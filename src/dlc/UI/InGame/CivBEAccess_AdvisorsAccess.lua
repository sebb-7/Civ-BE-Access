-- CivBEAccess_AdvisorsAccess.lua
-- Rising Tide Advisors panel: first-time "AI advisor" + concept links + Show Me / Thank you.
-- Injected at end of Expansion1 Advisors.lua after vanilla ContextPtr:SetInputHandler(InputHandler).
--
-- Requires _acc_advisor_last_event set at the start of OnAdvisorDisplayShow (injector).
-- Model: Up/Down cycle logical slots; Enter activates (same as click); Escape dismisses.

if CivBEAccess_AdvisorsAccess then return end
CivBEAccess_AdvisorsAccess = true

include("CivBEAccess_Speech")

local _acc_advisor_orig_input = InputHandler

local _nav_idx = 1
local _slots = {}

-- Speech from OnAdvisorDisplayShow payload + GameInfo (same sources vanilla writes
-- into Controls). Never Controls:GetText — native AV in ButtonControl::GetText; pcall
-- cannot catch it.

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
        Speech.say(msg, false)
    end)

    if not Controls.Question1String:IsHidden() then
        push("q1", function()
            local ev = _acc_advisor_last_event
            local q = _question_line(ev and ev.Concept1)
            return "Question. " .. q .. ". Press Enter for details."
        end, function() OnQuestion1Clicked() end)
    end
    if not Controls.Question2String:IsHidden() then
        push("q2", function()
            local ev = _acc_advisor_last_event
            local q = _question_line(ev and ev.Concept2)
            return "Question. " .. q .. ". Press Enter for details."
        end, function() OnQuestion2Clicked() end)
    end
    if not Controls.Question3String:IsHidden() then
        push("q3", function()
            local ev = _acc_advisor_last_event
            local q = _question_line(ev and ev.Concept3)
            return "Question. " .. q .. ". Press Enter for details."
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
        local lbl = "Dismiss."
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
        return lbl .. ". Press Enter to continue. Escape also closes."
    end, function() _run_dismiss_like_button() end)

    if _nav_idx > #_slots then _nav_idx = #_slots end
    if _nav_idx < 1 then _nav_idx = 1 end
end

local function _speak_idx()
    if #_slots == 0 then return end
    local s = _slots[_nav_idx]
    if s and s.speak then
        Speech.say(s.speak(), false)
    end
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

function InputHandler(uiMsg, wParam, lParam)
    if not IsAdvisorDisplayOpen() or uiMsg ~= KeyEvents.KeyDown then
        return _acc_advisor_orig_input(uiMsg, wParam, lParam)
    end

    local nk = tonumber(wParam) or -1

    -- Escape: delegate
    if wParam == Keys.VK_ESCAPE then
        return _acc_advisor_orig_input(uiMsg, wParam, lParam)
    end

    -- Up / Left: previous
    if wParam == Keys.VK_UP or wParam == Keys.VK_LEFT then
        _move(-1)
        return true
    end

    -- Down / Right: next
    if wParam == Keys.VK_DOWN or wParam == Keys.VK_RIGHT then
        _move(1)
        return true
    end

    -- Enter
    if nk == 13 or nk == 102 or wParam == Keys.VK_RETURN then
        _activate()
        return true
    end

    return _acc_advisor_orig_input(uiMsg, wParam, lParam)
end

if ContextPtr and ContextPtr.SetInputHandler then
    ContextPtr:SetInputHandler(InputHandler)
else
    print("ACCESSIBILITY: ERROR AdvisorsAccess: ContextPtr not ready; keyboard nav not hooked.")
end

local _acc_open = AdvisorOpen
function AdvisorOpen()
    _acc_open()
    _nav_idx = 1
    -- #region agent log
    do
        local logp =
            "c:\\Users\\SEBASTIAN\\Documents\\beyond earth\\.claude\\debug-c61bd4.log"
        local f = io and io.open(logp, "a")
        if f then
            f:write(
                '{"sessionId":"c61bd4","hypothesisId":"H2","location":"Advisors.AdvisorOpen","message":"eventinfo_not_gettext","timestamp":'
                    .. tostring((os.time and os.time() * 1000) or 0)
                    .. "}\n"
            )
            f:close()
        end
    end
    -- #endregion
    _rebuild_slots()
    _speak_idx()
end

print("ACCESSIBILITY: AdvisorsAccess loaded.")
