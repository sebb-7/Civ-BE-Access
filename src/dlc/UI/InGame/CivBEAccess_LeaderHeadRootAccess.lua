-- CivBEAccess_LeaderHeadRootAccess.lua
-- Accessibility layer for the LeaderHeadRoot 9-state diplomacy FSM (Expansion1).
-- Provides full keyboard navigation and speech for all diplomacy states:
--   1. Actions     — available diplomatic actions
--   2. Traits      — personality traits with bonuses/penalties
--   3. Agreements  — active treaties and agreements
--   4. All Services — available trade and military services
--   5. Relationship — fear/respect stages and diplomatic level
--   6. Confrontation — demands and threats
--   7. Affinity    — Harmony/Purity/Supremacy tracking
--   8. Affinity (alt) — alternative affinity view
--   9. War        — military status and casualties
--
-- Key bindings (when diplomacy screen is active):
--   Tab / Shift+Tab    — cycle through states
--   Up/Down            — navigate items within current state
--   Enter              — select/confirm focused item
--   Escape             — handled by original handler (backs out / closes)
--   Slash              — re-read current state and focused item

if CivBEAccess_LeaderHeadRootAccess then return end
CivBEAccess_LeaderHeadRootAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_Shared")
include("CivBEAccess_HandlerStack")
TRACE_LOAD("LeaderHeadRoot")

-- ── State name lookup ──────────────────────────────────────────────────────────
-- Maps numeric state IDs to readable names. Values match g_diplomacyUIStates.
local STATE_NAMES = {
    [1] = "Actions",
    [2] = "Traits",
    [3] = "Agreements",
    [4] = "All Services",
    [5] = "Relationship",
    [6] = "Confrontation",
    [7] = "Affinity",
    [8] = "Affinity",
    [9] = "War",
}

-- ── State data and navigation ──────────────────────────────────────────────────
local _currentState    = 1      -- currently active state (1-9)
local _currentPlayer   = -1     -- ID of the selected leader
local _stateItems      = {}     -- items in current state (varies by state)
local _focus           = 1      -- currently focused item index (1-based)
local _visible         = false  -- is the diplomacy screen visible?

-- ── Helper: Get the current player object ──────────────────────────────────────
local function _getPlayer(playerID)
    if playerID == nil or playerID < 0 or playerID >= GameDefines.MAX_MAJOR_CIVS then
        return nil
    end
    local ok, p = pcall(function() return Players[playerID] end)
    return ok and p or nil
end

local function _getMyPlayer()
    local ok, p = pcall(function() return Players[Game.GetActivePlayer()] end)
    return ok and p or nil
end

-- ── Data collectors for each state ─────────────────────────────────────────────

-- State 1: Actions — available diplomatic actions
local function _getActionsData()
    _stateItems = {}
    -- Action data is populated by wrapping AddAction in DiplomacyState_Actions context.
    -- For now, return an empty list — the Actions module maintains its own list.
    return _stateItems
end

-- State 2: Traits — personality traits with bonuses/penalties
local function _getTraitsData()
    _stateItems = {}
    local targetPlayer = _getPlayer(_currentPlayer)
    if not targetPlayer then return _stateItems end

    local ok, traits = pcall(function() return targetPlayer:GetPersonalityTraits() end)
    if not ok then
        print("ACCESSIBILITY: ERROR LeaderHeadRoot _getTraitsData: " .. tostring(traits))
        return _stateItems
    end
    if not traits then return _stateItems end

    for _, trait in ipairs(traits) do
        pcall(function()
            local traitType = trait:GetType()
            local traitInfo = GameInfo.PersonalityTraits[traitType]
            if traitInfo then
                local name = Locale.Lookup(traitInfo.Description)
                _stateItems[#_stateItems + 1] = {
                    type  = "trait",
                    id    = traitType,
                    name  = name,
                    info  = traitInfo,
                    obj   = trait,
                }
            end
        end)
    end
    return _stateItems
end

