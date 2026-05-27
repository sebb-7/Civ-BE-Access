-- CivBEAccess_HandlerStack.lua
-- LIFO stack of active UI input handlers. Owns the single ContextPtr:SetInputHandler
-- registration for each Lua context. Overlays push/pop; they never call SetInputHandler.
--
-- Handler shape (all fields except name are optional):
--   name             (string, required)  — used by pop() and logs
--   capturesAllInput (bool)              — swallow unhandled keys when true (modal default)
--   passthroughKeys  ({[nk]=true})       — even when capturesAllInput, let these through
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

-- ── Dispatch ──────────────────────────────────────────────────────────────────

local function _dispatch(uiMsg, wParam, lParam)
    if uiMsg ~= KeyEvents.KeyDown then return false end
    local nk    = tonumber(wParam) or wParam
    local ctrl  = UIManager and UIManager:GetControl() or false
    local shift = UIManager and UIManager:GetShift()   or false
    local alt   = UIManager and UIManager:GetAlt()     or false
    TRACE("HandlerStack", "DISPATCH", "vk=%s top=%s",
          tostring(nk), tostring(_stack[#_stack] and _stack[#_stack].name))
    for i = #_stack, 1, -1 do
        local h = _stack[i]
        -- passthroughKeys: let Escape (or other explicit keys) reach the engine
        -- even when capturesAllInput=true.
        if h.capturesAllInput and h.passthroughKeys and h.passthroughKeys[nk] then
            break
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
function HandlerStack.install()
    ContextPtr:SetInputHandler(_dispatch)
    TRACE("HandlerStack", "INSTALL", "ok")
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
