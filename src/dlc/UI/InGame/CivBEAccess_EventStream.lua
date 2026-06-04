-- CivBEAccess_EventStream.lua
-- Canonical gameplay event normalization (no speech, no UI, no fog math).
-- SerialEventGameMessagePopup acknowledgements stay in CivBEAccess_EventPopupService.
if CivBEAccess_EventStream then return end
CivBEAccess_EventStream = true
EventStream = {}

local ES = EventStream

include("CivBEAccess_Shared")
pcall(function() include("WorldVisibility") end)
pcall(function() include("CivBEAccess_SystemConsistency") end)
pcall(function() include("CivBEAccess_Unit") end)
pcall(function() include("CivBEAccess_UnitTruth") end)

local DEDUP_MS = (Consistency and Consistency.DEDUP_MS) or 720
local NOTIF_GAP_MS = 420
local NOTIF_QUEUE_CAP = 24
local SEL_DEBOUNCE_MS = 300

local _sequence = 0
local _dedupAt = {}
local _dedupSticky = {}
local _consumer = nil
local _lastSelKey = nil
local _lastSelTick = 0
local _notifFifo = {}
local _notifLastEmitTick = 0
local _firaxisInGameUpdate = nil

local PRIORITY = {
    turn_system = 10,
    victory = 15,
    city = 30,
    unit = 40,
    research = 50,
    virtue = 55,
    diplomacy = 60,
    notification = 70,
    alert = 80,
    selection = 90,
}

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

local function _tick()
    if CivBEAccess and CivBEAccess.GetTickCount then
        return CivBEAccess.GetTickCount()
    end
    return 0
end

local function _activePlayerId()
    return safe(function() return Game.GetActivePlayer() end, -1)
end

local function _activeTeamId(pid)
    pid = pid or _activePlayerId()
    if pid == nil or pid < 0 or not Players or not Players[pid] then return nil end
    return safe(function() return Players[pid]:GetTeam() end, nil)
end

local function _nextSequence()
    _sequence = _sequence + 1
    return _sequence
end

local function _visibilityForPlot(playerId, x, y)
    if not WorldVisibility or not WorldVisibility.plotVisibilityClass then
        return WorldVisibility and WorldVisibility.HIDDEN or "hidden"
    end
    local plot = nil
    if Map and Map.GetPlot and x ~= nil and y ~= nil then
        plot = safe(function() return Map.GetPlot(x, y) end, nil)
    end
    if not plot then return WorldVisibility.HIDDEN end
    return WorldVisibility.plotVisibilityClass(playerId, plot)
end

local function _visibilityForUnit(playerId, unit)
    if not unit or not WorldVisibility then
        return WorldVisibility and WorldVisibility.HIDDEN or "hidden"
    end
    local plot = safe(function() return unit:GetPlot() end, nil)
    if plot then
        return WorldVisibility.plotVisibilityClass(playerId, plot)
    end
    if CivBEAccess_UnitTruth and CivBEAccess_UnitTruth.resolve then
        local truth = CivBEAccess_UnitTruth.resolve(unit, nil, playerId, _activeTeamId(playerId))
        if truth and truth.visibilityState and truth.visibilityState.visibility then
            return truth.visibilityState.visibility
        end
    end
    return WorldVisibility.HIDDEN
end

local function _scannerHint(x, y)
    if not ScannerContext or not ScannerContext.resolveInstance then return nil end
    if x == nil or y == nil then return nil end
    local plot = Map and Map.GetPlot and safe(function() return Map.GetPlot(x, y) end, nil)
    if not plot or not plot.GetPlotIndex then return nil end
    local pi = safe(function() return plot:GetPlotIndex() end, nil)
    if pi == nil then return nil end
    return { plotIndex = pi, x = x, y = y }
end

function ES.compare(a, b)
    if a.priority ~= b.priority then return a.priority < b.priority end
    return (a.sequence or 0) < (b.sequence or 0)
end

