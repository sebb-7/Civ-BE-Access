-- tests/reality_anchor.lua
-- RealityAnchor: read-only capture of actual game signals.
-- Records what actually happened — no simulation, no prediction, no synthetic state.
--
-- Modes:
--   offline     — no live game; captures only what the test harness provides
--   integration — live game running; hooks to real dispatch / speech / log signals
--
-- Design constraints:
--   - NEVER synthesize state
--   - NEVER predict frame boundaries
--   - NEVER write to production mod code
--   - ONLY observe and record
--   - All buffers are bounded ring buffers; oldest entries dropped on overflow
--
-- Depends on: ring_buffer.lua, log_tracker.lua
-- Used by: diff_recorder.lua, ScenarioRunner (when reality compare is enabled)

RealityAnchor = RealityAnchor or {}

-- ── Mode detection ────────────────────────────────────────────────────────────

local _integrationMode = false
local _installed       = false

-- isIntegration() → true when running with a live game (tolk global present)
function RealityAnchor.isIntegration()
    return _integrationMode
end

-- ── Signal buffers ────────────────────────────────────────────────────────────
-- Each buffer stores { step, tick, ... } entries.
-- step is injected by the harness via RealityAnchor.setStepIdx().

local _inputSignals  = RingBuffer.new(200)  -- actual key dispatch events
local _speechSignals = RingBuffer.new(100)  -- actual speech events
local _logSignals    = RingBuffer.new(500)  -- log lines (from LogTracker ingestion)
local _contextEvents = RingBuffer.new(50)   -- show/hide context transitions
local _frameMarkers  = RingBuffer.new(100)  -- actual log-based frame boundaries

local _stepIdx = 0

function RealityAnchor.setStepIdx(n)
    _stepIdx = n
end

-- ── Reset ─────────────────────────────────────────────────────────────────────

function RealityAnchor.reset()
    _inputSignals:clear()
    _speechSignals:clear()
    _logSignals:clear()
    _contextEvents:clear()
    _frameMarkers:clear()
    _stepIdx = 0
    _installed = false
    _integrationMode = false
end

-- ── Manual injection (offline mode / harness-driven) ─────────────────────────
-- These are called by the test harness to feed observed events when
-- the real game is not running.

function RealityAnchor.injectInputSignal(vk, consumed, ownerName)
    _inputSignals:push({
        step      = _stepIdx,
        tick      = os.clock(),
        vk        = vk,
        consumed  = consumed,
        owner     = ownerName or "(unknown)",
        source    = "injected",
    })
end

function RealityAnchor.injectSpeechSignal(text, kind, interrupt)
    _speechSignals:push({
        step      = _stepIdx,
        tick      = os.clock(),
        text      = text,
        kind      = kind      or "unknown",
        interrupt = interrupt or false,
        source    = "injected",
    })
end

function RealityAnchor.injectContextEvent(eventType, contextName)
    -- eventType: "show" | "hide"
    _contextEvents:push({
        step        = _stepIdx,
        tick        = os.clock(),
        eventType   = eventType,
        contextName = contextName,
        source      = "injected",
    })
end

function RealityAnchor.injectFrameMarker(reason)
    _frameMarkers:push({
        step   = _stepIdx,
        tick   = os.clock(),
        reason = reason or "manual",
        source = "injected",
    })
end

-- ── Integration-mode hooks ────────────────────────────────────────────────────
-- These are installed when a live game is detected (tolk global present).
-- They wrap SpeechTracker (already wraps Speech.*) and HandlerStack (already
-- wrapped by InputTracker) — so we tap the already-instrumented path rather
-- than double-wrapping the originals.

