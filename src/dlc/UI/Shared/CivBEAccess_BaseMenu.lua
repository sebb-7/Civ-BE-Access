-- CivBEAccess_BaseMenu.lua
-- Core LIFO menu container. Stack-based navigation with focus cursor,
-- item visibility, key dispatch, and lifecycle callbacks.
--
-- Dependencies: CivBEAccess_BaseMenuItems, CivBEAccess_HandlerStack, Speech module
-- Exports: BaseMenu.create(name) → table with push/pop/addItem/move/handleKey methods
--
-- Usage:
--   local menu = BaseMenu.create("myMenu")
--   menu:push()
--   menu:addItem({ label = "Option 1", on_click = function() ... end })
--   menu:addItem({ label = "Option 2", on_click = function() ... end })
if CivBEAccess_BaseMenu then return end
CivBEAccess_BaseMenu = {}

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_BaseMenuItems")
local Items = CivBEAccess_BaseMenuItems

local Menu = CivBEAccess_BaseMenu

local _stack = {}
local _lastSpeech = nil
local _focusById = {}

local function _log(msg)
    if Speech and Speech.logDev then Speech.logDev("MENU " .. tostring(msg))
    else print("CivBEAccess dev: MENU " .. tostring(msg)) end
end

local function _speakKind(kind, data, interrupt, force)
    if not Speech or not Speech.render or not Speech.announce then return end
    local line = Speech.render(kind, data or {})
    if not line or line == "" then return end
    if not force and line == _lastSpeech then return end
    _lastSpeech = line
    Speech.announce(kind, data or {}, { interrupt = interrupt ~= false })
end

local function _playSound(kind)
    local sound = nil
    if kind == "submenu" then
        sound = "AS2D_INTERFACE_MENU_SELECT"
    elseif kind == "confirm" then
        sound = "AS2D_INTERFACE_BUTTON_CLICK"
    elseif kind == "invalid" then
        sound = "AS2D_INTERFACE_CANCEL"
    elseif kind == "target" then
        sound = "AS2D_INTERFACE_POPUP"
    end
    if not sound or not Events or not Events.AudioPlay2DSound then return end
    local ok, err = pcall(function() Events.AudioPlay2DSound(sound) end)
    if not ok then _log("ERROR sound " .. tostring(kind) .. ": " .. tostring(err)) end
end

-- Item factories are exported from CivBEAccess_BaseMenuItems
-- Re-export them on the Menu object for backward compatibility
Menu.item = Items.button
Menu.slider = Items.slider
Menu.submenu = Items.submenu
Menu.tabContainer = Items.tabContainer

local function _frameId(frame)
    if not frame then return nil end
    local menu = frame.menu
    return menu and (menu.id or menu.label or frame.name) or frame.name
end

local function _getTab(frame)
    local menu = frame.menu
    if not menu or not menu.tabs then return nil end
    if frame.tabIndex < 1 then frame.tabIndex = 1 end
    if frame.tabIndex > #menu.tabs then frame.tabIndex = #menu.tabs end
    return menu.tabs[frame.tabIndex]
end

local function _items(frame)
    if not frame then return {} end
    if frame.items then return frame.items end
    local menu = frame.menu
    local source = menu
    local tab = _getTab(frame)
    if tab then source = tab end
    local ok, result = pcall(function()
        if source.build then return source.build() end
        return source.items or {}
    end)
    if not ok then
        _log("ERROR build " .. tostring(_frameId(frame)) .. ": " .. tostring(result))
        frame.items = {}
    else
        frame.items = result or {}
    end
    return frame.items
end

