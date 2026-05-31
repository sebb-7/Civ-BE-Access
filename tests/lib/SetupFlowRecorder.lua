-- tests/lib/SetupFlowRecorder.lua
-- Offline bridge: enables SetupFlowDiag + integrates ScenarioRunner / trackers.
-- Tolerates failures — always collects diagnostics for setup_flow_live_replay_spec.

SetupFlowRecorder = SetupFlowRecorder or {}

local _installed = false
local _scenarioName = nil

function SetupFlowRecorder.install()
    if _installed then return end
    _installed = true

    if not SetupFlowDiag then
        include("CivBEAccess_SetupFlowDiag")
    end
    SetupFlowDiag.enable()
    SetupFlowDiag.reset()

    if CivBEAccess_SpeechDiag and CivBEAccess_SpeechDiag.install then
        CivBEAccess_SpeechDiag.install()
    end

    if SnapshotEngine and SnapshotEngine.recordTransition then
        local _origTrans = SnapshotEngine.recordTransition
        SnapshotEngine.recordTransition = function(fromName, toName, stepIdx)
            _origTrans(fromName, toName, stepIdx)
            if SetupFlowDiag and SetupFlowDiag.recordTransition then
                pcall(SetupFlowDiag.recordTransition, {
                    screen = toName,
                    previousCategory = fromName,
                    currentCategory = toName,
                    transitionCompleted = true,
                    speechEmitted = SpeechTracker and SpeechTracker.getLastText and SpeechTracker.getLastText(),
                })
            end
        end
    end
end

function SetupFlowRecorder.beginScenario(name, clearAll)
    _scenarioName = name
    if clearAll then SetupFlowDiag.reset() end
    SetupFlowDiag.stageReached("scenario:" .. tostring(name))
    SetupFlowDiag.stageReached(tostring(name))
    SetupFlowRecorder.frameBoundary(name, "scenario_start")
end

function SetupFlowRecorder.frameBoundary(screen, reason)
    SetupFlowDiag.frameBoundary(screen, reason)
    if ScenarioRunner and ScenarioRunner.getFrameIndex then
        local fi = ScenarioRunner.getFrameIndex()
        if fi and fi > 0 and SetupFlowDiag then
            -- keep frame counters aligned when ScenarioRunner drives frames
        end
    end
end

function SetupFlowRecorder.recordKey(vk, consumed, screen, meta)
    meta = meta or {}
    if not KeyIsEnter then return end
    local isEnter = (vk == (Keys and Keys.VK_RETURN) or vk == 13 or vk == 102)
    if KeyIsEnter then
        isEnter = isEnter or KeyIsEnter(vk)
    end
    if not isEnter then return end

    SetupFlowDiag.recordEnter({
        screen = screen or _scenarioName,
        consumed = consumed,
        category = meta.category,
        selectionIndex = meta.selectionIndex,
        selectionChanged = meta.selectionChanged,
        handlerChanged = meta.handlerChanged,
        speechAck = meta.speechAck,
    })
end

function SetupFlowRecorder.afterEnter(meta)
    SetupFlowDiag.finishEnter(meta or {})
end

function SetupFlowRecorder.recordTransition(opts)
    SetupFlowDiag.recordTransition(opts)
end

function SetupFlowRecorder.handlerBefore(label)
    return SetupFlowDiag.snapshotHandlerStack(label .. "_before")
end

function SetupFlowRecorder.handlerAfter(label, beforeSnap, screen)
    local after = SetupFlowDiag.snapshotHandlerStack(label .. "_after")
    SetupFlowDiag.detectHandlerLeak(beforeSnap, after, screen)
    return after
end

function SetupFlowRecorder.printSummary()
    SetupFlowDiag.printSummary()
    return SetupFlowDiag.formatSummary()
end

function SetupFlowRecorder.getClassifications()
    return SetupFlowDiag.getClassifications()
end

function SetupFlowRecorder.getTransitions()
    return SetupFlowDiag.getTransitions()
end

-- Extend SnapshotEngine.report when available
function SetupFlowRecorder.patchFailureSnapshot()
    if not SnapshotEngine or not SnapshotEngine.report then return end
    local _origReport = SnapshotEngine.report
    SnapshotEngine.report = function(failedStep, failReason)
        local base = _origReport(failedStep, failReason)
        if SetupFlowDiag and SetupFlowDiag.isEnabled() then
            return base .. "\n" .. SetupFlowDiag.formatSummary()
        end
        return base
    end
end

print("SetupFlowRecorder loaded.")