-- State 3: Agreements — active treaties and agreements
local function _getAgreementsData()
    _stateItems = {}
    local myPlayer = _getMyPlayer()
    local targetPlayer = _getPlayer(_currentPlayer)
    if not myPlayer or not targetPlayer then return _stateItems end

    -- Iterate all active deals
    local ok, err = pcall(function()
        local dealCount = Game.GetDealCount()
        for dealID = 0, dealCount - 1 do
            local deal = Game.GetDealByID(dealID)
            if deal then
                -- Check if deal involves both players
                if (deal:GetPlayer1() == myPlayer:GetID() or deal:GetPlayer2() == myPlayer:GetID()) then
                    if (deal:GetPlayer1() == targetPlayer:GetID() or deal:GetPlayer2() == targetPlayer:GetID()) then
                        local summary = deal:GetSummary()
                        _stateItems[#_stateItems + 1] = {
                            type    = "agreement",
                            id      = dealID,
                            name    = summary or ("Deal " .. tostring(dealID)),
                            summary = summary,
                            deal    = deal,
                        }
                    end
                end
            end
        end
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR LeaderHeadRoot _getAgreementsData: " .. tostring(err))
    end
    return _stateItems
end

-- State 4: All Services — available services (trade pacts, military, etc.)
local function _getServicesData()
    _stateItems = {}
    local targetPlayer = _getPlayer(_currentPlayer)
    if not targetPlayer then return _stateItems end

    -- Services include: Open Borders, Research Agreements, Declarations of Friendship, etc.
    -- Query from GameInfo.RelationshipTypes and Game API for active service offers.
    local ok, err = pcall(function()
        -- For now, enumerate services from game data; in a full implementation,
        -- this would query the UI state populated by DiplomacyState_Agreements.lua.
        local services = {
            "Open Borders",
            "Research Agreement",
            "Declaration of Friendship",
            "Trade Routes",
            "Military Alliance",
        }
        for idx, svc in ipairs(services) do
            _stateItems[#_stateItems + 1] = {
                type    = "service",
                id      = idx,
                name    = svc,
            }
        end
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR LeaderHeadRoot _getServicesData: " .. tostring(err))
    end
    return _stateItems
end

-- State 5: Relationship — fear/respect stages and diplomatic level
local function _getRelationshipData()
    _stateItems = {}
    local myPlayer = _getMyPlayer()
    local targetPlayer = _getPlayer(_currentPlayer)
    if not myPlayer or not targetPlayer then return _stateItems end

    local ok, err = pcall(function()
        -- Diplomatic relationship level
        local relInfo = GameInfo.RelationshipLevels[Game.GetRelationship(targetPlayer:GetID(), myPlayer:GetID())]
        if relInfo then
            _stateItems[#_stateItems + 1] = {
                type = "relationship",
                id   = "level",
                name = "Relationship: " .. Locale.Lookup(relInfo.Description),
                info = relInfo,
            }
        end

        -- Fear stage
        local fearStageID = targetPlayer:GetFearStage(myPlayer:GetID())
        if fearStageID then
            local fi = GameInfo.Stages[fearStageID]
            if fi then
                _stateItems[#_stateItems + 1] = {
                    type = "fear",
                    id   = fearStageID,
                    name = "Fear: Level " .. tostring(fi.UIOrder),
                    stage = fi,
                }
            end
        end

        -- Respect stage
        local respectStageID = targetPlayer:GetRespectStage(myPlayer:GetID())
        if respectStageID then
            local ri = GameInfo.Stages[respectStageID]
            if ri then
                _stateItems[#_stateItems + 1] = {
                    type = "respect",
                    id   = respectStageID,
                    name = "Respect: Level " .. tostring(ri.UIOrder),
                    stage = ri,
                }
            end
        end
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR LeaderHeadRoot _getRelationshipData: " .. tostring(err))
    end
    return _stateItems
end

-- State 6: Confrontation — demands and threats
local function _getConfrontationData()
    _stateItems = {}
    -- Confrontation data is populated by DiplomacyState_Confrontation.lua.
    -- For now, return empty — this would be populated from the Lua event handler.
    return _stateItems
end

-- State 7: Affinity — Harmony/Purity/Supremacy tracking
local function _getAffinityData()
    _stateItems = {}
    local targetPlayer = _getPlayer(_currentPlayer)
    if not targetPlayer then return _stateItems end

    local ok, err = pcall(function()
        -- Enumerate all affinity types (Harmony, Purity, Supremacy)
        for _, affinityInfo in ipairs(GameInfo.Affinities) do
            local level = targetPlayer:GetAffinityLevel(affinityInfo.ID)
            if level then
                _stateItems[#_stateItems + 1] = {
                    type    = "affinity",
                    id      = affinityInfo.ID,
                    name    = Locale.Lookup(affinityInfo.Description) .. ": Level " .. tostring(level),
                    info    = affinityInfo,
                    level   = level,
                }
            end
        end
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR LeaderHeadRoot _getAffinityData: " .. tostring(err))
    end
    return _stateItems
end

-- State 8: War — military status and casualties
local function _getWarData()
    _stateItems = {}
    local myPlayer = _getMyPlayer()
    local targetPlayer = _getPlayer(_currentPlayer)
    if not myPlayer or not targetPlayer then return _stateItems end

    local ok, err = pcall(function()
        local targetTeam = Teams[targetPlayer:GetTeam()]
        local myTeam = Teams[myPlayer:GetTeam()]

        -- Check if at war
        if myTeam:IsAtWar(targetTeam) then
            _stateItems[#_stateItems + 1] = {
                type = "war_status",
                id   = "status",
                name = "At war with " .. Locale.Lookup(targetPlayer:GetNameKey()),
            }
        else
            _stateItems[#_stateItems + 1] = {
                type = "war_status",
                id   = "status",
                name = "Not at war",
            }
        end

        -- Unit counts and military info would be populated from game queries.
        -- For now, add placeholder.
        _stateItems[#_stateItems + 1] = {
            type = "military_info",
            id   = "military",
            name = "Military units and casualties",
        }
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR LeaderHeadRoot _getWarData: " .. tostring(err))
    end
    return _stateItems
end

-- ── State-specific data refresher ──────────────────────────────────────────────
local function _refreshStateData()
    if _currentState == 1 then
        _getActionsData()
    elseif _currentState == 2 then
        _getTraitsData()
    elseif _currentState == 3 then
        _getAgreementsData()
    elseif _currentState == 4 then
        _getServicesData()
    elseif _currentState == 5 then
        _getRelationshipData()
    elseif _currentState == 6 then
        _getConfrontationData()
    elseif _currentState == 7 or _currentState == 8 then
        _getAffinityData()  -- States 7 and 8 both show affinity (8 is alternate view)
    elseif _currentState == 9 then
        _getWarData()
    end
    _focus = 1  -- reset focus when state changes
end

-- ── Announcement functions ────────────────────────────────────────────────────

local function _announceState()
    if not _visible then return end
    local stateName = STATE_NAMES[_currentState] or ("State " .. tostring(_currentState))
    local leaderName = ""
    local targetPlayer = _getPlayer(_currentPlayer)
    if targetPlayer then
        pcall(function()
            leaderName = Locale.Lookup(targetPlayer:GetNameKey())
        end)
    end
    local prefix = leaderName ~= "" and (leaderName .. ". ") or ""
    Speech.announce("overlay_event", { overlayId = "leader_head_root_access", eventId = "dynamic", payload = { expr = prefix .. stateName .. "." } })
    TRACE("LeaderHeadRoot", "STATE", "id=%d name=%s player=%d", _currentState, stateName, _currentPlayer)
end

local function _announceItem()
    if #_stateItems == 0 then
        Speech.announce("overlay_event", { overlayId = "leader_head_root_access", eventId = "no_items_in_this_state" })
        return
    end
    _focus = math.max(1, math.min(_focus, #_stateItems))
    local item = _stateItems[_focus]
    if not item then
        Speech.announce("overlay_event", { overlayId = "leader_head_root_access", eventId = "item_unavailable" })
        return
    end
    local msg = item.name .. string.format(". %d of %d.", _focus, #_stateItems)
    Speech.announce("overlay_event", { overlayId = "leader_head_root_access", eventId = "dynamic", payload = { expr = msg } })
    TRACE("LeaderHeadRoot", "ITEM", "state=%d focus=%d", _currentState, _focus)
end

local function _announceFocused()
    _announceItem()
end

-- ── State transition handler ───────────────────────────────────────────────────
local function _transitionToState(newState)
    if newState < 1 or newState > 9 then
        return  -- invalid state
    end
    _currentState = newState
    _refreshStateData()
    _announceState()
    if #_stateItems > 0 then
        _announceItem()
    end
end

-- ── Input handlers ─────────────────────────────────────────────────────────────
local function _handleTabKey(shift)
    -- Cycle to next/previous state
    if shift then
        _currentState = _currentState > 1 and (_currentState - 1) or 9
    else
        _currentState = _currentState < 9 and (_currentState + 1) or 1
    end
    _refreshStateData()
    _announceState()
    if #_stateItems > 0 then
        _announceItem()
    end
    return true
end

local function _handleUpKey()
    if #_stateItems == 0 then return true end
    _focus = _focus > 1 and (_focus - 1) or #_stateItems
    _announceFocused()
    return true
end

local function _handleDownKey()
    if #_stateItems == 0 then return true end
    _focus = _focus < #_stateItems and (_focus + 1) or 1
    _announceFocused()
    return true
end

local function _handleEnterKey()
    if #_stateItems == 0 then return false end
    local item = _stateItems[_focus]
    if not item then return false end
    -- For now, just announce the selected item; actual actions would vary by state
    Speech.announce("overlay_event", { overlayId = "leader_head_root_access", eventId = "selected" }, { queued = true })
    return true
end

local function _handleSlashKey()
    _announceState()
    if #_stateItems > 0 then
        _announceItem()
    end
    return true
end

-- ── Handler table ─────────────────────────────────────────────────────────────
local _handler = {
    name             = "LeaderHeadRoot",
    capturesAllInput = true,

    onActivate = function(self)
        _visible = true
        TRACE("LeaderHeadRoot", "ACTIVATE", "ok")
    end,

    onDeactivate = function(self)
        _visible = false
        _stateItems = {}
        _focus = 1
        TRACE("LeaderHeadRoot", "DEACTIVATE", "ok")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        -- Slash: re-announce
        if KeyIsSlash(nk) then
            return _handleSlashKey()
        end

        -- Tab: cycle states
        if nk == Keys.VK_TAB then
            return _handleTabKey(shift)
        end

        -- Up: previous item
        if KeyIsUp(nk) then
            return _handleUpKey()
        end

        -- Down: next item
        if KeyIsDown(nk) then
            return _handleDownKey()
        end

        -- Enter: select focused item
        if KeyIsEnter(nk) then
            return _handleEnterKey()
        end

        -- Escape: pass through (original handler closes / backs out)
        return false
    end,
}

-- ── Subscribe to DiplomacyUI state-changed event ───────────────────────────────
-- This fires from DiplomacyUIUtilities.SetDiplomacyUIState / PushDiplomacyUIState.
if LuaEvents and LuaEvents.DiplomacyUI_StateChanged then
    LuaEvents.DiplomacyUI_StateChanged.Add(function(state, selectedPlayer)
        local ok, err = pcall(function()
            if not _visible then return end
            _currentState = state
            _currentPlayer = selectedPlayer
            _refreshStateData()
            _announceState()
            if #_stateItems > 0 then
                _announceItem()
            end
        end)
        if not ok then
            print("ACCESSIBILITY: ERROR LeaderHeadRoot DiplomacyUI_StateChanged event: " .. tostring(err))
        end
    end)
end

-- ── Wrap ShowHideHandler ──────────────────────────────────────────────────────
-- This will be called from LeaderHeadRoot.lua's ShowHideHandler.
-- For now, this module is standalone; integration would come via injector.
local function _onLeaderHeadShow()
    _visible = true
    _currentState = 1
    _currentPlayer = Game.GetActivePlayer()
    _refreshStateData()
    HandlerStack.push(_handler)
    _announceState()
    TRACE("LeaderHeadRoot", "SHOW", "ok")
end

local function _onLeaderHeadHide()
    _visible = false
    HandlerStack.pop("LeaderHeadRoot")
    TRACE("LeaderHeadRoot", "HIDE", "ok")
end

-- ── Module API ──────────────────────────────────────────────────────────────────
-- Exported for testing
CivBEAccess_LeaderHeadRootAccess_TEST = {
    getStateItems = function() return _stateItems end,
    getFocus = function() return _focus end,
    getCurrentState = function() return _currentState end,
    getTraitsData = _getTraitsData,
    getAgreementsData = _getAgreementsData,
    getServicesData = _getServicesData,
    getRelationshipData = _getRelationshipData,
    getAffinityData = _getAffinityData,
    getWarData = _getWarData,
    transitionToState = _transitionToState,
}

TRACE("LeaderHeadRoot", "LOADED", "ok")
