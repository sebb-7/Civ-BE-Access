-- CivBEAccess_DiplomacySummaryAccess.lua
-- Accessibility layer for the Diplomacy Summary popup (leader scoreboard).
-- On show: announces player count and reads first entry.
-- Up/Down: cycle through leaders.
-- Slash: re-read current entry in detail.

if CivBEAccess_DiplomacySummaryAccess then return end
CivBEAccess_DiplomacySummaryAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_Shared")
TRACE_LOAD("DiplomacySummary")

local _players = {}   -- ordered list of player objects to show
local _focus   = 1
local _visible = false

local function _myPlayer()
    local ok, p = pcall(function() return Players[Game.GetActivePlayer()] end)
    return ok and p or nil
end

local function _buildList()
    _players = {}
    local myPlayer = _myPlayer()
    if not myPlayer then return end
    local myTeam = Teams[myPlayer:GetTeam()]
    local ok = pcall(function()
        for i = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
            local p = Players[i]
            if p and p:IsEverAlive() and not p:IsMinorCiv() then
                -- Always include self; include others if met
                if i == Game.GetActivePlayer() or myTeam:HasMet(p:GetTeam()) then
                    _players[#_players + 1] = p
                end
            end
        end
    end)
end

local _relNames = {
    "Neutral", "Friendly", "Allied",
    "Hostile", "Denounced", "At War"
}

local function _speakEntry(p, idx, total)
    if not p then
        Speech.say("No entries.", true)
        return
    end
    local ok, msg = pcall(function()
        local myID = Game.GetActivePlayer()
        local isSelf = (p:GetID() == myID)
        local name = p:GetName()
        local parts = { name }
        if isSelf then
            table.insert(parts, "(you)")
        else
            -- Relationship
            local relInfo = GameInfo.RelationshipLevels[Game.GetRelationship(p:GetID(), myID)]
            if relInfo then
                table.insert(parts, _relNames[relInfo.ID + 1] or relInfo.Type)
            end
            -- Fear/Respect
            local fearStageID, respectStageID = nil, nil
            pcall(function()
                fearStageID = p:GetFearStage(myID)
                respectStageID = p:GetRespectStage(myID)
            end)
            if fearStageID then
                local fi = GameInfo.Stages[fearStageID]
                if fi then table.insert(parts, "fear " .. tostring(fi.UIOrder)) end
            end
            if respectStageID then
                local ri = GameInfo.Stages[respectStageID]
                if ri then table.insert(parts, "respect " .. tostring(ri.UIOrder)) end
            end
        end
        return table.concat(parts, ". ") .. string.format(". %d of %d.", idx, total)
    end)
    Speech.say((ok and msg) or "Entry unavailable.", true)
end

local function _onShow()
    _visible = true
    _focus   = 1
    _buildList()
    TRACE("DiploSummary", "LEADERS", "count=%d", #_players)
    local count = #_players
    if count == 0 then
        Speech.say("Diplomacy Summary. No known leaders.", true)
        return
    end
    Speech.say(string.format("Diplomacy Summary. %d leader%s.", count, count == 1 and "" or "s"), true)
    _speakEntry(_players[1], 1, count)
end

-- Wrap ShowHideHandler
local _origSHH = ShowHideHandler
function ShowHideHandler(isHide)
    if _origSHH then pcall(_origSHH, isHide) end
    _visible = not isHide
    if not isHide then _onShow() end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

-- Wrap InputHandler
local _origInput = InputHandler
local function _myInput(msg, wParam, lParam)
    if msg ~= KeyEvents.KeyDown then
        if _origInput then return _origInput(msg, wParam, lParam) end
        return false
    end
    if not _visible then
        if _origInput then return _origInput(msg, wParam, lParam) end
        return false
    end
    local nk = KeyNorm(wParam)

    -- Slash: re-read
    if KeyIsSlash(nk) then
        if #_players > 0 then
            _focus = math.max(1, math.min(_focus, #_players))
            _speakEntry(_players[_focus], _focus, #_players)
        end
        return true
    end
    -- Up
    if KeyIsUp(nk) then
        if #_players > 0 then
            _focus = _focus > 1 and (_focus - 1) or #_players
            _speakEntry(_players[_focus], _focus, #_players)
        end
        return true
    end
    -- Down
    if KeyIsDown(nk) then
        if #_players > 0 then
            _focus = _focus < #_players and (_focus + 1) or 1
            _speakEntry(_players[_focus], _focus, #_players)
        end
        return true
    end
    -- Escape/Enter: pass through
    if _origInput then return _origInput(msg, wParam, lParam) end
    return false
end

function InputHandler(msg, wParam, lParam)
    return _myInput(msg, wParam, lParam)
end
ContextPtr:SetInputHandler(InputHandler)

TRACE("DiplomacySummary", "LOADED", "ok")
