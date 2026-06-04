-- CivBEAccess_SelectPlanetAccess.lua
-- TARGET FILE: assets/DLC/Expansion1/UI/FrontEnd/GameSetup/SelectPlanet.lua
-- Enter: select map (Callback + PlanetSelected) OR confirm (OnAcceptSelectedPlanet).
-- When Start is visible and confirm is done, Enter passes through to PreGame for OnStart.
if CivBEAccess_SelectPlanetAccess then return end
CivBEAccess_SelectPlanetAccess = true

include("CivBEAccess_Shared")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_PlanetKeyBridge")
pcall(include, "CivBEAccess_SetupFlowDiag")
pcall(include, "CivBEAccess_SpeechDiag")
TRACE_LOAD("SelectPlanet")

local SCREEN_ID = "SelectPlanet"

ACCBE_PlanetLastKeyHandled = ACCBE_PlanetLastKeyHandled or false

local function _sq(text)
    Speech.announce("overlay_event", { overlayId = "select_planet_access", eventId = "speech_line", payload = { text = text } }, { queued = true, screenId = SCREEN_ID })
end

local function _si(text)
    Speech.announce("overlay_event", { overlayId = "select_planet_access", eventId = "speech_line", payload = { text = text } }, { screenId = SCREEN_ID })
end

local function _snav(text)
    Speech.announce("overlay_event", { overlayId = "select_planet_access", eventId = "speech_line", payload = { text = text } }, { navigation = true, screenId = SCREEN_ID })
end

local g_focus = 1
local g_items = {}
local _accepting = false
local _planetNavEvtSerialHandled = nil
local _planetLuaEventsRegistered = false
local _prepGameStartSerialHandled = nil
local _teardownAfterStartSerialHandled = nil
local _gameStartSwallow = false
local _planetLeafSelected = false
local _planetConfirmed = false
local _suppressSpeak = false
local _lastSelectedFocus = nil
local _panelOpen = false
local _introSeq = 0

local ICON_INDEX_CUSTOM = 24

local function _deferFrames(fn, frameCount)
    local frames = frameCount or 1
    if ContextPtr and ContextPtr.SetUpdate and ContextPtr.ClearUpdate then
        local left = frames
        ContextPtr:SetUpdate(function()
            left = left - 1
            if left > 0 then return end
            ContextPtr:ClearUpdate()
            fn()
        end)
    else
        fn()
    end
end

local function _needsConfirm()
    return (_planetLeafSelected or ACCBE_PlanetSelected == true) and not _planetConfirmed
end

local function _setKeyHandled(v)
    ACCBE_PlanetLastKeyHandled = v == true
end

