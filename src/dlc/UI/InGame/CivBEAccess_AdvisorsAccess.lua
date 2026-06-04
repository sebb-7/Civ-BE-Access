-- CivBEAccess_AdvisorsAccess.lua
-- Rising Tide Advisors panel: advisor message + concept links ("What are cities?") +
-- Show Me / Thank you. Injected at end of Expansion1 Advisors.lua.
--
-- Requires _acc_advisor_last_event set at the start of OnAdvisorDisplayShow (injector).
-- Up/Down (or Left/Right) cycle slots; Enter activates; Escape dismisses the panel.
if CivBEAccess_AdvisorsAccess then return end
CivBEAccess_AdvisorsAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Shared")
include("CivBEAccess_Keys")

local SCREEN_ID = "Advisors"

local _nav_idx = 1
local _slots = {}

local function _sq(text)
    Speech.announce("overlay_event", { overlayId = "advisors_access", eventId = "speech_line", payload = { text = text } }, { queued = true, screenId = SCREEN_ID })
end

local function _ev_header_body(ev)
    if not ev then
        return "", ""
    end
    local h, b = "", ""
    pcall(function()
        if ev.TitleText then
            h = Locale.ConvertTextKey(Locale.ToUpper(ev.TitleText))
        end
    end)
    pcall(function()
        if ev.BodyText then
            b = Locale.ConvertTextKey(ev.BodyText)
        end
    end)
    return h, b
end

local function _question_line(conceptKey)
    if not conceptKey or conceptKey == "" then
        return "Question."
    end
    local concept = GameInfo.Concepts[conceptKey]
    if not concept or not concept.AdvisorQuestion then
        return "Question."
    end
    local q = ""
    pcall(function()
        q = Locale.ConvertTextKey(concept.AdvisorQuestion)
    end)
    return (q ~= "" and q) or "Question."
end

local function _run_dismiss_like_button()
    pcall(function()
        OnAdvisorDismissClicked()
        local ev = _acc_advisor_last_event
        local fux = PreGame and PreGame.IsUsingFirstTimeUserExperience
        if ev and ev.Tutorial and ev.Tutorial ~= "" and fux and fux() then
            local row = GameInfo.Tutorials[ev.Tutorial]
            if row then
                Events.SerialEventGameMessagePopup{
                    Type = ButtonPopupTypes.BUTTONPOPUP_TUTORIAL,
                    Data1 = row.ID,
                }
            end
        end
    end)
end

local function _show_me_tutorial()
    local ev = _acc_advisor_last_event
    if not ev or not ev.Tutorial or ev.Tutorial == "" then return end
    local row = GameInfo.Tutorials[ev.Tutorial]
    if not row then return end
    Events.SerialEventGameMessagePopup{
        Type = ButtonPopupTypes.BUTTONPOPUP_TUTORIAL,
        Data1 = row.ID,
    }
    Events.AdvisorDisplayHide()
end

