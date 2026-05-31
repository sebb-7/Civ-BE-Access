-- CivBEAccess_Screen.lua
-- Process-wide screen-stack wrapper. Backed by the C-side registry in
-- civbeaccess_lib.c (functions CivBEAccess.Screen_*). This Lua module is the
-- only public API screens should use; the raw C primitives are intentionally
-- not documented for direct use.
--
-- WHY process-wide via C: CivBE creates separate lua_State* instances per
-- popup context (proven by the TryClaimInstall saga). Lua tables cannot cross
-- state boundaries, so a single source of truth for "what screen is on top
-- right now" must live in C. Per-state Lua wrappers query the same C store.
--
-- Contract for every screen handler (see also CivBEAccess_HandlerStack):
--   - Provide _envProbe = function() return CivBEAccess ~= nil end
--     (or similar closure over a module global that goes nil on Context wipe)
--   - Implement onActivate(self) that calls Speech.say to re-establish
--     orientation when this screen becomes the top.
--   - Clear stateful upvalues in onDeactivate so a re-push starts clean.
--
-- Composition shapes:
--   modal              true  → captures all input subject to passthroughKeys
--   scanner_transparent true → Scanner / cursor layer underneath stays live
--                              (Civ V Access "beaconsTransparent" pattern;
--                               solves Move-mode + scanner coexistence).
--
-- top_seq + setOnMutated:
--   The stack carries a monotonically increasing top_seq, bumped on every
--   mutation. The local observer (set_on_mutated) fires synchronously after
--   mutations made FROM THIS state. Cross-state mutations are observed by
--   polling top_seq once per tick (TickPump does this for us).
if CivBEAccess_Screen then return end
CivBEAccess_Screen = {}

include("CivBEAccess_Shared")
if TRACE_LOAD then TRACE_LOAD("Screen") end

local _C = CivBEAccess  -- captured at load time; closures see proxy injection

-- Local resume-listener: name → function(snapshot). Fires when this state's
-- tick observes that the C-side top_seq changed and the new top is owned by
-- a screen this state knows about.
local _resume_listeners = {}

-- Local escape-listener: name → function(). Fires when Screen.escape() is
-- invoked while this name is top AND owned by this state.
local _escape_listeners = {}

-- Single-slot stack-mutation observer (Civ V Access setOnMutated pattern).
local _on_mutated = nil

-- Owner-state identity. Each state generates its own ID at module load.
-- Used so cross-state queries can distinguish "is the top mine or someone
-- else's?" without needing a real lua_State* pointer in Lua.
local function _gen_state_id()
    -- Random + tick gives enough uniqueness across the ~3 popup VMs.
    local tick = (_C and _C.GetTickCount and _C.GetTickCount()) or 0
    -- Stir with a non-determinism source (tostring of a fresh table — its
    -- heap address is state-local and stable for the life of the state).
    local stir = tostring({})
    return tostring(tick) .. ":" .. stir
end

CivBEAccess_Screen._state_id = _gen_state_id()

-- ── Pure-Lua fallback ─────────────────────────────────────────────────────────
-- When the proxy is not loaded (offline tests, or proxy missing), we still
-- need *some* stack to keep handlers functioning within one state. This
-- fallback is per-state — cross-state coordination is gone, but everything
-- else works. The fallback is NEVER used when the C-side registry exists.
local _fallback = nil
local function _ensure_fallback()
    if _fallback then return end
    _fallback = { entries = {}, seq = 0 }
end

local function _have_c()
    return _C and _C.Screen_Push and _C.Screen_Peek
end

-- ── Public API ────────────────────────────────────────────────────────────────