local function _currentFrame()
    return _stack[#_stack]
end

local function _currentItem(frame)
    local its = _items(frame)
    return its[frame.focus]
end


local function _announceFocus(force)
    local frame = _currentFrame()
    if not frame then return false end
    local its = _items(frame)
    if #its == 0 then
        _speakKind("menu_no_items", {}, true, force)
        return true
    end
    if frame.focus < 1 then frame.focus = 1 end
    if frame.focus > #its then frame.focus = #its end
    local item = its[frame.focus]
    if item and item.onFocus then
        local ok, err = pcall(item.onFocus, item)
        if not ok then
            _log("ERROR onFocus " .. tostring(item.label) .. ": " .. tostring(err))
        end
    end
    _log("focus " .. tostring(_frameId(frame)) .. " " .. tostring(frame.focus))
    _speakKind("menu_item", Items.focusSpeechData(item), true, force)
    return true
end

local function _rememberFocus(frame)
    local id = _frameId(frame)
    if id then _focusById[id] = frame.focus end
end

local function _push(menu, name)
    local id = menu.id or name or menu.label or "menu"
    local frame = {
        menu = menu,
        name = name or id,
        focus = _focusById[id] or 1,
        tabIndex = menu.tabIndex or 1,
        items = nil,
    }
    _stack[#_stack + 1] = frame
    _log("push " .. tostring(id))
    if menu.speakDescription == true then
        if menu.descriptionKey then
            _speakKind("menu_description", { descriptionKey = menu.descriptionKey }, true, true)
        elseif menu.description and menu.description ~= "" then
            _speakKind("menu_description", { description = menu.description }, true, true)
        end
    end
    _announceFocus(true)
end

function Menu.open(menu, name)
    if not menu then return false end
    if CivBEAccess_Targeting and CivBEAccess_Targeting.dismissQuiet then
        CivBEAccess_Targeting.dismissQuiet()
    end
    _focusById = {}
    _stack = {}
    _lastSpeech = nil
    _push(menu, name)
    return true
end

function Menu.dismissWithoutSpeech()
    for i = #_stack, 1, -1 do
        local frame = _stack[i]
        if frame and frame.menu and frame.menu.onClose then
            local ok, err = pcall(frame.menu.onClose)
            if not ok then
                _log("ERROR dismiss onClose " .. tostring(_frameId(frame)) .. ": " .. tostring(err))
            end
        end
        _rememberFocus(frame)
    end
    _stack = {}
    _lastSpeech = nil
    _log("dismissQuiet")
    return true
end

function Menu.push(menu, name)
    if not menu then return false end
    _push(menu, name)
    return true
end

function Menu.close(label)
    local frame = _currentFrame()
    if frame then
        _rememberFocus(frame)
        if frame.menu and frame.menu.onClose then
            local ok, err = pcall(frame.menu.onClose)
            if not ok then
                _log("ERROR Menu onClose " .. tostring(_frameId(frame)) .. ": " .. tostring(err))
            end
        end
    end
    _stack = {}
    _lastSpeech = nil
    _log("close")
    if label then _speakKind("menu_closed", { label = label }, true, true) end
    return true
end

function Menu.back()
    if #_stack <= 0 then return false end
    local frame = _currentFrame()
    _rememberFocus(frame)
    _stack[#_stack] = nil
    if #_stack == 0 then
        _log("close")
        _speakKind("menu_closed", {}, true, true)
        return true
    end
    _log("back " .. tostring(_frameId(_currentFrame())))
    _playSound("submenu")
    _announceFocus(true)
    return true
end

function Menu.isOpen()
    return #_stack > 0
end

function Menu.rebuild()
    local frame = _currentFrame()
    if not frame then return false end
    frame.items = nil
    return _announceFocus(true)
end

function Menu.reread()
    local frame = _currentFrame()
    if not frame then
        if _lastSpeech then _speakKind("menu_repeat", { line = _lastSpeech }, true, true)
        else _speakKind("menu_no_items", {}, true, true) end
        return true
    end
    local menu = frame.menu
    if menu and menu.helpTextKey then
        _speakKind(menu.helpTextKey, {}, true, true)
    elseif menu and menu.helpText and menu.helpText ~= "" then
        _speakKind("menu_help", { helpText = menu.helpText }, true, true)
    end
    return _announceFocus(true)
end

local function _moveFocus(delta)
    local frame = _currentFrame()
    if not frame then return false end
    local its = _items(frame)
    if #its == 0 then
        _speakKind("menu_no_items", {}, true, true)
        return true
    end
    local nextFocus = frame.focus + delta
    if nextFocus < 1 then
        frame.focus = 1
        _log("focus clamp first")
        return _announceFocus(false)
    elseif nextFocus > #its then
        frame.focus = #its
        _log("focus clamp last")
        return _announceFocus(false)
    end
    frame.focus = nextFocus
    return _announceFocus(false)
end

local function _setFocus(index)
    local frame = _currentFrame()
    if not frame then return false end
    local its = _items(frame)
    if #its == 0 then return true end
    if index < 1 then index = 1 end
    if index > #its then index = #its end
    frame.focus = index
    return _announceFocus(true)
end

function Menu.selectIndex(index)
    return _setFocus(index)
end

local function _activate()
    local frame = _currentFrame()
    if not frame then return false end
    local item = _currentItem(frame)
    if not item then
        _speakKind("menu_no_item", {}, true, true)
        return true
    end
    local disabled, reason = Items.isDisabled(item)
    if disabled then
        _playSound("invalid")
        _speakKind("menu_item", Items.focusSpeechData(item), true, true)
        return true
    end
    if item.kind == "submenu" then
        _playSound("submenu")
        local ok, submenu = pcall(function()
            return {
                id = item.id or item.label,
                label = item.label,
                description = item.description,
                build = item.build,
                meta = item.meta,
            }
        end)
        if not ok then
            _log("ERROR submenu " .. tostring(item.label) .. ": " .. tostring(submenu))
            return true
        end
        Menu.push(submenu, item.label)
        return true
    end
    if item.activate then
        _playSound("confirm")
        local ok, result = pcall(item.activate, item)
        if not ok then
            _log("ERROR activate " .. tostring(item.label) .. ": " .. tostring(result))
        elseif result == false then
            _playSound("invalid")
        end
        return true
    end
    _speakKind("menu_item", Items.focusSpeechData(item), true, true)
    return true
end

local function _adjustSlider(delta)
    local frame = _currentFrame()
    if not frame then return false end
    local item = _currentItem(frame)
    if not item or item.kind ~= "slider" then return false end
    local disabled, reason = Items.isDisabled(item)
    if disabled then
        _playSound("invalid")
        _speakKind("menu_item", Items.focusSpeechData(item), true, true)
        return true
    end
    if item.setValue then
        local ok, err = pcall(item.setValue, delta, item)
        if not ok then
            _log("ERROR Menu slider set " .. tostring(item.label) .. ": " .. tostring(err))
        end
    end
    return _announceFocus(true)
end

local function _changeTab(delta)
    local frame = _currentFrame()
    if not frame or not frame.menu or not frame.menu.tabs or #frame.menu.tabs == 0 then
        return false
    end
    frame.tabIndex = ((frame.tabIndex - 1 + delta) % #frame.menu.tabs) + 1
    frame.items = nil
    frame.focus = 1
    local tab = _getTab(frame)
    local label = (tab and tab.label) or "Tab"
    _log("tab " .. tostring(_frameId(frame)) .. " " .. tostring(frame.tabIndex))
    _speakKind("menu_tab", { label = label, labelKey = tab and tab.labelKey }, true, true)
    _announceFocus(true)
    return true
end

function Menu.handleKey(wParam, mods)
    if #_stack == 0 then return false end
    mods = mods or {}
    local shift = mods.shift
    -- All key checks route through KeyIs* predicates from CivBEAccess_Keys.lua.
    -- Windows VK constants (Keys.VK_UP=38, VK_DOWN=40, VK_HOME=36, etc.) do NOT
    -- match CivBE's empirical delivery codes (Up=84, Down=86, Home=78, …), which
    -- is why every nav key here was silently dead before. Same bug class as the
    -- ScannerHandler fix on 2026-06-03.
    local nk = tonumber(wParam) or wParam

    -- Dual-test: accept both CivBE empirical codes (preferred, via KeyIs*) AND
    -- legacy Windows VK codes (via Keys.VK_*). Some keyboards/builds deliver one
    -- or the other; matching both keeps the menu working across them. Same
    -- dual-test pattern CLAUDE.md mandates for Alt+letter unit shortcuts.
    if KeyIsUp(nk)   or nk == Keys.VK_UP    then return _moveFocus(-1) end
    if KeyIsDown(nk) or nk == Keys.VK_DOWN  then return _moveFocus(1)  end
    if KeyIsHome(nk) or nk == Keys.VK_HOME  then return _setFocus(1)   end
    if KeyIsEnd(nk)  or nk == Keys.VK_END   then
        local frame = _currentFrame()
        return _setFocus(#_items(frame))
    end
    if KeyIsEnter(nk) then return _activate() end
    if KeyIsEsc(nk)   then return Menu.back() end
    -- F1: empirical code 53, Windows VK_F1 = 112.
    if nk == 53 or nk == Keys.VK_F1 then return Menu.reread() end
    -- Tab: empirical code 101, Windows VK_TAB = 9.
    if nk == 101 or nk == Keys.VK_TAB then
        return _changeTab(shift and -1 or 1) or true
    end
    if KeyIsLeft(nk) or nk == Keys.VK_LEFT then
        if _adjustSlider(shift and -10 or -1) then return true end
        return Menu.back()
    end
    if KeyIsRight(nk) or nk == Keys.VK_RIGHT then
        if _adjustSlider(shift and 10 or 1) then return true end
        local item = _currentItem(_currentFrame())
        if item and item.kind == "submenu" then return _activate() end
        _speakKind("menu_no_submenu", {}, true, true)
        return true
    end
    return false
end

function Menu.playSound(kind)
    _playSound(kind)
end

function Menu.lastSpeech()
    return _lastSpeech
end

print("CivBEAccess dev: Shared menu framework loaded.")
