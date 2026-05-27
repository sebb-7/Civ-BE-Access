-- tests/speech_tracker.lua
-- SpeechTracker: intercepts Speech.speakInterrupt / speakQueued / say / silence
-- and records each speech event in bounded ring buffers.
-- Validates: no duplicates within window, interrupt consistency, no stale speech.
--
-- Depends on: ring_buffer.lua (must be dofile'd first), Speech module loaded
-- Reset: SpeechTracker.reset() clears TEST HARNESS STATE ONLY.

SpeechTracker = SpeechTracker or {}

local _speechEvents = RingBuffer.new(100)
local _stepIdx      = 0
local _lastText     = nil    -- for duplicate detection
local _lastStep     = -1

-- reset() — clears tracker buffers. Does NOT touch Speech module state.
function SpeechTracker.reset()
    _speechEvents:clear()
    _stepIdx   = 0
    _lastText  = nil
    _lastStep  = -1
end

-- setStepIdx(n) — annotate events with current scenario step
function SpeechTracker.setStepIdx(n)
    _stepIdx = n
end

-- ── Intercept Speech functions ───────────────────────────────────────────────
-- Must be called AFTER Speech module is loaded.
-- Replaces module-level functions with tracking wrappers.

local function _record(text, kind, interrupt)
    _speechEvents:push({
        step      = _stepIdx,
        text      = text,
        kind      = kind,      -- "interrupt", "queued", "silence", "say"
        interrupt = interrupt,
        tick      = os.clock(),
    })
end

function SpeechTracker.install()
    if not Speech then
        error("SpeechTracker.install: Speech module not loaded")
    end

    local _origInterrupt = Speech.speakInterrupt
    local _origQueued    = Speech.speakQueued
    local _origSay       = Speech.say
    local _origSilence   = Speech.silence

    Speech.speakInterrupt = function(text)
        _record(text, "interrupt", true)
        if _origInterrupt then return _origInterrupt(text) end
    end

    Speech.speakQueued = function(text)
        _record(text, "queued", false)
        if _origQueued then return _origQueued(text) end
    end

    Speech.say = function(text, interrupt)
        _record(text, "say", interrupt)
        if _origSay then return _origSay(text, interrupt) end
    end

    Speech.silence = function()
        _record(nil, "silence", nil)
        if _origSilence then return _origSilence() end
    end

    SpeechTracker._origInterrupt = _origInterrupt
    SpeechTracker._origQueued    = _origQueued
    SpeechTracker._origSay       = _origSay
    SpeechTracker._origSilence   = _origSilence
end

-- uninstall() — restore original Speech functions
function SpeechTracker.uninstall()
    if not Speech then return end
    if SpeechTracker._origInterrupt then Speech.speakInterrupt = SpeechTracker._origInterrupt end
    if SpeechTracker._origQueued    then Speech.speakQueued    = SpeechTracker._origQueued    end
    if SpeechTracker._origSay       then Speech.say            = SpeechTracker._origSay       end
    if SpeechTracker._origSilence   then Speech.silence        = SpeechTracker._origSilence   end
end

-- ── Validation helpers ───────────────────────────────────────────────────────

-- expectSpeech(text) → (ok, message)
-- Checks that the most recent spoken text contains the given substring.
function SpeechTracker.expectSpeech(text)
    local snap = _speechEvents:snapshot()
    -- Search most recent first
    for i = #snap, 1, -1 do
        local ev = snap[i]
        if ev.text and ev.text:find(text, 1, true) then
            return true, nil
        end
    end
    -- Collect last 5 speech events for context in error message
    local last = _speechEvents:last(5)
    local lines = {}
    for _, ev in ipairs(last) do
        lines[#lines + 1] = string.format("  step=%d kind=%s text=%q",
            ev.step, tostring(ev.kind), tostring(ev.text))
    end
    return false, string.format(
        "Expected speech containing %q; last %d events:\n%s",
        text, #last, table.concat(lines, "\n"))
end

-- expectInterrupt(text) → (ok, message)
-- Like expectSpeech but also verifies interrupt=true.
function SpeechTracker.expectInterrupt(text)
    local snap = _speechEvents:snapshot()
    for i = #snap, 1, -1 do
        local ev = snap[i]
        if ev.text and ev.text:find(text, 1, true) then
            if ev.interrupt then
                return true, nil
            else
                return false, string.format(
                    "Found speech %q at step %d but interrupt=false", text, ev.step)
            end
        end
    end
    return false, string.format("Speech %q not found in recent events", text)
end

-- assertNoDuplicateOnSameStep() → (ok, message)
-- Detects when the same text is spoken twice at the same step index (stale speech).
function SpeechTracker.assertNoDuplicateOnSameStep()
    local snap = _speechEvents:snapshot()
    local seen = {}  -- step+text → true
    for _, ev in ipairs(snap) do
        if ev.text then
            local key = tostring(ev.step) .. ":" .. ev.text
            if seen[key] then
                return false, string.format(
                    "Duplicate speech %q at step %d", ev.text, ev.step)
            end
            seen[key] = true
        end
    end
    return true, nil
end

-- getLastText() → text of the most recent speech event (nil if none)
function SpeechTracker.getLastText()
    local snap = _speechEvents:snapshot()
    for i = #snap, 1, -1 do
        if snap[i].text then return snap[i].text end
    end
    return nil
end

-- ── Frame boundary ───────────────────────────────────────────────────────────

local _speechFrameIndex = 0
local _speechCountThisFrame = 0  -- events since last frame()

-- frame(frameIdx) — called by ScenarioRunner.frame()
function SpeechTracker.frame(frameIdx)
    _speechFrameIndex       = frameIdx or (_speechFrameIndex + 1)
    _speechCountThisFrame   = 0
end

function SpeechTracker.getFrameIndex()
    return _speechFrameIndex
end

-- getCountThisFrame() → speech events since last frame() call
function SpeechTracker.getCountThisFrame()
    return _speechCountThisFrame
end

-- Override _record to tag each event with the current frame index and count
local _origInstall = SpeechTracker.install
function SpeechTracker.install()
    if not Speech then
        error("SpeechTracker.install: Speech module not loaded")
    end

    local _origInterrupt = Speech.speakInterrupt
    local _origQueued    = Speech.speakQueued
    local _origSay       = Speech.say
    local _origSilence   = Speech.silence

    local function _rec(text, kind, interrupt)
        _speechCountThisFrame = _speechCountThisFrame + 1
        _speechEvents:push({
            step      = _stepIdx,
            frame     = _speechFrameIndex,
            text      = text,
            kind      = kind,
            interrupt = interrupt,
            tick      = os.clock(),
        })
    end

    Speech.speakInterrupt = function(text)
        _rec(text, "interrupt", true)
        if _origInterrupt then return _origInterrupt(text) end
    end

    Speech.speakQueued = function(text)
        _rec(text, "queued", false)
        if _origQueued then return _origQueued(text) end
    end

    Speech.say = function(text, interrupt)
        _rec(text, "say", interrupt)
        if _origSay then return _origSay(text, interrupt) end
    end

    Speech.silence = function()
        _rec(nil, "silence", nil)
        if _origSilence then return _origSilence() end
    end

    SpeechTracker._origInterrupt = _origInterrupt
    SpeechTracker._origQueued    = _origQueued
    SpeechTracker._origSay       = _origSay
    SpeechTracker._origSilence   = _origSilence
end

-- ── Snapshot accessor for failure_snapshot.lua ──────────────────────────────

function SpeechTracker.getSnapshot() return _speechEvents:snapshot() end

print("speech_tracker loaded.")
