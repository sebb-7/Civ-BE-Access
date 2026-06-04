-- CivBEAccess_ProductionPopupAccess.lua
-- Announces the Choose Production popup and enables keyboard item navigation.
-- Injected into Expansion1's ProductionPopup.lua after SetShowHideHandler (line 1446),
-- which is after InputHandler is defined (line 1405) and registered (line 1421).
--
-- Navigation: Up/Down browses items, Enter queues selected item, Escape dismisses.
-- GetCurrentCity() is a global defined in ProductionPopup.lua; safe to call here.
if CivBEAccess_ProductionPopupAccess then return end
CivBEAccess_ProductionPopupAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Keys")
include("CivBEAccess_ScreenBase")
pcall(function() include("CivBEAccess_AccessibilityTextService") end)

local _POPUP_TYPE = ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_CHOOSEPRODUCTION"]

local function _cityFromPopup(popupInfo)
    local pid = Game and Game.GetActivePlayer and Game.GetActivePlayer()
    local player = pid and Players and Players[pid]
    if player and popupInfo and popupInfo.Data1 and popupInfo.Data1 >= 0 then
        local ok, c = pcall(function() return player:GetCityByID(popupInfo.Data1) end)
        if ok and c then return c end
    end
    if GetCurrentCity then
        local ok2, c2 = pcall(GetCurrentCity)
        if ok2 and c2 then return c2 end
    end
    return nil
end

-- ── Navigation state ──────────────────────────────────────────────────────────
local _items     = {}    -- { name, orderType, id, disabled }

-- ── Item list builder (production mode only) ──────────────────────────────────
-- Mirrors the visibility checks the popup uses for its own rendering.
-- Iterates units, projects, buildings in the same order the popup does.
local function _buildItems(city)
    local list = {}

    for unit in GameInfo.Units() do
        local ok, err = pcall(function()
            if city:CanTrain(unit.ID, false, true) then
                table.insert(list, {
                    name      = Locale.ConvertTextKey(unit.Description),
                    orderType = OrderTypes.ORDER_TRAIN,
                    id        = unit.ID,
                    disabled  = not city:CanTrain(unit.ID),
                })
            end
        end)
        if not ok then
            print("ACCESSIBILITY: ERROR prod unit item: " .. tostring(err))
        end
    end

    for project in GameInfo.Projects() do
        local ok, err = pcall(function()
            if city:CanCreate(project.ID, 0, 1) then
                table.insert(list, {
                    name      = Locale.ConvertTextKey(project.Description),
                    orderType = OrderTypes.ORDER_CREATE,
                    id        = project.ID,
                    disabled  = not city:CanCreate(project.ID),
                })
            end
        end)
        if not ok then
            print("ACCESSIBILITY: ERROR prod project item: " .. tostring(err))
        end
    end

    for building in GameInfo.Buildings() do
        local ok, err = pcall(function()
            if city:CanConstruct(building.ID, 0, 1) then
                table.insert(list, {
                    name      = Locale.ConvertTextKey(building.Description),
                    orderType = OrderTypes.ORDER_CONSTRUCT,
                    id        = building.ID,
                    disabled  = not city:CanConstruct(building.ID),
                })
            end
        end)
        if not ok then
            print("ACCESSIBILITY: ERROR prod building item: " .. tostring(err))
        end
    end

    return list
end

-- ── Format focused item ───────────────────────────────────────────────────────
local function _formatFocused(self)
    if #_items == 0 then return "" end
    local item = _items[self:focus()]
    if not item then return "" end
    local city = GetCurrentCity and GetCurrentCity()

    local detail = item.name
    local turns = nil
    local tip = nil

    if city then
        local okT, t = pcall(function()
            if item.orderType == OrderTypes.ORDER_TRAIN then
                return city:GetUnitProductionTurnsLeft(item.id)
            elseif item.orderType == OrderTypes.ORDER_CONSTRUCT then
                return city:GetBuildingProductionTurnsLeft(item.id)
            elseif item.orderType == OrderTypes.ORDER_CREATE then
                return city:GetProjectProductionTurnsLeft(item.id)
            end
            return nil
        end)
        if okT and t and t > 0 then turns = t end

        if item.disabled then
            local okTip, raw = pcall(function()
                if item.orderType == OrderTypes.ORDER_TRAIN then
                    return city:CanTrainTooltip(item.id)
                elseif item.orderType == OrderTypes.ORDER_CONSTRUCT then
                    return city:CanConstructTooltip(item.id)
                elseif item.orderType == OrderTypes.ORDER_CREATE then
                    return city:CanCreateTooltip(item.id)
                end
                return nil
            end)
            if okTip and raw and raw ~= "" then
                tip = Locale.ConvertTextKey(raw)
                if AccessibilityTextService and AccessibilityTextService.PrepareForSpeech then
                    tip = AccessibilityTextService.PrepareForSpeech(tip)
                end
            end
        end
    end

    if item.disabled then
        detail = detail .. ". Unavailable."
        if tip and tip ~= "" then detail = detail .. " " .. tip end
    else
        if turns then
            detail = detail .. ". " .. tostring(turns) .. " turns at current production."
        else
            detail = detail .. ". Available."
        end
    end

    return detail
