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
include("CivBEAccess_OverlayRouting")
include("CivBEAccess_WorldMapAnnounce")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Foreground")
TRACE_LOAD("DiplomacySummary")

-- Close this popup cleanly from any context. OnClose() (defined in the base
-- DiplomacySummaryPopup.lua we inject into) dequeues/hides this popup in its
-- own context. Used as the Foreground closeFn so opening another overview
-- dismisses this one.
local function _engineClose()
    if type(OnClose) == "function" then
        local ok, err = pcall(OnClose)
        if not ok then
            print("ACCESSIBILITY: ERROR DiplomacySummary engineClose: " .. tostring(err))
        end
    end
end


-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

local _players = {}   -- ordered list of player objects to show
local _focus   = 1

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
        Speech.speakInterrupt("No entries.")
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
    Speech.speakInterrupt((ok and msg) or "Entry unavailable.")
end

local function _onShow()
    if CivBEAccess_OverlayRouting and CivBEAccess_OverlayRouting.closeOtherPopupsExcept then
        pcall(function()
            CivBEAccess_OverlayRouting.closeOtherPopupsExcept(
                ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_DIPLOMACY_OVERVIEW)
        end)
    end
    _focus   = 1
    _buildList()
    TRACE("DiploSummary", "LEADERS", "count=%d", #_players)
    local count = #_players
    if count == 0 then
        Speech.speakInterrupt("Diplomacy Summary. No known leaders.")
        return
    end
    Speech.speakInterrupt(string.format("Diplomacy Summary. %d leader%s.", count, count == 1 and "" or "s"))
    _speakEntry(_players[1], 1, count)
end

-- ── Handler table ─────────────────────────────────────────────────────────────
local _handler = {
    name             = "DiplomacySummary",
    -- capturesAllInput = false: Escape passes through to C++ to close the panel.
    capturesAllInput = false,

    onActivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(true) end)
        CivBEAccess_Foreground.claim("DiplomacySummary", _engineClose)
        _onShow()
    end,

    onDeactivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(false) end)
        CivBEAccess_Foreground.release("DiplomacySummary")
        _players = {}
        _focus   = 1
        pcall(function() CivBEAccess_WorldMapAnnounce.afterOverlayHide("diplomacy_summary") end)
        TRACE("DiplomacySummary", "HIDE", "ok")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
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
        return false
    end,
}

-- ── Wrap ShowHideHandler ──────────────────────────────────────────────────────
local _pushed  = false   -- guard: ShowHideHandler fires multiple times on show
local _origSHH = ShowHideHandler
function ShowHideHandler(isHide, bInitState)
    if _origSHH then pcall(_origSHH, isHide, bInitState) end
    if not bInitState then HandlerStack.install() end
    if bInitState then return end
    if not _gameReady then return end
    if not isHide then
        if not _pushed then HandlerStack.push(_handler); _pushed = true end
    else
        if _pushed then HandlerStack.pop("DiplomacySummary"); _pushed = false end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("DiplomacySummary", "LOADED", "ok")
