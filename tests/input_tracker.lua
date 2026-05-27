-- tests/input_tracker.lua
-- InputTracker: wraps HandlerStack to record push/pop events and key dispatches.
-- Detects orphan handlers (pushed but never popped), stack imbalance,
-- and Enter/Escape delegation failures.
--
-- Depends on: ring_buffer.lua (must be dofile'd first), HandlerStack
-- Reset: InputTracker.reset() clears TEST HARNESS STATE ONLY.

dofile("tests/ring_buffer.lua")

InputTracker = InputTracker or {}

local _pushEvents  = RingBuffer.new(200)
local _popEvents   = RingBuffer.new(200)
local _keyEvents   = RingBuffer.new(200)
local _pushCount   = {}  -- name → how many times pushed (net)
local _stepIdx     = 0   -- current scenario step (set by ScenarioRunner)

-- reset() — clears all tracker state. Does NOT touch HandlerStack itself.
function InputTracker.reset()
    _pushEvents:clear()
    _popEvents:clear()
    _keyEvents:clear()
    _pushCount  = {}
    _stepIdx    = 0
end

-- setStepIdx(n) — called by ScenarioRunner to annotate events with step
function InputTracker.setStepIdx(n)
    _stepIdx = n
end

-- ── Intercept HandlerStack.push/pop ─────────────────────────────────────────

local _origPush = HandlerStack.push
local _origPop  = HandlerStack.pop

function HandlerStack.push(handler)
    local name = (handler and handler.name) or "unnamed"
    _pushCount[name] = (_pushCount[name] or 0) + 1
    _pushEvents:push({
        step = _stepIdx,
        name = name,
        tick = os.clock(),
        stack_before = HandlerStack.size(),
    })
    return _origPush(handler)
end

function HandlerStack.pop(name)
    _popEvents:push({
        step = _stepIdx,
        name = name,
        tick = os.clock(),
        stack_before = HandlerStack.size(),
    })
    if _pushCount[name] and _pushCount[name] > 0 then
        _pushCount[name] = _pushCount[name] - 1
    end
    return _origPop(name)
end

-- recordKey(vk, consumed) — called by ScenarioRunner after each key dispatch
function InputTracker.recordKey(vk, consumed)
    _keyEvents:push({
        step     = _stepIdx,
        vk       = vk,
        consumed = consumed,
        owner    = HandlerStack.active_name(),
        tick     = os.clock(),
        snapshot = HandlerStack.snapshot(),
    })
end

-- ── Validation helpers ───────────────────────────────────────────────────────

-- getOrphanHandlers() → list of handler names that were pushed but never popped
function InputTracker.getOrphanHandlers()
    local orphans = {}
    for name, count in pairs(_pushCount) do
        if count > 0 then
            orphans[#orphans + 1] = name .. " (pushed " .. count .. " extra time(s))"
        end
    end
    return orphans
end

-- assertNoOrphans() → (ok, message)
function InputTracker.assertNoOrphans()
    local orphans = InputTracker.getOrphanHandlers()
    if #orphans == 0 then
        return true, nil
    end
    return false, "Orphan handlers: " .. table.concat(orphans, ", ")
end

-- assertInputOwner(name) → (ok, message)
-- Verifies that the given name is the active handler on the stack right now.
function InputTracker.assertInputOwner(name)
    local active = HandlerStack.active_name()
    if active == name then
        return true, nil
    end
    return false, string.format(
        "Expected input owner '%s' but got '%s'", tostring(name), tostring(active))
end

-- assertStackSize(n) → (ok, message)
function InputTracker.assertStackSize(n)
    local actual = HandlerStack.size()
    if actual == n then
        return true, nil
    end
    return false, string.format(
        "Expected stack size %d but got %d (stack: %s)",
        n, actual, table.concat(HandlerStack.snapshot(), ", "))
end

-- ── Frame boundary ───────────────────────────────────────────────────────────

local _frameIndex       = 0
local _frameKeyCount    = 0   -- keys dispatched in current frame (for divergence detection)
local _frameChanges     = {}  -- push/pop events in current frame

-- frame(frameIdx) — advance the frame counter; called by ScenarioRunner.frame()
function InputTracker.frame(frameIdx)
    _frameIndex     = frameIdx or (_frameIndex + 1)
    _frameKeyCount  = 0
    _frameChanges   = {}
end

-- getFrameIndex() → current frame counter
function InputTracker.getFrameIndex()
    return _frameIndex
end

-- getFrameKeyCount() → keys dispatched since last frame boundary
function InputTracker.getFrameKeyCount()
    return _frameKeyCount
end

-- Override recordKey to also track per-frame count
local _origRecordKey = InputTracker.recordKey
function InputTracker.recordKey(vk, consumed)
    _frameKeyCount = _frameKeyCount + 1
    if _origRecordKey then _origRecordKey(vk, consumed) end
end

-- ── Snapshot accessors for failure_snapshot.lua ─────────────────────────────

function InputTracker.getPushSnapshot()  return _pushEvents:snapshot() end
function InputTracker.getPopSnapshot()   return _popEvents:snapshot() end
function InputTracker.getKeySnapshot()   return _keyEvents:snapshot() end
function InputTracker.getStackSnapshot() return HandlerStack.snapshot() end

print("input_tracker loaded.")
