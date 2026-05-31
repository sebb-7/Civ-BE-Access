-- Per-context state for the current Lua state only.
-- Each CivBE context (FrontEnd, InGame, etc.) is an isolated Lua state —
-- nothing here is visible across contexts.
if CivBEAccess_Shared then return end

CivBEAccess_Shared = {}

-- Arbitrary key/value store; consumers use their own namespaced keys.
local _state = {}

function CivBEAccess_Shared.get(key)
    return _state[key]
end

function CivBEAccess_Shared.set(key, value)
    _state[key] = value
end

function CivBEAccess_Shared.clear(key)
    _state[key] = nil
end

-- ============================================================
-- CivBEAccess Unified Trace System
-- Every module calls TRACE() instead of bare print().
-- Output format:  CIVBEACCESS_TRACE: [Module] Event data
-- This prefix is mirrored to proxy_debug.log automatically.
-- ============================================================
--- Phase-1 debug alias: CIVBE_TRACE("INPUT", screen, key) → TRACE(screen, "INPUT", key)
function CIVBE_TRACE(kind, ...)
    TRACE(tostring(kind or "TRACE"), ...)
end

function TRACE(module, event, ...)
    local args = {...}
    local msg
    if #args == 0 then
        msg = ""
    elseif type(args[1]) == "string" and args[1]:find("%%") then
        local ok, s = pcall(string.format, args[1], unpack(args, 2))
        msg = ok and s or table.concat(args, " ")
    else
        local parts = {}
        for _, v in ipairs(args) do parts[#parts+1] = tostring(v) end
        msg = table.concat(parts, " ")
    end
    print(string.format("CIVBEACCESS_TRACE: [%s] %s %s", tostring(module), tostring(event), msg))
end

-- Call at top of every InputHandler before any branching.
function TRACE_KEY(module, wParam)
    local vkn = tonumber(wParam)
    local ctrl  = false
    local shift = false
    local alt   = false
    pcall(function() ctrl  = UIManager:GetControl() end)
    pcall(function() shift = UIManager:GetShift() end)
    pcall(function() alt   = UIManager:GetAlt() end)
    TRACE(module, "KEY",
        "vk=%s(%s) ctrl=%s shift=%s alt=%s",
        tostring(wParam), tostring(vkn),
        tostring(ctrl), tostring(shift), tostring(alt))
end

-- Call at top of every module file to confirm it loaded.
function TRACE_LOAD(module, version)
    TRACE(module, "LOAD", "v=%s", tostring(version or "1"))
end

-- ============================================================
-- DIAGNOSTIC: Dump all Keys constants to identify VK codes
-- Remove after docs/key-consumption.md is complete
-- ============================================================
function DumpAllKeyConstants()
    local names = {
        -- Navigation
        "VK_PRIOR","VK_NEXT","VK_HOME","VK_END","VK_INSERT","VK_DELETE",
        "VK_LEFT","VK_UP","VK_RIGHT","VK_DOWN",
        "VK_RETURN","VK_ESCAPE","VK_SPACE","VK_BACK","VK_TAB",
        -- Modifiers
        "VK_SHIFT","VK_CONTROL","VK_MENU",
        -- Letters (especially O, R, S, T, U for arrow remapping)
        "VK_A","VK_O","VK_R","VK_S","VK_T","VK_U","VK_V","VK_W",
        -- Digits
        "VK_0","VK_1","VK_2","VK_3","VK_4","VK_5","VK_6","VK_7","VK_8","VK_9",
        -- Numpad
        "VK_NUMPAD0","VK_NUMPAD1","VK_NUMPAD2","VK_NUMPAD3","VK_NUMPAD4",
        "VK_NUMPAD5","VK_NUMPAD6","VK_NUMPAD7","VK_NUMPAD8","VK_NUMPAD9",
        -- Function keys
        "VK_F1","VK_F2","VK_F3","VK_F4","VK_F5","VK_F6",
        -- OEM
        "VK_OEM_1","VK_OEM_2","VK_OEM_3","VK_OEM_4","VK_OEM_5",
        "VK_OEM_6","VK_OEM_7","VK_OEM_COMMA","VK_OEM_PERIOD","VK_OEM_MINUS","VK_OEM_PLUS",
    }
    for _, name in ipairs(names) do
        if Keys and Keys[name] ~= nil then
            local v = tonumber(Keys[name]) or Keys[name]
            local n = tonumber(v) or -1
            local asc = (n >= 32 and n < 127) and string.char(n) or "?"
            print(string.format("CIVBEACCESS_TRACE: [KeyDump] Keys.%-20s = %4d  0x%02X  '%s'",
                name, n, n, asc))
        end
    end
    print("CIVBEACCESS_TRACE: [KeyDump] COMPLETE")
end
