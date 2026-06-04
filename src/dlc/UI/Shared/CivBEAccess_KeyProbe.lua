-- CivBEAccess_KeyProbe.lua
-- Diagnostic key-code probe. Activated by **triple-tapping Shift within 1.5s**
-- via a hook in CivBEAccess_WorldViewAccess.lua's baseline handler. While
-- active, every keydown is spoken and logged (vk number + best-guess name +
-- modifier state) and CONSUMED so the game does not react to probe keystrokes.
-- Triple-tap Shift again (or wait for Escape) to deactivate.
--
-- Why triple-Shift and not Ctrl+Shift+P: the 2026-06-01 keyboard trace showed
-- that on the user's laptop, Ctrl (vk=17) and P (vk=80) never reach Lua —
-- they are either remapped by an embedded numpad layer or consumed by the
-- engine. Shift (vk=16) does reach as confirmed by repeated dispatches in the
-- trace, so triple-Shift is the only chord we can guarantee fires.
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

-- Triple-tap detector: store timestamps of the last few Shift presses. When 3
-- of them fall inside a 1.5-second window, toggle the probe. We use a tiny
-- ring buffer instead of os.time / GetTickCount because CivBE's HavokScript
-- VMs may not expose either reliably (see docs/civbe/proxy-injection-findings).
-- Instead we count consecutive Shift presses with NO other key in between —
-- pressing Shift, Shift, Shift in a row without other keys arms the toggle.
local _shiftRun = 0  -- count of consecutive Shift-only presses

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
    [106] = "Shift (confirmed by user)",
    [107] = "Ctrl, probably — by elimination from 106=Shift, 108=Alt; not yet independently probed",
    [108] = "Alt (confirmed by user — was previously misidentified as Escape, which caused the DiplomacySummary crash)",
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
        -- Triple-Shift while the probe is active = deactivate. Track Shift
        -- presses; everything else resets the run.
        if nk == 106 then  -- real Shift, per 2026-06-01 user probe data
            _shiftRun = _shiftRun + 1
            if _shiftRun >= 3 then
                _shiftRun = 0
                CivBEAccess_KeyProbe.deactivate()
                return true
            end
        else
            _shiftRun = 0
        end
        local name = _nameOf(nk)
        local mods = _modifierString(ctrl, shift, alt)
        local line = string.format("vk %d, %s, %s", nk, name, mods)
        Speech.announce("overlay_event", { overlayId = "key_probe", eventId = "dynamic", payload = { expr = line } })
        print("ACCESSIBILITY: PROBE " .. line)
        return true   -- consume so the game does not react during the probe
    end,
}

function CivBEAccess_KeyProbe.activate()
    if _active then return end
    _active = true
    _shiftRun = 0
    HandlerStack.push(_handler)
    Speech.announce("overlay_event", { overlayId = "key_probe", eventId = "key_probe_on_press_any_key_to_hear_its_code_triple_tap_shift" })
    print("ACCESSIBILITY: PROBE session start")
end

function CivBEAccess_KeyProbe.deactivate()
    if not _active then return end
    HandlerStack.pop("KeyProbe")
    _active = false
    Speech.announce("overlay_event", { overlayId = "key_probe", eventId = "key_probe_off" })
    print("ACCESSIBILITY: PROBE session end")
end

function CivBEAccess_KeyProbe.isActive() return _active end

-- Hook for other handlers to call at the top of their handleKey. Returns true
-- if the trigger was completed (caller should also return true to consume).
-- The trigger is three Shift presses (vk=16) in a row with nothing else
-- between them. This is the chord we know works on the user's keyboard
-- because the 2026-06-01 trace shows vk=16 dispatching reliably while vk=17
-- (Ctrl) and vk=80 (P) never reach Lua.
function CivBEAccess_KeyProbe.checkToggle(nk, ctrl, shift, alt)
    if _active then
        -- While the probe is active, the probe's own handleKey owns Shift.
        -- The baseline check should NOT toggle here — let the keypress reach
        -- the probe handler at the top of the stack.
        return false
    end
    if nk == 106 then  -- real Shift, per 2026-06-01 user probe data
        _shiftRun = _shiftRun + 1
        if _shiftRun >= 3 then
            _shiftRun = 0
            CivBEAccess_KeyProbe.activate()
            return true
        end
        -- Don't consume single / double Shift presses — Shift may be a real
        -- modifier the player is using. We just count and continue.
        return false
    end
    -- Any non-Shift key breaks the run.
    _shiftRun = 0
    return false
end

print("ACCESSIBILITY: KeyProbe loaded.")
