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

local _POPUP_CHOOSETECH = ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_CHOOSETECH"]
local _POPUP_STEAL      = ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_CHOOSE_TECH_TO_STEAL"]

local g_techs  = {}   -- { id, name, turns, iValue }
local g_cursor = 1

-- ── Build the accessible tech list ───────────────────────────────────────────
local function _buildTechList()
    g_techs  = {}
    g_cursor = 1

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

-- ── Announce current tech slot ────────────────────────────────────────────────
local function _announceTech()
    if #g_techs == 0 then
        Speech.speakQueued("No technologies available.")
        return
    end
    local t = g_techs[g_cursor]
    local pos  = tostring(g_cursor) .. " of " .. tostring(#g_techs)
    local info = t.name
    if t.turns and t.turns > 0 then
        info = info .. ". " .. tostring(t.turns) .. " turns"
    end
    Speech.speakInterrupt(pos .. ". " .. info .. ".")
end

-- ── Select the focused tech ───────────────────────────────────────────────────
local function _selectCurrent()
    if #g_techs == 0 then return end
    local t   = g_techs[g_cursor]
    local ok, err = pcall(TechSelected, t.id, t.iValue)
    if not ok then
        print("ACCESSIBILITY: ERROR TechPopup TechSelected: " .. tostring(err))
    end
end

-- ── Handler ───────────────────────────────────────────────────────────────────
local _handler = {
    name             = "TechPopup",
    capturesAllInput = true,
    passthroughKeys  = { [27] = true },   -- VK_ESCAPE passes through to engine close
    handleKey        = function(self, nk, ctrl, shift, alt)
        -- Up / Left: previous
        local isUp = KeyIsUp(nk)
        local isLf = KeyIsLeft(nk)

        -- Down / Right: next
        local isDn = KeyIsDown(nk)
        local isRt = KeyIsRight(nk)

        -- Enter
        local isEnter = KeyIsEnter(nk)

        if isUp or isLf then
            if #g_techs > 0 then
                g_cursor = ((g_cursor - 2) % #g_techs) + 1
                _announceTech()
            end
            return true
        elseif isDn or isRt then
            if #g_techs > 0 then
                g_cursor = (g_cursor % #g_techs) + 1
                _announceTech()
            end
            return true
        elseif isEnter then
            _selectCurrent()
            HandlerStack.pop("TechPopup")
            return true
        end

        -- Escape: pass through (passthroughKeys handles it)
        if KeyIsEsc(nk) then
            HandlerStack.pop("TechPopup")
            return false
        end

        return false
    end,
}

-- ── Hook the same popup event to announce on show ─────────────────────────────
-- Registers AFTER TechPopup's OnDisplay because the include runs later in the
-- file — so by the time our handler fires, OnDisplay has fully run.
local function _onSerialEvent(popupInfo)
    local isChooseTech = _POPUP_CHOOSETECH ~= nil and popupInfo.Type == _POPUP_CHOOSETECH
    local isStealTech  = _POPUP_STEAL ~= nil and popupInfo.Type == _POPUP_STEAL
    if not isChooseTech and not isStealTech then
        return
    end
    if popupInfo.Data1 ~= Game.GetActivePlayer() then return end

    local ok, err = pcall(function()
        _buildTechList()
        local count = #g_techs
        if count == 0 then
            Speech.speakQueued("Choose research. No technologies available.")
            return
        end
        local mode = isStealTech and "Steal technology. " or "Choose research. "
        Speech.speakQueued(mode .. tostring(count) .. " options. Arrow keys to browse, Enter to select.")
        _announceTech()
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR TechPopup show handler: " .. tostring(err))
    end
    HandlerStack.push(_handler)
end
Events.SerialEventGameMessagePopup.Add(_onSerialEvent)
-- Deferred install: avoid double-call during popup init (base file calls SetInputHandler
-- before our include; second call at load time corrupts the preprocessor list → crash).
-- CivBEAccess_GameReady fires from LoadScreenClose after all InGame UI is initialised.
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function()
        HandlerStack.install()
    end)
end)

print("ACCESSIBILITY: TechPopup keyboard nav registered.")
