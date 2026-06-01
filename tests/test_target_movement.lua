-- tests/test_target_movement.lua
-- Locks: arrow keys move the target cursor in Targeting mode. Was broken
-- because Targeting.handleKey only checked Keys.Q/E/A/D/Z/C (Windows VK) +
-- Keys.VK_NUMPAD* — neither set matches a CivBE-remapped no-numpad keyboard.
local _pass, _fail = 0, 0
local function expect(desc, cond)
    if cond then print("  PASS  " .. desc); _pass = _pass + 1
    else            print("  FAIL  " .. desc); _fail = _fail + 1 end
end
print("\n[Target movement]")

-- Fresh modules
CivBEAccess_Targeting = nil
include("CivBEAccess_Keys")
include("CivBEAccess_Targeting")
local T = CivBEAccess_Targeting

-- Capture which direction was passed to Map.PlotDirection (the next-plot
-- lookup). The test harness's Map polyfill always returns a fixed sentinel
-- plot, so we are not asserting cursor position, only that the direction
-- predicate routed the keypress correctly.
local _lastDir = nil
local _origPlotDirection = Map.PlotDirection
Map.PlotDirection = function(x, y, dir)
    _lastDir = dir
    return _origPlotDirection(x, y, dir)
end

-- Synthesise a Targeting state (the test seam is added in Task A.3).
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })

T.handleKey(84, {shift=false})  -- Up arrow alone → NE
expect("Up arrow → NORTHEAST", _lastDir == DirectionTypes.DIRECTION_NORTHEAST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(84, {shift=true})   -- Up arrow + shift → NW
expect("Shift+Up → NORTHWEST", _lastDir == DirectionTypes.DIRECTION_NORTHWEST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(86, {shift=false})  -- Down arrow alone → SE
expect("Down arrow → SOUTHEAST", _lastDir == DirectionTypes.DIRECTION_SOUTHEAST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(86, {shift=true})   -- Down + shift → SW
expect("Shift+Down → SOUTHWEST", _lastDir == DirectionTypes.DIRECTION_SOUTHWEST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(83, {})             -- Left arrow → W
expect("Left arrow → WEST", _lastDir == DirectionTypes.DIRECTION_WEST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(85, {})             -- Right arrow → E
expect("Right arrow → EAST", _lastDir == DirectionTypes.DIRECTION_EAST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(17, {})             -- Letter Q (vk=17 in CivBE) → NW
expect("Q letter → NORTHWEST", _lastDir == DirectionTypes.DIRECTION_NORTHWEST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(3, {})              -- Letter C (vk=3 in CivBE) → SE
expect("C letter → SOUTHEAST", _lastDir == DirectionTypes.DIRECTION_SOUTHEAST)

Map.PlotDirection = _origPlotDirection
print(string.format("\n[Target movement] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