function ES.normalize(partial)
    partial = partial or {}
    return {
        eventType = partial.eventType or "unknown",
        scope = partial.scope or "player",
        payload = partial.payload or {},
        visibilityClass = partial.visibilityClass or (WorldVisibility and WorldVisibility.HIDDEN or "hidden"),
        speechKind = partial.speechKind or "gameplay_alert",
        priority = partial.priority or PRIORITY.alert,
        sequence = partial.sequence or _nextSequence(),
        dedupeKey = partial.dedupeKey,
        queued = partial.queued ~= false,
        suppressSpeech = partial.suppressSpeech,
        suppressReason = partial.suppressReason,
        truthGeneration = partial.truthGeneration,
    }
end

function ES.isDuplicate(dedupeKey)
    if not dedupeKey or dedupeKey == "" then return false end
    local now = _tick()
    if now > 0 then
        local last = _dedupAt[dedupeKey]
        if last and (now - last) < DEDUP_MS then return true end
        _dedupAt[dedupeKey] = now
        return false
    end
    if _dedupSticky[dedupeKey] then return true end
    _dedupSticky[dedupeKey] = true
    return false
end

function ES.resetDedupe()
    _dedupAt = {}
    _dedupSticky = {}
    _lastSelKey = nil
    _lastSelTick = 0
    if Consistency and Consistency.resetAll then
        Consistency.resetAll()
    end
end

local function _dispatch(evt)
    if Consistency and Consistency.mayEmit and not Consistency.mayEmit(evt) then
        return
    end
    if _consumer then
        local ok, err = pcall(_consumer, evt)
        if not ok then
            print("ACCESSIBILITY: ERROR EventStream consumer: " .. tostring(err))
        end
    end
end

