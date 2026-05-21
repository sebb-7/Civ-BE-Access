-- CivBEAccess_Input.lua
-- Keyboard handler stack with modifier-key tracking and binding-table support.
--
-- Backwards-compatible with the original push(fn, name) convention.
-- The new style uses a handler table:
--
--   Input.push({
--       name             = "MyHandler",
--       capturesAllInput = true,
--       passthroughKeys  = { [Keys.VK_ESCAPE] = true },
--       bindings         = {
--           Input.bind(Keys.Q, Input.MOD_NONE,  fn_move_nw, "Move cursor NW"),
--           Input.bind(Keys.S, Input.MOD_SHIFT, fn_coords,  "Coordinates"),
--       },
--   })
--
-- Modifier constants are exposed as Input.MOD_NONE / MOD_SHIFT / MOD_CTRL / MOD_ALT.
-- Modifier state is tracked by watching VK_SHIFT / VK_CONTROL / VK_MENU key events.
if Input then return end
Input = {}

-- ── Modifier constants ────────────────────────────────────────────────────────
local MOD_NONE  = 0
local MOD_SHIFT = 1
local MOD_CTRL  = 2
local MOD_ALT   = 4

Input.MOD_NONE  = MOD_NONE
Input.MOD_SHIFT = MOD_SHIFT
Input.MOD_CTRL  = MOD_CTRL
Input.MOD_ALT   = MOD_ALT

-- Windows VK codes for modifier keys (same in HavokScript / CivBE)
local VK_SHIFT   = 16
local VK_CONTROL = 17
local VK_MENU    = 18   -- Alt / Menu key

-- ── Internal state ────────────────────────────────────────────────────────────
local _stack = {}
local _shift = false
local _ctrl  = false
local _alt   = false

local function _getMods()
    local m = 0
    if _shift then m = m + MOD_SHIFT end
    if _ctrl  then m = m + MOD_CTRL  end
    if _alt   then m = m + MOD_ALT   end
    return m
end

-- ── Binding index builder ─────────────────────────────────────────────────────
-- Converts the flat bindings list into a two-level lookup:
--   handler._index[keycode][mods] = fn
-- so each dispatch is two table lookups instead of a linear scan.
local function _buildIndex(h)
    if not h.bindings then return end
    h._index = {}
    for _, b in ipairs(h.bindings) do
        local k = b.key
        if k then
            if not h._index[k] then h._index[k] = {} end
            h._index[k][b.mods or MOD_NONE] = b.fn
        end
    end
end

-- ── Dispatch ──────────────────────────────────────────────────────────────────
-- Called on every key event by ContextPtr:SetInputHandler.
local function _dispatch(msg, key)
    -- Update modifier state on BOTH KeyDown and KeyUp so the flags stay
    -- accurate when the user releases Shift/Ctrl/Alt before the next press.
    if key == VK_SHIFT   then _shift = (msg == KeyEvents.KeyDown); return false end
    if key == VK_CONTROL then _ctrl  = (msg == KeyEvents.KeyDown); return false end
    if key == VK_MENU    then _alt   = (msg == KeyEvents.KeyDown); return false end

    -- Only dispatch actual key-down events to handlers.
    if msg ~= KeyEvents.KeyDown then return false end

    local mods = _getMods()

    -- Walk the stack top-to-bottom. The topmost handler gets first crack.
    for i = #_stack, 1, -1 do
        local h = _stack[i]

        -- passthroughKeys: when capturesAllInput is true, certain keys are
        -- deliberately not consumed by this handler so the engine can still
        -- handle them (F-keys, Escape, etc.).
        if h.capturesAllInput and h.passthroughKeys and h.passthroughKeys[key] then
            break   -- fall out of loop; engine handles it
        end

        -- 1. Try the binding table (new-style handlers).
        local fn = nil
        if h._index then
            local byKey = h._index[key]
            if byKey then fn = byKey[mods] end
        end
        if fn then
            local ok, err = pcall(fn)
            if not ok then
                print("ACCESSIBILITY: ERROR Input [" .. tostring(h.name) .. "]: " .. tostring(err))
            end
            return true  -- consumed
        end

-- 2. Try the legacy raw fn (called with key, mods).
--    Return anything other than false to consume the key; return false so the
--    dispatcher tries lower stack entries / default Forge routing.
        if h.fn then
            -- Legacy handlers may return false to defer to lower stack entries /
            -- the engine handler (matching Options/DLC callers that already return booleans).
            local ok, ret = pcall(h.fn, key, mods)
            if not ok then
                print("ACCESSIBILITY: ERROR Input [" .. tostring(h.name) .. "]: " .. tostring(ret))
            elseif ret ~= false then
                return true
            end
            -- ret == false: fall through and try handlers below / default routing.
        end

        -- 3. No binding matched and no raw fn.
        --    capturesAllInput: block the key (don't pass to lower handlers or engine).
        --    Otherwise: fall through to the next handler down.
        if h.capturesAllInput then
            return true  -- blocked
        end
    end
    return false  -- no handler consumed the key
end

-- ── Public API ────────────────────────────────────────────────────────────────

--- Register the single dispatch hook with the current ContextPtr.
--- Call once per Context (safe to call multiple times — replaces prior hook).
function Input.install()
    ContextPtr:SetInputHandler(_dispatch)
end

--- Create a binding entry for a handler's bindings table.
--- key   — virtual key code (e.g. Keys.Q, Keys.VK_RETURN)
--- mods  — modifier mask   (Input.MOD_NONE, MOD_SHIFT, MOD_CTRL, MOD_ALT,
---                          or sums like MOD_SHIFT + MOD_CTRL)
--- fn    — function()      called with no arguments when the chord fires
--- desc  — optional string for the help system
function Input.bind(key, mods, fn, desc)
    return { key = key, mods = mods or MOD_NONE, fn = fn, desc = desc or "" }
end

--- Push a handler onto the stack.
---
--- New style: Input.push(table)  where table has the fields shown at the top.
--- Old style: Input.push(fn, name)  — fn(key, mods) is called for every key.
function Input.push(handler_or_fn, name)
    local h
    if type(handler_or_fn) == "function" then
        -- Legacy convention keeps working unchanged.
        h = { fn = handler_or_fn, name = name or "unnamed", capturesAllInput = false }
    else
        h = handler_or_fn
        h.name = h.name or name or "unnamed"
    end
    _buildIndex(h)
    _stack[#_stack + 1] = h
end

--- Pop the top handler if its name matches (or unconditionally if name is nil).
function Input.pop(name)
    if #_stack == 0 then return end
    if name == nil or _stack[#_stack].name == name then
        _stack[#_stack] = nil
    end
end

--- Remove the first handler with the given name, anywhere in the stack.
--- Used by the boot to evict a stale Baseline from a prior game load.
function Input.removeByName(name)
    for i = #_stack, 1, -1 do
        if _stack[i].name == name then
            table.remove(_stack, i)
            return
        end
    end
end

--- Name of the top handler, or nil.
function Input.active_name()
    local top = _stack[#_stack]
    return top and top.name or nil
end

--- Current modifier mask (readable from within a binding fn if needed).
function Input.getMods()  return _getMods() end
function Input.isShift()  return _shift end
function Input.isCtrl()   return _ctrl  end
function Input.isAlt()    return _alt   end