-- install() — idempotent; safe to call multiple times.
function RealityAnchor.install()
    if _installed then return end

    -- Detect integration mode: tolk global exists = proxy DLL present = live game
    _integrationMode = (tolk ~= nil)

    if _integrationMode then
        -- Tap SpeechTracker's event stream (already installed over Speech.*)
        -- We wrap the *already-wrapped* functions to observe their outputs.
        -- This means we see exactly what SpeechTracker sees, no double-originals.
        if Speech then
            local _prevInterrupt = Speech.speakInterrupt
            local _prevQueued    = Speech.speakQueued
            local _prevSay       = Speech.say

            Speech.speakInterrupt = function(text)
                RealityAnchor.injectSpeechSignal(text, "interrupt", true)
                if _prevInterrupt then return _prevInterrupt(text) end
            end

            Speech.speakQueued = function(text)
                RealityAnchor.injectSpeechSignal(text, "queued", false)
                if _prevQueued then return _prevQueued(text) end
            end

            Speech.say = function(text, interrupt)
                RealityAnchor.injectSpeechSignal(text, "say", interrupt)
                if _prevSay then return _prevSay(text, interrupt) end
            end
        end

        -- Tap HandlerStack dispatch via monkey-patch on dispatch closure
        -- (InputTracker already wraps push/pop; we observe keys after dispatch)
        if HandlerStack then
            local _prevDispatch = HandlerStack._dispatch
            if _prevDispatch then
                HandlerStack._dispatch = function(uiMsg, vk, lParam)
                    local result = _prevDispatch(uiMsg, vk, lParam)
                    RealityAnchor.injectInputSignal(vk, result, HandlerStack.active_name and HandlerStack.active_name())
                    return result
                end
            end
        end
    end

    -- In all modes: ingest log signals from LogTracker (if live logs loaded)
    -- This is fire-and-forget; LogTracker handles its own offline detection.
    -- RealityAnchor mirrors the log into its own bounded buffer.
    if not LogTracker.isOffline() then
        -- Capture current log state as baseline (don't re-read; LogTracker
        -- already has the lines; we sample them at install time)
        local luaLines = LogTracker.getLuaSnapshot()
        for _, entry in ipairs(luaLines) do
            if entry.text and entry.text:find("ACCESSIBILITY:", 1, true) then
                _logSignals:push({
                    step   = _stepIdx,
                    tick   = os.clock(),
                    source = entry.source or "lua_log",
                    text   = entry.text,
                })
            end
        end
    end

    _installed = true
end

-- ── Snapshot accessors ────────────────────────────────────────────────────────

function RealityAnchor.getInputSignals()    return _inputSignals:snapshot()  end
function RealityAnchor.getSpeechSignals()   return _speechSignals:snapshot() end
function RealityAnchor.getLogSignals()      return _logSignals:snapshot()    end
function RealityAnchor.getContextEvents()   return _contextEvents:snapshot() end
function RealityAnchor.getFrameMarkers()    return _frameMarkers:snapshot()  end

-- getSignalsAtStep(n) → { input={}, speech={}, context={}, log={} }
-- Collects all signals recorded at a specific step index.
function RealityAnchor.getSignalsAtStep(n)
    local function _filter(buf)
        local out = {}
        for _, e in ipairs(buf:snapshot()) do
            if e.step == n then out[#out + 1] = e end
        end
        return out
    end
    return {
        input   = _filter(_inputSignals),
        speech  = _filter(_speechSignals),
        context = _filter(_contextEvents),
        log     = _filter(_logSignals),
        frames  = _filter(_frameMarkers),
    }
end

-- getLastSpeechText() → most recent actual speech text, or nil
function RealityAnchor.getLastSpeechText()
    local snap = _speechSignals:snapshot()
    for i = #snap, 1, -1 do
        if snap[i].text then return snap[i].text end
    end
    return nil
end

-- getLastInputOwner() → most recent actual input owner, or nil
function RealityAnchor.getLastInputOwner()
    local snap = _inputSignals:snapshot()
    for i = #snap, 1, -1 do
        if snap[i].owner then return snap[i].owner end
    end
    return nil
end

print("reality_anchor loaded.")
