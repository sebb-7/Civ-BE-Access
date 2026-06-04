-- CivBEAccess_PopupAccessibilityService.lua
-- Semantic popup narration + dev-only classification (no raw struct dumps to TTS).
if PopupAccessibilityService then return end
PopupAccessibilityService = {}

include("CivBEAccess_Speech")
include("CivBEAccess_ScreenBase")

local P = PopupAccessibilityService

--- When true, unknown popups also speak a single generic line (default: silent + log only).
P.speakUnknownPopups = false

--- Popup types that already have dedicated narration elsewhere (tutorial wrap, bespoke screens).
local _speechSuppressedTypes = {}

local _typeLabels = {}

local function _add(t, label)
    if t ~= nil and label and label ~= "" then
        _typeLabels[t] = label
    end
end

function PopupAccessibilityService.register(t, label)
    _add(t, label)
end

function PopupAccessibilityService.registerDefaults()
    if not ButtonPopupTypes then return end
    local function suppress(popupConst)
        local num = ButtonPopupTypes[popupConst]
        if num ~= nil then
            _speechSuppressedTypes[num] = true
        end
    end

    suppress("BUTTONPOPUP_TUTORIAL")
    -- Dedicated SerialEvent handlers already narrate these; avoid double speech.
    suppress("BUTTONPOPUP_CHOOSEPRODUCTION")
    suppress("BUTTONPOPUP_CHOOSETECH")
    suppress("BUTTONPOPUP_CHOOSE_TECH_TO_STEAL")
    suppress("BUTTONPOPUP_CHOOSEPOLICY")
    suppress("BUTTONPOPUP_UNIT_UPGRADE")
    suppress("BUTTONPOPUP_CHOOSE_INTERNATIONAL_TRADE_ROUTE")
    suppress("BUTTONPOPUP_TECH_TREE")
    -- Narrated by CivBEAccess_EventPopupService.lua (semantic content):
    suppress("BUTTONPOPUP_AFFINITY_LEVEL_UP")
    suppress("BUTTONPOPUP_ARTIFACT_ACQUIRED")
    suppress("BUTTONPOPUP_MARVEL_DISCOVERED")
    suppress("BUTTONPOPUP_QUEST_OBJECTIVE_RECEIVED")
    suppress("BUTTONPOPUP_BARBARIAN_CAMP_REWARD")
    suppress("BUTTONPOPUP_NEW_ERA")
    suppress("BUTTONPOPUP_TECH_AWARD")
    suppress("BUTTONPOPUP_WONDER_COMPLETED_ACTIVE_PLAYER")
    suppress("BUTTONPOPUP_QUEST_COMPLETE")
    suppress("BUTTONPOPUP_GOODY_HUT_REWARD")
    _add(ButtonPopupTypes.BUTTONPOPUP_RENAME_UNIT, "Rename unit.")
    _add(ButtonPopupTypes.BUTTONPOPUP_RENAME_CITY, "Rename city.")
    -- BUTTONPOPUP_ADVISOR_INFO: article narrated in full by
    -- CivBEAccess_AdvisorInfoAccess (event-driven ShowHideHandler).
    -- The generic "Advisor information." headline was stomping it — suppress.
    suppress("BUTTONPOPUP_ADVISOR_INFO")
    _add(ButtonPopupTypes.BUTTONPOPUP_ADVISOR_COUNSEL, "Advisor counsel.")
    -- Tech web: CivBEAccess_TechTreeAccess speaks the full keyboard intro — no generic duplicate here.
    _add(ButtonPopupTypes.BUTTONPOPUP_DIPLOMACY_OVERVIEW, "Diplomacy overview.")
    _add(ButtonPopupTypes.BUTTONPOPUP_DIPLOMACY_PENDING_TRANSACTIONS, "Diplomacy transactions.")
    _add(ButtonPopupTypes.BUTTONPOPUP_AFFINITY_OVERVIEW, "Affinity overview.")
    _add(ButtonPopupTypes.BUTTONPOPUP_TRADE_ROUTE_OVERVIEW, "Trade route overview.")
    _add(ButtonPopupTypes.BUTTONPOPUP_TEXT, "Message.")
    _add(ButtonPopupTypes.BUTTONPOPUP_CONFIRM_CITY_TASK, "City confirmation.")
end

function PopupAccessibilityService.labelForPopupType(popupType)
    return _typeLabels[popupType]
end

-- ── Notification log screen ───────────────────────────────────────────────────
-- Module-level entry list: rebuilt each time the popup fires.
local _notifEntries = {}