--- Push a screen onto the stack.
--- opts = {
---   modal               = bool   (default false),
---   scanner_transparent = bool   (default false),
---   engine_popup_type   = int    (-1 = none; ButtonPopupTypes value for engine popups),
---   on_activate         = fn()   (optional; registers _resume_listeners[name]),
---   on_escape           = fn()   (optional; registers _escape_listeners[name]),
--- }
--- Returns true if pushed, false if name was already on the stack.
function CivBEAccess_Screen.push(name, opts)
    if type(name) ~= "string" or name == "" then return false end
    opts = opts or {}
    local modal       = opts.modal and 1 or 0
    local transparent = opts.scanner_transparent and 1 or 0
    local engine_t    = opts.engine_popup_type or -1

    if opts.on_activate then _resume_listeners[name] = opts.on_activate end
    if opts.on_escape   then _escape_listeners[name] = opts.on_escape   end

    local pushed
    if _have_c() then
        pushed = _C.Screen_Push(name, CivBEAccess_Screen._state_id,
                                modal, transparent, engine_t) == 1
    else
        _ensure_fallback()
        for _, e in ipairs(_fallback.entries) do
            if e.name == name then return false end
        end
        _fallback.entries[#_fallback.entries + 1] = {
            name = name,
            owner_state_id = CivBEAccess_Screen._state_id,
            modal = modal == 1,
            scanner_transparent = transparent == 1,
            engine_popup_type = engine_t,
            engine_owned = false,
        }
        _fallback.seq = _fallback.seq + 1
        pushed = true
    end

    if pushed and _on_mutated then pcall(_on_mutated, "push", name) end
    if TRACE then TRACE("Screen", "PUSH", "%s pushed=%s", name, tostring(pushed)) end
    return pushed
end

--- Pop first match from top. Returns true if popped.
function CivBEAccess_Screen.pop(name)
    if type(name) ~= "string" then return false end
    local popped
    if _have_c() then
        popped = _C.Screen_Pop(name) == 1
    else
        _ensure_fallback()
        popped = false
        for i = #_fallback.entries, 1, -1 do
            if _fallback.entries[i].name == name then
                table.remove(_fallback.entries, i)
                _fallback.seq = _fallback.seq + 1
                popped = true
                break
            end
        end
    end
    if popped and _on_mutated then pcall(_on_mutated, "pop", name) end
    if TRACE then TRACE("Screen", "POP", "%s popped=%s", name, tostring(popped)) end
    return popped
end

--- Atomic pop-top + push. Use when one screen replaces another (F-key
--- overviews replacing each other). Returns true if push succeeded.
function CivBEAccess_Screen.replace(name, opts)
    local top = CivBEAccess_Screen.peek()
    if top and top.name then
        CivBEAccess_Screen.pop(top.name)
    end
    return CivBEAccess_Screen.push(name, opts)
end

--- Pop everything above the named entry (Civ V Access popAbove).
--- Does NOT pop the target itself. Returns count popped.
function CivBEAccess_Screen.pop_above(name)
    if type(name) ~= "string" then return 0 end
    if _have_c() then
        return _C.Screen_PopAbove(name)
    end
    _ensure_fallback()
    local target_idx
    for i, e in ipairs(_fallback.entries) do
        if e.name == name then target_idx = i; break end
    end
    if not target_idx then return 0 end
    local removed = 0
    while #_fallback.entries > target_idx do
        table.remove(_fallback.entries)
        removed = removed + 1
    end
    if removed > 0 then
        _fallback.seq = _fallback.seq + 1
        if _on_mutated then pcall(_on_mutated, "pop_above", name) end
    end
    return removed
end

