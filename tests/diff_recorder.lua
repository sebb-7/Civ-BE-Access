-- tests/diff_recorder.lua
-- DiffRecorder: compares expected (harness model) vs actual (RealityAnchor signals).
-- Classifies every mismatch into exactly one failure type:
--   INPUT_DESYNC   — key consumed/owner mismatch
--   SPEECH_DESYNC  — expected speech not in actual signals at step
--   FRAME_DESYNC   — frame boundary fired in model but not observed in logs
--   STATE_DESYNC   — HandlerStack state differs from observed context events
--   LOG_ONLY       — error visible in logs only; no harness-side failure
--
-- Writes classified diffs to CivBEAccess_debug/reality_diff.ndjson (ring 200).
-- Falls back to an in-memory ring buffer when the game directory is not accessible.
--
-- Depends on: ring_buffer.lua, reality_anchor.lua

DiffRecorder = DiffRecorder or {}

-- ── NDJSON output path ────────────────────────────────────────────────────────

local _NDJSON_PATH = os.getenv("USERPROFILE") and
    (os.getenv("USERPROFILE") ..
     "\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth" ..
     "\\CivBEAccess_debug\\reality_diff.ndjson")

local _ndjsonAvailable = false  -- set to true if file opens successfully

local function _initNdjson()
    if not _NDJSON_PATH then return end
    local f = io.open(_NDJSON_PATH, "a")
    if f then
        f:close()
        _ndjsonAvailable = true
    end
end

pcall(_initNdjson)

-- ── In-memory ring buffer (always available) ──────────────────────────────────

local _diffRing = RingBuffer.new(200)

-- ── Step-level expectations ───────────────────────────────────────────────────
-- Set by ScenarioRunner before each step runs; cleared after comparison.

local _pendingExpected = {
    step         = 0,
    input_owner  = nil,   -- expected HandlerStack owner name at this step
    speech_text  = nil,   -- expected speech substring
    frame        = false, -- whether a frame boundary was expected this step
    state_size   = nil,   -- expected HandlerStack size
}

function DiffRecorder.expectInputOwner(name)   _pendingExpected.input_owner = name  end
function DiffRecorder.expectSpeech(text)       _pendingExpected.speech_text = text  end
function DiffRecorder.expectFrame()            _pendingExpected.frame = true        end
function DiffRecorder.expectStateSize(n)       _pendingExpected.state_size = n      end

-- setStep(n) — update step index for logging; does NOT clear pending expectations.
-- Expectations persist until compareStep() clears them.
-- Call reset() to force-clear all state between scenarios.
function DiffRecorder.setStep(n)
    _pendingExpected.step = n
end

-- ── Failure type constants ────────────────────────────────────────────────────

DiffRecorder.INPUT_DESYNC  = "INPUT_DESYNC"
DiffRecorder.SPEECH_DESYNC = "SPEECH_DESYNC"
DiffRecorder.FRAME_DESYNC  = "FRAME_DESYNC"
DiffRecorder.STATE_DESYNC  = "STATE_DESYNC"
DiffRecorder.LOG_ONLY      = "LOG_ONLY"

-- ── Record a diff entry ───────────────────────────────────────────────────────

local function _ndjsonEscape(s)
    if type(s) ~= "string" then s = tostring(s) end
    s = s:gsub('\\', '\\\\')
    s = s:gsub('"',  '\\"')
    s = s:gsub('\n', '\\n')
    s = s:gsub('\r', '\\r')
    s = s:gsub('\t', '\\t')
    return s
end

local function _writeNdjson(entry)
    if not _ndjsonAvailable or not _NDJSON_PATH then return end
    local f = io.open(_NDJSON_PATH, "a")
    if not f then return end
    -- Minimal NDJSON: one JSON object per line
    local line = string.format(
        '{"step":%d,"tick":%.4f,"type":"%s","expected":"%s","actual":"%s","detail":"%s"}',
        entry.step,
        entry.tick or 0,
        _ndjsonEscape(entry.type),
        _ndjsonEscape(entry.expected or ""),
        _ndjsonEscape(entry.actual or ""),
        _ndjsonEscape(entry.detail or ""))
    f:write(line .. "\n")
    f:close()
end

local function _record(failType, expected, actual, detail)
    local entry = {
        step     = _pendingExpected.step,
        tick     = os.clock(),
        type     = failType,
        expected = tostring(expected),
        actual   = tostring(actual),
        detail   = detail or "",
    }
    _diffRing:push(entry)
    pcall(_writeNdjson, entry)
end

-- ── Comparison functions ──────────────────────────────────────────────────────

-- compareInputOwner(actualOwner) — check if actual owner matches expectation.
-- Returns (matched, diffEntry or nil)
function DiffRecorder.compareInputOwner(actualOwner)
    if not _pendingExpected.input_owner then return true, nil end
    if actualOwner == _pendingExpected.input_owner then return true, nil end
    _record(
        DiffRecorder.INPUT_DESYNC,
        _pendingExpected.input_owner,
        actualOwner,
        "HandlerStack owner mismatch at step " .. _pendingExpected.step)
    return false, _diffRing:snapshot()[_diffRing:size()]
end

-- compareSpeech(actualText) — check if actual speech matches expected substring.
-- actualText can be nil (nothing spoken).
function DiffRecorder.compareSpeech(actualText)
    if not _pendingExpected.speech_text then return true, nil end
    local expected = _pendingExpected.speech_text
    if actualText and actualText:find(expected, 1, true) then return true, nil end
    _record(
        DiffRecorder.SPEECH_DESYNC,
        expected,
        actualText or "(none)",
        "Expected speech substring not found at step " .. _pendingExpected.step)
    return false, _diffRing:snapshot()[_diffRing:size()]
