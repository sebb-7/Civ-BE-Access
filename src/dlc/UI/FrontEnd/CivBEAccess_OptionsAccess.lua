-- CivBEAccess_OptionsAccess.lua
-- Keyboard access for the tabbed Options screen.
-- Injected into assets\UI\Options\OptionsMenu.lua.
if CivBEAccess_OptionsAccess then return end
CivBEAccess_OptionsAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Input")
include("CivBEAccess_Keys")
include("CivBEAccess_HandlerStack")

local SCREEN_ID = "Options"
print("CIVBEACCESS_TRACE: [Options] LOAD v=3 speech-tags-coalesce")

local function _si(text)
    Speech.announce("overlay_event", { overlayId = "options_access", eventId = "speech_line", payload = { text = text } }, { screenId = SCREEN_ID })
end

local function _sq(text)
    Speech.announce("overlay_event", { overlayId = "options_access", eventId = "speech_line", payload = { text = text } }, { queued = true, screenId = SCREEN_ID })
end

local function _snav(text)
    Speech.announce("overlay_event", { overlayId = "options_access", eventId = "speech_line", payload = { text = text } }, { navigation = true, screenId = SCREEN_ID })
end

local _AUDIO_STEP = 0.05
local _RANGE_STEP = 0.05
local _MAX_SQUELCH_LEVEL = 5000

local _tabIndex = 1
local _focus = 1
local _tabs = nil

local function _loc(key)
    local ok, value = pcall(Locale.ConvertTextKey, key)
    if ok and value then return value end
    return key
end

local function _boolText(value)
    if value then return "on" end
    return "off"
end

local function _safeGet(label, fn, fallback)
    local ok, value = pcall(fn)
    if ok then return value end
    print("ACCESSIBILITY: ERROR Options read " .. tostring(label) .. ": " .. tostring(value))
    return fallback
end

local function _refresh()
    if UpdateOptionsDisplay then pcall(UpdateOptionsDisplay) end
end

local function _makeCheck(label, getFn, setFn)
    return {
        label = label,
        kind = "check",
        getSpeechText = function(item)
            return item.label .. ": " .. _boolText(_safeGet(item.label, getFn, false)) .. "."
        end,
        speak = function(item)
            _si(item:getSpeechText())
        end,
        activate = function(item)
            local nextValue = not _safeGet(item.label, getFn, false)
            local ok, err = pcall(setFn, nextValue)
            if not ok then
                print("ACCESSIBILITY: ERROR Options set " .. tostring(item.label) .. ": " .. tostring(err))
                return
            end
            _refresh()
            _si(item.label .. ": " .. _boolText(nextValue) .. ".")
        end,
    }
end

local function _makeAction(label, fn)
    return {
        label = label,
        kind = "action",
        getSpeechText = function(item)
            return item.label .. "."
        end,
        speak = function(item)
            _si(item:getSpeechText())
        end,
        activate = function(item)
            local ok, err = pcall(fn)
            if not ok then
                print("ACCESSIBILITY: ERROR Options action " .. tostring(item.label) .. ": " .. tostring(err))
                return
            end
            _refresh()
            _si(item.label .. ".")
        end,
    }
end

local function _makeRange(label, getFn, setFn, minValue, maxValue, step, formatter)
    return {
        label = label,
        kind = "range",
        getSpeechText = function(item)
            local value = _safeGet(item.label, getFn, minValue)
            return item.label .. ": " .. formatter(value) .. "."
        end,
        speak = function(item)
            _si(item:getSpeechText())
        end,
        adjust = function(item, delta)
            local value = _safeGet(item.label, getFn, minValue)
            value = math.max(minValue, math.min(maxValue, value + (delta * step)))
            local ok, err = pcall(setFn, value)
            if not ok then
                print("ACCESSIBILITY: ERROR Options adjust " .. tostring(item.label) .. ": " .. tostring(err))
                return
            end
            _refresh()
            _si(item.label .. ": " .. formatter(value) .. ".")
        end,
    }
