-- CivBEAccess_PopupAccessibilityService.lua
-- Semantic popup narration + dev-only classification (no raw struct dumps to TTS).
if PopupAccessibilityService then return end
PopupAccessibilityService = {}

include("CivBEAccess_Speech")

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
    _add(ButtonPopupTypes.BUTTONPOPUP_ADVISOR_INFO, "Advisor information.")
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

local function handleNotificationLogPopup()
    local title = Locale.ConvertTextKey("TXT_KEY_POP_NOTIFICATION_LOG") or ""

    local okBuild, summary = pcall(function()
        local pid = Game.GetActivePlayer()
        local p = pid ~= nil and Players[pid]
        if not p or not p.GetNumNotifications then
            return { count = nil, readable = {} }
        end
        local n = p:GetNumNotifications()
        if n == nil or n < 0 then n = 0 end

        --- Collect notification text; API index base varies by build — try 1..n then fall back to 0..n-1.
        local seen = {}
        local out = {}
        local function pushLine(raw)
            if raw == nil or raw == "" then return end
            local txt = Locale.ConvertTextKey(raw)
            if txt == nil or txt == "" then return end
            if seen[txt] then return end
            seen[txt] = true
            table.insert(out, txt)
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
        return { count = n, readable = out }
    end)

    local spOpts = {
        interrupt = false,
        localize = false,
        dedupe = false,
    }

    if not okBuild or not summary then
        SpeakAccessible(title ~= "" and title or "Notification log.", spOpts)
        return
    end

    if summary.count ~= nil then
        if summary.count <= 0 then
            SpeakAccessible(title .. ". No logged notifications.", spOpts)
            return
        end

        SpeakAccessible(title .. ". " .. tostring(summary.count) .. " entr" .. (
            summary.count == 1 and "y" or "ies"
        ) .. ".", spOpts)
        SpeakAccessible(
            "To open a highlighted item, activate the game's notification sidebar or diplomacy panel.",
            spOpts)
        local maxRows = math.min(#summary.readable, 40)
        if maxRows <= 0 then
            SpeakAccessible(title .. ". Text not available via game API.", spOpts)
            return
        end
        if #summary.readable ~= summary.count and Speech and Speech.logDev then
            Speech.logDev(string.format(
                "NotificationLog: spoke %d/%d lines (indices may omit empty rows)",
                #summary.readable, summary.count))
        end
        for j = 1, maxRows do
            local line = AccessibilityTextService
                and AccessibilityTextService.PrepareForSpeech(summary.readable[j])
                or summary.readable[j]
            SpeakAccessible(string.format("%d. %s", j, line), spOpts)
        end
        return
    end

    SpeakAccessible(title ~= "" and title or "Notification log.", spOpts)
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
        SpeakAccessible(label, { interrupt = false, localize = false, detail = false })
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
        SpeakAccessible("A popup opened.", { interrupt = false, localize = false })
    end
end

PopupAccessibilityService.registerDefaults()

print("CivBEAccess dev: PopupAccessibilityService loaded.")
