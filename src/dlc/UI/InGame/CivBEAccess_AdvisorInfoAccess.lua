-- CivBEAccess_AdvisorInfoAccess.lua
-- Advisor concept detail popup (BUTTONPOPUP_ADVISOR_INFO): keyboard-only navigation
-- aligned with other CivBEAccess menus — Up/Down, Enter, Escape.
--
-- Slots: main article, each related concept, optional Civilopedia link, Back, Forward, Close.
-- Injected after ContextPtr:SetInputHandler in AdvisorInfoPopup.lua.

if CivBEAccess_AdvisorInfoAccess then return end
CivBEAccess_AdvisorInfoAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Shared")

local _orig_sh   = ShowHideHandler

-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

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
    local adv, title, body = _article_speech_parts()
    if not title or title == "" then
        Speech.speakQueued("Article.")
        return
    end
    Speech.speakQueued("Article. " .. adv .. ". " .. title .. ". " .. (body or ""))
end

local function _speak_slot(idx)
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
            Speech.speakQueued("Related " .. tostring(li + 1) .. " of " .. tostring(rc)
                .. ". " .. lab .. ". Enter to open.")
        else
            Speech.speakQueued("Related concept.")
        end
        return
    end
    base = 2 + rc
    if Controls.Civilopedia_List and not Controls.Civilopedia_List:IsHidden() then
        if idx == base then
            Speech.speakQueued("Civilopedia link. Enter to open.")
            return
        end
        base = base + 1
    end
    if Controls.Back and not Controls.Back:IsHidden() then
        if idx == base then
            Speech.speakQueued("Back. Enter to go back in history.")
            return
        end
        base = base + 1
    end
    if Controls.Forward and not Controls.Forward:IsHidden() then
        if idx == base then
            Speech.speakQueued("Forward. Enter to go forward in history.")
            return
        end
        base = base + 1
    end
    Speech.speakQueued("Close. Enter or Escape to dismiss.")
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
        Speech.speakQueued("Related topics: " .. table.concat(parts, ". "))
    end
end

local _handler = {
    name = "AdvisorInfo",
    capturesAllInput = true,
    onActivate = function(self)
        _nav = 1
        pcall(function()
            _speak_main()
            _announce_all_related()
        end)
    end,
    onDeactivate = function(self)
        -- cleanup on hide
    end,
    handleKey = function(self, nk, ctrl, shift, alt)
        -- HandlerStack calls with (self, nk, ctrl, shift, alt), not (uiMsg, wParam, lParam)
        -- nk = numeric key code (e.g., 38 for Up)
        -- ctrl, shift, alt = boolean modifiers

        local vk = nk

        -- Escape: close popup
        if vk == 27 or vk == Keys.VK_ESCAPE then
            Close()
            return true
        end

        -- Up / Left: previous  (CivBE: Up=84, Left=83; also A=65)
        if KeyIsUp(vk) or KeyIsLeft(vk) or vk == 65 then
            _nav = _nav - 1
            _clamp()
            _speak_slot(_nav)
            return true
        end

        -- Down / Right: next  (CivBE: Down=86, Right=85; also D=68)
        if KeyIsDown(vk) or KeyIsRight(vk) or vk == 68 then
            _nav = _nav + 1
            _clamp()
            _speak_slot(_nav)
            return true
        end

        -- Enter / Spacebar: activate slot (like clicking button)
        if vk == 13 or vk == 101 or vk == 102 or vk == 32 or vk == Keys.VK_RETURN or vk == Keys.VK_SPACE then
            _activate_slot(_nav)
            return true
        end

        -- Slash: repeat current item
        if vk == 191 then
            _speak_slot(_nav)
            return true
        end

        return true  -- capturesAllInput: swallow unrecognized keys
    end,
}

function ShowHideHandler(bIsHide, bInitState)
    local ok, err = pcall(_orig_sh, bIsHide, bInitState)
    if not ok then
        print("ACCESSIBILITY: ERROR AdvisorInfo ShowHideHandler: " .. tostring(err))
    end
    if not bInitState then HandlerStack.install() end
    if bInitState then return end
    if not _gameReady then return end
    -- Push/pop only on show/hide (not on init state change)
    if bIsHide then
        HandlerStack.pop("AdvisorInfo")
        TRACE("AdvisorInfo", "HIDE")
    else
        -- Show event: push handler
        if HandlerStack.active_name() ~= "AdvisorInfo" then
            HandlerStack.push(_handler)
            TRACE("AdvisorInfo", "SHOW")
        end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

print("ACCESSIBILITY: AdvisorInfoAccess loaded.")
