-- CivBEAccess_HandlerStack.lua
-- LIFO stack of active UI input handlers. Owns the single ContextPtr:SetInputHandler
-- registration for each Lua context. Overlays push/pop; they never call SetInputHandler.
--
-- Handler shape (all fields except name are optional):
--   name             (string, required)  — used by pop() and logs
--   capturesAllInput (bool)              — swallow unhandled keys when true (modal default)
--   passthroughKeys  ({[nk]=true} OR fn) — even when capturesAllInput, let these through.
--                                          Table form lists explicit codes; function form
--                                          is a predicate (e.g. KeyIsEsc) checked per-key.
--   passthroughEsc   (bool)              — shorthand for "let any Escape variant through".
--                                          Equivalent to passthroughKeys=KeyIsEsc but
--                                          centralises the helper lookup. PREFER this.
--   onActivate       (fn(self))          — fired on first push only
--   onResume         (fn(self))          — fired when a handler above is popped and this
--                                          handler is re-exposed; silent input restoration.
--                                          If nil, nothing happens (no re-announcement).
--   onSuspend        (fn(self))          — fired when something is pushed above this handler
--   onDeactivate     (fn(self))          — fired on pop/removal
--   handleKey        (fn(self,nk,ctrl,shift,alt) -> bool)  — return true = consumed
if HandlerStack then return end
HandlerStack = {}
include("CivBEAccess_Shared")
include("CivBEAccess_Keys")
TRACE_LOAD("HandlerStack")

local _stack = {}