--- Top of stack or nil. Returned table is a snapshot (safe to mutate caller-side).
function CivBEAccess_Screen.peek()
    if _have_c() then
        local name, owner, modal, transparent, engine_owned, engine_t, depth =
            _C.Screen_Peek()
        if not name then return nil end
        return {
            name = name,
            owner_state_id = owner,
            modal = modal == 1,
            scanner_transparent = transparent == 1,
            engine_owned = engine_owned == 1,
            engine_popup_type = engine_t,
            depth = depth,
        }
    end
    _ensure_fallback()
    local e = _fallback.entries[#_fallback.entries]
    if not e then return nil end
    return {
        name = e.name,
        owner_state_id = e.owner_state_id,
        modal = e.modal,
        scanner_transparent = e.scanner_transparent,
        engine_owned = e.engine_owned,
        engine_popup_type = e.engine_popup_type,
        depth = #_fallback.entries,
    }
end

--- O(n) but n≤32 in practice.
function CivBEAccess_Screen.is_top(name)
    local top = CivBEAccess_Screen.peek()
    return top ~= nil and top.name == name
end

function CivBEAccess_Screen.contains(name)
    if _have_c() then
        return _C.Screen_Contains(name) == 1
    end
    _ensure_fallback()
    for _, e in ipairs(_fallback.entries) do
        if e.name == name then return true end
    end
    return false
end

--- Monotonic int bumped on every mutation. Per-tick polling target for
--- cross-state resume detection.
function CivBEAccess_Screen.top_seq()
    if _have_c() then return _C.Screen_TopSeq() end
    _ensure_fallback()
    return _fallback.seq
end

--- Ordered list of names, bottom→top. For tests and diagnostics.
function CivBEAccess_Screen.snapshot()
    if _have_c() then
        local n = _C.Screen_Depth()
        local out = {}
        for i = 1, n do
            out[i] = _C.Screen_NameAt(i)
        end
        return out
    end
    _ensure_fallback()
    local out = {}
    for i, e in ipairs(_fallback.entries) do out[i] = e.name end
    return out
end

function CivBEAccess_Screen.depth()
    if _have_c() then return _C.Screen_Depth() end
    _ensure_fallback()
    return #_fallback.entries
end

--- Evict all entries owned by a state. Called by purge_dead_env when a
--- handler's _envProbe says its home Context is gone.
function CivBEAccess_Screen.purge_state(owner_state_id)
    if not owner_state_id then return 0 end
    if _have_c() then
        local n = _C.Screen_PurgeState(owner_state_id)
        if n > 0 and _on_mutated then pcall(_on_mutated, "purge", owner_state_id) end
        return n
    end
    _ensure_fallback()
    local removed = 0
    for i = #_fallback.entries, 1, -1 do
        if _fallback.entries[i].owner_state_id == owner_state_id then
            table.remove(_fallback.entries, i)
            removed = removed + 1
        end
    end
    if removed > 0 then
        _fallback.seq = _fallback.seq + 1
        if _on_mutated then pcall(_on_mutated, "purge", owner_state_id) end
    end
    return removed
end

--- Single-slot observer for any local mutation. Replaces any prior listener.
function CivBEAccess_Screen.set_on_mutated(fn)
    _on_mutated = fn
end

--- Fire Escape semantics on the current top.
--- If top is owned by this state and has a registered on_escape, calls it.
--- If top is owned by another state, returns false (the engine routes
--- Escape to the focused context — defense-in-depth only).
function CivBEAccess_Screen.escape()
    local top = CivBEAccess_Screen.peek()
    if not top then return false end
    if top.owner_state_id ~= CivBEAccess_Screen._state_id then return false end
    local cb = _escape_listeners[top.name]
    if cb then
        local ok, err = pcall(cb)
        if not ok then
            print("ACCESSIBILITY: ERROR Screen.escape [" .. top.name .. "]: " .. tostring(err))
            return false
        end
        return true
    end
    -- No registered escape callback: default to pop.
    return CivBEAccess_Screen.pop(top.name)
end

--- TickPump-driven: detect "top changed since last tick" and run the resume
--- listener for the new top if owned by this state.
local _last_seq = -1
function CivBEAccess_Screen._tick()
    local seq = CivBEAccess_Screen.top_seq()
    if seq == _last_seq then return end
    _last_seq = seq
    local top = CivBEAccess_Screen.peek()
    if not top then return end
    if top.owner_state_id ~= CivBEAccess_Screen._state_id then return end
    local cb = _resume_listeners[top.name]
    if cb then
        local ok, err = pcall(cb, top)
        if not ok then
            print("ACCESSIBILITY: ERROR Screen.onActivate [" .. top.name .. "]: " .. tostring(err))
        end
    end
end

-- ── Backward-compat alias ────────────────────────────────────────────────────
-- HandlerStack and other modules will reference `Screen` directly for brevity.
Screen = CivBEAccess_Screen
