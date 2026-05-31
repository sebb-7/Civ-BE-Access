-- CivBEAccess_Foreground.lua
-- Cross-state single-foreground-owner protocol. Makes the accessible overview
-- menus MUTUALLY EXCLUSIVE: opening one closes whichever was open before, so
-- you never end up with stacked menus (open Economic, press F4 → Diplomacy
-- opens and Economic closes; Escape → back to the map).
--
-- WHY LuaEvents and not the C-side Screen registry: every overview popup runs
-- in its OWN lua_State (separate Lua context). Plain globals and Lua tables do
-- not cross states, and the proxy's CivBEAccess/Screen_* C registry is nil in
-- every UI VM (see docs/civbe/proxy-injection-findings.md). `LuaEvents` IS an
-- engine-backed bus that genuinely crosses states (already proven in production
-- by CivBEAccess_GameReady and CivBEAccess_ModalOpen). So foreground hand-off
-- rides LuaEvents.CivBEAccess_ScreenForeground.
--
-- Protocol:
--   * A screen calls Foreground.claim(name, closeFn) from its onActivate.
--     This records the local owner and broadcasts the claim to every state.
--   * Each OTHER state that currently holds a foreground screen receives the
--     broadcast; since the new owner's name differs from its own, it calls its
--     stored closeFn to close itself. The new screen is now the sole foreground.
--   * A screen calls Foreground.release(name) from its onDeactivate. This only
--     clears the local claim (no broadcast) so a later, unrelated claim never
--     fires a stale close against a screen that is already gone.
--
-- closeFn is supplied by each screen because every screen closes differently
-- (engine processed-popup event, OnClose(), HideWindow(), HandlerStack.pop).
-- Foreground stays close-mechanism-agnostic: it only decides WHEN to close.
if CivBEAccess_Foreground then return end
CivBEAccess_Foreground = {}

include("CivBEAccess_Shared")
if TRACE_LOAD then TRACE_LOAD("Foreground") end

-- Per-state ownership. A single Lua context shows at most one of our tracked
-- overviews at a time, so one local slot is sufficient.
local _local_name  = nil    -- name of the foreground screen owned by THIS state
local _local_close = nil    -- function() that closes it, or nil
local _suppress    = false  -- reentrancy guard while we close ourselves
local _seq         = 0      -- monotonic claim counter (diagnostics / echo skip)

local function _broadcast(name, seq)
    if not LuaEvents or not LuaEvents.CivBEAccess_ScreenForeground then return end
    local ok, err = pcall(function() LuaEvents.CivBEAccess_ScreenForeground(name, seq) end)
    if not ok then
        print("ACCESSIBILITY: ERROR Foreground.broadcast [" .. tostring(name) .. "]: " .. tostring(err))
    end
end

-- ── Incoming claim handler (may originate from any state) ───────────────────────

local function _on_foreground(name, seq)
    -- Ignore the echo of our own broadcast and any re-claim of the screen we
    -- already own; only a DIFFERENT screen taking the foreground closes us.
    if _suppress then return end
    if _local_name == nil then return end
    if name == _local_name then return end

    local closer  = _local_close
    local closing  = _local_name
    -- Clear local ownership BEFORE closing so the close's own onDeactivate /
    -- release(name) does not double-fire or re-enter.
    _local_name  = nil
    _local_close = nil

    if closer then
        _suppress = true
        local ok, err = pcall(closer)
        _suppress = false
        if not ok then
            print("ACCESSIBILITY: ERROR Foreground.close [" .. tostring(closing) .. "]: " .. tostring(err))
        end
    end
    if TRACE then
        TRACE("Foreground", "AUTOCLOSE", "%s for=%s seq=%s",
              tostring(closing), tostring(name), tostring(seq))
    end
end

-- ── Public API ──────────────────────────────────────────────────────────────────

--- Claim the foreground for `name`. closeFn (optional) is invoked in THIS state
--- if another screen later claims the foreground, so this screen closes cleanly.
function CivBEAccess_Foreground.claim(name, closeFn)
    if type(name) ~= "string" or name == "" then return end
    _local_name  = name
    _local_close = (type(closeFn) == "function") and closeFn or nil
    _seq = _seq + 1
    if TRACE then TRACE("Foreground", "CLAIM", "%s seq=%d", name, _seq) end
    _broadcast(name, _seq)
end

--- Release the foreground claim for `name` (call from onDeactivate). Clears the
--- local claim without broadcasting a new owner, so no stale close can fire.
function CivBEAccess_Foreground.release(name)
    if _local_name == name then
        _local_name  = nil
        _local_close = nil
        if TRACE then TRACE("Foreground", "RELEASE", "%s", tostring(name)) end
    end
end

--- Name of the foreground screen owned by THIS state, or nil.
function CivBEAccess_Foreground.current()
    return _local_name
end

pcall(function()
    if LuaEvents and LuaEvents.CivBEAccess_ScreenForeground then
        LuaEvents.CivBEAccess_ScreenForeground.Add(_on_foreground)
    end
end)

-- ── Test seams ────────────────────────────────────────────────────────────────

--- Reset all per-state foreground state. Tests only.
function CivBEAccess_Foreground._reset()
    _local_name  = nil
    _local_close = nil
    _suppress    = false
    _seq         = 0
end

--- Drive an incoming foreground claim as if from another state, without needing
--- a live LuaEvents bus. Tests only.
function CivBEAccess_Foreground._inject(name, seq)
    _on_foreground(name, seq)
end
