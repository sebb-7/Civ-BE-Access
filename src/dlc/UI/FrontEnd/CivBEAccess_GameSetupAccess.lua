if CivBEAccess_GameSetupAccess then return end
CivBEAccess_GameSetupAccess = true

include("CivBEAccess_AccessibilityTextService")
include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_Shared")
pcall(include, "CivBEAccess_SetupFlowDiag")
pcall(include, "CivBEAccess_SpeechDiag")

TRACE_LOAD("GameSetup")

-- GameSetupScreen uses OnShowHandler + SetShowHandler, not ShowHideHandler + SetShowHideHandler
local function _enterLike(wParam)
    if Keys then
        if wParam == Keys.VK_RETURN then return true end
        if Keys.RETURN ~= nil and wParam == Keys.RETURN then return true end
        if Keys.ENTER ~= nil and wParam == Keys.ENTER then return true end
    end
    local n = tonumber(wParam)
    if n == nil then return false end
    if n == 13 then return true end
    -- vk 102 is VK_NUMPAD6 — hex East in WorldView — do not alias to Enter here.
    return KeyIsEnter(n)
end

-- Read setup labels from PreGame/GameInfo — never ForgeUI GetText/GetButton (native AV).
local function _loc(key)
    if not key or key == "" then return "" end
    local ok, s = pcall(Locale.ConvertTextKey, key)
    return (ok and s) or tostring(key)
end

local function _announceSettings()
    local diff, speed, size = "Unknown", "Unknown", "Unknown"
    pcall(function()
        local info = GameInfo.HandicapInfos[PreGame.GetHandicap(0)]
        if info and info.Description then
            diff = _loc(info.Description)
        end
    end)
    pcall(function()
        local info = GameInfo.GameSpeeds[PreGame.GetGameSpeed()]
        if info and info.Description then
            speed = _loc(info.Description)
        end
    end)
    pcall(function()
        if PreGame.IsRandomWorldSize() then
            size = _loc("TXT_KEY_RANDOM_MAP_SIZE")
        else
            local info = GameInfo.Worlds[PreGame.GetWorldSize()]
            if info and info.Description then
                size = _loc(info.Description)
            end
        end
    end)

    -- Reset deduplication when screen shows, so announcement always plays on first show
    pcall(function() AccessibilityTextService.resetDedupe() end)

    Speech.speakInterrupt(
        "Setup game options. Difficulty " .. diff ..
        ". Speed " .. speed ..
        ". Map size " .. size ..
        ". Enter to accept, Escape to go back."
    )
    if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
        if CivBEAccess_SpeechDiag then CivBEAccess_SpeechDiag.setContext("GameSetup", "GameSetupAccess", nil) end
        pcall(SetupFlowDiag.stageReached, "GameSetup")
        pcall(SetupFlowDiag.recordTransition, {
            screen = "GameSetup",
            currentCategory = "Difficulty",
            speechEmitted = "Setup game options",
            transitionCompleted = true,
        })
    end
end

local _accepting = false
local _inputInstalled = false
local _origShow = OnShowHandler  -- CRITICAL: Use OnShowHandler, not ShowHideHandler
local _origInput = InputHandler

local function _installInputOnce()
    if _inputInstalled then return end
    _inputInstalled = true
    ContextPtr:SetInputHandler(InputHandler)
end

function OnShowHandler()
    -- Call original handler if it exists
    if _origShow then pcall(_origShow) end

    _accepting = false
    TRACE("GameSetup", "SHOW")
    -- Never SetInputHandler at module load — hotload during boot races ForgeUI (GetText AV).
    if ContextPtr and ContextPtr.SetUpdate and ContextPtr.ClearUpdate then
        ContextPtr:SetUpdate(function()
            ContextPtr:ClearUpdate()
            _installInputOnce()
            pcall(_announceSettings)
        end)
    else
        _installInputOnce()
        pcall(_announceSettings)
    end
end
ContextPtr:SetShowHandler(OnShowHandler)  -- CRITICAL: Use SetShowHandler, not SetShowHideHandler

-- Add Enter=Accept on top of the existing Escape=Back handler.
function InputHandler(uiMsg, wParam, lParam)
    if uiMsg == KeyEvents.KeyDown then
        TRACE_KEY("GameSetup", wParam)

        if _enterLike(wParam) then
            if _accepting then return true end
            if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
                pcall(SetupFlowDiag.recordEnter, {
                    screen = "GameSetup",
                    consumed = true,
                    category = "Difficulty",
                    selectionChanged = false,
                    handlerChanged = false,
                    speechAck = false,
                })
            end
            _accepting = true
            local ok, err = pcall(OnAccept)
            _accepting = false
            if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
                pcall(SetupFlowDiag.finishEnter, { recovered = ok })
            end
            if not ok then
                TRACE("GameSetup", "ACCEPT_ERROR", tostring(err))
            else
                TRACE("GameSetup", "ACCEPT_OK")
            end
            return true
        end
    end

    if _origInput then return _origInput(uiMsg, wParam, lParam) end
    return false
end

print("CIVBEACCESS_TRACE: [GameSetup] LOAD ok (input deferred to show)")