end

-- ── Engine close ──────────────────────────────────────────────────────────────
local function _engineClose()
    local ok, err = pcall(OnClose)
    if not ok then print("ACCESSIBILITY: ERROR ProductionPopup OnClose: " .. tostring(err)) end
end

-- ── Screen instance ───────────────────────────────────────────────────────────
local _screen = Screen.new({
    name             = "ProductionPopup",
    titleText        = "Choose production",
    capturesAllInput = true,
    engineClose      = _engineClose,
    buildItems       = function(self)
        -- _items is populated before open(); rebuild just re-counts the list.
        return #_items
    end,
    formatFocused = _formatFocused,
    selectFocused = function(self)
        -- In move-city interface mode, let engine handle input.
        if UI and UI.GetInterfaceMode
           and InterfaceModeTypes
           and UI.GetInterfaceMode() == InterfaceModeTypes.INTERFACEMODE_MOVE_CITY then
            return
        end
        if #_items == 0 then return end
        local item = _items[self:focus()]
        if not item or item.disabled then return end
        local city = GetCurrentCity and GetCurrentCity()
        if city then
            local okPush = pcall(function()
                Game.CityPushOrder(city, item.orderType, item.id, false, true, true)
            end)
            local cname = ""
            pcall(function() cname = city:GetName() or "" end)
            if okPush then
                Speech.announce("overlay_event", {
                    overlayId = "production_popup_access",
                    eventId = "speech_line",
                    payload = {
                        text = "Queued " .. item.name .. (cname ~= "" and (" in " .. cname) or "") .. ".",
                    },
                })
            else
                Speech.announce("overlay_event", { overlayId = "production_popup_access", eventId = "could_not_queue_that_production_item" })
            end
        end
        _screen:close()
        _engineClose()
    end,
})

-- ── Popup-open detector ───────────────────────────────────────────────────────
local _pushed = false
local _pendingPopupInfo = nil

local function _applyProductionCity(city, traceTag)
    local cityName = ""
    if city then
        local ok, name = pcall(function() return city:GetName() end)
        if ok and name and name ~= "" then cityName = name end
    end

    _items = {}
    if city then
        local ok, result = pcall(_buildItems, city)
        if ok and result then _items = result end
        print(string.format(
            "CIVBEACCESS_TRACE: [ProductionPopup] BUILD_ITEMS tag=%s city=%s items=%d ok=%s err=%s",
            tostring(traceTag), tostring(cityName), #_items, tostring(ok), tostring(not ok and result or "")))
    else
        print("CIVBEACCESS_TRACE: [ProductionPopup] BUILD_ITEMS_SKIPPED tag="
            .. tostring(traceTag) .. " city_nil")
    end

    if _pushed then
        _screen:rebuild()
        _screen:speakFocused()
    end

    if cityName ~= "" then
        Speech.announce("overlay_event", {
            overlayId = "production_popup_access",
            eventId = "speech_line",
            payload = { text = "City: " .. cityName .. "." },
        }, { queued = true })
    end
end

local function _onProductionPopup(popupInfo)
    if _POPUP_TYPE == nil or popupInfo.Type ~= _POPUP_TYPE then return end
    if _pushed then return end

    local player = Players[Game.GetActivePlayer()]
    if not player or not player:IsTurnActive() then return end

    _pendingPopupInfo = popupInfo
    local city = _cityFromPopup(popupInfo)

    local function _openWithCity(c, tag)
        _applyProductionCity(c, tag)
        _screen:open()
        _pushed = true
    end

    if city then
        _openWithCity(city, "open")
        return
    end

    -- Data1 may be -1 from end-turn open; wait one frame for vanilla OnPopup/UpdateWindow.
    if ContextPtr and type(ContextPtr.SetUpdate) == "function" then
        ContextPtr:SetUpdate(function()
            if ContextPtr.ClearUpdate then ContextPtr:ClearUpdate() end
            if _pushed then return end
            local late = _cityFromPopup(_pendingPopupInfo)
            _openWithCity(late, late and "deferred" or "open_no_city")
        end)
    else
        _openWithCity(nil, "open_no_city")
    end
end
Events.SerialEventGameMessagePopup.Add(_onProductionPopup)

-- Wrap OnClose to release the screen when the popup closes.
local _origOnClose = OnClose
function OnClose(...)
    _screen:close()
    _pushed = false
    if _origOnClose then return _origOnClose(...) end
end

-- Deferred install: avoid double-call during popup init (base file calls SetInputHandler
-- before our include; second call at load time corrupts the preprocessor list → crash).
-- CivBEAccess_GameReady fires from LoadScreenClose after all InGame UI is initialised.
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function()
        HandlerStack.install()
    end)
end)

print("ACCESSIBILITY: ProductionPopupAccess loaded.")
