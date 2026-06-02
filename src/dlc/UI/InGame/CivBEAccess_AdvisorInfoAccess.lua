-- CivBEAccess_AdvisorInfoAccess.lua
-- Advisor concept detail popup (BUTTONPOPUP_ADVISOR_INFO): article opened from
-- "What are cities?" links on the Advisors panel.
--
-- Slots: main article, each related concept, optional Civilopedia link, Back, Forward, Close.
-- Escape closes and returns to the Advisors list (vanilla Close() restores the modal).
--
-- NOTE: This popup is ShowHideHandler-based, not event-driven.
if CivBEAccess_AdvisorInfoAccess then return end
CivBEAccess_AdvisorInfoAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Shared")
include("CivBEAccess_Keys")
include("CivBEAccess_ScreenBase")

local SCREEN_ID = "AdvisorInfo"

local _orig_sh   = ShowHideHandler

-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

-- ── Slot helpers ──────────────────────────────────────────────────────────────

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

local function _speak_main_text()
    local adv, title, body = _article_speech_parts()
    if not title or title == "" then
        return "Article."
    end
    return "Article. " .. adv .. ". " .. title .. ". " .. (body or "")
end

local function _slot_text(idx)
    local rc = _related_count()
    if idx == 1 then
        return _speak_main_text()
    end
    if idx <= 1 + rc then
        local li = idx - 2
        local key = g_strConceptList[li]
        if key and GameInfo.Concepts[key] then
            local lab = Locale.ConvertTextKey(GameInfo.Concepts[key].Description)
            return "Related " .. tostring(li + 1) .. " of " .. tostring(rc)
                   .. ". " .. lab .. ". Enter to open."
        else
            return "Related concept."
        end
    end
    local base = 2 + rc
    if Controls.Civilopedia_List and not Controls.Civilopedia_List:IsHidden() then
        if idx == base then
            return "Civilopedia link. Enter to open."
        end
        base = base + 1
    end
    if Controls.Back and not Controls.Back:IsHidden() then
        if idx == base then
            return "Back. Enter to go back in history."
        end
        base = base + 1
    end
    if Controls.Forward and not Controls.Forward:IsHidden() then
        if idx == base then
            return "Forward. Enter to go forward in history."
        end
        base = base + 1
    end
    return "Close. Enter or Escape to return to the advisor list."
end

local function _activate_slot(idx)
    local rc = _related_count()
    if idx == 1 then
        Speech.speakInterrupt(_speak_main_text())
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

-- ── Engine close ──────────────────────────────────────────────────────────────
local function _engineClose()
    pcall(Close)
end

-- ── Screen instance ───────────────────────────────────────────────────────────
local _screen = Screen.new({
    name             = SCREEN_ID,
    titleText        = "Advisor article",
    capturesAllInput = true,
    engineClose      = _engineClose,
    buildItems       = function(self)
        return _slot_count()
    end,
    formatFocused = function(self)
        return _slot_text(self:focus())
    end,
    selectFocused = function(self)
        _activate_slot(self:focus())
    end,
})

-- ── Event-driven trigger (replaces ShowHideHandler which never fires) ────────
-- The trace confirmed ShowHideHandler does NOT fire when the article popup
-- opens — only Events.SerialEventGameMessagePopup reliably fires for it.
-- ShowHideHandler is kept to forward to the original (vanilla popup wiring)
-- and to call _screen:close() on hide.
function ShowHideHandler(bIsHide, bInitState)
    local ok, err = pcall(_orig_sh, bIsHide, bInitState)
    if not ok then
        print("ACCESSIBILITY: ERROR AdvisorInfo ShowHideHandler: " .. tostring(err))
    end
    if not bInitState then HandlerStack.install() end
    if bInitState then return end
    if bIsHide and _screen._pushed then
        _screen:close()
        TRACE("AdvisorInfo", "HIDE via SHH")
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

-- Open the screen when the popup fires.  g_strConcept is set by vanilla
-- OnPopup() which runs BEFORE SerialEventGameMessagePopup listeners fire,
-- so article content is available when we open.
local _adv_info_type = ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_ADVISOR_INFO"]
pcall(function()
    Events.SerialEventGameMessagePopup.Add(function(popupInfo)
        if not popupInfo or not _adv_info_type then return end
        if popupInfo.Type ~= _adv_info_type then return end
        if not _gameReady then return end
        if _screen._pushed then return end
        _screen:open()
        TRACE("AdvisorInfo", "SHOW via SerialEvent")
    end)
end)

print("ACCESSIBILITY: AdvisorInfoAccess loaded (Screen base, event-driven).")
