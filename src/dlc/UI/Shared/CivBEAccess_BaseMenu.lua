-- CivBEAccess_BaseMenu.lua
-- Core LIFO menu container. Stack-based navigation with focus cursor,
-- item visibility, key dispatch, and lifecycle callbacks.
-- Dependency: CivBEAccess_HandlerStack, Speech module
if CivBEAccess_BaseMenu then return end
CivBEAccess_BaseMenu = {}

include("CivBEAccess_Speech")

local Menu = CivBEAccess_BaseMenu

local _stack = {}
local _lastSpeech = nil
local _focusById = {}

local function _log(msg)
    if Speech and Speech.logDev then Speech.logDev("MENU " .. tostring(msg))
    else print("CivBEAccess dev: MENU " .. tostring(msg)) end
end

local function _speak(text, interrupt, force)
    if not text or text == "" then return end
    if not force and text == _lastSpeech then return end
    _lastSpeech = text
    SpeakAccessible(text, {
        interrupt = interrupt ~= false,
        forceSpeak = force == true,
    })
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

local function _copyOptions(target, opts)
    if not opts then return target end
    target.id = opts.id
    target.description = opts.description
    target.disabled = opts.disabled
    target.disabledReason = opts.disabledReason
    target.meta = opts.meta
    target.onFocus = opts.onFocus
    target.hotkey = opts.hotkey
    target.largeStep = opts.largeStep
    target.step = opts.step
    return target
end

function Menu.item(label, activate, opts)
    return _copyOptions({
        kind = "item",
        label = label,
        activate = activate,
    }, opts)
end

function Menu.slider(label, getValue, setValue, opts)
    return _copyOptions({
        kind = "slider",
        label = label,
        getValue = getValue,
        setValue = setValue,
    }, opts)
end

function Menu.submenu(label, build, opts)
    return _copyOptions({
        kind = "submenu",
        label = label,
        build = build,
    }, opts)
end

function Menu.tabContainer(id, tabs, opts)
    local m = {
        id = id,
        label = (opts and opts.label) or id,
        description = opts and opts.description,
        tabs = tabs or {},
    }
    return m
end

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

local function _isDisabled(item)
    if not item then return true, "No item." end
    if type(item.disabled) == "function" then
        local ok, disabled = pcall(item.disabled)
        if not ok then
            _log("ERROR disabled " .. tostring(item.label) .. ": " .. tostring(disabled))
            return true, "Unavailable."
        end
        if disabled then return true, item.disabledReason or "Unavailable." end
    elseif item.disabled then
        return true, item.disabledReason or "Unavailable."
    end
    return false, nil
end

local function _itemValueText(item)
    if not item or item.kind ~= "slider" or not item.getValue then return "" end
    local ok, value = pcall(item.getValue)
    if not ok then
        _log("ERROR slider value " .. tostring(item.label) .. ": " .. tostring(value))
        return ""
    end
    return ". " .. tostring(value)
end

local function _itemSpeech(item)
    if not item then return "No items." end
    local disabled, reason = _isDisabled(item)
    local label = item.label or "Item"
    if disabled then
        local r = reason or "Unavailable."
        return label .. ". " .. r .. _itemValueText(item)
    end
    return label .. _itemValueText(item)
end

local function _announceFocus(force)
    local frame = _currentFrame()
    if not frame then return false end
    local its = _items(frame)
    if #its == 0 then
        _speak("No items.", true, force)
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
    _speak(_itemSpeech(item), true, force)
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
    if menu.description and menu.description ~= "" and menu.speakDescription == true then
        _speak(menu.description, true, true)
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
    if label then _speak(label, true, true) end
    return true
end

function Menu.back()
    if #_stack <= 0 then return false end
    local frame = _currentFrame()
    _rememberFocus(frame)
    _stack[#_stack] = nil
    if #_stack == 0 then
        _log("close")
        _speak("Menu closed.", true, true)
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
        _speak(_lastSpeech or "No menu.", true, true)
        return true
    end
    local menu = frame.menu
    local helpText = menu and (menu.helpText or menu.help) or ""
    if helpText ~= "" then
        _speak(helpText, true, true)
    end
    return _announceFocus(true)
end

local function _moveFocus(delta)
    local frame = _currentFrame()
    if not frame then return false end
    local its = _items(frame)
    if #its == 0 then
        _speak("No items.", true, true)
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
        _speak("No item.", true, true)
        return true
    end
    local disabled, reason = _isDisabled(item)
    if disabled then
        _playSound("invalid")
        _speak((item.label or "Item") .. ". " .. (reason or "Unavailable."), true, true)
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
    _speak(item.label or "Item", true, true)
    return true
end

local function _adjustSlider(delta)
    local frame = _currentFrame()
    if not frame then return false end
    local item = _currentItem(frame)
    if not item or item.kind ~= "slider" then return false end
    local disabled, reason = _isDisabled(item)
    if disabled then
        _playSound("invalid")
        _speak((item.label or "Slider") .. ". " .. (reason or "Unavailable."), true, true)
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
    _speak(label .. ".", true, true)
    _announceFocus(true)
    return true
end

function Menu.handleKey(wParam, mods)
    if #_stack == 0 then return false end
    mods = mods or {}
    local shift = mods.shift

    if wParam == Keys.VK_UP then return _moveFocus(-1) end
    if wParam == Keys.VK_DOWN then return _moveFocus(1) end
    if wParam == Keys.VK_HOME then return _setFocus(1) end
    if wParam == Keys.VK_END then
        local frame = _currentFrame()
        return _setFocus(#_items(frame))
    end
    if wParam == Keys.VK_RETURN or tonumber(wParam) == 13 then return _activate() end
    if wParam == Keys.VK_ESCAPE then return Menu.back() end
    if wParam == Keys.VK_F1 then return Menu.reread() end
    if wParam == Keys.VK_TAB then
        return _changeTab(shift and -1 or 1) or true
    end
    if wParam == Keys.VK_LEFT then
        if _adjustSlider(shift and -10 or -1) then return true end
        return Menu.back()
    end
    if wParam == Keys.VK_RIGHT then
        if _adjustSlider(shift and 10 or 1) then return true end
        local item = _currentItem(_currentFrame())
        if item and item.kind == "submenu" then return _activate() end
        _speak("No submenu.", true, true)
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
