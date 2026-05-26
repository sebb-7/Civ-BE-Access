-- CivBEAccess_SelectPlanetAccess.lua
-- TARGET FILE: assets/DLC/Expansion1/UI/FrontEnd/GameSetup/SelectPlanet.lua
-- ShowHideHandler:      ShowHideHandler(bIsHide)  — registered line 405
-- Confirm:              OnAcceptSelectedPlanet()  — registered line 859 (SelectButton)
-- Navigation:           m_currentFolder.Items[]   — exposed via _acc_planet_folder()
-- SetInputHandler:      none in base file (direct install on show)
--
-- Direct handler + LuaEvents from PreGame (separate VMs). Serial dedup on AccPlanetNav* suppresses stale duplicate listeners.
if CivBEAccess_SelectPlanetAccess then return end
CivBEAccess_SelectPlanetAccess = true

include("CivBEAccess_Shared")
include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
TRACE_LOAD("SelectPlanet")

local g_focus = 1
local g_items = {}
local _accepting = false
-- Cross-VM: PreGameScreen fires LuaEvents.AccPlanetNav* with a serial; duplicates (stale registrations) skip here.
local _planetNavEvtSerialHandled = nil
-- Suppress repeated speaks during initial show + rebuild cycle (LuaEvents fire immediately after ShowHideHandler)
local _suppressSpeak = false