local function _enqueueNotification(evt)
    if #_notifFifo >= NOTIF_QUEUE_CAP then
        table.remove(_notifFifo, 1)
        print("ACCESSIBILITY: ERROR EventStream notification queue full; dropping oldest.")
    end
    _notifFifo[#_notifFifo + 1] = evt
end

local function _drainNotificationQueue()
    if #_notifFifo == 0 then return end
    local now = _tick()
    if now > 0 and _notifLastEmitTick > 0 and (now - _notifLastEmitTick) < NOTIF_GAP_MS then
        return
    end
    local evt = table.remove(_notifFifo, 1)
    if not evt then return end
    _dispatch(evt)
    local tickAfter = _tick()
    _notifLastEmitTick = (tickAfter > 0) and tickAfter or (_notifLastEmitTick + NOTIF_GAP_MS)
end

function ES.emit(partial)
    local evt = ES.normalize(partial)
    if evt.dedupeKey and ES.isDuplicate(evt.dedupeKey) then
        return false
    end
    if evt.speechKind == "notification_line" then
        _enqueueNotification(evt)
        return true
    end
    _dispatch(evt)
    return true
end

function ES.emitBatch(events, batchId)
    if not events or #events == 0 then return end
    if Consistency and Consistency.beginBatch then
        Consistency.beginBatch(batchId or "emit_batch")
    end
    local sorted = {}
    for i = 1, #events do
        sorted[i] = ES.normalize(events[i])
    end
    table.sort(sorted, ES.compare)
    for _, evt in ipairs(sorted) do
        if not (evt.dedupeKey and ES.isDuplicate(evt.dedupeKey)) then
            if evt.speechKind == "notification_line" then
                _enqueueNotification(evt)
            else
                _dispatch(evt)
            end
        end
    end
    if Consistency and Consistency.endBatch then
        Consistency.endBatch()
    end
end

function ES.setConsumer(fn)
    _consumer = fn
end

function ES.getLastTurnBatch()
    return ES._lastTurnBatch
end

local function _syncWorldViewEpoch()
    if Consistency and Consistency.invalidateWorldView then
        Consistency.invalidateWorldView()
    else
        pcall(function()
            if ScannerContext and ScannerContext.invalidate then
                ScannerContext.invalidate()
            end
        end)
    end
end

function ES.emitTurnTransition(kind)
    local pid = _activePlayerId()
    local turn = safe(function() return Game.GetGameTurn() end, 0)
    local batch = {}
    if kind == "start" then
        _syncWorldViewEpoch()
        batch[#batch + 1] = {
            eventType = "turn_start",
            scope = "system",
            speechKind = "player_turn",
            payload = { turn = turn, playerId = pid },
            priority = PRIORITY.turn_system,
            dedupeKey = "turn_start:" .. tostring(turn) .. ":" .. tostring(pid),
            queued = true,
        }
    else
        batch[#batch + 1] = {
            eventType = "turn_end",
            scope = "system",
            speechKind = "player_turn_end",
            payload = { turn = turn, playerId = pid },
            priority = PRIORITY.turn_system,
            dedupeKey = "turn_end:" .. tostring(turn) .. ":" .. tostring(pid),
            queued = true,
        }
        _syncWorldViewEpoch()
    end
    ES._lastTurnBatch = {}
    for i = 1, #batch do
        ES._lastTurnBatch[i] = ES.normalize(batch[i])
    end
    ES.emitBatch(ES._lastTurnBatch, "turn_" .. tostring(kind) .. ":" .. tostring(turn))
end

local function _emitUnitLifecycle(eventType, speechKind, playerID, unit, dedupeKey, priority)
    if not unit then
        if Consistency and Consistency.recordSuppress then
            Consistency.recordSuppress("unit_missing", eventType, dedupeKey)
        end
        return
    end
    local resolved = Consistency and Consistency.resolveUnitEvent
        and Consistency.resolveUnitEvent(unit, playerID, nil)
    if not resolved or not resolved.payload then
        if resolved and resolved.suppressReason and Consistency.recordSuppress then
            Consistency.recordSuppress(resolved.suppressReason, eventType, dedupeKey)
        end
        return
    end
    ES.emit({
        eventType = eventType,
        scope = "unit",
        speechKind = speechKind,
        payload = resolved.payload,
        visibilityClass = resolved.visibilityClass,
        suppressSpeech = not resolved.speak,
        suppressReason = resolved.suppressReason,
        truthGeneration = resolved.truthGeneration,
        priority = priority,
        dedupeKey = dedupeKey,
        queued = true,
    })
end

-- ── Normalizers (engine → structured events) ─────────────────────────────────

local function _localeMaybe(s)
    if s == nil or s == "" then return nil end
    local text = safe(function() return Locale.ConvertTextKey(s) end, nil)
    if text == nil or text == "" then return s end
    return text
end

function ES.onUnitSelectionChanged(playerID, unitID, hexX, hexY, bSelected, bEditable)
    if not bSelected then
        _lastSelKey = nil
        return
    end
    if playerID ~= _activePlayerId() then return end

    local selKey = tostring(playerID) .. ":" .. tostring(unitID)
    local now = _tick()
    if now > 0 and _lastSelTick > 0 and (now - _lastSelTick) < SEL_DEBOUNCE_MS and selKey == _lastSelKey then
        return
    end

    local player = Players and Players[playerID]
    local unit = player and player.GetUnitByID and player:GetUnitByID(unitID)
    if not unit then return end

    local resolved = Consistency and Consistency.resolveUnitEvent
        and Consistency.resolveUnitEvent(unit, playerID, nil)
    if not resolved or not resolved.payload then return end

    local ok = ES.emit({
        eventType = "unit_selected",
        scope = "unit",
        speechKind = "unit_brief",
        payload = resolved.payload,
        visibilityClass = resolved.visibilityClass,
        suppressSpeech = not resolved.speak,
        suppressReason = resolved.suppressReason,
        truthGeneration = resolved.truthGeneration,
        priority = PRIORITY.selection,
        dedupeKey = "unit_sel:" .. selKey,
        queued = false,
    })
    if ok ~= false then
        _lastSelTick = now
        _lastSelKey = selKey
    end
end

function ES.onBuildFinished(playerID, cityID, buildingType, plotX, plotY, bGold)
    if playerID ~= _activePlayerId() then return end
    local player = Players and Players[playerID]
    local city = player and player.GetCityByID and player:GetCityByID(cityID)
    local row = GameInfo and GameInfo.Buildings and GameInfo.Buildings[buildingType]
    local x, y = plotX, plotY
    if city and city.GetX then
        x = safe(function() return city:GetX() end, x)
        y = safe(function() return city:GetY() end, y)
    end
    ES.emit({
        eventType = "city_production_complete",
        scope = "city",
        speechKind = "build_finished",
        payload = {
            buildingKey = row and row.Description or nil,
            cityNameKey = city and city.GetNameKey and city:GetNameKey() or nil,
            cityName = city and city.GetName and city:GetName() or nil,
            cityId = cityID,
        },
        visibilityClass = _visibilityForPlot(playerID, x, y),
        priority = PRIORITY.city,
        dedupeKey = "build:" .. tostring(playerID) .. ":" .. tostring(cityID) .. ":" .. tostring(buildingType),
        queued = true,
    })
end

function ES.onCityCaptureComplete(ownerID, plotX, plotY, playerID, cityID, bCapital, bConquest)
    if playerID ~= _activePlayerId() then return end
    local player = Players and Players[playerID]
    local city = player and player.GetCityByID and player:GetCityByID(cityID)
    ES.emit({
        eventType = "city_captured",
        scope = "city",
        speechKind = "city_captured",
        payload = {
            cityNameKey = city and city.GetNameKey and city:GetNameKey() or nil,
            cityName = city and city.GetName and city:GetName() or nil,
            cityId = cityID,
            capital = bCapital == true,
        },
        visibilityClass = _visibilityForPlot(playerID, plotX, plotY),
        priority = PRIORITY.city,
        dedupeKey = "capture:" .. tostring(playerID) .. ":" .. tostring(cityID),
        queued = true,
    })
end

function ES.onCityCreated(hexPos, playerID, cityID, cultureType, eraType, continent, populationSize, size, fowState)
    if playerID ~= _activePlayerId() then return end
    local player = Players and Players[playerID]
    local city = player and player.GetCityByID and player:GetCityByID(cityID)
    local x, y = nil, nil
    if city then
        x = safe(function() return city:GetX() end, nil)
        y = safe(function() return city:GetY() end, nil)
    end
    ES.emit({
        eventType = "city_founded",
        scope = "city",
        speechKind = "city_founded",
        payload = {
            cityNameKey = city and city.GetNameKey and city:GetNameKey() or nil,
            cityName = city and city.GetName and city:GetName() or nil,
            cityId = cityID,
            population = populationSize,
            scanner = _scannerHint(x, y),
        },
        visibilityClass = _visibilityForPlot(playerID, x, y),
        priority = PRIORITY.city,
        dedupeKey = "city_found:" .. tostring(playerID) .. ":" .. tostring(cityID),
        queued = true,
    })
end

function ES.onCityKilled(playerID, cityID)
    local pid = _activePlayerId()
    if playerID ~= pid then return end
    ES.emit({
        eventType = "city_lost",
        scope = "city",
        speechKind = "city_lost",
        payload = { cityId = cityID, playerId = playerID },
        visibilityClass = WorldVisibility and WorldVisibility.VISIBLE or "visible",
        priority = PRIORITY.city,
        dedupeKey = "city_lost:" .. tostring(playerID) .. ":" .. tostring(cityID),
        queued = true,
    })
end

function ES.onTeamTech(teamID, techID)
    local pid = _activePlayerId()
    if pid == nil or pid < 0 then return end
    local team = _activeTeamId(pid)
    if team == nil or teamID ~= team then return end
    local row = GameInfo and GameInfo.Technologies and GameInfo.Technologies[techID]
    ES.emit({
        eventType = "research_complete",
        scope = "team",
        speechKind = "research_complete",
        payload = {
            techTypeId = techID,
            techKey = row and row.Description or nil,
            teamId = teamID,
        },
        visibilityClass = WorldVisibility and WorldVisibility.VISIBLE or "visible",
        priority = PRIORITY.research,
        dedupeKey = "tech:" .. tostring(teamID) .. ":" .. tostring(techID),
        queued = true,
    })
end

function ES.onPlayerAdoptPolicy(playerID, policyID)
    if playerID ~= _activePlayerId() then return end
    local row = GameInfo and GameInfo.Policies and GameInfo.Policies[policyID]
    ES.emit({
        eventType = "virtue_adopted",
        scope = "player",
        speechKind = "virtue_adopted",
        payload = {
            policyId = policyID,
            policyKey = row and row.Description or nil,
        },
        visibilityClass = WorldVisibility and WorldVisibility.VISIBLE or "visible",
        priority = PRIORITY.virtue,
        dedupeKey = "virtue:" .. tostring(playerID) .. ":" .. tostring(policyID),
        queued = true,
    })
end

function ES.onPlayerAdoptPolicyBranch(playerID, branchID)
    if playerID ~= _activePlayerId() then return end
    local row = GameInfo and GameInfo.PolicyBranches and GameInfo.PolicyBranches[branchID]
    ES.emit({
        eventType = "virtue_branch",
        scope = "player",
        speechKind = "virtue_branch",
        payload = {
            branchId = branchID,
            branchKey = row and row.Description or nil,
        },
        visibilityClass = WorldVisibility and WorldVisibility.VISIBLE or "visible",
        priority = PRIORITY.virtue,
        dedupeKey = "virtue_branch:" .. tostring(playerID) .. ":" .. tostring(branchID),
        queued = true,
    })
end

function ES.onTeamMeet(teamA, teamB)
    local team = _activeTeamId()
    if team == nil or (team ~= teamA and team ~= teamB) then return end
    ES.emit({
        eventType = "diplomacy_team_met",
        scope = "world",
        speechKind = "diplomacy_met",
        payload = { teamA = teamA, teamB = teamB, activeTeam = team },
        visibilityClass = WorldVisibility and WorldVisibility.VISIBLE or "visible",
        priority = PRIORITY.diplomacy,
        dedupeKey = "meet:" .. tostring(teamA) .. ":" .. tostring(teamB),
        queued = true,
    })
end

function ES.onOutpostFounded(playerID, x, y)
    if playerID ~= _activePlayerId() then return end
    ES.emit({
        eventType = "outpost_founded",
        scope = "world",
        speechKind = "outpost_founded",
        payload = { x = x, y = y, scanner = _scannerHint(x, y) },
        visibilityClass = _visibilityForPlot(playerID, x, y),
        priority = PRIORITY.city,
        dedupeKey = "outpost:" .. tostring(playerID) .. ":" .. tostring(x) .. ":" .. tostring(y),
        queued = true,
    })
end

function ES.onUnitCreated(playerID, unitID, hexVec, unitType, cultureType, civID, primaryColor, secondaryColor, fogState, selected, military, notInvisible)
    if playerID ~= _activePlayerId() then return end
    local player = Players and Players[playerID]
    local unit = player and player.GetUnitByID and player:GetUnitByID(unitID)
    _emitUnitLifecycle(
        "unit_created",
        "unit_created",
        playerID,
        unit,
        "unit_create:" .. tostring(playerID) .. ":" .. tostring(unitID),
        PRIORITY.unit
    )
end

function ES.onUnitDestroyed(playerID, unitID, unitType, hexVec)
    if playerID ~= _activePlayerId() then return end
    local x, y = nil, nil
    if hexVec and hexVec.x and hexVec.y then
        x, y = hexVec.x, hexVec.y
    end
    local row = GameInfo and GameInfo.Units and unitType and GameInfo.Units[unitType]
    ES.emit({
        eventType = "unit_destroyed",
        scope = "unit",
        speechKind = "unit_destroyed",
        payload = {
            unitId = unitID,
            unitTypeId = unitType,
            nameKey = row and row.Description or nil,
            scanner = _scannerHint(x, y),
        },
        visibilityClass = _visibilityForPlot(playerID, x, y),
        priority = PRIORITY.unit,
        dedupeKey = "unit_destroy:" .. tostring(playerID) .. ":" .. tostring(unitID),
        queued = true,
    })
end

function ES.onGameplayAlert(message)
    if not message or message == "" then return end
    ES.emit({
        eventType = "gameplay_alert",
        scope = "player",
        speechKind = "gameplay_alert",
        payload = { messageKey = message },
        visibilityClass = WorldVisibility and WorldVisibility.VISIBLE or "visible",
        priority = PRIORITY.alert,
        dedupeKey = "alert:" .. tostring(message),
        queued = true,
    })
end

function ES.onNotificationAdded(_Id2, _ntype, toolTip2, strSummary2, _gv, _xd, ePlayer2, _x2, _y2)
    local pid = _activePlayerId()
    if ePlayer2 ~= nil and tonumber(ePlayer2) ~= nil and pid ~= nil and ePlayer2 ~= pid then
        return
    end
    local a = _localeMaybe(strSummary2)
    local b = _localeMaybe(toolTip2)
    local line = nil
    if a and b and b ~= a then
        line = a .. ". " .. b
    elseif a then
        line = a
    elseif b then
        line = b
    end
    if not line then return end
    ES.emit({
        eventType = "notification",
        scope = "player",
        speechKind = "notification_line",
        payload = { text = line, notificationType = _ntype },
        visibilityClass = WorldVisibility and WorldVisibility.VISIBLE or "visible",
        priority = PRIORITY.notification,
        dedupeKey = "notif:" .. tostring(_ntype) .. ":" .. line,
        queued = true,
    })
end

function ES.onVictoryTest()
    ES.emit({
        eventType = "victory_test",
        scope = "system",
        speechKind = "victory_progress",
        payload = {},
        visibilityClass = WorldVisibility and WorldVisibility.VISIBLE or "visible",
        priority = PRIORITY.victory,
        dedupeKey = "victory_test",
        queued = true,
    })
end

function ES.installNotificationPacing()
    local okHook, hookErr = pcall(function()
        if not Events or not Events.NotificationAdded or not Events.NotificationAdded.Add then
            error("Events.NotificationAdded unavailable")
        end
        Events.NotificationAdded.Add(ES.onNotificationAdded)
    end)
    if not okHook then
        print("ACCESSIBILITY: ERROR EventStream NotificationAdded: " .. tostring(hookErr))
        return false
    end

    local canPace = ContextPtr ~= nil and type(ContextPtr.SetUpdate) == "function"
    if not canPace then
        print("ACCESSIBILITY: ERROR EventStream notification pacing: ContextPtr unavailable.")
        return true
    end

    _firaxisInGameUpdate = OnUpdate
    function OnUpdate(dt)
        if _firaxisInGameUpdate then
            pcall(_firaxisInGameUpdate, dt)
        end
        _drainNotificationQueue()
    end
    ContextPtr:SetUpdate(OnUpdate)
    return true
end

function ES.clearSelectionDedupe()
    _lastSelKey = nil
    _lastSelTick = 0
end

function ES.installHooks()
    -- UnitSelectionChanged: CivBEAccess_GameEvents.lua (side effects) calls ES.onUnitSelectionChanged.
    pcall(function() Events.ActivePlayerTurnStart.Add(function() ES.emitTurnTransition("start") end) end)
    pcall(function() Events.ActivePlayerTurnEnd.Add(function() ES.emitTurnTransition("end") end) end)
    pcall(function() GameEvents.TeamTechResearched.Add(ES.onTeamTech) end)
    pcall(function() GameEvents.BuildFinished.Add(ES.onBuildFinished) end)
    pcall(function() GameEvents.CityCaptureComplete.Add(ES.onCityCaptureComplete) end)
    pcall(function() Events.GameplayAlertMessage.Add(ES.onGameplayAlert) end)
    pcall(function() Events.SerialEventCityCreated.Add(ES.onCityCreated) end)
    pcall(function() GameEvents.CityKilled.Add(ES.onCityKilled) end)
    pcall(function() GameEvents.PlayerAdoptPolicy.Add(ES.onPlayerAdoptPolicy) end)
    pcall(function() GameEvents.PlayerAdoptPolicyBranch.Add(ES.onPlayerAdoptPolicyBranch) end)
    pcall(function() GameEvents.TeamMeet.Add(ES.onTeamMeet) end)
    pcall(function() GameEvents.OutpostFounded.Add(ES.onOutpostFounded) end)
    pcall(function() Events.SerialEventUnitCreated.Add(ES.onUnitCreated) end)
    pcall(function() Events.SerialEventUnitDestroyed.Add(ES.onUnitDestroyed) end)
    pcall(function() GameEvents.GameCoreTestVictory.Add(ES.onVictoryTest) end)
    ES.installNotificationPacing()
end

print("CivBEAccess dev: EventStream loaded.")
