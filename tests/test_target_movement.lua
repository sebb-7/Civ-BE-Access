-- tests/test_target_movement.lua
-- Locks the hex-direction contract for Targeting:
--   * Letters Q E A D Z C move the cursor (NW NE W E SW SE)
--   * Arrow keys do NOT move the cursor — they are reserved for menu
--     navigation inside overlays per 2026-06-01 user requirement.
-- Originally this file expected arrow-key hex movement too. The user
-- rejected that mapping; arrows are now letter-only. Tests updated to
-- match.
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

local function _fresh()
    _lastDir = nil
    T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
end

-- ── Letters move the target cursor ───────────────────────────────────────────
_fresh()
T.handleKey(17, {})              -- Letter Q (vk=17) → NW
expect("Q letter → NORTHWEST", _lastDir == DirectionTypes.DIRECTION_NORTHWEST)

_fresh()
T.handleKey(5, {})               -- Letter E (vk=5)  → NE
expect("E letter → NORTHEAST", _lastDir == DirectionTypes.DIRECTION_NORTHEAST)

_fresh()
T.handleKey(1, {})               -- Letter A (vk=1)  → W
expect("A letter → WEST", _lastDir == DirectionTypes.DIRECTION_WEST)

_fresh()
T.handleKey(4, {})               -- Letter D (vk=4)  → E
expect("D letter → EAST", _lastDir == DirectionTypes.DIRECTION_EAST)

_fresh()
T.handleKey(26, {})              -- Letter Z (vk=26) → SW
expect("Z letter → SOUTHWEST", _lastDir == DirectionTypes.DIRECTION_SOUTHWEST)

_fresh()
T.handleKey(3, {})               -- Letter C (vk=3)  → SE
expect("C letter → SOUTHEAST", _lastDir == DirectionTypes.DIRECTION_SOUTHEAST)

-- ── Arrow keys do NOT move the target cursor ─────────────────────────────────
-- They belong to menu and list navigation. Targeting must leave them alone
-- so they fall through to overlays / vanilla.
_fresh()
T.handleKey(84, {})              -- Up arrow (vk=84)
expect("Up arrow does not move target", _lastDir == nil)

_fresh()
T.handleKey(86, {})              -- Down arrow (vk=86)
expect("Down arrow does not move target", _lastDir == nil)

_fresh()
T.handleKey(83, {})              -- Left arrow (vk=83)
expect("Left arrow does not move target", _lastDir == nil)

_fresh()
T.handleKey(85, {})              -- Right arrow (vk=85)
expect("Right arrow does not move target", _lastDir == nil)

-- ── Shift + arrow also do nothing in target mode ─────────────────────────────
_fresh()
T.handleKey(84, {shift=true})    -- Shift+Up
expect("Shift+Up does not move target", _lastDir == nil)

_fresh()
T.handleKey(86, {shift=true})    -- Shift+Down
expect("Shift+Down does not move target", _lastDir == nil)

Map.PlotDirection = _origPlotDirection

-- ── KeyIsEnter must not treat the M key (vk=13) as Enter ──────────────────────
-- On the probed keyboard Enter=102 and M=13. The legacy 13 fallback made Alt+M
-- and M-in-menus fire Enter; it was removed.
expect("KeyIsEnter(102) true (real Enter)", KeyIsEnter(102) == true)
expect("KeyIsEnter(13) false (13 is the M key)", KeyIsEnter(13) == false)

print(string.format("\n[Target movement] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