end

local function _makeChoice(label, getFn, setFn, values, texts)
    return {
        label = label,
        kind = "choice",
        getSpeechText = function(item)
            local value = _safeGet(item.label, getFn, values[1])
            local text = texts[value] or tostring(value)
            return item.label .. ": " .. text .. "."
        end,
        speak = function(item)
            _si(item:getSpeechText())
        end,
        adjust = function(item, delta)
            local value = _safeGet(item.label, getFn, values[1])
            local index = 1
            for i, candidate in ipairs(values) do
                if candidate == value then index = i end
            end
            index = math.max(1, math.min(#values, index + delta))
            value = values[index]
            local ok, err = pcall(setFn, value)
            if not ok then
                print("ACCESSIBILITY: ERROR Options choice " .. tostring(item.label) .. ": " .. tostring(err))
                return
            end
            _refresh()
            local text = texts[value] or tostring(value)
            _si(item.label .. ": " .. text .. ".")
        end,
    }
end

local function _audioValue(knobName)
    local okID, id = pcall(GetVolumeKnobIDFromName, knobName)
    if not okID or id == nil then return 0 end
    local okValue, value = pcall(GetVolumeKnobValue, id)
    if okValue and value then return value end
    return 0
end

local function _setAudioValue(knobName, value)
    local okID, id = pcall(GetVolumeKnobIDFromName, knobName)
    if okID and id then pcall(SetVolumeKnobValue, id, value) end
end

local function _makeAudio(label, knobName)
    return _makeRange(
        label,
        function() return _audioValue(knobName) end,
        function(value) _setAudioValue(knobName, value) end,
        0,
        1,
        _AUDIO_STEP,
        function(value) return tostring(math.floor((value * 100) + 0.5)) .. " percent" end
    )
end

local function _buildTabs()
    if _tabs then return end

    local graphicsText = {
        [0] = m_GraphicsProfileText and m_GraphicsProfileText[0] or _loc("TXT_KEY_OPSCREEN_SETTINGS_MINIMUM"),
        [1] = m_GraphicsProfileText and m_GraphicsProfileText[1] or _loc("TXT_KEY_OPSCREEN_SETTINGS_LOW"),
        [2] = m_GraphicsProfileText and m_GraphicsProfileText[2] or _loc("TXT_KEY_OPSCREEN_SETTINGS_MEDIUM"),
        [3] = m_GraphicsProfileText and m_GraphicsProfileText[3] or _loc("TXT_KEY_OPSCREEN_SETTINGS_HIGH"),
        [4] = m_GraphicsProfileText and m_GraphicsProfileText[4] or _loc("TXT_KEY_OPSCREEN_SETTINGS_ULTRA"),
        [5] = m_GraphicsProfileText and m_GraphicsProfileText[5] or _loc("TXT_KEY_OPSCREEN_SETTINGS_CUSTOM"),
    }

    local bindMouseText = {
        [0] = m_BindMouseText and m_BindMouseText[0] or _loc("TXT_KEY_NEVER"),
        [1] = m_BindMouseText and m_BindMouseText[1] or _loc("TXT_KEY_FULLSCREEN_ONLY"),
        [2] = m_BindMouseText and m_BindMouseText[2] or _loc("TXT_KEY_ALWAYS"),
    }

    _tabs = {
        {
            name = _loc("TXT_KEY_GAME_OPTIONS"),
            index = 1,
            items = {
                _makeCheck(_loc("TXT_KEY_OPSCREEN_AUTO_WORKERS_DONT_REPLACE"), OptionsManager.IsAutoWorkersDontReplace_Cached, OnAutoWorkersDontReplaceCheckbox),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_AUTO_WORKERS_DONT_REMOVE_FEATURES"), OptionsManager.IsAutoWorkersDontRemoveFeatures_Cached, OnAutoWorkersDontRemoveFeaturesCheckbox),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_NO_REWARD_POPUPS"), OptionsManager.IsNoRewardPopups_Cached, OnNoRewardPopupsCheckbox),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_NO_TILE_RECOMMENDATIONS"), OptionsManager.IsNoTileRecommendations_Cached, OnNoTileRecommendationsCheckbox),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_CIVILIAN_YIELDS"), OptionsManager.IsCivilianYields_Cached, OnCivilianYieldsCheckbox),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_QUICK_SELECTION_ADVANCE"), OptionsManager.GetQuickSelectionAdvanceEnabled_Cached, OnQuickSelectionAdvCheckbox),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_DISABLE_PLANETFALL_FX"), OptionsManager.GetPlanetfallFXDisabled_Cached, OnDisablePlanetfallFXCheckbox),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_HIDE_ADVISOR_INTRO"), OptionsManager.GetHideAdvisorIntro_Cached, OnHideAdvisorIntroCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_SPLAYER_AUTO_END_TURN"), OptionsManager.GetSinglePlayerAutoEndTurnEnabled_Cached, OnSinglePlayerAutoEndTurnCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_SPLAYER_QUICK_COMBAT"), OptionsManager.GetSinglePlayerQuickCombatEnabled_Cached, OnSinglePlayerQuickCombatCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_SPLAYER_QUICK_MOVEMENT"), OptionsManager.GetSinglePlayerQuickMovementEnabled_Cached, OnSinglePlayerQuickMovementCheck),
                _makeAction(_loc("TXT_KEY_OPSCREEN_RESET_TUTORIAL"), OnResetTutorial),
            },
        },
        {
            name = _loc("TXT_KEY_INTERFACE_OPTIONS"),
            index = 2,
            items = {
                _makeCheck(_loc("TXT_KEY_OPSCREEN_DYNAMIC_CAMERA_ZOOM"), OptionsManager.GetStraightZoom_Cached, OnZoomCheck),
                _makeCheck(_loc("TXT_KEY_AUTO_UNIT_CYCLE"), OptionsManager.GetAutoUnitCycle_Cached, OnAutoUnitCycleCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_SCORE_LIST"), OptionsManager.GetScoreList_Cached, OnScoreListCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_MP_SCORE_LIST"), OptionsManager.GetMPScoreList_Cached, OnMPScoreListCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_ENABLE_MAP_INERTIA"), OptionsManager.GetEnableMapInertia_Cached, OnEnableMapInertia),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_ENABLE_MINIMAP_TRANSPARENCY"), OptionsManager.GetEnableTransparentMinimap_Cached, OnEnableTransparentMinimap),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_SKIP_INTRO_VIDEO"), OptionsManager.GetSkipIntroVideo_Cached, OnSkipIntroVideo),
                _makeChoice(_loc("TXT_KEY_BIND_MOUSE"), OptionsManager.GetBindMouseMode_Cached, OnBindMousePull, { 0, 1, 2 }, bindMouseText),
                _makeRange(_loc("TXT_KEY_DRAG_SPEED"), OptionsManager.GetDragSpeed_Cached, OptionsManager.SetDragSpeed_Cached, 0, 2, _RANGE_STEP, function(value) return string.format("%.1f", value) end),
                _makeRange(_loc("TXT_KEY_OPSCREEN_TOOLTIP_1_TIMER_LENGTH"), OptionsManager.GetTooltip1Seconds_Cached, OptionsManager.SetTooltip1Seconds_Cached, 0, 5000, 100, function(value) return tostring(math.floor(value / 100) / 10) .. " seconds" end),
            },
        },
        {
            name = _loc("TXT_KEY_VIDEO_OPTIONS"),
            index = 3,
            items = {
                _makeChoice(_loc("TXT_KEY_OPSCREEN_GRAPHICS_QUALITY"), OptionsManager.GetGraphicsProfile_Cached, OnGraphicsProfilePull, { 0, 1, 2, 3, 4, 5 }, graphicsText),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_FULLSCREEN"), OptionsManager.GetFullscreen_Cached, OnFullscreen),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_VSYNC"), OptionsManager.GetVSync_Cached, OnVSync),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_THREADED_RENDERING"), OptionsManager.GetThreadedRendering_Cached, OnThreadedRendering),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_FADE_SHADOWS"), OptionsManager.GetFadeShadows_Cached, OnFadeShadows),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_UI_BLUR"), OptionsManager.GetUIBlur_Cached, OnUIBlur),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_MAP_BLUR"), OptionsManager.GetMapBlur_Cached, OnMapBlur),
            },
        },
        {
            name = _loc("TXT_KEY_AUDIO_OPTIONS"),
            index = 4,
            items = {
                _makeAudio(_loc("TXT_KEY_OPSCREEN_MUSIC"), "USER_VOLUME_MUSIC"),
                _makeAudio(_loc("TXT_KEY_OPSCREEN_SOUND_EFFECTS"), "USER_VOLUME_SFX"),
                _makeAudio(_loc("TXT_KEY_OPSCREEN_SPEECH"), "USER_VOLUME_SPEECH"),
                _makeAudio(_loc("TXT_KEY_OPSCREEN_AMBIENCE"), "USER_VOLUME_AMBIENCE"),
                _makeAudio(_loc("TXT_KEY_OPSCREEN_VOICE_CHAT"), "USER_VOLUME_VOICECHAT"),
            },
        },
        {
            name = _loc("TXT_KEY_MULTIPLAYER_OPTIONS"),
            index = 5,
            items = {
                _makeCheck(_loc("TXT_KEY_OPSCREEN_MULTIPLAYER_AUTO_END_TURN"), OptionsManager.GetMultiplayerAutoEndTurnEnabled_Cached, OnMultiplayerAutoEndTurnCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_MULTIPLAYER_QUICK_COMBAT"), OptionsManager.GetMultiplayerQuickCombatEnabled_Cached, OnMultiplayerQuickCombatCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_MULTIPLAYER_QUICK_MOVEMENT"), OptionsManager.GetMultiplayerQuickMovementEnabled_Cached, OnMultiplayerQuickMovementCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_TURN_NOTIFY_STEAM_INVITE"), OptionsManager.GetTurnNotifySteamInvite_Cached, OnTurnNotifySteamInviteCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_TURN_NOTIFY_EMAIL"), OptionsManager.GetTurnNotifyEmail_Cached, OnTurnNotifyEmailCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_TURN_NOTIFY_SMTP_TLS"), OptionsManager.GetTurnNotifySmtpTLS_Cached, OnTurnNotifySmtpTLSCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_VOICECHAT_ENABLED"), OptionsManager.GetVoiceChat_Cached, OnVoiceChatEnabledCheck),
                _makeCheck(_loc("TXT_KEY_OPSCREEN_VOICECHAT_PUSH_TO_TALK"), OptionsManager.GetVoiceChatPushToTalk_Cached, OnPushToTalkCheck),
                _makeRange(_loc("TXT_KEY_OPSCREEN_VOICECHAT_SQUELCH_SLIDER"), OptionsManager.GetVoiceChatSquelch_Cached, OptionsManager.SetVoiceChatSquelch_Cached, 0, _MAX_SQUELCH_LEVEL, 250, function(value) return tostring(math.floor((value / _MAX_SQUELCH_LEVEL) * 100 + 0.5)) .. " percent" end),
            },
        },
    }
