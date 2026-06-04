-- CivBEAccess_SystemConsistency.lua
-- Cross-layer invariants: UnitTruth → visibility → EventStream → Speech; scanner epoch alignment.
if CivBEAccess_SystemConsistency then return end
CivBEAccess_SystemConsistency = true
Consistency = {}

local C = Consistency

C.DEDUP_MS = 720
C.SUPPRESS_LOG_MAX = 48

local _epoch = 0
local _batchDepth = 0
local _batchId = nil
local _suppressLog = {}
local _speechDedupAt = {}

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

function C.tick()
    if CivBEAccess and CivBEAccess.GetTickCount then
        return CivBEAccess.GetTickCount()
    end
    return 0
end

function C.getEpoch()
    return _epoch
end

function C.beginBatch(batchId)
    _batchDepth = _batchDepth + 1
    _batchId = batchId or ("batch_" .. tostring(_batchDepth))
end

function C.endBatch()
    if _batchDepth > 0 then _batchDepth = _batchDepth - 1 end
    if _batchDepth == 0 then _batchId = nil end
end

function C.inBatch()
    return _batchDepth > 0
end

function C.getBatchId()
    return _batchId
end

function C.recordSuppress(reason, eventType, dedupeKey)
    if #_suppressLog >= C.SUPPRESS_LOG_MAX then
        table.remove(_suppressLog, 1)
    end
    _suppressLog[#_suppressLog + 1] = {
        reason = reason,
        eventType = eventType or "unknown",
        dedupeKey = dedupeKey,
        epoch = _epoch,
        tick = C.tick(),
    }
end

function C.getSuppressLog()
    return _suppressLog
end

function C.resetSuppressLog()
    _suppressLog = {}
end

function C.bumpEpoch()
    _epoch = _epoch + 1
    if CivBEAccess_UnitTruth and CivBEAccess_UnitTruth.bumpGeneration then
        CivBEAccess_UnitTruth.bumpGeneration()
    end
    if ScannerContext and ScannerContext.invalidate then
        ScannerContext.invalidate(_epoch)
    end
end

function C.invalidateWorldView()
    C.bumpEpoch()
end

--- UnitTruth must run before any unit event payload or visibility tag.
function C.resolveUnitEvent(unit, playerId, plot)
    if not unit or not CivBEAccess_UnitTruth or not CivBEAccess_UnitTruth.resolve then
        return nil
    end
    playerId = playerId or safe(function() return Game.GetActivePlayer() end, -1)
    local team = nil
    if playerId >= 0 and Players and Players[playerId] then
        team = safe(function() return Players[playerId]:GetTeam() end, nil)
    end
    if not plot and unit.GetPlot then
        plot = safe(function() return unit:GetPlot() end, nil)
    end
    local truth = CivBEAccess_UnitTruth.resolve(unit, plot, playerId, team)
    if not truth then
        return {
            payload = nil,
            visibilityClass = WorldVisibility and WorldVisibility.HIDDEN or "hidden",
            speak = false,
            suppressReason = "unit_truth_unresolved",
            truthGeneration = CivBEAccess_UnitTruth.getGeneration and CivBEAccess_UnitTruth.getGeneration() or 0,
        }
    end
    local vis = WorldVisibility and WorldVisibility.HIDDEN or "hidden"
    if truth.visibilityState and truth.visibilityState.visibility then
        vis = truth.visibilityState.visibility
    end
    local speak = vis ~= (WorldVisibility and WorldVisibility.HIDDEN or "hidden")
    if truth.visibilityState and truth.visibilityState.hidden == true then
        speak = false
    end
    return {
        payload = truth.snapshot,
        visibilityClass = vis,
        speak = speak,
        suppressReason = speak and nil or "visibility_hidden",
        truthGeneration = truth.truthGeneration,
        truth = truth,
    }
end

--- Gate EventStream dispatch: visibility must be resolved on the record first.
function C.mayEmit(evt)
    if not evt then return false end
    if evt.visibilityClass == nil or evt.visibilityClass == "" then
        C.recordSuppress("missing_visibility", evt.eventType, evt.dedupeKey)
        return false
    end
    local hidden = WorldVisibility and WorldVisibility.HIDDEN or "hidden"
    if evt.scope == "unit" and evt.visibilityClass == hidden then
        evt.suppressSpeech = true
        evt.suppressReason = evt.suppressReason or "visibility_hidden"
        C.recordSuppress(evt.suppressReason, evt.eventType, evt.dedupeKey)
        return true
    end
    if evt.scope == "world" and evt.visibilityClass == hidden then
        evt.suppressSpeech = true
        evt.suppressReason = evt.suppressReason or "plot_not_visible"
        C.recordSuppress(evt.suppressReason, evt.eventType, evt.dedupeKey)
        return true
    end
    return true
end

function C.shouldSpeak(evt)
    if not evt then return false end
    if evt.suppressSpeech == true then return false end
    if evt.dedupeKey and C.isSpeechDuplicate(evt.dedupeKey) then
        C.recordSuppress("speech_dedupe", evt.eventType, evt.dedupeKey)
        return false
    end
    return true
end

function C.isSpeechDuplicate(dedupeKey)
    if not dedupeKey or dedupeKey == "" then return false end
    local now = C.tick()
    if now > 0 then
        local last = _speechDedupAt[dedupeKey]
        if last and (now - last) < C.DEDUP_MS then return true end
        _speechDedupAt[dedupeKey] = now
        return false
    end
    if _speechDedupAt[dedupeKey] then return true end
    _speechDedupAt[dedupeKey] = true
    return false
end

function C.resetSpeechDedupe()
    _speechDedupAt = {}
end

function C.resetAll()
    C.resetSpeechDedupe()
    C.resetSuppressLog()
end

function C.scannerFingerprint()
    if ScannerContext and ScannerContext.fingerprint then
        return ScannerContext.fingerprint()
    end
    return "no_scanner"
end

function C.replaySnapshot()
    return {
        epoch = C.getEpoch(),
        scanner = C.scannerFingerprint(),
        truthGeneration = CivBEAccess_UnitTruth and CivBEAccess_UnitTruth.getGeneration
            and CivBEAccess_UnitTruth.getGeneration() or 0,
    }
end

print("CivBEAccess dev: SystemConsistency loaded.")
