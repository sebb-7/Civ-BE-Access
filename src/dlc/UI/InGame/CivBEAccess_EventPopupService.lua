-- CivBEAccess_EventPopupService.lua
-- Single service that auto-speaks every acknowledgement popup in the game.
-- Subscribes to Events.SerialEventGameMessagePopup and announces popup
-- content from GameInfo before the player has to dismiss each window.
--
-- Popup types handled (Expansion1 + base game):
--   BUTTONPOPUP_AFFINITY_LEVEL_UP      — affinity name and new level
--   BUTTONPOPUP_ARTIFACT_ACQUIRED      — artifact name
--   BUTTONPOPUP_MARVEL_DISCOVERED      — marvel quest name
--   BUTTONPOPUP_QUEST_OBJECTIVE_RECEIVED — quest name and new objective
--   BUTTONPOPUP_BARBARIAN_CAMP_REWARD  — alien nest cleared, reward type
--   BUTTONPOPUP_NEW_ERA / TECH_AWARD   — new era / award name (base)
--   BUTTONPOPUP_WONDER_COMPLETED_ACTIVE_PLAYER — wonder name (base)
--   BUTTONPOPUP_QUEST_COMPLETE         — quest completed (base)
--   BUTTONPOPUP_GOODY_HUT_REWARD       — goody hut (base)
--
-- Dependency: CivBEAccess_Shared (TRACE_LOAD), CivBEAccess_Speech

if CivBEAccess_EventPopupService then return end

include("CivBEAccess_Shared")
include("CivBEAccess_Speech")

if type(TRACE_LOAD) ~= "function" then
    print("ACCESSIBILITY: ERROR: EventPopupService TRACE_LOAD missing after CivBEAccess_Shared")
    return
end
TRACE_LOAD("EventPopupService")

-- ── Helpers ───────────────────────────────────────────────────────────────────

local function _loc(key, ...)
    if not key then return "" end
    local ok, s = pcall(Locale.ConvertTextKey, key, ...)
    return (ok and s) or key
end

local function _say(msg)
    -- Non-interrupting: stacks with popup labels and avoids cutting off queued lines.
    if msg and msg ~= "" then
        Speech.announce("overlay_event", { overlayId = "event_popup_service", eventId = "dynamic", payload = { expr = msg } }, { queued = true })
        TRACE("EventPopupService", "SPEAK", msg)
    end
end

local function _activePlayer()
    local ok, p = pcall(function() return Players[Game.GetActivePlayer()] end)
    return ok and p or nil
end

-- ── Per-popup handlers ────────────────────────────────────────────────────────

local function _onAffinityLevelUp(info)
    local player = _activePlayer()
    if not player then return end
    -- Data1 = playerID, Data2 = affinityID, Data3 = affinityLevel
    if info.Data1 ~= Game.GetActivePlayer() then return end
    local msg = ""
    local ok = pcall(function()
        local affinityInfo = GameInfo.Affinity_Types[info.Data2]
        local level = info.Data3
        local affinityName = _loc(affinityInfo.Description)
        msg = string.format("%s level %d reached.", affinityName, level)
    end)
    if not ok or msg == "" then msg = "Affinity level up." end
    _say(msg)
end

local function _onArtifactAcquired(info)
    if info.Data1 ~= Game.GetActivePlayer() then return end
    local msg = ""
    local ok = pcall(function()
        local artifactInfo = GameInfo.Artifacts[info.Data2]
        local name = _loc(artifactInfo.Description)
        msg = "Artifact acquired: " .. name .. "."
    end)
    if not ok or msg == "" then msg = "Artifact acquired." end
    _say(msg)
end

local function _onMarvelDiscovered(info)
    if info.Data1 ~= Game.GetActivePlayer() then return end
    local msg = ""
    local ok = pcall(function()
        local quest = Players[info.Data1]:GetQuestWithIndex(info.Data2)
        if quest then
            local nameOverride = quest:GetNameOverride()
            local name = nameOverride and nameOverride ~= "" and nameOverride
                or _loc(GameInfo.Quests[quest:GetType()].Description)
            msg = "Marvel discovered: " .. name .. "."
        end
    end)
    if not ok or msg == "" then msg = "Marvel discovered." end
    _say(msg)
end

local function _onQuestObjectiveReceived(info)
    if info.Data1 ~= Game.GetActivePlayer() then return end
    local msg = ""
    local ok = pcall(function()
        local player   = Players[info.Data1]
        local quest    = player:GetQuestWithIndex(info.Data2)
        local objectives = quest:GetObjectives()
        local newObj   = objectives[info.Data3]
        local questInfo = GameInfo.Quests[quest:GetType()]

        local nameOverride = quest:GetNameOverride()
        local questName = nameOverride and nameOverride ~= "" and nameOverride
            or _loc(questInfo.Description)

        local objSummary = ""
        if newObj then
            objSummary = _loc(newObj:GetSummary())
        end

        if #objectives == 1 then
            -- New quest received
            msg = "New quest: " .. questName .. ". " .. objSummary
        else
            msg = "Quest updated: " .. questName .. ". " .. objSummary
        end
    end)
    if not ok or msg == "" then msg = "Quest objective received." end
    _say(msg)
end