-- ── Frame-block API (no-op stubs after this session's revert) ────────────────
-- Pre-session uncommitted work added isBlocked() / blockNextFrame() that
-- callers (PreGameAccess et al) rely on. Restored as inert stubs so the
-- contract holds without re-introducing whatever runtime behaviour they had.
function HandlerStack.isBlocked() return false end
function HandlerStack.blockNextFrame() end

-- ── Dispatch ──────────────────────────────────────────────────────────────────

local function _dispatch(uiMsg, wParam, lParam)
    if uiMsg ~= KeyEvents.KeyDown then return false end
    if HandlerStack.isBlocked() then return false end
    local nk    = tonumber(wParam) or wParam
    local ctrl  = UIManager and UIManager:GetControl() or false
    local shift = UIManager and UIManager:GetShift()   or false
    local alt   = UIManager and UIManager:GetAlt()     or false
    TRACE("HandlerStack", "DISPATCH", "vk=%s top=%s",
          tostring(nk), tostring(_stack[#_stack] and _stack[#_stack].name))
    for i = #_stack, 1, -1 do
        local h = _stack[i]
        -- passthroughKeys: let specific keys reach the engine even when
        -- capturesAllInput=true. Two forms supported:
        --   passthroughKeys = { [27] = true }  -- explicit table of codes
        --   passthroughKeys = KeyIsEsc          -- predicate function(nk)->bool
        -- Plus a shorthand: passthroughEsc = true ⇒ KeyIsEsc(nk) automatically.
        -- The shorthand exists because Escape is by far the most common
        -- passthrough; pinning it to KeyIsEsc means a single edit in Keys.lua
        -- (e.g. adding vk=103 for this user's keyboard) lights up every
        -- screen at once, instead of every screen having to list every code.
        if h.capturesAllInput then
            local letThrough = false
            if h.passthroughEsc and KeyIsEsc and KeyIsEsc(nk) then
                letThrough = true
            elseif type(h.passthroughKeys) == "function" then
                letThrough = h.passthroughKeys(nk) == true
            elseif h.passthroughKeys and h.passthroughKeys[nk] then
                letThrough = true
            end
            if letThrough then break end
        end
        local consumed = false
        if h.handleKey then
            local ok, ret = pcall(h.handleKey, h, nk, ctrl, shift, alt)
            if not ok then
                print("ACCESSIBILITY: ERROR HandlerStack [" .. tostring(h.name) .. "]: " .. tostring(ret))
            elseif ret == true then
                consumed = true
            end
        end
        if consumed then return true end
        if h.capturesAllInput then return true end  -- barrier: swallow unhandled
    end
    return false
end

-- ── Public API ────────────────────────────────────────────────────────────────

--- Register the single dispatch hook with the current ContextPtr.
--- Call once at boot (idempotent — each call replaces the prior registration).
-- ── Cross-VM single-installer guard ─────────────────────────────────────────
-- Problem: CivBE pre-creates multiple sibling Lua VMs per popup that all share
-- one C++ ContextPtr. Each VM calling SetInputHandler corrupts the UIManager
-- input-preprocessor linked list → EXCEPTION_ACCESS_VIOLATION.
--
-- Solution: LuaEvents request-response mutex, scoped to the ContextPtr.
-- LuaEvents fire synchronously across all Lua VMs (proven in production).
-- tostring(ContextPtr) is unique per C++ object — sibling VMs sharing a C++
-- ContextPtr produce the SAME string; independent popups produce different ones.
--
-- Protocol:
--   install() fires CivBEAccess_InputQuery(ctx_id) before touching SetInputHandler.
--   Any already-installed VM with the same ctx_id responds by firing
--   CivBEAccess_InputClaim(ctx_id) synchronously, setting _sibling_claimed=true.
--   If _sibling_claimed, we skip SetInputHandler and mark ourselves as done.
--   If we DO install, we broadcast CivBEAccess_InputClaim so all registered
--   siblings (loaded before us) also mark themselves as done.
--
-- This replaces the TryClaimInstall proxy guard which is always n/a because
-- CivBEAccess injection never reached the sibling VMs.

local _installed      = false
local _sibling_claimed = false
local _ctx_id = (ContextPtr ~= nil) and tostring(ContextPtr) or ("noCtx_" .. math.random(1,999999))

-- ── Register listener: hear when any sibling (same ctx) claims install ───────
pcall(function()
    if LuaEvents and LuaEvents.CivBEAccess_InputClaim then
        LuaEvents.CivBEAccess_InputClaim.Add(function(ctx)
            if ctx == _ctx_id then _sibling_claimed = true end
        end)
    end
end)

-- ── Register responder: reply to queries from sibling VMs ────────────────────
pcall(function()
    if LuaEvents and LuaEvents.CivBEAccess_InputQuery then
        LuaEvents.CivBEAccess_InputQuery.Add(function(ctx)
            if ctx == _ctx_id and _installed then
                -- A sibling is asking; we're installed — tell them to skip.
                pcall(function() LuaEvents.CivBEAccess_InputClaim(ctx) end)
            end
        end)
    end
end)

function HandlerStack.install()
    if _installed then return end
    local _cbe = type(CivBEAccess) == "table"
    TRACE("HandlerStack", "INSTALL_PROBE",
          "CivBEAccess=%s TryClaim=%s GetTick=%s Screen_Push=%s Screen_Peek=%s tolk=%s globals=%s",
          type(CivBEAccess),
          _cbe and type(CivBEAccess.TryClaimInstall) or "n/a",
          _cbe and type(CivBEAccess.GetTickCount) or "n/a",
          _cbe and type(CivBEAccess.Screen_Push) or "n/a",
          _cbe and type(CivBEAccess.Screen_Peek) or "n/a",
          type(tolk),
          type(_G) == "table" and type(rawget(_G, "CivBEAccess")) or "noG")

    -- Query: are any sibling VMs already installed for our ContextPtr?
    -- Fires synchronously; any installed sibling responds before we proceed.
    pcall(function()
        if LuaEvents and LuaEvents.CivBEAccess_InputQuery then
            LuaEvents.CivBEAccess_InputQuery(_ctx_id)
        end
    end)

    if _sibling_claimed then
        _installed = true   -- sibling owns handler for this ContextPtr; we skip
        TRACE("HandlerStack", "INSTALL", "skip (sibling owns ctx %s via LuaEvent)", _ctx_id)
        return
    end

    -- Proxy guard: TryClaimInstall reads the C++ ContextPtr address and uses a
    -- process-global table to deduplicate across all sibling VMs.
    -- Primary: CivBEAccess.TryClaimInstall (nil if injection missed this VM).
    -- Fallback: ACCBEPlanetVkQueue.TryClaimInstall (shared table the proxy
    --   populates for ALL VMs including siblings; always reachable).
    local _tryClaimFn = (CivBEAccess and CivBEAccess.TryClaimInstall)
                     or (ACCBEPlanetVkQueue and ACCBEPlanetVkQueue.TryClaimInstall)
    if _tryClaimFn then
        local ok, claim = pcall(_tryClaimFn)
        if ok and (claim == 0 or claim == false) then
            _installed = true
            TRACE("HandlerStack", "INSTALL", "skip (claimed by sibling via TryClaimInstall)")
            return
        end
    end

    ContextPtr:SetInputHandler(_dispatch)
    _installed = true
    TRACE("HandlerStack", "INSTALL", "ok ctx=%s", _ctx_id)

    -- Broadcast: sibling VMs that were already listening (loaded before us)
    -- now mark themselves as done so they won't call SetInputHandler either.
    pcall(function()
        if LuaEvents and LuaEvents.CivBEAccess_InputClaim then
            LuaEvents.CivBEAccess_InputClaim(_ctx_id)
        end
    end)
end

--- Push a handler onto the stack.
--- Supports both new-style (table) and legacy (fn, name) signatures.
---   HandlerStack.push({ name="X", capturesAllInput=true, handleKey=fn, ... })
---   HandlerStack.push(fn, "X")   -- legacy: fn(nk, mods) where mods is a bitmask
function HandlerStack.push(handler_or_fn, legacy_name)
    local h
    if type(handler_or_fn) == "function" then
        local fn = handler_or_fn
        local nm = legacy_name or "unnamed"
        h = {
            name             = nm,
            capturesAllInput = false,
            handleKey        = function(self, nk, ctrl, shift, alt)
                local mods = (shift and 1 or 0) + (ctrl and 2 or 0) + (alt and 4 or 0)
                local ok, ret = pcall(fn, nk, mods)
                if not ok then
                    print("ACCESSIBILITY: ERROR HandlerStack [" .. nm .. "]: " .. tostring(ret))
                    return false
                end
                return ret ~= false
            end,
        }
    else
        h = handler_or_fn
        h.name = h.name or legacy_name or "unnamed"
    end
    -- Notify current top it is losing focus
    local prev = _stack[#_stack]
    if prev and prev.onSuspend then pcall(prev.onSuspend, prev) end
    _stack[#_stack + 1] = h
    TRACE("HandlerStack", "PUSH", h.name)
    if h.onActivate then pcall(h.onActivate, h) end
end

--- Pop the first handler with the given name (from top of stack).
--- Fires onDeactivate on the popped handler, then onResume (not onActivate) on the
--- new top — the re-exposed handler silently resumes input without re-announcing.
function HandlerStack.pop(name)
    for i = #_stack, 1, -1 do
        if _stack[i].name == name then
            local h = _stack[i]
            table.remove(_stack, i)
            TRACE("HandlerStack", "POP", name)
            if h.onDeactivate then pcall(h.onDeactivate, h) end
            local newTop = _stack[#_stack]
            if newTop and newTop.onResume then pcall(newTop.onResume, newTop) end
            return
        end
    end
    TRACE("HandlerStack", "POP_MISS", name or "nil")
end

--- Remove the first handler with the given name, anywhere in the stack,
--- without firing onActivate on the new top (used by boot cleanup).
function HandlerStack.removeByName(name)
    for i = #_stack, 1, -1 do
        if _stack[i].name == name then
            local h = _stack[i]
            table.remove(_stack, i)
            if h.onDeactivate then pcall(h.onDeactivate, h) end
            return
        end
    end
end

--- Returns the top handler or nil.
function HandlerStack.peek()
    return _stack[#_stack]
end

--- Name of the top handler or nil.
function HandlerStack.active_name()
    local top = _stack[#_stack]
    return top and top.name or nil
end

--- Returns an ordered list of handler names (bottom of stack → top).
--- Safe to call at any time. Used by tests and diagnostics.
function HandlerStack.snapshot()
    local out = {}
    for i, h in ipairs(_stack) do
        out[i] = h.name or "unnamed"
    end
    return out
end

--- Returns the current stack depth.
function HandlerStack.size()
    return #_stack
end

--- Check stack integrity. Returns (ok, issues) where issues is a list of strings.
--- Detects: nil names, duplicate names, non-table entries.
--- Intended for test assertions and diagnostic logging only.
function HandlerStack.assertIntegrity()
    local seen = {}
    local issues = {}
    for i, h in ipairs(_stack) do
        if type(h) ~= "table" then
            issues[#issues + 1] = "index " .. i .. " is not a table"
        elseif h.name == nil then
            issues[#issues + 1] = "handler at index " .. i .. " has nil name"
        elseif seen[h.name] then
            issues[#issues + 1] = "duplicate name at indices "
                .. seen[h.name] .. " and " .. i .. ": " .. tostring(h.name)
        else
            seen[h.name] = i
        end
    end
    return #issues == 0, issues
end

--- Backward-compatibility aliases so FrontEnd modules using Input.xxx keep working.
--- Input.push / pop / install / active_name / removeByName all route here.
Input = HandlerStack