local function _rebuildItems()
    local folder = type(_acc_planet_folder) == "function" and _acc_planet_folder()
    g_items = {}
    if not folder or not folder.Items then return end
    for _, v in ipairs(folder.Items) do
        if v.Items == nil or #v.Items > 0 then
            g_items[#g_items + 1] = v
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
    if _suppressSpeak and not force then return end
    if #g_items == 0 then
        _si("No items.")
        return
    end
    local item = g_items[g_focus]
    if not item then return end
    local lbl = _labelAt(g_focus)
    local desc = item.Description or ""
    local ok, err = pcall(function()
        if desc ~= "" then
            if #desc > 240 then desc = desc:sub(1, 240) end
            _snav(lbl .. ". " .. desc)
        else
            _snav(lbl)
        end
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR SelectPlanet focus speech: " .. tostring(err))
    end
    TRACE("SelectPlanet", "FOCUS", "%d/%d %s", g_focus, #g_items, lbl)
end

local function _speakIntroOnce()
    _introSeq = _introSeq + 1
    local seq = _introSeq
    _deferFrames(function()
        if seq ~= _introSeq or not _panelOpen then return end
        _sq("Planet. Up and Down to browse maps. Enter to select, Enter again to confirm.")
    end, 1)
end

local function _moveFocus(delta)
    if #g_items == 0 then return false end
    g_focus = ((g_focus - 1 + delta) % #g_items) + 1
    _speakFocus()
    return true
end

local _handlePlanetKey

local _planetHandler = {
    name             = SCREEN_ID,
    capturesAllInput = true,
    passthroughKeys  = { [108] = true, [27] = true },
    releaseUnhandled = false,

    handleKey = function(self, nk, ctrl, shift, alt)
        if _gameStartSwallow then
            CIVBE_TRACE("INPUT", SCREEN_ID, "game_start_swallow vk=" .. tostring(nk))
            return true
        end
        if HandlerStack.isBlocked() then
            CIVBE_TRACE("INPUT", SCREEN_ID, "blocked vk=" .. tostring(nk))
            return false
        end
        if _planetConfirmed and (KeyIsEnter(nk) or KeyIsEsc(nk)) then
            self.releaseUnhandled = true
            return false
        end
        self.releaseUnhandled = false
        CIVBE_TRACE("INPUT", SCREEN_ID, "vk=" .. tostring(nk))
        local consumed = _handlePlanetKey(nk)
        if not consumed and KeyIsEsc(nk) then
            self.releaseUnhandled = true
            return false
        end
        if not consumed and _planetConfirmed and KeyIsEnter(nk) then
            self.releaseUnhandled = true
            return false
        end
        return consumed == true
    end,
}

local function _selectFocusedItem()
    local item = g_items[g_focus]
    if not item then return false end
    local isFolder = item.Items and #item.Items > 0
    local focusAtSelect = g_focus
    local label = _labelAt(g_focus)

    if isFolder then
        HandlerStack.blockNextFrame()
        _deferFrames(function()
            if item.Callback then
                local ok, err = pcall(item.Callback)
                if not ok then
                    print("ACCESSIBILITY: ERROR SelectPlanet folder: " .. tostring(err))
                    return
                end
            end
            _rebuildItems()
            g_focus = 1
            _lastSelectedFocus = nil
            _planetLeafSelected = false
            ACCBE_PlanetSelected = false
            _speakFocus()
            TRACE("SelectPlanet", "FOLDER", _labelAt(g_focus))
        end, 2)
        TRACE("SelectPlanet", "FOLDER_DEFER", label)
        return true
    end

    HandlerStack.blockNextFrame()
    _deferFrames(function()
        if item.Callback then
            local ok, err = pcall(item.Callback)
            if not ok then
                print("ACCESSIBILITY: ERROR SelectPlanet activate: " .. tostring(err))
                return
            end
        end
        if item.Icon ~= nil and item.Icon[1] ~= ICON_INDEX_CUSTOM and LuaEvents and LuaEvents.PlanetSelected then
            pcall(function() LuaEvents.PlanetSelected(item.Icon) end)
        end
    end, 2)
    _lastSelectedFocus = focusAtSelect
    _planetLeafSelected = true
    ACCBE_PlanetSelected = true
    _planetConfirmed = false
    ACCBE_PlanetConfirmed = false
    if CivBEAccess_PlanetKeyBridge and CivBEAccess_PlanetKeyBridge.setPlanetConfirmed then
        pcall(CivBEAccess_PlanetKeyBridge.setPlanetConfirmed, false)
    end
    TRACE("SelectPlanet", "SELECT", "focus=%d label=%s", focusAtSelect, label)
    _si(label .. " selected. Press Enter again to confirm.")
    return true
end

local function _confirmSelection()
    if _accepting then return true end
    if _planetConfirmed then return false end
    if not _planetLeafSelected and ACCBE_PlanetSelected ~= true then
        TRACE("SelectPlanet", "CONFIRM_SKIP", "planet not selected")
        return false
    end
    if _lastSelectedFocus ~= nil and _lastSelectedFocus ~= g_focus then
        return false
    end
    _accepting = true
    _setKeyHandled(true)
    HandlerStack.blockNextFrame()
    _deferFrames(function()
        local ok, err = pcall(OnAcceptSelectedPlanet)
        _accepting = false
        if not ok then
            print("ACCESSIBILITY: ERROR SelectPlanet accept: " .. tostring(err))
            _setKeyHandled(false)
            return
        end
        _planetConfirmed = true
        ACCBE_PlanetConfirmed = true
        if CivBEAccess_PlanetKeyBridge and CivBEAccess_PlanetKeyBridge.setPlanetConfirmed then
            pcall(CivBEAccess_PlanetKeyBridge.setPlanetConfirmed, true)
        end
        _planetLeafSelected = false
        if _planetHandler then
            _planetHandler.releaseUnhandled = true
        end
        ACCBE_PlanetReleaseEnter = true
        pcall(function()
            if LuaEvents and LuaEvents.AccPlanetConfirmed then
                local serial = (ACCBE_PlanetConfirmSerial or 0) + 1
                ACCBE_PlanetConfirmSerial = serial
                LuaEvents.AccPlanetConfirmed(serial)
            end
        end)
        TRACE("SelectPlanet", "CONFIRM", "ok")
        _sq("Planet confirmed. Press Enter to start the game.")
    end, 4)
    return true
end

local function _handleEnter()
    if _accepting then
        _setKeyHandled(true)
        return true
    end
    if #g_items == 0 then _rebuildItems() end
    local item = g_items[g_focus]
    if not item then
        _setKeyHandled(false)
        return false
    end
    local isFolder = item.Items and #item.Items > 0

    if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
        pcall(SetupFlowDiag.recordEnter, {
            screen = SCREEN_ID,
            consumed = true,
            category = "Planet",
            selectionIndex = g_focus,
        })
    end

    if not isFolder and _lastSelectedFocus == g_focus and _needsConfirm() then
        local confirmed = _confirmSelection()
        if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
            pcall(SetupFlowDiag.finishEnter, { selectionChanged = confirmed })
        end
        _setKeyHandled(confirmed)
        return confirmed
    end

    if _planetConfirmed then
        _setKeyHandled(false)
        return false
    end

    local selected = _selectFocusedItem()
    if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
        pcall(SetupFlowDiag.finishEnter, { selectionChanged = selected })
    end
    _setKeyHandled(selected)
    return selected
end

_handlePlanetKey = function(wParam)
    _setKeyHandled(false)
    if type(_acc_planet_folder) ~= "function" then return false end
    if #g_items == 0 then _rebuildItems() end

    local nk = KeyNorm(wParam)

    if _planetConfirmed then
        if KeyIsEnter(nk) then
            _setKeyHandled(false)
            return false
        end
        if KeyIsUp(nk) or KeyIsDown(nk) or nk == 38 or nk == 40
            or (Keys and (wParam == Keys.VK_UP or wParam == Keys.VK_DOWN)) then
            _setKeyHandled(true)
            return true
        end
    end

    if _accepting
        and (KeyIsEnter(nk)
            or nk == 32
            or (Keys and wParam == Keys.VK_SPACE)) then
        _setKeyHandled(true)
        return true
    end

    if KeyIsEnter(nk) and _planetConfirmed then
        _setKeyHandled(false)
        return false
    end

    if KeyIsDown(nk) or nk == 40 or (Keys and wParam == Keys.VK_DOWN) then
        local ok = _moveFocus(1)
        _setKeyHandled(ok)
        return ok
    elseif KeyIsUp(nk) or nk == 38 or (Keys and wParam == Keys.VK_UP) then
        local ok = _moveFocus(-1)
        _setKeyHandled(ok)
        return ok
    elseif KeyIsEnter(nk) then
        return _handleEnter()
    elseif nk == 32 or (Keys and wParam == Keys.VK_SPACE) then
        local ok = _selectFocusedItem()
        _setKeyHandled(ok)
        return ok
    elseif KeyIsEsc(nk) then
        -- Consume Escape so vanilla SelectPlanet does not bubble to quit dialogs.
        _setKeyHandled(true)
        return true
    end
    return false
end

function AccSelectPlanetRebuildNav()
    if type(_acc_planet_folder) ~= "function" then return end
    _rebuildItems()
    TRACE("SelectPlanet", "REBUILD_NAV", "count=%d", #g_items)
end

function AccSelectPlanetTryKeyDown(wParam)
    return _handlePlanetKey(wParam)
end

function AccSelectPlanetDrainQueuedKeys()
    TRACE("SelectPlanet", "DRAIN_STUB", "no queue")
end

local function _planetNavDup(serial)
    if serial == nil then return false end
    if serial == _planetNavEvtSerialHandled then return true end
    _planetNavEvtSerialHandled = serial
    return false
end

local function _prepGameStartDup(serial)
    if serial == nil then
        if _gameStartSwallow then return true end
        return false
    end
    if serial == _prepGameStartSerialHandled then return true end
    _prepGameStartSerialHandled = serial
    return false
end

local function _teardownAfterStartDup(serial)
    if serial == nil then
        if _teardownAfterStartSerialHandled == -1 then return true end
        _teardownAfterStartSerialHandled = -1
        return false
    end
    if serial == _teardownAfterStartSerialHandled then return true end
    _teardownAfterStartSerialHandled = serial
    return false
end

local function _releasePlanetAfterGameStart(serial)
    if _teardownAfterStartDup(serial) then
        TRACE("SelectPlanet", "TEARDOWN", "dedupe serial=%s", tostring(serial))
        return
    end
    _gameStartSwallow = false
    _accepting = true
    _panelOpen = false
    _introSeq = _introSeq + 1
    Speech.clearActiveScreen(SCREEN_ID)
    if ContextPtr and ContextPtr.ClearUpdate then
        pcall(function() ContextPtr:ClearUpdate() end)
    end
    if _planetHandler then
        _planetHandler.capturesAllInput = false
        _planetHandler.releaseUnhandled = true
        _planetHandler = nil
    end
    -- Never pop/uninstall/SetInputHandler here — triple sibling VMs doing that right before
    -- PreGame OnStart() correlated with native PreGameScreen ScrollPanel teardown AVs.
    TRACE("SelectPlanet", "TEARDOWN", "flags_only serial=%s", tostring(serial))
end

local function _registerPlanetLuaEvents()
    if _planetLuaEventsRegistered then return end
    _planetLuaEventsRegistered = true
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
            _handleEnter()
        end)
        LuaEvents.AccPlanetNavSpace.Add(function(serial)
            if _planetNavDup(serial) then return end
            if #g_items == 0 then _rebuildItems() end
            _selectFocusedItem()
        end)
        LuaEvents.AccPlanetConfirmed.Add(function(serial)
            if serial ~= nil and _planetConfirmed then return end
        end)
        LuaEvents.AccPlanetPrepareGameStart.Add(function(serial)
            if _prepGameStartDup(serial) then
                TRACE("SelectPlanet", "PREP_GAME_START", "dedupe serial=%s", tostring(serial))
                return
            end
            _accepting = true
            _gameStartSwallow = true
            if _planetHandler then
                _planetHandler.releaseUnhandled = false
            end
            TRACE("SelectPlanet", "PREP_GAME_START", "swallow_flag serial=%s", tostring(serial))
        end)
        LuaEvents.AccPlanetTeardownAfterStart.Add(function(serial)
            _releasePlanetAfterGameStart(serial)
        end)
        LuaEvents.AccPlanetResetConfirm.Add(function()
            _planetConfirmed = false
            _planetLeafSelected = false
            _lastSelectedFocus = nil
            _accepting = false
            ACCBE_PlanetConfirmed = false
            ACCBE_PlanetLastKeyHandled = false
            ACCBE_PlanetReleaseEnter = false
            if _planetHandler then
                _planetHandler.releaseUnhandled = false
            end
            if CivBEAccess_PlanetKeyBridge and CivBEAccess_PlanetKeyBridge.setPlanetConfirmed then
                pcall(CivBEAccess_PlanetKeyBridge.setPlanetConfirmed, false)
            end
            TRACE("SelectPlanet", "RESET_CONFIRM", "cross_vm")
        end)
    end)
end
_registerPlanetLuaEvents()

local _origInput    = InputHandler   -- base handler, restored on hide so our dispatch isn't left dangling
local _origShowHide = ShowHideHandler
function ShowHideHandler(bIsHide)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, bIsHide)
        if not ok then
            print("ACCESSIBILITY: ERROR SelectPlanet ShowHideHandler: " .. tostring(err))
        end
    end
    if bIsHide then
        _introSeq = _introSeq + 1
        _panelOpen = false
        Speech.clearActiveScreen(SCREEN_ID)
        if ContextPtr and ContextPtr.ClearUpdate then
            pcall(function() ContextPtr:ClearUpdate() end)
        end
        if _planetHandler then
            _planetHandler.capturesAllInput = false
            _planetHandler = nil
        end
        HandlerStack.removeByName(SCREEN_ID)
        _accepting = false
        _suppressSpeak = false
        _lastSelectedFocus = nil
        _planetLeafSelected = false
        if not _planetConfirmed then
            _planetConfirmed = false
            ACCBE_PlanetConfirmed = false
            if CivBEAccess_PlanetKeyBridge and CivBEAccess_PlanetKeyBridge.setPlanetConfirmed then
                pcall(CivBEAccess_PlanetKeyBridge.setPlanetConfirmed, false)
            end
        end
        if _planetHandler then
            _planetHandler.releaseUnhandled = false
            _planetHandler = nil
        end
        _gameStartSwallow = false
        _prepGameStartSerialHandled = nil
        _teardownAfterStartSerialHandled = nil
        ACCBE_PlanetSelected = false
        -- Restore the original ShowHideHandler to prevent stale pointers persisting into next context
        if _origShowHide then
            pcall(function() ContextPtr:SetShowHideHandler(_origShowHide) end)
        end
        TRACE("SelectPlanet", "HIDE", "ok")
    else
        if _panelOpen then
            return
        end
        _panelOpen = true
        _accepting = false
        _planetNavEvtSerialHandled = nil
        _lastSelectedFocus = nil
        _planetLeafSelected = false
        _planetConfirmed = false
        ACCBE_PlanetConfirmed = false
        if CivBEAccess_PlanetKeyBridge and CivBEAccess_PlanetKeyBridge.setPlanetConfirmed then
            pcall(CivBEAccess_PlanetKeyBridge.setPlanetConfirmed, false)
        end
        _planetHandler.releaseUnhandled = false
        _gameStartSwallow = false
        ACCBE_PlanetSelected = false
        Speech.setActiveScreen(SCREEN_ID)
        -- Defer SetInputHandler a few frames so the FrontEnd setup tree is fully
        -- built before we register. A synchronous install here corrupts the
        -- process-wide UIManager input-preprocessor list (-> AddInputPreProcessor
        -- crash when the engine builds the InGame UI). Matches SinglePlayer/MainMenu.
        _deferFrames(function()
            if not _panelOpen then return end
            HandlerStack.install("FrontEnd.SelectPlanet")
            if HandlerStack.active_name() ~= SCREEN_ID then
                HandlerStack.push(_planetHandler)
            end
        end, 3)
        _rebuildItems()
        _suppressSpeak = true
        if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
            if CivBEAccess_SpeechDiag and CivBEAccess_SpeechDiag.install then
                pcall(CivBEAccess_SpeechDiag.install)
            end
            if CivBEAccess_SpeechDiag then
                CivBEAccess_SpeechDiag.setContext(SCREEN_ID, "SelectPlanetAccess", "Planet")
            end
            pcall(SetupFlowDiag.stageReached, SCREEN_ID)
            pcall(SetupFlowDiag.snapshotHandlerStack, "SelectPlanet_show")
        end
        TRACE("SelectPlanet", "SHOW", "count=%d first=%s", #g_items, _labelAt(1))
        _speakIntroOnce()
        _suppressSpeak = false
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("SelectPlanet", "INIT", "HandlerStack+SpeechBus v=8 teardown-after-serial")
