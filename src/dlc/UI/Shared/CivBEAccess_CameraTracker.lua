-- CivBEAccess_CameraTracker.lua
-- Recovers world camera position by view matrix inversion + ray-plane casting.
-- Enables announcements of real-world map coordinates for spatial UI.
--
-- Dependencies: none (pure math, subscribed to Events.CameraViewChanged)
-- Exports: CameraTracker.getCameraFocus() → { x, y } world coords or nil
--          CameraTracker.raycastToGround(viewportX, viewportY) → { x, y } or nil
--
-- Matrix math: 4x4 inversion via cofactor expansion; ray-plane casting
-- Edge cases: Handles singular matrices, parallel rays, behind-camera intersections
--
-- Usage:
--   local focus = CameraTracker.getCameraFocus()  -- current camera center
--   local ground = CameraTracker.raycastToGround(0.5, 0.5)  -- cast to Z=0

CivBEAccess_CameraTracker = CivBEAccess_CameraTracker or {}
local CameraTracker = CivBEAccess_CameraTracker

-- ── Matrix math ───────────────────────────────────────────────────────────────

-- 4x4 matrix inversion (row-major, 16 floats).
-- Returns inverted matrix, or nil on singular matrix.
local function _invert4x4(m)
    local function _det2x2(a, b, c, d)
        return a*d - b*c
    end

    local function _det3x3(a, b, c, d, e, f, g, h, i)
        return a * (e*i - f*h) - b * (d*i - f*g) + c * (d*h - e*g)
    end

    -- Compute cofactors and determinant
    local inv = {}
    local det = 0

    -- Cofactor expansion along row 1
    inv[1]  = _det3x3(m[6], m[7], m[8], m[10], m[11], m[12], m[14], m[15], m[16])
    inv[2]  = -_det3x3(m[2], m[3], m[4], m[10], m[11], m[12], m[14], m[15], m[16])
    inv[3]  = _det3x3(m[2], m[3], m[4], m[6], m[7], m[8], m[14], m[15], m[16])
    inv[4]  = -_det3x3(m[2], m[3], m[4], m[6], m[7], m[8], m[10], m[11], m[12])

    det = m[1]*inv[1] + m[5]*inv[2] + m[9]*inv[3] + m[13]*inv[4]

    if math.abs(det) < 1e-6 then return nil end

    -- Complete the adjugate matrix
    inv[5]  = -_det3x3(m[5], m[7], m[8], m[9], m[11], m[12], m[13], m[15], m[16])
    inv[6]  = _det3x3(m[1], m[3], m[4], m[9], m[11], m[12], m[13], m[15], m[16])
    inv[7]  = -_det3x3(m[1], m[3], m[4], m[5], m[7], m[8], m[13], m[15], m[16])
    inv[8]  = _det3x3(m[1], m[3], m[4], m[5], m[7], m[8], m[9], m[11], m[12])

    inv[9]  = _det3x3(m[5], m[6], m[8], m[9], m[10], m[12], m[13], m[14], m[16])
    inv[10] = -_det3x3(m[1], m[2], m[4], m[9], m[10], m[12], m[13], m[14], m[16])
    inv[11] = _det3x3(m[1], m[2], m[4], m[5], m[6], m[8], m[13], m[14], m[16])
    inv[12] = -_det3x3(m[1], m[2], m[4], m[5], m[6], m[8], m[9], m[10], m[12])

    inv[13] = -_det3x3(m[5], m[6], m[7], m[9], m[10], m[11], m[13], m[14], m[15])
    inv[14] = _det3x3(m[1], m[2], m[3], m[9], m[10], m[11], m[13], m[14], m[15])
    inv[15] = -_det3x3(m[1], m[2], m[3], m[5], m[6], m[7], m[13], m[14], m[15])
    inv[16] = _det3x3(m[1], m[2], m[3], m[5], m[6], m[7], m[9], m[10], m[11])

    -- Scale by 1/det
    for i = 1, 16 do
        inv[i] = inv[i] / det
    end

    return inv
end

-- 4D vector × 4x4 matrix (row-major)
local function _mulVec4Mat(v, m)
    local x, y, z, w = v[1], v[2], v[3], v[4]
    return {
        x*m[1] + y*m[5] + z*m[9] + w*m[13],
        x*m[2] + y*m[6] + z*m[10] + w*m[14],
        x*m[3] + y*m[7] + z*m[11] + w*m[15],
        x*m[4] + y*m[8] + z*m[12] + w*m[16],
    }
end

-- ── Camera tracking ───────────────────────────────────────────────────────────

local _viewMatrix = nil
local _cameraPos = { x = 0, y = 0 }

local function _install()
    pcall(function()
        Events.CameraViewChanged.Add(function(viewMatrix)
            if viewMatrix and #viewMatrix >= 16 then
                _viewMatrix = viewMatrix
            end
        end)
    end)
end

-- Recover camera position (eye) from view matrix.
-- Returns { x, y } in world coordinates, or nil if view matrix is not set.
function CameraTracker.getCameraFocus()
    if not _viewMatrix then return nil end

    local invView = _invert4x4(_viewMatrix)
    if not invView then return nil end

    -- Camera eye is the translation column of the inverse view matrix (column 4)
    local eye = {
        invView[13],
        invView[14],
        invView[15],
        1,
    }

    -- (This is already world-space; no further transform needed.)
    _cameraPos = { x = eye[1], y = eye[2] }
    return _cameraPos
end

-- Ray-plane intersection: cast from camera through viewport coord into world.
-- viewportX, viewportY: [-1, 1] normalized device coordinates.
-- Returns { x, y } at Z=0 ground plane, or nil if no intersection.
function CameraTracker.raycastToGround(viewportX, viewportY)
    if not _viewMatrix then return nil end

    local invView = _invert4x4(_viewMatrix)
    if not invView then return nil end

    -- Construct ray in camera space: from eye through the viewport point.
    -- Eye is at (0, 0, 0) in camera space.
    -- Direction: viewport point represents a direction in camera space.
    local rayDir = {
        viewportX,
        viewportY,
        -1,  -- forward into scene (camera looks down -Z)
        0,   -- direction vector, not a point
    }

    -- Transform ray direction to world space
    local worldDir = _mulVec4Mat(rayDir, invView)

    -- Ray origin in world space (camera eye)
    local rayOrigin = CameraTracker.getCameraFocus()
    if not rayOrigin then return nil end

    -- Ray: P = rayOrigin + t * worldDir
    -- Plane: Z = 0
    -- Solve: (rayOrigin.z + t * worldDir[3]) = 0
    if math.abs(worldDir[3]) < 1e-6 then
        -- Ray is parallel to ground; no intersection
        return nil
    end

    local t = -rayOrigin.y / worldDir[3]  -- map Y axis to Z for CivBE conventions
    if t < 0 then return nil end  -- behind camera

    return {
        x = rayOrigin.x + t * worldDir[1],
        y = rayOrigin.y + t * worldDir[2],
    }
end

pcall(_install)
print("CivBEAccess dev: CameraTracker loaded.")
