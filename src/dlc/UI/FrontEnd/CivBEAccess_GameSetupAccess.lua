if CivBEAccess_GameSetupAccess then return end
CivBEAccess_GameSetupAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")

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
    Speech.say(
        "Setup game options. Difficulty " .. diff ..
        ". Speed " .. speed ..
        ". Map size " .. size ..
        ". Enter to accept, Escape to go back.",
        false
    )
end

local _inputHooked = false

local _origShow = OnShowHandler
function OnShowHandler()
    _origShow()
    if not _inputHooked and ContextPtr and ContextPtr.SetInputHandler then
        ContextPtr:SetInputHandler(InputHandler)
        _inputHooked = true
    end
    _announceSettings()
end
ContextPtr:SetShowHandler(OnShowHandler)

-- Add Enter=Accept on top of the existing Escape=Back handler.
local _origInput = InputHandler
function InputHandler(uiMsg, wParam, lParam)
    if uiMsg == KeyEvents.KeyDown and _enterLike(wParam) then
        pcall(OnAccept)
        return true
    end
    return _origInput(uiMsg, wParam, lParam)
end

print("ACCESSIBILITY: GameSetupAccess loaded.")
