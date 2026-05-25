-- CivBEAccess_OverlayRouting.lua
-- Single source of truth: when WorldView should NOT move the accessibility map cursor with arrow keys
-- and should pass those arrows (and related routing) to Firaxis popups / city screen instead.
--
-- Engine APIs (UI.IsCityScreenUp / UI.IsPopupTypeOpen) are authoritative when accurate; DLC mirrors
-- visibility from ShowHide / city enter-exit where those APIs lag or miss Rising Tide edge cases.
if CivBEAccess_OverlayRouting then return end
CivBEAccess_OverlayRouting = {}

include("CivBEAccess_Shared")

local function _popupOpen(popupType)
    if popupType == nil then
        return false
    end
    if UI == nil or type(UI.IsPopupTypeOpen) ~= "function" then
        return false
    end
    local ok, v = pcall(UI.IsPopupTypeOpen, popupType)
    return ok and v == true
end

--- True when a modal UI should receive arrow keys instead of the map cursor (WorldView passes through).
function CivBEAccess_OverlayRouting.shouldYieldArrowsToVanilla()
    if CivBEAccess_Shared.get("acc_city_screen_visible") then
        return true
    end
    if CivBEAccess_Shared.get("acc_tech_web_visible") then
        return true
    end
    if CivBEAccess_Shared.get("acc_quest_log_visible") then
        return true
    end

    if UI and type(UI.IsCityScreenUp) == "function" then
        local ok, up = pcall(UI.IsCityScreenUp)
        if ok and up then
            return true
        end
    end
    if UI and type(UI.IsDiploActive) == "function" then
        local ok, up = pcall(UI.IsDiploActive)
        if ok and up then
            return true
        end
    end
    if not ButtonPopupTypes then
        return false
    end
    local t = ButtonPopupTypes
    if _popupOpen(t.BUTTONPOPUP_TECH_TREE) then return true end
    if _popupOpen(t.BUTTONPOPUP_CHOOSEPRODUCTION) then return true end
    if _popupOpen(t.BUTTONPOPUP_CHOOSETECH) then return true end
    if _popupOpen(t.BUTTONPOPUP_CHOOSE_TECH_TO_STEAL) then return true end
    if _popupOpen(t.BUTTONPOPUP_CHOOSEPOLICY) then return true end
    if _popupOpen(t.BUTTONPOPUP_UNIT_UPGRADE) then return true end
    if _popupOpen(t.BUTTONPOPUP_QUEST_LOG) then return true end
    if _popupOpen(t.BUTTONPOPUP_QUEST_PROMPT) then return true end
    if _popupOpen(t.BUTTONPOPUP_DIPLOMACY_OVERVIEW) then return true end
    if _popupOpen(t.BUTTONPOPUP_DIPLOMACY_PENDING_TRANSACTIONS) then return true end
    if _popupOpen(t.BUTTONPOPUP_ECONOMIC_OVERVIEW) then return true end
    if _popupOpen(t.BUTTONPOPUP_MILITARY_OVERVIEW) then return true end
    if _popupOpen(t.BUTTONPOPUP_AFFINITY_OVERVIEW) then return true end
    if _popupOpen(t.BUTTONPOPUP_TRADE_ROUTE_OVERVIEW) then return true end
    if _popupOpen(t.BUTTONPOPUP_CHOOSE_INTERNATIONAL_TRADE_ROUTE) then return true end
    if _popupOpen(t.BUTTONPOPUP_ESPIONAGE_OVERVIEW) then return true end
    if t.BUTTONPOPUP_ADVISOR_INFO and _popupOpen(t.BUTTONPOPUP_ADVISOR_INFO) then return true end
    if t.BUTTONPOPUP_ADVISOR_COUNSEL and _popupOpen(t.BUTTONPOPUP_ADVISOR_COUNSEL) then return true end
    if t.BUTTONPOPUP_NOTIFICATION_LOG and _popupOpen(t.BUTTONPOPUP_NOTIFICATION_LOG) then return true end
    if t.BUTTONPOPUP_TUTORIAL and _popupOpen(t.BUTTONPOPUP_TUTORIAL) then return true end
    if t.BUTTONPOPUP_RENAME_UNIT and _popupOpen(t.BUTTONPOPUP_RENAME_UNIT) then return true end
    if t.BUTTONPOPUP_RENAME_CITY and _popupOpen(t.BUTTONPOPUP_RENAME_CITY) then return true end
    if t.BUTTONPOPUP_CHOOSE_PLOT_PROJECT_SITE and _popupOpen(t.BUTTONPOPUP_CHOOSE_PLOT_PROJECT_SITE) then return true end
    if t.BUTTONPOPUP_DECLAREWARRANGESTRIKE and _popupOpen(t.BUTTONPOPUP_DECLAREWARRANGESTRIKE) then return true end
    return false
