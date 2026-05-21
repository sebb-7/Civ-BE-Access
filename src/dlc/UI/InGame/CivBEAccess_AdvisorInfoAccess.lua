-- CivBEAccess_AdvisorInfoAccess.lua
-- Advisor concept detail popup (BUTTONPOPUP_ADVISOR_INFO): keyboard-only navigation
-- aligned with other CivBEAccess menus — Up/Down, Enter, Escape.
--
-- Slots: main article, each related concept, optional Civilopedia link, Back, Forward, Close.
-- Injected after ContextPtr:SetInputHandler in AdvisorInfoPopup.lua.

if CivBEAccess_AdvisorInfoAccess then return end
CivBEAccess_AdvisorInfoAccess = true

include("CivBEAccess_Speech")

local _orig_sh   = ShowHideHandler
local _orig_inp  = InputHandler

local _nav = 1

local function _related_count()
    local n = 0
    while g_strConceptList and g_strConceptList[n] do
        n = n + 1
    end
    return n
end

local function _slot_count()
    local n = 1
    n = n + _related_count()
    if Controls.Civilopedia_List and not Controls.Civilopedia_List:IsHidden() then
        n = n + 1
    end
    if Controls.Back and not Controls.Back:IsHidden() then n = n + 1 end
    if Controls.Forward and not Controls.Forward:IsHidden() then n = n + 1 end
    n = n + 1
    return n
end

local function _clamp()
    local hi = _slot_count()
    if hi < 1 then hi = 1 end
    if _nav < 1 then _nav = hi end
    if _nav > hi then _nav = 1 end
end

-- Mirror AdvisorInfoPopup.ShowConcept: read from GameInfo + g_strConcept only.
-- Never Controls:GetText — native ButtonControl::GetText can AV; pcall does not catch it.
local function _article_speech_parts()
    local key = g_strConcept
    if not key or not GameInfo.Concepts[key] then
        return nil
    end
    local row = GameInfo.Concepts[key]
    local title = ""
    local body = ""
    local adv = ""
    pcall(function()
        title = Locale.ConvertTextKey(row.Description)
    end)
    pcall(function()
        if row.Summary then
            body = Locale.ConvertTextKey(row.Summary)
        end
    end)
    local a = row.Advisor
    if a == "MILITARY" then
        pcall(function()
            adv = Locale.ConvertTextKey("TXT_KEY_ADVISOR_MILITARY_TITLE")
        end)
    elseif a == "ECONOMIC" then
        pcall(function()
            adv = Locale.ConvertTextKey("TXT_KEY_ADVISOR_ECON_TITLE")
        end)
    elseif a == "FOREIGN" then
        pcall(function()
            adv = Locale.ConvertTextKey("TXT_KEY_ADVISOR_FOREIGN_TITLE")
        end)
    elseif a == "SCIENCE" then
        pcall(function()
            adv = Locale.ConvertTextKey("TXT_KEY_ADVISOR_SCIENCE_TITLE")
        end)
    end
    return adv, title, body
end

local function _speak_main()
    -- #region agent log
    do
        local logp =
            "c:\\Users\\SEBASTIAN\\Documents\\beyond earth\\.claude\\debug-c61bd4.log"
        local f = io and io.open(logp, "a")
        if f then
            f:write(
                '{"sessionId":"c61bd4","hypothesisId":"H1","location":"AdvisorInfo._speak_main","message":"gameinfo_not_gettext","timestamp":'
                    .. tostring((os.time and os.time() * 1000) or 0)
                    .. "}\n"
            )
            f:close()
        end
    end
    -- #endregion
    local adv, title, body = _article_speech_parts()
    if not title or title == "" then
        Speech.say("Article.", false)
        return
    end
    Speech.say("Article. " .. adv .. ". " .. title .. ". " .. (body or ""), false)
end