local function _rebuild_slots()
    _slots = {}
    local function push(kind, speak_fn, act_fn)
        _slots[#_slots + 1] = { kind = kind, speak = speak_fn, act = act_fn }
    end

    push("main", function()
        local h, b = _ev_header_body(_acc_advisor_last_event)
        if h == "" and b == "" then return "Advisor message." end
        return "Advisor. " .. h .. ". " .. b
    end, function()
        local h, b = _ev_header_body(_acc_advisor_last_event)
        local msg = "Advisor. " .. h .. ". " .. b
        if h == "" and b == "" then msg = "Advisor message." end
        _sq(msg)
    end)

    if not Controls.Question1String:IsHidden() then
        push("q1", function()
            local ev = _acc_advisor_last_event
            local q = _question_line(ev and ev.Concept1)
            return "Question. " .. q .. ". Press Enter for the article."
        end, function() OnQuestion1Clicked() end)
    end
    if not Controls.Question2String:IsHidden() then
        push("q2", function()
            local ev = _acc_advisor_last_event
            local q = _question_line(ev and ev.Concept2)
            return "Question. " .. q .. ". Press Enter for the article."
        end, function() OnQuestion2Clicked() end)
    end
    if not Controls.Question3String:IsHidden() then
        push("q3", function()
            local ev = _acc_advisor_last_event
            local q = _question_line(ev and ev.Concept3)
            return "Question. " .. q .. ". Press Enter for the article."
        end, function() OnQuestion3Clicked() end)
    end

    if not Controls.ActivateButton:IsHidden() then
        push("activate", function()
            local ev = _acc_advisor_last_event
            local extra = ""
            if ev and ev.ActivateButtonText and tostring(ev.ActivateButtonText) ~= "" then
                extra = tostring(ev.ActivateButtonText)
            end
            if extra ~= "" then
                return "Help. " .. extra .. ". Press Enter to open."
            end
            return "Help. Press Enter to open."
        end, function() OnAdvisorHelpClicked() end)
    end

    if not Controls.ShowMeButton:IsHidden() then
        push("showme", function()
            return "Show me how. Press Enter to open the guided tutorial."
        end, function() _show_me_tutorial() end)
    end

    push("dismiss", function()
        local ev = _acc_advisor_last_event
        local lbl = "Thank you."
        pcall(function()
            if ev
                and ev.Tutorial
                and ev.Tutorial ~= ""
                and GameInfo.Tutorials[ev.Tutorial]
                and PreGame
                and PreGame.IsUsingFirstTimeUserExperience
                and PreGame.IsUsingFirstTimeUserExperience()
            then
                lbl = Locale.ConvertTextKey("TXT_KEY_ADVISOR_SHOW_ME")
            else
                lbl = Locale.ConvertTextKey("TXT_KEY_ADVISOR_THANK_YOU")
            end
        end)
        return lbl .. ". Press Enter to dismiss. Escape also closes."
    end, function() _run_dismiss_like_button() end)

    if _nav_idx > #_slots then _nav_idx = #_slots end
    if _nav_idx < 1 then _nav_idx = 1 end
end

local function _speak_idx()
    if #_slots == 0 then return end
    local s = _slots[_nav_idx]
    if s and s.speak then
        _sq(s.speak())
    end
end

local function _intro_hint()
    local n = #_slots
    if n <= 1 then return end
    _sq(string.format(
        "Advisor panel. %d items. Up and Down to browse. Enter to activate. Escape to dismiss.",
        n))
end

local function _move(delta)
    if not IsAdvisorDisplayOpen() then return end
    _rebuild_slots()
    if #_slots == 0 then return end
    _nav_idx = _nav_idx + delta
    if _nav_idx < 1 then _nav_idx = #_slots end
    if _nav_idx > #_slots then _nav_idx = 1 end
    _speak_idx()
end

local function _activate()
    if not IsAdvisorDisplayOpen() then return end
    _rebuild_slots()
    local s = _slots[_nav_idx]
    if not s or not s.act then return end
    s.act()
end

ACCBE_AdvisorPanelConsumed = false

local function _route_panel_key(nk, ctrl, shift, alt)
    ACCBE_AdvisorPanelConsumed = false
    if not IsAdvisorDisplayOpen() then return end
    if KeyIsEsc(nk) then
        Events.AdvisorDisplayHide()
        ACCBE_AdvisorPanelConsumed = true
        return
    end
    if KeyIsUp(nk) or KeyIsLeft(nk) then
        _move(-1)
        ACCBE_AdvisorPanelConsumed = true
        return
    end
    if KeyIsDown(nk) or KeyIsRight(nk) then
        _move(1)
        ACCBE_AdvisorPanelConsumed = true
        return
    end
    if KeyIsEnter(nk) then
        _activate()
        ACCBE_AdvisorPanelConsumed = true
    end
end

function AccRouteAdvisorPanelKey(nk, ctrl, shift, alt)
    _route_panel_key(nk, ctrl, shift, alt)
end

pcall(function()
    LuaEvents.AccAdvisorPanelKey.Add(function(nk, ctrl, shift, alt)
        AccRouteAdvisorPanelKey(nk, ctrl, shift, alt)
    end)
end)

local _handler = {
    name = SCREEN_ID,
    capturesAllInput = true,

    onActivate = function()
        Speech.silenceAll()
        Speech.setActiveScreen(SCREEN_ID)
        _rebuild_slots()
        _intro_hint()
        _speak_idx()
    end,

    onResume = function()
        if not IsAdvisorDisplayOpen() then return end
        _rebuild_slots()
        _speak_idx()
    end,

    onDeactivate = function()
        Speech.clearActiveScreen(SCREEN_ID)
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        _route_panel_key(nk, ctrl, shift, alt)
        return ACCBE_AdvisorPanelConsumed == true
    end,
}

local _acc_open = AdvisorOpen
function AdvisorOpen()
    _acc_open()
    _nav_idx = 1
    pcall(function() LuaEvents.CivBEAccess_ModalActive("Advisors") end)
    HandlerStack.install()
    if HandlerStack.active_name() ~= SCREEN_ID then
        HandlerStack.push(_handler)
    else
        _rebuild_slots()
        _intro_hint()
        _speak_idx()
    end
end

Events.AdvisorDisplayHide.Add(function()
    pcall(function() LuaEvents.CivBEAccess_ModalActive("") end)
    pcall(function()
        if LuaEvents and LuaEvents.AccAdvisorInfoForceClose then
            LuaEvents.AccAdvisorInfoForceClose()
        end
    end)
    HandlerStack.pop("AdvisorInfo")
    HandlerStack.pop(SCREEN_ID)
    pcall(function()
        if InterfaceModeTypes and UI and UI.GetInterfaceMode
            and UI.GetInterfaceMode() == InterfaceModeTypes.INTERFACEMODE_PLANETFALL
            and AccPlanetfallRefreshPlots then
            AccPlanetfallRefreshPlots("advisor_dismiss")
        end
    end)
end)

pcall(function()
    Events.SerialEventGameMessagePopupProcessed.Add(function(popupID)
        if popupID ~= ButtonPopupTypes.BUTTONPOPUP_ADVISOR_INFO then
            return
        end
        if not IsAdvisorDisplayOpen() then return end
        _rebuild_slots()
        _speak_idx()
    end)
end)

print("ACCESSIBILITY: AdvisorsAccess loaded (v=4 worldview-key-bridge).")