local function _onBarbarianCampReward(info)
    -- Data1 = yieldType, Data2 = rewardYield, Data3 = rewardScience, Data4 = cityID
    local msg = ""
    local ok = pcall(function()
        local yieldType = info.Data1
        local rewardYield = info.Data2
        local rewardScience = info.Data3
        local cityID = info.Data4
        local city = nil
        if cityID and cityID >= 0 then
            city = Players[Game.GetActivePlayer()]:GetCityByID(cityID)
        end

        local yieldInfo = GameInfo.Yields[yieldType]
        local yieldName = yieldInfo and _loc(yieldInfo.Description) or "yield"

        if rewardScience and rewardScience > 0 then
            msg = string.format("Alien nest cleared. Gained %d %s and %d science.",
                rewardYield, yieldName, rewardScience)
        else
            msg = string.format("Alien nest cleared. Gained %d %s.", rewardYield, yieldName)
        end
    end)
    if not ok or msg == "" then msg = "Alien nest cleared." end
    _say(msg)
end

local function _onNewEra(info)
    local msg = ""
    local ok = pcall(function()
        local eraInfo = GameInfo.Eras[info.Data1]
        if eraInfo then
            msg = "New era: " .. _loc(eraInfo.Description) .. "."
        end
    end)
    if not ok or msg == "" then msg = "New era reached." end
    _say(msg)
end

local function _onTechAward(info)
    local msg = ""
    local ok = pcall(function()
        local techInfo = GameInfo.Technologies[info.Data1]
        if techInfo then
            msg = "Technology awarded: " .. _loc(techInfo.Description) .. "."
        end
    end)
    if not ok or msg == "" then msg = "Technology awarded." end
    _say(msg)
end

local function _onWonderCompleted(info)
    local msg = ""
    local ok = pcall(function()
        local buildingInfo = GameInfo.Buildings[info.Data1]
        if buildingInfo then
            msg = "Wonder completed: " .. _loc(buildingInfo.Description) .. "."
        end
    end)
    if not ok or msg == "" then msg = "Wonder completed." end
    _say(msg)
end

local function _onQuestComplete(info)
    if info.Data1 ~= Game.GetActivePlayer() then return end
    local msg = ""
    local ok = pcall(function()
        local player = Players[info.Data1]
        local quest  = player:GetQuestWithIndex(info.Data2)
        if quest then
            local nameOverride = quest:GetNameOverride()
            local questInfo = GameInfo.Quests[quest:GetType()]
            local name = nameOverride and nameOverride ~= "" and nameOverride
                or _loc(questInfo.Description)
            msg = "Quest complete: " .. name .. "."
        end
    end)
    if not ok or msg == "" then msg = "Quest complete." end
    _say(msg)
end

local function _onGoodyHutReward(info)
    -- Data1 = GoodyHutType, Data2 = extra data
    local msg = ""
    local ok = pcall(function()
        local goodyInfo = GameInfo.GoodyHuts[info.Data1]
        if goodyInfo then
            msg = "Expedition reward: " .. _loc(goodyInfo.Description) .. "."
        end
    end)
    if not ok or msg == "" then msg = "Expedition reward received." end
    _say(msg)
end

-- ── Dispatcher ────────────────────────────────────────────────────────────────

local _handlers = {}

local function _registerHandlers()
    if not ButtonPopupTypes then
        TRACE("EventPopupService", "ERROR", "ButtonPopupTypes not available yet")
        return
    end

    local function reg(popupConst, fn)
        local ptype = ButtonPopupTypes[popupConst]
        if ptype ~= nil then
            _handlers[ptype] = fn
            TRACE("EventPopupService", "REG", "%s = %s", popupConst, tostring(ptype))
        else
            TRACE("EventPopupService", "SKIP", "%s not found in ButtonPopupTypes", popupConst)
        end
    end

    reg("BUTTONPOPUP_AFFINITY_LEVEL_UP",         _onAffinityLevelUp)
    reg("BUTTONPOPUP_ARTIFACT_ACQUIRED",          _onArtifactAcquired)
    reg("BUTTONPOPUP_MARVEL_DISCOVERED",          _onMarvelDiscovered)
    reg("BUTTONPOPUP_QUEST_OBJECTIVE_RECEIVED",   _onQuestObjectiveReceived)
    reg("BUTTONPOPUP_BARBARIAN_CAMP_REWARD",       _onBarbarianCampReward)
    reg("BUTTONPOPUP_NEW_ERA",                    _onNewEra)
    reg("BUTTONPOPUP_TECH_AWARD",                 _onTechAward)
    reg("BUTTONPOPUP_WONDER_COMPLETED_ACTIVE_PLAYER", _onWonderCompleted)
    reg("BUTTONPOPUP_QUEST_COMPLETE",             _onQuestComplete)
    reg("BUTTONPOPUP_GOODY_HUT_REWARD",           _onGoodyHutReward)
end

local function _onSerialEventPopup(popupInfo)
    if not popupInfo then return end
    local handler = _handlers[popupInfo.Type]
    if handler then
        local ok, err = pcall(handler, popupInfo)
        if not ok then
            print("ACCESSIBILITY: ERROR: EventPopupService handler failed: " .. tostring(err))
        end
    end
end

local function _handlerCount()
    local n = 0
    for _ in pairs(_handlers) do n = n + 1 end
    return n
end

local function _install()
    _registerHandlers()

    local hookOk, hookErr = pcall(function()
        if not Events or not Events.SerialEventGameMessagePopup
            or not Events.SerialEventGameMessagePopup.Add then
            error("Events.SerialEventGameMessagePopup unavailable")
        end
        Events.SerialEventGameMessagePopup.Add(_onSerialEventPopup)
    end)
    if not hookOk then
        print("ACCESSIBILITY: ERROR: EventPopupService hook failed: " .. tostring(hookErr))
        return false
    end

    TRACE("EventPopupService", "READY", "handlers=%d", _handlerCount())
    return true
end

if _install() then
    CivBEAccess_EventPopupService = true
end