-- Mirrors SelectPlanet.lua (must match game's ICON_INDEX_CUSTOM).
local ICON_INDEX_CUSTOM = 24

local function _rebuildItems()
    local folder = type(_acc_planet_folder) == "function" and _acc_planet_folder()
    g_items = {}
    if not folder or not folder.Items then return end
    for _, v in ipairs(folder.Items) do
        if v.Items == nil or #v.Items > 0 then
            g_items[#g_items+1] = v
        end
    end
    if g_focus > #g_items then g_focus = 1 end
    TRACE("SelectPlanet", "REBUILD", "count=%d", #g_items)
end

local function _labelAt(i)
    local item = g_items[i]
    if not item then return "" end
    local name = item.Name or ""
    name = name:gsub("%s*%[ICON_ARROW_RIGHT%]", ""):gsub("%s*%[ICON_ARROW_LEFT%].*", "back")
    if item.Items and #item.Items > 0 then name = name .. " (folder)" end
    return name
end

local function _speakFocus(force)
    -- Skip during initial show + rebuild cycle to avoid duplication from LuaEvents firing immediately after
    if _suppressSpeak and not force then return end

    if #g_items == 0 then
        Speech.say("No items.", true)
        return
    end
    local item = g_items[g_focus]
    if not item then return end
    local lbl = _labelAt(g_focus)
    local desc = item.Description or ""
    if desc ~= "" then
        Speech.say(lbl .. ". " .. desc, true)
    else
        Speech.say(lbl, true)
    end
    TRACE("SelectPlanet", "FOCUS", "%d/%d %s", g_focus, #g_items, lbl)
end

local function _moveFocus(delta)
    if #g_items == 0 then return false end
    g_focus = ((g_focus - 1 + delta) % #g_items) + 1
    _speakFocus()
    return true
end

local function _activateFocus()
    if _accepting then return end
    local item = g_items[g_focus]
    if not item then return end
    local isFolder = item.Items and #item.Items > 0
    if item.Callback then
        local ok, err = pcall(item.Callback)
        if not ok then
            print("ACCESSIBILITY: ERROR SelectPlanet activate: " .. tostring(err))
            return
        end
    end
    TRACE("SelectPlanet", "ACTIVATE", "folder=%s label=%s", tostring(isFolder), _labelAt(g_focus))
    if isFolder then
        _rebuildItems()
        g_focus = 1
        _speakFocus()
    else
        -- Leaf map: PlanetSelected then OnAcceptSelectedPlanet (fires NextLoadout in vanilla).
        if item.Icon ~= nil and item.Icon[1] ~= ICON_INDEX_CUSTOM and LuaEvents and LuaEvents.PlanetSelected then
            pcall(function() LuaEvents.PlanetSelected(item.Icon) end)
        end
        _accepting = true
        local ok, err = pcall(OnAcceptSelectedPlanet)
        _accepting = false
        if not ok then
            print("ACCESSIBILITY: ERROR SelectPlanet accept: " .. tostring(err))
        else
            TRACE("SelectPlanet", "CONFIRM", "ok")
        end
    end
end

-- Direct input handler installed on SelectPlanet's own ContextPtr
local function _onInput(uiMsg, wParam, lParam)
    if uiMsg ~= KeyEvents.KeyDown then return false end
    TRACE_KEY("SelectPlanet", wParam)

    local nk = KeyNorm(wParam)
    if KeyIsDown(nk) or nk == 40 or (Keys and wParam == Keys.VK_DOWN) then
        _moveFocus(1); return true
    end
    if KeyIsUp(nk) or nk == 38 or (Keys and wParam == Keys.VK_UP) then
        _moveFocus(-1); return true
    end
    if KeyIsEnter(nk) or nk == 13 or (Keys and wParam == Keys.VK_RETURN) then
        _activateFocus(); return true
    end
    if KeyIsEsc(nk) or (Keys and wParam == Keys.VK_ESCAPE) then return false end
    return false
end

-- AccSelectPlanetRebuildNav: called from PreGameAccess when the section is focused.
function AccSelectPlanetRebuildNav()
    if type(_acc_planet_folder) ~= "function" then return end
    _rebuildItems()
    TRACE("SelectPlanet", "REBUILD_NAV", "count=%d", #g_items)
end

-- AccSelectPlanetTryKeyDown: kept for backward compat with CivBEAccess_PreGameAccess.
-- PreGameAccess calls this when keys arrive at the PreGame ContextPtr.
-- The direct handler above also catches keys arriving at SelectPlanet's ContextPtr.
function AccSelectPlanetTryKeyDown(wParam)
    if type(_acc_planet_folder) ~= "function" then return false end
    if #g_items == 0 then _rebuildItems() end

    local nk = KeyNorm(wParam)
    if _accepting
        and (KeyIsEnter(nk) or nk == 13
            or nk == 32
            or (Keys and wParam == Keys.VK_RETURN)
            or (Keys and wParam == Keys.VK_SPACE)) then
        return true
    end

    if KeyIsDown(nk) or nk == 40 or (Keys and wParam == Keys.VK_DOWN) then
        return _moveFocus(1)
    elseif KeyIsUp(nk) or nk == 38 or (Keys and wParam == Keys.VK_UP) then
        return _moveFocus(-1)
    elseif KeyIsEnter(nk) or nk == 13 or (Keys and wParam == Keys.VK_RETURN) then
        _activateFocus(); return true
    elseif nk == 32 or (Keys and wParam == Keys.VK_SPACE) then
        _activateFocus()
        return true
    elseif KeyIsEsc(nk) or (Keys and wParam == Keys.VK_ESCAPE) then
        return false
    end
    return false
end

-- AccSelectPlanetDrainQueuedKeys: stub for compat — no queue in this version.
function AccSelectPlanetDrainQueuedKeys()
    TRACE("SelectPlanet", "DRAIN_STUB", "no queue in direct mode")
end

local function _planetNavDup(serial)
    if serial == nil then return false end
    if serial == _planetNavEvtSerialHandled then return true end
    _planetNavEvtSerialHandled = serial
    return false
end

local function _registerPlanetLuaEvents()
    pcall(function()
        if not LuaEvents or not LuaEvents.AccPlanetNavUp or not LuaEvents.AccPlanetNavUp.Add then
            return
        end
        LuaEvents.AccPlanetNavUp.Add(function(serial)
            if _planetNavDup(serial) then return end
            if #g_items == 0 then _rebuildItems() end
            if #g_items == 0 then return end
            _moveFocus(-1)
        end)
        LuaEvents.AccPlanetNavDown.Add(function(serial)
            if _planetNavDup(serial) then return end
            if #g_items == 0 then _rebuildItems() end
            if #g_items == 0 then return end
            _moveFocus(1)
        end)
        LuaEvents.AccPlanetNavConfirm.Add(function(serial)
            if _planetNavDup(serial) then return end
            if #g_items == 0 then _rebuildItems() end
            _activateFocus()
        end)
        LuaEvents.AccPlanetNavSpace.Add(function(serial)
            if _planetNavDup(serial) then return end
            if #g_items == 0 then _rebuildItems() end
            _activateFocus()
        end)
    end)
end
_registerPlanetLuaEvents()

-- Wrap SelectPlanet's ShowHideHandler
local _origShowHide = ShowHideHandler
function ShowHideHandler(bIsHide)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, bIsHide)
        if not ok then
            print("ACCESSIBILITY: ERROR SelectPlanet ShowHideHandler: " .. tostring(err))
        end
    end
    if bIsHide then
        ContextPtr:SetInputHandler(nil)
        _accepting = false
        _suppressSpeak = false
        TRACE("SelectPlanet", "HIDE", "ok")
    else
        _accepting = false
        _planetNavEvtSerialHandled = nil
        -- Suppress speaks in LuaEvent handlers that fire immediately after this show
        _suppressSpeak = true
        _rebuildItems()
        ContextPtr:SetInputHandler(_onInput)
        TRACE("SelectPlanet", "SHOW", "count=%d first=%s", #g_items, _labelAt(1))
        -- Planet section intro is spoken by CivBEAccess_PreGameAccess._announceSection;
        -- avoid duplicating "Choose Planet…" when this popup opens.
        _speakFocus(true)  -- force=true to override _suppressSpeak for the initial announcement
        -- Reset suppress flag so that LuaEvent-triggered moves will announce normally
        _suppressSpeak = false
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("SelectPlanet", "INIT", "registered")
