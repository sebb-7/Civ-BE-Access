-- Cross-system consistency: UnitTruth, ScannerContext, EventStream, EventSpeech, ActionCollector.
if not unpack then unpack = table.unpack end

local _pass, _fail = 0, 0
local function expect(msg, cond)
    if cond then _pass = _pass + 1; print("  PASS  " .. msg)
    else _fail = _fail + 1; print("  FAIL  " .. msg) end
end

print("\n[System consistency]")

function include(name)
    local dirs = {
        "src/dlc/UI/Shared",
        "src/dlc/UI/FrontEnd",
        "src/dlc/UI/InGame",
    }
    for _, dir in ipairs(dirs) do
        local path = dir .. "/" .. name .. ".lua"
        local f = io.open(path, "r")
        if f then
            f:close()
            dofile(path)
            return
        end
    end
    error("include: " .. name)
end

_spoken = {}
tolk = {
    speak = function(text, interrupt)
        _spoken[#_spoken + 1] = { kind = "speak", text = text, interrupt = interrupt }
    end,
    silence = function() end,
}

CivBEAccess = { GetTickCount = function() return CivBEAccess._tick or 0 end, _tick = 0 }
Game = { GetActivePlayer = function() return 0 end, GetGameTurn = function() return 12 end }
Players = {
    [0] = {
        GetTeam = function() return 1 end,
        GetUnitByID = function(id) return _units[0] and _units[0][id] end,
        GetCityByID = function() return nil end,
    },
}
Map = {
    GetPlot = function(x, y)
        return {
            GetX = function() return x or 0 end,
            GetY = function() return y or 0 end,
            GetPlotIndex = function() return (x or 0) * 100 + (y or 0) end,
            IsVisible = function() return true end,
            IsRevealed = function() return true end,
            GetNumUnits = function() return 0 end,
        }
    end,
    GetPlotByIndex = function() return Map.GetPlot(2, 2) end,
}
Locale = { ConvertTextKey = function(k) return k end }
GameInfo = { Units = { [42] = { Description = "Scout" } }, Buildings = {}, Technologies = {}, UnitPromotions = {} }
GameInfoActions = {
    [0] = { Visible = true, Type = "MISSION_SLEEP", TextKey = "TXT_KEY_SLEEP" },
}
Game.CanHandleAction = function(iAction, _, visOnly)
    if visOnly then return GameInfoActions[iAction] ~= nil end
    return iAction == 0
end

local function make_unit()
    return {
        GetOwner = function() return 0 end,
        GetID = function() return 7 end,
        GetUnitType = function() return 42 end,
        GetPlot = function() return Map.GetPlot(2, 2) end,
        GetMaxHitPoints = function() return 100 end,
        GetDamage = function() return 0 end,
        MovesLeft = function() return 2 end,
        MaxMoves = function() return 2 end,
        GetBaseCombatStrength = function() return 5 end,
        GetBaseRangedCombatStrength = function() return 0 end,
        IsAutomated = function() return false end,
        IsEmbarked = function() return false end,
        IsFortified = function() return false end,
        IsTrade = function() return false end,
        IsReadyToMove = function() return true end,
    }
end

_units = { [0] = { [7] = make_unit() } }

include("WorldVisibility")
include("CivBEAccess_Unit")
include("CivBEAccess_UnitTruth")
include("CivBEAccess_SystemConsistency")
include("CivBEMap_ScannerCore")
include("CivBEMap_ScannerIntent")
include("CivBEMap_Scanner")
include("CivBEAccess_ScannerContext")
include("CivBEAccess_ActionCollector")
include("CivBEAccess_Speech")
include("CivBEAccess_EventStream")
include("CivBEAccess_EventSpeech")

_units[0] = _units[0] or {}
_units[0][7] = _units[0][7] or make_unit()
Players[0] = Players[0] or {}
Players[0].GetTeam = function() return 1 end
Players[0].GetUnitByID = function(id) return _units[0] and _units[0][id] end
Players[0].GetCityByID = function() return nil end

Consistency.resetAll()
EventStream.resetDedupe()
EventStream.setConsumer(EventSpeech.consume)

local u = _units[0][7]
local truth1 = CivBEAccess_UnitTruth.resolve(u, u:GetPlot(), 0, 1)
local truth2 = CivBEAccess_UnitTruth.resolve(u, u:GetPlot(), 0, 1)
expect("UnitTruth stable generation same tick", truth1.truthGeneration == truth2.truthGeneration)
expect("UnitTruth snapshot hp stable", truth1.snapshot.hp == truth2.snapshot.hp)

local AC = CivBEAccess_ActionCollector
local acTruth = AC.resolveTruth(u)
expect("ActionCollector uses same truth generation", acTruth.truthGeneration == truth1.truthGeneration)
local recs = AC.collect(u)
expect("ActionCollector records from current truth", #recs == #CivBEAccess_UnitTruth.actionRecords(truth1))

local resolved = Consistency.resolveUnitEvent(u, 0, nil)
expect("resolveUnitEvent speaks for visible owned unit", resolved.speak == true)
expect("resolveUnitEvent payload from truth", resolved.payload and resolved.payload.hp == 100)

Consistency.bumpEpoch()
local fp1 = ScannerContext.fingerprint()
local fp2 = ScannerContext.fingerprint()
expect("scanner fingerprint stable within epoch", fp1 == fp2)

Consistency.bumpEpoch()
local fp3 = ScannerContext.fingerprint()
expect("scanner epoch advances on bump", fp3 ~= fp1 or ScannerContext.getEpoch() > 0)

_spoken = {}
EventStream.resetDedupe()
Consistency.resetAll()
EventStream.emitTurnTransition("start")
local batch1 = EventStream.getLastTurnBatch()
expect("turn batch has one event", batch1 and #batch1 == 1)
expect("turn batch ordered turn_start", batch1[1].eventType == "turn_start")

_spoken = {}
EventStream.emitTurnTransition("start")
expect("duplicate turn speech suppressed", #_spoken == 0)

Consistency.resetAll()
EventStream.resetDedupe()
local captured = {}
EventStream.setConsumer(function(evt) captured[#captured + 1] = evt end)
local pre = Consistency.resolveUnitEvent(u, 0, nil)
EventStream.emit({
    eventType = "unit_selected",
    scope = "unit",
    speechKind = "unit_brief",
    payload = pre.payload,
    visibilityClass = pre.visibilityClass,
    truthGeneration = pre.truthGeneration,
    priority = 40,
    dedupeKey = "unit_sel:0:7",
    queued = false,
})
expect("unit event emits with truthGeneration", #captured == 1 and captured[1].truthGeneration ~= nil)
captured = {}
EventStream.emit({
    eventType = "unit_selected",
    scope = "unit",
    speechKind = "unit_brief",
    payload = pre.payload,
    visibilityClass = pre.visibilityClass,
    dedupeKey = "unit_sel:0:7",
    queued = false,
})
expect("stream dedupe collapses repeat unit event", #captured == 0)

local snapA = Consistency.replaySnapshot()
local snapB = Consistency.replaySnapshot()
expect("replay snapshot deterministic", snapA.scanner == snapB.scanner and snapA.epoch == snapB.epoch)

print(string.format("\n[System consistency] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
