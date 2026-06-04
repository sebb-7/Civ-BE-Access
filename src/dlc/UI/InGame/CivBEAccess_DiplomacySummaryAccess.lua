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
include("CivBEAccess_ScreenBase")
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

-- ── _gameReady fallback (2026-06-03) ─────────────────────────────────────
-- CivBEAccess_GameReady fires from InGame.lua's ShowHideHandler via our boot
-- include. When InGame.lua / WorldView.lua fail to load (e.g. under the
-- QuickStart bypass path, engine InterfaceModeTypes nil at file-load time),
-- the event never fires and every gated popup stays dead. _isGameReady() flips
-- the flag once Game.GetGameTurn() returns a non-negative number — proof that
-- the game is actually running in InGame.
local function _isGameReady()
    if _gameReady then return true end
    local ok, turn = pcall(function()
        return Game and Game.GetGameTurn and Game.GetGameTurn()
    end)
    if ok and type(turn) == "number" and turn >= 0 then
        _gameReady = true
        return true
    end
    return false
end
local _players = {}   -- ordered list of player objects to show

local function _myPlayer()
    local ok, p = pcall(function() return Players[Game.GetActivePlayer()] end)
    return ok and p or nil
end

local function _buildList()
    _players = {}
    local myPlayer = _myPlayer()
    if not myPlayer then return end
    local myTeam = Teams[myPlayer:GetTeam()]
    pcall(function()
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

-- Returns a formatted string for the leader at index idx out of total.
local function _formatEntry(p, idx, total)
    if not p then return "Entry unavailable." end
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
    return (ok and msg) or "Entry unavailable."
end

-- ── Screen instance ───────────────────────────────────────────────────────────

local _screen = Screen.new({
    name          = "DiplomacySummary",
    titleText     = "Diplomacy summary",
    afterHideKey  = "diplomacy_summary",
    engineClose   = _engineClose,
    buildItems    = function(self)
        if CivBEAccess_OverlayRouting and CivBEAccess_OverlayRouting.closeOtherPopupsExcept then
            pcall(function()
                CivBEAccess_OverlayRouting.closeOtherPopupsExcept(
                    ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_DIPLOMACY_OVERVIEW)
            end)
        end
        _buildList()
        TRACE("DiploSummary", "LEADERS", "count=%d", #_players)
        return #_players
    end,
    formatFocused = function(self)
        local idx = self:focus()
        return _formatEntry(_players[idx], idx, #_players)
    end,
    onTeardown    = function(self)
        _players = {}
        TRACE("DiplomacySummary", "HIDE", "ok")
    end,
})

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _origShow = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origShow then
        local ok, err = pcall(_origShow, bIsHide, bInitState)
        if not ok then print("ACCESSIBILITY: ERROR DiplomacySummary ShowHideHandler: " .. tostring(err)) end
    end
    if not bInitState then HandlerStack.install() end
    if bInitState or not _isGameReady() then return end
    if not bIsHide then _screen:open() else _screen:close() end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("DiplomacySummary", "LOADED", "ok")
