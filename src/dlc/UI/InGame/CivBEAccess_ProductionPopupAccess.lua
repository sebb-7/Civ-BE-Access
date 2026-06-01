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
pcall(function() include("CivBEAccess_AccessibilityTextService") end)

local _POPUP_TYPE = ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_CHOOSEPRODUCTION"]

-- ── Navigation state ──────────────────────────────────────────────────────────
local _items     = {}    -- { name, orderType, id, disabled }
local _cursor    = 1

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

local function _announceItem()
    if #_items == 0 then
        Speech.speakInterrupt("No production items available.")
        return
    end
    local item = _items[_cursor]
    local city = GetCurrentCity()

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

    Speech.speakInterrupt(detail)
end

-- ── Handler ───────────────────────────────────────────────────────────────────
local _handler = {
    name             = "ProductionPopup",
    capturesAllInput = true,
    passthroughEsc   = true,              -- any Escape variant (KeyIsEsc) reaches engine OnClose
    handleKey        = function(self, nk, ctrl, shift, alt)
        -- In move-city interface mode, let engine handle input.
        if UI and UI.GetInterfaceMode
           and InterfaceModeTypes
           and UI.GetInterfaceMode() == InterfaceModeTypes.INTERFACEMODE_MOVE_CITY then
            return false
        end

        if KeyIsUp(nk) then
            if #_items > 0 then
                _cursor = (_cursor - 2) % #_items + 1
                _announceItem()
            end
            return true
        elseif KeyIsDown(nk) then
            if #_items > 0 then
                _cursor = _cursor % #_items + 1
                _announceItem()
            end
            return true
        elseif KeyIsEnter(nk) then
            if #_items > 0 and not _items[_cursor].disabled then
                local city = GetCurrentCity()
                local item = _items[_cursor]
                if city then
                    local okPush = pcall(function()
                        Game.CityPushOrder(city, item.orderType, item.id, false, true, true)
                    end)
                    local cname = ""
                    pcall(function() cname = city:GetName() or "" end)
                    if okPush then
                        Speech.speakInterrupt(
                            "Queued " .. item.name .. (cname ~= "" and (" in " .. cname) or "") .. "."
                        )
                    else
                        Speech.speakInterrupt("Could not queue that production item.")
                    end
                end
            end
            HandlerStack.pop("ProductionPopup")
            local ok, err = pcall(OnClose)
            if not ok then print("ACCESSIBILITY: ERROR ProductionPopup OnClose: " .. tostring(err)) end
            return true
        elseif KeyIsEsc(nk) then
            HandlerStack.pop("ProductionPopup")
            return false   -- pass through so engine OnClose fires
        end

        return false
    end,
}

-- ── Popup-open detector ───────────────────────────────────────────────────────
-- SerialEventGameMessagePopup fires after OnPopup() sets g_currentCityOwnerID/
-- g_currentCityID, so GetCurrentCity() is valid when our handler runs.
local function _onProductionPopup(popupInfo)
    if _POPUP_TYPE == nil or popupInfo.Type ~= _POPUP_TYPE then return end

    local player = Players[Game.GetActivePlayer()]
    if not player or not player:IsTurnActive() then return end

    local city    = GetCurrentCity()
    local cityName = ""
    if city then
        local ok, name = pcall(function() return city:GetName() end)
        if ok and name and name ~= "" then cityName = name end
    end

    -- Build item list and reset cursor.
    _items  = {}
    _cursor = 1
    if city then
        local ok, result = pcall(_buildItems, city)
        if ok and result then _items = result end
    end
    -- Announce popup context, item count, and name of first item.
    local msg = "Choose production"
    if cityName ~= "" then msg = msg .. " for " .. cityName end
    msg = msg .. ". " .. tostring(#_items) .. " items."
    if #_items > 0 then msg = msg .. " " .. _items[1].name end
    Speech.speakQueued(msg)
    HandlerStack.push(_handler)
end
Events.SerialEventGameMessagePopup.Add(_onProductionPopup)
-- Deferred install: avoid double-call during popup init (base file calls SetInputHandler
-- before our include; second call at load time corrupts the preprocessor list → crash).
-- CivBEAccess_GameReady fires from LoadScreenClose after all InGame UI is initialised.
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function()
        HandlerStack.install()
    end)
end)

print("ACCESSIBILITY: ProductionPopupAccess loaded.")