end

--- Close an open popup using Firaxis processed event (Data2=0), not toggle spam.
local function _closePopupType(popupType)
    if popupType == nil then return end
    if not _popupOpen(popupType) then return end
    pcall(function()
        if Events and Events.SerialEventGameMessagePopupProcessed
            and Events.SerialEventGameMessagePopupProcessed.CallImmediate then
            Events.SerialEventGameMessagePopupProcessed.CallImmediate(popupType, 0)
        end
    end)
end

--- When opening one overlay from the keyboard, close other tracked popups first.
function CivBEAccess_OverlayRouting.closeOtherPopupsExcept(keepPopupType)
    if not ButtonPopupTypes then return end
    local t = ButtonPopupTypes
    local list = {
        t.BUTTONPOPUP_TECH_TREE,
        t.BUTTONPOPUP_CHOOSEPRODUCTION,
        t.BUTTONPOPUP_CHOOSETECH,
        t.BUTTONPOPUP_CHOOSE_TECH_TO_STEAL,
        t.BUTTONPOPUP_CHOOSEPOLICY,
        t.BUTTONPOPUP_UNIT_UPGRADE,
        t.BUTTONPOPUP_QUEST_LOG,
        t.BUTTONPOPUP_QUEST_PROMPT,
        t.BUTTONPOPUP_DIPLOMACY_OVERVIEW,
        t.BUTTONPOPUP_DIPLOMACY_PENDING_TRANSACTIONS,
        t.BUTTONPOPUP_ECONOMIC_OVERVIEW,
        t.BUTTONPOPUP_MILITARY_OVERVIEW,
        t.BUTTONPOPUP_AFFINITY_OVERVIEW,
        t.BUTTONPOPUP_TRADE_ROUTE_OVERVIEW,
        t.BUTTONPOPUP_CHOOSE_INTERNATIONAL_TRADE_ROUTE,
        t.BUTTONPOPUP_ESPIONAGE_OVERVIEW,
        t.BUTTONPOPUP_ADVISOR_INFO,
        t.BUTTONPOPUP_ADVISOR_COUNSEL,
        t.BUTTONPOPUP_NOTIFICATION_LOG,
        t.BUTTONPOPUP_TUTORIAL,
        t.BUTTONPOPUP_CHOOSE_PLOT_PROJECT_SITE,
    }
    for i = 1, #list do
        local p = list[i]
        if p ~= nil and p ~= keepPopupType then
            _closePopupType(p)
        end
    end
end

function CivBEAccess_OverlayRouting.openPopup(popupType, data)
    if not ButtonPopupTypes or not Events or not Events.SerialEventGameMessagePopup then
        return false
    end
    if popupType == nil then return false end
    CivBEAccess_OverlayRouting.closeOtherPopupsExcept(popupType)
    local ok = false
    pcall(function()
        Events.SerialEventGameMessagePopup({
            Type = popupType,
            Data1 = data and data.Data1 or -1,
            Data2 = data and data.Data2 or -1,
            Data3 = data and data.Data3 or -1,
            Option1 = false,
            Option2 = false,
        })
        ok = true
    end)
    return ok
end
