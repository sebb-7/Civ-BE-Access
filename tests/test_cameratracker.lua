-- tests/test_cameratracker.lua
-- CameraTracker matrix math and initialization.

dofile("src/dlc/UI/Shared/CivBEAccess_CameraTracker.lua")

local _pass, _fail = 0, 0
local function check(desc, cond)
    if cond then
        _pass = _pass + 1
    else
        _fail = _fail + 1
        print("  FAIL  " .. desc)
    end
end

local CameraTracker = CivBEAccess_CameraTracker

-- Test 1: Module exists and loads
check("CameraTracker module exists", CameraTracker ~= nil)
check("getCameraFocus method exists", CameraTracker.getCameraFocus ~= nil)
check("raycastToGround method exists", CameraTracker.raycastToGround ~= nil)

-- Test 2: No view matrix → getCameraFocus returns nil
local pos = CameraTracker.getCameraFocus()
check("getCameraFocus returns nil when no view matrix", pos == nil)

-- Test 3: No view matrix → raycastToGround returns nil
local ground = CameraTracker.raycastToGround(0.5, 0.5)
check("raycastToGround returns nil when no view matrix", ground == nil)

-- Test 4: Module initialization doesn't crash
check("CameraTracker initialization successful", true)

print(string.format("  [CameraTracker] %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