end

-- compareFrameMarker(actualFrameMarkers) — check if a frame boundary was observed.
-- actualFrameMarkers: list of frame marker entries from RealityAnchor at this step.
function DiffRecorder.compareFrameMarker(actualFrameMarkers)
    if not _pendingExpected.frame then return true, nil end
    if actualFrameMarkers and #actualFrameMarkers > 0 then return true, nil end
    _record(
        DiffRecorder.FRAME_DESYNC,
        "frame_boundary_expected",
        "(none observed)",
        "Model expected frame boundary but no log marker at step " .. _pendingExpected.step)
    return false, _diffRing:snapshot()[_diffRing:size()]
end

-- compareStateSize(actualSize) — check HandlerStack depth.
function DiffRecorder.compareStateSize(actualSize)
    if not _pendingExpected.state_size then return true, nil end
    if actualSize == _pendingExpected.state_size then return true, nil end
    _record(
        DiffRecorder.STATE_DESYNC,
        tostring(_pendingExpected.state_size),
        tostring(actualSize),
        "HandlerStack size mismatch at step " .. _pendingExpected.step)
    return false, _diffRing:snapshot()[_diffRing:size()]
end

-- recordLogOnlyError(logText) — emit a LOG_ONLY diff for an error visible only in logs.
function DiffRecorder.recordLogOnlyError(logText)
    _record(
        DiffRecorder.LOG_ONLY,
        "(no harness failure)",
        logText,
        "Log error at step " .. _pendingExpected.step .. " not reflected in harness state")
end

-- ── Full step comparison ──────────────────────────────────────────────────────
-- hasPendingExpectations() → true if any expectation field is set
local function _hasPending()
    return _pendingExpected.input_owner ~= nil
        or _pendingExpected.speech_text ~= nil
        or _pendingExpected.frame       ~= false
        or _pendingExpected.state_size  ~= nil
end

-- compareStep(stepIdx) — run all pending comparisons for the current step.
-- Pulls actual signals from RealityAnchor.
-- IMPORTANT: only runs comparisons if at least one expectation field is set.
-- Clears pending expectations after running so they don't bleed to future steps.
-- Returns list of diff entries produced (may be empty = all matched or no expectations).
function DiffRecorder.compareStep(stepIdx)
    -- Update step for logging even if no pending expectations
    _pendingExpected.step = stepIdx or _pendingExpected.step

    if not _hasPending() then return {} end

    local sigs = RealityAnchor.getSignalsAtStep(stepIdx)
    local diffs = {}

    -- Input owner check
    local actualOwner = RealityAnchor.getLastInputOwner()
    local ok, d = DiffRecorder.compareInputOwner(actualOwner)
    if not ok and d then diffs[#diffs + 1] = d end

    -- Speech check
    local actualSpeech = RealityAnchor.getLastSpeechText()
    ok, d = DiffRecorder.compareSpeech(actualSpeech)
    if not ok and d then diffs[#diffs + 1] = d end

    -- Frame marker check
    ok, d = DiffRecorder.compareFrameMarker(sigs.frames)
    if not ok and d then diffs[#diffs + 1] = d end

    -- State size check
    local actualSize = HandlerStack and HandlerStack.size and HandlerStack.size() or 0
    ok, d = DiffRecorder.compareStateSize(actualSize)
    if not ok and d then diffs[#diffs + 1] = d end

    -- Log-only errors: scan log signals at this step for errors not seen by harness
    for _, logEntry in ipairs(sigs.log) do
        if logEntry.text and logEntry.text:find("ACCESSIBILITY: ERROR", 1, true) then
            DiffRecorder.recordLogOnlyError(logEntry.text)
            local snap = _diffRing:snapshot()
            diffs[#diffs + 1] = snap[#snap]
        end
    end

    -- Clear pending expectations so they don't bleed to the next step
    _pendingExpected.input_owner = nil
    _pendingExpected.speech_text = nil
    _pendingExpected.frame       = false
    _pendingExpected.state_size  = nil

    return diffs
end

-- ── Snapshot accessors ────────────────────────────────────────────────────────

function DiffRecorder.getAll()
    return _diffRing:snapshot()
end

function DiffRecorder.count()
    return _diffRing:size()
end

function DiffRecorder.countByType(failType)
    local n = 0
    for _, e in ipairs(_diffRing:snapshot()) do
        if e.type == failType then n = n + 1 end
    end
    return n
end

function DiffRecorder.reset()
    _diffRing:clear()
    _pendingExpected.step        = 0
    _pendingExpected.input_owner = nil
    _pendingExpected.speech_text = nil
    _pendingExpected.frame       = false
    _pendingExpected.state_size  = nil
end

-- ── Summary for failure reports ───────────────────────────────────────────────

function DiffRecorder.summary()
    local snap = _diffRing:snapshot()
    if #snap == 0 then return "  (no reality diffs)" end
    local lines = {}
    for _, e in ipairs(snap) do
        lines[#lines + 1] = string.format(
            "    step=%d [%s] expected=%q actual=%q | %s",
            e.step, e.type, e.expected, e.actual, e.detail)
    end
    return table.concat(lines, "\n")
end

print("diff_recorder loaded.")