local function _speak_slot(idx)
    local base = 1
    local rc = _related_count()
    if idx == 1 then
        _speak_main()
        return
    end
    if idx <= 1 + rc then
        local li = idx - 2
        local key = g_strConceptList[li]
        if key and GameInfo.Concepts[key] then
            local lab = Locale.ConvertTextKey(GameInfo.Concepts[key].Description)
            Speech.say("Related " .. tostring(li + 1) .. " of " .. tostring(rc)
                .. ". " .. lab .. ". Enter to open.", false)
        else
            Speech.say("Related concept.", false)
        end
        return
    end
    base = 2 + rc
    if Controls.Civilopedia_List and not Controls.Civilopedia_List:IsHidden() then
        if idx == base then
            Speech.say("Civilopedia link. Enter to open.", false)
            return
        end
        base = base + 1
    end
    if Controls.Back and not Controls.Back:IsHidden() then
        if idx == base then
            Speech.say("Back. Enter to go back in history.", false)
            return
        end
        base = base + 1
    end
    if Controls.Forward and not Controls.Forward:IsHidden() then
        if idx == base then
            Speech.say("Forward. Enter to go forward in history.", false)
            return
        end
        base = base + 1
    end
    Speech.say("Close. Enter or Escape to dismiss.", false)
end

local function _activate_slot(idx)
    local base = 1
    local rc = _related_count()
    if idx == 1 then
        _speak_main()
        return
    end
    if idx <= 1 + rc then
        ConceptSelected(idx - 2)
        return
    end
    base = 2 + rc
    if Controls.Civilopedia_List and not Controls.Civilopedia_List:IsHidden() then
        if idx == base then
            OnCivilopediaListClicked()
            return
        end
        base = base + 1
    end
    if Controls.Back and not Controls.Back:IsHidden() then
        if idx == base then
            OnBackClicked()
            return
        end
        base = base + 1
    end
    if Controls.Forward and not Controls.Forward:IsHidden() then
        if idx == base then
            OnForwardClicked()
            return
        end
        base = base + 1
    end
    Close()
end

local function _announce_all_related()
    if not g_strConceptList then return end
    local parts = {}
    local rc = _related_count()
    for i = 0, rc - 1 do
        local key = g_strConceptList[i]
        if key and GameInfo.Concepts[key] then
            parts[#parts + 1] = Locale.ConvertTextKey(GameInfo.Concepts[key].Description)
        end
    end
    if #parts > 0 then
        Speech.say("Related topics: " .. table.concat(parts, ". "), false)
    end
end

function ShowHideHandler(bIsHide, bInitState)
    local ok, err = pcall(_orig_sh, bIsHide, bInitState)
    if not ok then
        print("ACCESSIBILITY: AdvisorInfo ShowHideHandler error: " .. tostring(err))
    end
    if not bInitState and not bIsHide then
        _nav = 1
        pcall(function()
            _speak_main()
            _announce_all_related()
        end)
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

function InputHandler(uiMsg, wParam, lParam)
    if uiMsg ~= KeyEvents.KeyDown then
        if _orig_inp then return _orig_inp(uiMsg, wParam, lParam) end
        return false
    end

    local nk = tonumber(wParam) or -1

    -- Escape: delegate
    if wParam == Keys.VK_ESCAPE then
        if _orig_inp then return _orig_inp(uiMsg, wParam, lParam) end
        return false
    end

    -- Up / Left: previous
    if wParam == Keys.VK_UP or wParam == Keys.VK_LEFT then
        _nav = _nav - 1
        _clamp()
        _speak_slot(_nav)
        return true
    end

    -- Down / Right: next
    if wParam == Keys.VK_DOWN or wParam == Keys.VK_RIGHT then
        _nav = _nav + 1
        _clamp()
        _speak_slot(_nav)
        return true
    end

    -- Enter
    if nk == 13 or nk == 102 or wParam == Keys.VK_RETURN then
        _activate_slot(_nav)
        return true
    end

    if _orig_inp then return _orig_inp(uiMsg, wParam, lParam) end
    return true
end
ContextPtr:SetInputHandler(InputHandler)

print("ACCESSIBILITY: AdvisorInfoAccess loaded.")