local _notifScreen = Screen.new({
    name             = "NotificationLog",
    titleText        = "Notification log",
    capturesAllInput = true,
    emptyText        = "No logged notifications. Press Escape to close.",
    engineClose      = function()
        -- The notification log is a queued engine popup. Dequeue it via UIManager
        -- if available; pcall so this is safe when the engine popup is already gone.
        pcall(function()
            if UIManager and UIManager.DequeuePopup then
                UIManager:DequeuePopup(ContextPtr)
            end
        end)
    end,
    buildItems = function(self)
        return #_notifEntries
    end,
    formatFocused = function(self)
        local i = self:focus()
        local n = self:itemCount()
        local e = _notifEntries[i]
        if not e then return "" end
        return tostring(i) .. " of " .. tostring(n) .. ". " .. e
    end,
})

local function _buildNotifEntries()
    _notifEntries = {}
    local pid = Game and Game.GetActivePlayer and Game.GetActivePlayer()
    local p = pid ~= nil and Players and Players[pid]
    if not p or not p.GetNumNotifications then return end

    local n = p:GetNumNotifications()
    if n == nil or n < 0 then n = 0 end

    -- Collect notification text; API index base varies by build — try 1..n first,
    -- fall back to 0..n-1 if that yields nothing.
    local seen = {}
    local out = {}
    local function pushLine(raw)
        if raw == nil or raw == "" then return end
        local txt = Locale.ConvertTextKey(raw)
        if txt == nil or txt == "" then return end
        if seen[txt] then return end
        seen[txt] = true
        local clean = AccessibilityTextService
            and AccessibilityTextService.PrepareForSpeech(txt)
            or txt
        table.insert(out, clean)
    end
    local function collectIndex(i)
        if not p.GetNotificationStr then return end
        local okLine, raw = pcall(function() return p:GetNotificationStr(i) end)
        if okLine and raw then pushLine(raw); return true end
        if p.GetNotificationIndex then
            local okIx, ix = pcall(function() return p:GetNotificationIndex(i) end)
            if okIx and ix then pushLine("Notification " .. tostring(ix)) end
        end
        return false
    end

    local cap = math.min(n, 50)
    if cap > 0 then
        for i = 1, cap do collectIndex(i) end
        if #out == 0 then
            for i = 0, math.min(cap - 1, 49) do collectIndex(i) end
        end
    end

    if #out ~= n and Speech and Speech.logDev then
        Speech.logDev(string.format(
            "NotificationLog: collected %d/%d lines (indices may omit empty rows)",
            #out, n))
    end
    _notifEntries = out
end

local function handleNotificationLogPopup()
    local okBuild, err = pcall(_buildNotifEntries)
    if not okBuild then
        print("ACCESSIBILITY: ERROR NotificationLog build: " .. tostring(err))
        Speech.announce("overlay_event", { overlayId = "popup_accessibility_service", eventId = "notification_log_error_reading_notifications" }, { queued = true })
        return
    end

    if #_notifEntries == 0 then
        -- Check whether the API reported any notifications at all.
        local pid = Game and Game.GetActivePlayer and Game.GetActivePlayer()
        local p = pid ~= nil and Players and Players[pid]
        local n = p and p.GetNumNotifications and p:GetNumNotifications() or nil
        if n ~= nil and n > 0 then
            -- Entries exist but text was unavailable via API.
            Speech.announce("overlay_event", { overlayId = "popup_accessibility_service", eventId = "notification_log_text_not_available_via_game_api" }, { queued = true })
        else
            Speech.announce("overlay_event", { overlayId = "popup_accessibility_service", eventId = "notification_log_no_logged_notifications" }, { queued = true })
        end
        return
    end

    _notifScreen:open()
end

function PopupAccessibilityService.handleSerialPopup(popupInfo)
    if not popupInfo then return end
    local t = popupInfo.Type
    if ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_NOTIFICATION_LOG
            and t == ButtonPopupTypes.BUTTONPOPUP_NOTIFICATION_LOG then
        handleNotificationLogPopup()
        return
    end
    if _speechSuppressedTypes[t] then
        return
    end
    local label = _typeLabels[t]
    if label then
        Speech.announce("popup_label", { label = label }, { interrupt = false, localize = false, detail = false })
        return
    end

    if Speech and Speech.logDev then
        Speech.logDev(
            "POPUP unclassified type=" .. tostring(t)
                .. " Data1=" .. tostring(popupInfo.Data1)
                .. " Data2=" .. tostring(popupInfo.Data2)
                .. " Data3=" .. tostring(popupInfo.Data3))
    end

    if P.speakUnknownPopups then
        Speech.announce("popup_opened", nil, { interrupt = false, localize = false })
    end
end

PopupAccessibilityService.registerDefaults()

print("CivBEAccess dev: PopupAccessibilityService loaded.")
