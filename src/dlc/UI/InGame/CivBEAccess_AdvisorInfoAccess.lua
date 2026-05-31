-- CivBEAccess_AdvisorInfoAccess.lua
-- Advisor concept detail popup (BUTTONPOPUP_ADVISOR_INFO): article opened from
-- "What are cities?" links on the Advisors panel.
--
-- Slots: main article, each related concept, optional Civilopedia link, Back, Forward, Close.
-- Escape closes and returns to the Advisors list (vanilla Close() restores the modal).
if CivBEAccess_AdvisorInfoAccess then return end
CivBEAccess_AdvisorInfoAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Shared")
include("CivBEAccess_Keys")

local SCREEN_ID = "AdvisorInfo"

local _orig_sh   = ShowHideHandler

-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)


local _nav = 1

local function _sq(text)
    Speech.speakQueued(text, SCREEN_ID)
end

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
        _sq("Article.")
        return
    end
    _sq("Article. " .. adv .. ". " .. title .. ". " .. (body or ""))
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
            _sq("Related " .. tostring(li + 1) .. " of " .. tostring(rc)
                .. ". " .. lab .. ". Enter to open.")
        else
            _sq("Related concept.")
        end
        return
    end
    local base = 2 + rc
    if Controls.Civilopedia_List and not Controls.Civilopedia_List:IsHidden() then
        if idx == base then
            _sq("Civilopedia link. Enter to open.")
            return
        end
        base = base + 1
    end
    if Controls.Back and not Controls.Back:IsHidden() then
        if idx == base then
            _sq("Back. Enter to go back in history.")
            return
        end
        base = base + 1
    end
    if Controls.Forward and not Controls.Forward:IsHidden() then
        if idx == base then
            _sq("Forward. Enter to go forward in history.")
            return
        end
        base = base + 1
    end
    _sq("Close. Enter or Escape to return to the advisor list.")
end

local function _activate_slot(idx)
    local rc = _related_count()
    if idx == 1 then
        _speak_main()
        return
    end
    if idx <= 1 + rc then
        ConceptSelected(idx - 2)
        return
    end
    local base = 2 + rc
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

local function _announce_intro()
    local n = _slot_count()
    if n > 1 then
        _sq(string.format(
            "Advisor article. %d items. Up and Down to browse. Escape returns to the advisor list.",
            n))
    end
end

local _handler = {
    name = SCREEN_ID,
    capturesAllInput = true,

    onActivate = function(self)
        Speech.silenceAll()
        Speech.setActiveScreen(SCREEN_ID)
        _nav = 1
        pcall(function()
            _announce_intro()
            _speak_main()
        end)
    end,

    onDeactivate = function(self)
        Speech.clearActiveScreen(SCREEN_ID)
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        if KeyIsEsc(nk) then
            Close()
            return true
        end

        if KeyIsUp(nk) or KeyIsLeft(nk) or nk == 65 then
            _nav = _nav - 1
            _clamp()
            _speak_slot(_nav)
            return true
        end

        if KeyIsDown(nk) or KeyIsRight(nk) or nk == 68 then
            _nav = _nav + 1
            _clamp()
            _speak_slot(_nav)
            return true
        end

        if KeyIsEnter(nk) or nk == 32 then
            _activate_slot(_nav)
            return true
        end

        if KeyIsSlash(nk) then
            _speak_slot(_nav)
            return true
        end

        return true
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
    if bIsHide then
        HandlerStack.pop(SCREEN_ID)
        TRACE("AdvisorInfo", "HIDE")
    else
        if HandlerStack.active_name() ~= SCREEN_ID then
            HandlerStack.push(_handler)
            TRACE("AdvisorInfo", "SHOW")
        end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

print("ACCESSIBILITY: AdvisorInfoAccess loaded (v=2 escape+speech).")
