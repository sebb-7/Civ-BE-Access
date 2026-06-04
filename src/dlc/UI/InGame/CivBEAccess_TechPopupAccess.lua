-- CivBEAccess_TechPopupAccess.lua
-- Keyboard navigation for the Tech Chooser popup (BUTTONPOPUP_CHOOSETECH /
-- BUTTONPOPUP_CHOOSE_TECH_TO_STEAL).  Injected into TechPopup.lua after
-- ContextPtr:SetInputHandler(InputHandler) so our event handler registers
-- AFTER OnDisplay — meaning stealingTechTargetPlayerID and the tech list are
-- fully set before our SerialEventGameMessagePopup handler fires.
--
-- Requires globals from TechPopup.lua injection:
--   _acc_tech_steal_target()  — returns stealingTechTargetPlayerID
--   TechSelected(eTech, iValue) — the existing confirm function
if CivBEAccess_TechPopupAccess then return end
CivBEAccess_TechPopupAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Keys")
include("CivBEAccess_ScreenBase")

local _POPUP_CHOOSETECH = ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_CHOOSETECH"]
local _POPUP_STEAL      = ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_CHOOSE_TECH_TO_STEAL"]

local g_techs = {}   -- { id, name, turns, iValue }

-- ── Build the accessible tech list ───────────────────────────────────────────
local function _buildTechList()
    g_techs = {}

    local playerID  = Game.GetActivePlayer()
    local player    = Players[playerID]
    if not player then return end

    local stealTarget = (_acc_tech_steal_target and _acc_tech_steal_target()) or -1
    local iDiscover   = player:GetNumFreeTechs()

    if Game.IsOption(GameOptionTypes.GAMEOPTION_NO_SCIENCE) then return end

    for tech in GameInfo.Technologies() do
        local techID = tech.ID
        if player:CanResearch(techID) then
            local add = false
            if stealTarget == -1 then
                -- Normal research
                if iDiscover > 0 then
                    add = player:CanResearchForFree(techID)
                else
                    add = true
                end
            else
                -- Espionage: show techs the opponent already has
                local opp = Players[stealTarget]
                if opp then
                    local oppTeam = Teams[opp:GetTeam()]
                    add = oppTeam and oppTeam:IsHasTech(techID)
                end
            end

            if add then
                local name  = Locale.ConvertTextKey(tech.Description)
                local turns = player:GetResearchTurnsLeft(techID, true)
                local iVal  = (stealTarget == -1) and iDiscover or stealTarget
                table.insert(g_techs, { id = techID, name = name,
                                        turns = turns, iValue = iVal })
            end
        end
    end
end

-- ── Format focused tech ───────────────────────────────────────────────────────
local function _formatFocused(self)
    if #g_techs == 0 then return "" end
    local t = g_techs[self:focus()]
    if not t then return "" end
    local pos  = tostring(self:focus()) .. " of " .. tostring(#g_techs)
    local info = t.name
    if t.turns and t.turns > 0 then
        info = info .. ". " .. tostring(t.turns) .. " turns"
    end
    return pos .. ". " .. info
end

-- ── Engine close ──────────────────────────────────────────────────────────────
local function _engineClose()
    pcall(function() UIManager:DequeuePopup(ContextPtr) end)
end

-- ── Screen instance ───────────────────────────────────────────────────────────
local _screen = Screen.new({
    name             = "TechPopup",
    titleText        = "Choose technology",
    capturesAllInput = true,
    engineClose      = _engineClose,
    buildItems       = function(self)
        return #g_techs
    end,
    formatFocused = _formatFocused,
    selectFocused = function(self)
        if #g_techs == 0 then return end
        local t   = g_techs[self:focus()]
        local ok, err = pcall(TechSelected, t.id, t.iValue)
        if not ok then
            print("ACCESSIBILITY: ERROR TechPopup TechSelected: " .. tostring(err))
        end
        _screen:close()
    end,
})

-- ── Hook the same popup event to announce on show ─────────────────────────────
-- Registers AFTER TechPopup's OnDisplay because the include runs later in the
-- file — so by the time our handler fires, OnDisplay has fully run.
local _pushed = false
local function _onSerialEvent(popupInfo)
    local isChooseTech = _POPUP_CHOOSETECH ~= nil and popupInfo.Type == _POPUP_CHOOSETECH
    local isStealTech  = _POPUP_STEAL ~= nil and popupInfo.Type == _POPUP_STEAL
    if not isChooseTech and not isStealTech then
        return
    end
    if popupInfo.Data1 ~= Game.GetActivePlayer() then return end
    if _pushed then return end

    local ok, err = pcall(function()
        _buildTechList()
        _screen:open()
        _pushed = true
        -- Speak mode prefix after the base intro.
        if isStealTech then
            Speech.announce("overlay_event", { overlayId = "tech_popup_access", eventId = "steal_technology_mode" }, { queued = true })
        end
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR TechPopup show handler: " .. tostring(err))
    end
end
Events.SerialEventGameMessagePopup.Add(_onSerialEvent)

-- Wrap OnHide/OnClose if available to release the screen.
local _origOnClose = OnClose
function OnClose(...)
    _screen:close()
    _pushed = false
    if _origOnClose then return _origOnClose(...) end
end

-- Deferred install: avoid double-call during popup init (base file calls SetInputHandler
-- before our include; second call at load time corrupts the preprocessor list → crash).
-- CivBEAccess_GameReady fires from LoadScreenClose after all InGame UI is initialised.
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function()
        HandlerStack.install()
    end)
end)

print("ACCESSIBILITY: TechPopup keyboard nav registered (Screen base).")