end

local function _currentItems()
    _buildTabs()
    return _tabs[_tabIndex].items
end

local function _currentItem()
    local items = _currentItems()
    if #items == 0 then return nil end
    if _focus < 1 then _focus = 1 end
    if _focus > #items then _focus = #items end
    return items[_focus]
end

local function _itemSpeechText(item)
    if item and item.getSpeechText then
        return item:getSpeechText()
    end
    if item and item.label then
        return item.label .. "."
    end
    return ""
end

local function _speakFocus(mode)
    local item = _currentItem()
    if not item then return end
    local text = _itemSpeechText(item)
    if text == "" then return end
    if mode == "queued" then
        _sq(text)
    elseif mode == "nav" then
        _snav(text)
    else
        _si(text)
    end
end

local function _selectTab(delta)
    _buildTabs()
    _tabIndex = ((_tabIndex - 1 + delta) % #_tabs) + 1
    _focus = 1
    pcall(OnCategory, _tabs[_tabIndex].index)
    _si(_tabs[_tabIndex].name .. ".")
    _speakFocus("queued")
end

local function _announceScreen()
    _buildTabs()
    _tabIndex = 1
    _focus = 1
    pcall(OnCategory, _tabs[_tabIndex].index)
    _si("Options.")
    _sq(_tabs[_tabIndex].name .. ".")
    _speakFocus("queued")
end

local function _moveFocus(delta)
    local items = _currentItems()
    if #items == 0 then return end
    _focus = ((_focus - 1 + delta) % #items) + 1
    _speakFocus("nav")
end

local function _activate()
    local item = _currentItem()
    if item and item.activate then item.activate(item) end
end

local function _adjust(delta)
    local item = _currentItem()
    if item and item.adjust then
        item.adjust(item, delta)
    else
        _activate()
    end
end

local function _isTab(nk)
    return nk == VK_TAB or (Keys and nk == Keys.VK_TAB)
end

local function _isEsc(nk)
    return KeyIsEsc(nk) or (Keys and nk == Keys.VK_ESCAPE)
end

local function _closeOptions()
    if type(OnCancel) == "function" then
        local ok, err = pcall(OnCancel)
        if ok then return true end
        print("ACCESSIBILITY: ERROR Options OnCancel: " .. tostring(err))
    end
    if type(OnBack) == "function" then
        local ok, err = pcall(OnBack)
        if ok then return true end
        print("ACCESSIBILITY: ERROR Options OnBack: " .. tostring(err))
    end
    return false
end

local _origInput = InputHandler

local function _accessKeyDown(nk, ctrl, shift, alt)
    if _isTab(nk) then
        if shift then _selectTab(-1) else _selectTab(1) end
        return true
    elseif KeyIsUp(nk) then
        _moveFocus(-1)
        return true
    elseif KeyIsDown(nk) then
        _moveFocus(1)
        return true
    elseif KeyIsLeft(nk) then
        _adjust(-1)
        return true
    elseif KeyIsRight(nk) then
        _adjust(1)
        return true
    elseif KeyIsEnter(nk) then
        _activate()
        return true
    elseif _isEsc(nk) then
        _closeOptions()
        return true
    end
    return false
end

local _optionsHandler = {
    name             = SCREEN_ID,
    capturesAllInput = false,
    handleKey = function(self, nk, ctrl, shift, alt)
        if HandlerStack.isBlocked() then
            return false
        end
        local consumed = _accessKeyDown(nk, ctrl, shift, alt)
        if consumed then return true end
        if _origInput then
            local ok, ret = pcall(_origInput, KeyEvents.KeyDown, nk, 0)
            if ok and ret == true then return true end
        end
        return false
    end,
}

local _origShowHide = ShowHideHandler
function ShowHideHandler(bIsHide, bIsInit)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, bIsHide, bIsInit)
        if not ok then
            print("ACCESSIBILITY: ERROR Options ShowHideHandler: " .. tostring(err))
        end
    end
    if not bIsInit and not bIsHide then
        Speech.silenceAll()
        Speech.setActiveScreen(SCREEN_ID)
        HandlerStack.install("FrontEnd.Options")
        if HandlerStack.active_name() ~= SCREEN_ID then
            HandlerStack.push(_optionsHandler)
        end
        _announceScreen()
    elseif not bIsInit and bIsHide then
        Speech.clearActiveScreen(SCREEN_ID)
        Speech.silenceAll()
        HandlerStack.pop(SCREEN_ID)
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
