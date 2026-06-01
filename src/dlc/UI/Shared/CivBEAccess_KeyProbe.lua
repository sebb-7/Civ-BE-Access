-- CivBEAccess_KeyProbe.lua
-- Diagnostic key-code probe. Activated by Ctrl+Shift+P (vk=80) via a hook in
-- CivBEAccess_WorldViewAccess.lua's baseline handler. While active, every
-- keydown is spoken and logged (vk number + best-guess name + modifier state)
-- and CONSUMED so the game does not react to probe keystrokes. Toggle off with
-- the same chord.
--
-- Use this to discover what code your specific keyboard sends for each
-- physical key. The names below are hints from common Windows VK codes; the
-- probe exists because those names do not necessarily match what your laptop
-- actually emits.
if CivBEAccess_KeyProbe then return end
CivBEAccess_KeyProbe = {}

include("CivBEAccess_Speech")
include("CivBEAccess_HandlerStack")
if TRACE_LOAD then TRACE_LOAD("KeyProbe") end

local _active = false

-- Best-guess names for common codes. NOT authoritative — that is the whole
-- point of the probe.
local _vkNames = {
    [8]   = "backspace",
    [9]   = "tab",
    [13]  = "enter legacy",
    [16]  = "shift",
    [17]  = "ctrl",
    [18]  = "alt",
    [20]  = "caps lock",
    [27]  = "escape legacy",
    [32]  = "space",
    [33]  = "page up",
    [34]  = "page down",
    [35]  = "end",
    [36]  = "home",
    [37]  = "left arrow Windows",
    [38]  = "up arrow Windows",
    [39]  = "right arrow Windows",
    [40]  = "down arrow Windows",
    [83]  = "left arrow CivBE or letter S",
    [84]  = "up arrow CivBE or letter T",
    [85]  = "right arrow CivBE or letter U",
    [86]  = "down arrow CivBE or letter V",
    [96]  = "numpad 0",
    [97]  = "numpad 1",
    [98]  = "numpad 2",
    [99]  = "numpad 3",
    [100] = "numpad 4",
    [101] = "numpad 5 or enter alternate",
    [102] = "enter CivBE or numpad 6",
    [103] = "numpad 7",
    [104] = "numpad 8",
    [105] = "numpad 9",
    [106] = "numpad multiply",
    [107] = "numpad add",
    [108] = "escape CivBE or numpad separator",
    [109] = "numpad subtract",
    [112] = "F1", [113] = "F2", [114] = "F3", [115] = "F4",
    [116] = "F5", [117] = "F6", [118] = "F7", [119] = "F8",
    [120] = "F9", [121] = "F10", [122] = "F11", [123] = "F12",
    [191] = "slash forward",
}
for code = 48, 57 do _vkNames[code] = "digit " .. (code - 48) end
for code = 65, 90 do _vkNames[code] = "letter " .. string.char(code) end

local function _nameOf(nk)
    return _vkNames[nk] or "unknown"
end

local function _modifierString(ctrl, shift, alt)
    local parts = {}
    if ctrl  then parts[#parts+1] = "ctrl"  end
    if shift then parts[#parts+1] = "shift" end
    if alt   then parts[#parts+1] = "alt"   end
    if #parts == 0 then return "no modifiers" end
    return table.concat(parts, " ")
end

local _handler = {
    name             = "KeyProbe",
    capturesAllInput = true,
    handleKey        = function(self, nk, ctrl, shift, alt)
        -- Ctrl+Shift+P (vk=80) deactivates. We also accept the same chord
        -- as a way to confirm the user knows the deactivation works.
        if nk == 80 and ctrl and shift then
            CivBEAccess_KeyProbe.deactivate()
            return true
        end
        local name = _nameOf(nk)
        local mods = _modifierString(ctrl, shift, alt)
        local line = string.format("vk %d, %s, %s", nk, name, mods)
        Speech.speakInterrupt(line)
        print("ACCESSIBILITY: PROBE " .. line)
        return true   -- consume so the game does not react during the probe
    end,
}

function CivBEAccess_KeyProbe.activate()
    if _active then return end
    _active = true
    HandlerStack.push(_handler)
    Speech.speakInterrupt(
        "Key probe on. Press any key to hear its code. Press control shift P to exit.")
    print("ACCESSIBILITY: PROBE session start")
end

function CivBEAccess_KeyProbe.deactivate()
    if not _active then return end
    HandlerStack.pop("KeyProbe")
    _active = false
    Speech.speakInterrupt("Key probe off.")
    print("ACCESSIBILITY: PROBE session end")
end

function CivBEAccess_KeyProbe.isActive() return _active end

-- Hook for other handlers to call at the top of their handleKey. Returns true
-- if the chord was the activation chord (caller should also return true).
function CivBEAccess_KeyProbe.checkToggle(nk, ctrl, shift, alt)
    if nk == 80 and ctrl and shift then
        if _active then
            CivBEAccess_KeyProbe.deactivate()
        else
            CivBEAccess_KeyProbe.activate()
        end
        return true
    end
    return false
end

print("ACCESSIBILITY: KeyProbe loaded.")
