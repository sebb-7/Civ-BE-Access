-- CivBEAccess_AdvancedSetupAccess.lua
-- Keyboard access for the Advanced Setup (game options) screen.
-- Injected into assets\DLC\Expansion1\UI\FrontEnd\GameSetup\AdvancedSetup.lua.
--
-- Controls:
--   Up/Down  -- cycle through a read-out of the key settings
--   Enter    -- start the game (same as the Start button)
--   Escape   -- go back (same as the Back button)
if CivBEAccess_AdvancedSetupAccess then return end
CivBEAccess_AdvancedSetupAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Input")
include("CivBEAccess_Keys")
pcall(include, "CivBEAccess_SetupFlowDiag")
pcall(include, "CivBEAccess_SpeechDiag")

local function _enterLike(wParam)
    local n = tonumber(wParam)
    if n == nil then return false end
    return KeyIsEnter(n)
end

-- ── Settings read-out list ────────────────────────────────────────────────────
-- Up/Down cycles through these so the user can hear each setting individually.

local _readouts = {
    {
        label = "Difficulty",
        read  = function()
            local ok, info = pcall(function()
                return GameInfo.HandicapInfos[PreGame.GetHandicap(0)]
            end)
            if ok and info then return Locale.ConvertTextKey(info.Description) end
            return "Unknown"
        end,
    },
    {
        label = "Game Speed",
        read  = function()
            local ok, info = pcall(function()
                return GameInfo.GameSpeeds[PreGame.GetGameSpeed()]
            end)
            if ok and info then return Locale.ConvertTextKey(info.Description) end
            return "Unknown"
        end,
    },
    {
        label = "Map Size",
        read  = function()
            if PreGame.IsRandomWorldSize() then return "Random" end
            local ok, info = pcall(function()
                return GameInfo.Worlds[PreGame.GetWorldSize()]
            end)
            if ok and info then return Locale.ConvertTextKey(info.Description) end
            return "Unknown"
        end,
    },
    {
        label = "Map Type",
        read  = function()
            if PreGame.IsRandomMapScript() then return "Random" end
            local ok, name = pcall(function()
                local script = PreGame.GetMapScript()
                local data = UI.GetMapPreview(script)
                if data and data.Name then return Locale.ConvertTextKey(data.Name) end
                return Path.GetFileNameWithoutExtension(script)
            end)
            if ok and name then return name end
            return "Unknown"
        end,
    },
}

local g_readout_focus = 1

local function _speakReadout()
    local r = _readouts[g_readout_focus]
    if not r then return end
    local ok, val = pcall(r.read)
    local valStr = (ok and val) and val or "Unknown"
    Speech.announce("overlay_event", { overlayId = "advanced_setup_access", eventId = "dynamic", payload = { expr = r.label .. ": " .. valStr .. "." } })
end

local function _moveReadout(delta)
    local n = #_readouts
    g_readout_focus = ((g_readout_focus - 1 + delta) % n) + 1
    _speakReadout()
end

-- ── Opening announcement ──────────────────────────────────────────────────────

local function _announceScreen()
    local parts = {}
    for _, r in ipairs(_readouts) do
        local ok, val = pcall(r.read)
        if ok and val then
            table.insert(parts, r.label .. ": " .. val)
        end
    end
    local summary = table.concat(parts, ". ")
    Speech.announce("overlay_event", { overlayId = "advanced_setup_access", eventId = "advanced_setup_summary_enter_to_start_escape_to_go_back_up_a" }, { queued = true })
end

-- ── Key handler ───────────────────────────────────────────────────────────────

local function _onKey(key)
    local nk = KeyNorm(key)
    if KeyIsUp(nk) then
        _moveReadout(-1)
    elseif KeyIsDown(nk) then
        _moveReadout(1)
    elseif _enterLike(key) then
        if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
            pcall(SetupFlowDiag.recordEnter, { screen = "AdvancedSetup", consumed = true, category = "Start" })
        end
        local ok, err = pcall(OnStartClicked)
        if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
            pcall(SetupFlowDiag.finishEnter, { recovered = ok })
        end
        if not ok then
            print("ACCESSIBILITY: ERROR AdvancedSetup OnStartClicked: " .. tostring(err))
        end
    elseif KeyIsEsc(nk) then
        local ok, err = pcall(OnBackClicked)
        if not ok then
            print("ACCESSIBILITY: ERROR AdvancedSetup OnBackClicked: " .. tostring(err))
        end
    end
end

-- ── ShowHideHandler wrapper ───────────────────────────────────────────────────

local _origInput    = InputHandler   -- base handler, restored on hide so our dispatch isn't left dangling
local _origShowHide = ShowHideHandler
local _shown = false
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
function ShowHideHandler(bIsHide, bIsInit)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, bIsHide, bIsInit)
        if not ok then
            print("ACCESSIBILITY: ERROR AdvancedSetup ShowHideHandler: " .. tostring(err))
        end
    end
    if not bIsHide then
        g_readout_focus = 1
        _shown = true
        -- Defer SetInputHandler a few frames so the FrontEnd setup tree finishes
        -- building first. A synchronous install corrupts the process-wide UIManager
        -- input-preprocessor list (-> AddInputPreProcessor crash when the engine
        -- builds the InGame UI). Matches SinglePlayer/MainMenu.
        _deferFrames(function()
            if not _shown then return end
            Input.install("FrontEnd.AdvancedSetup")
            Input.push(_onKey, "AdvancedSetup")
        end, 3)
        if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
            if CivBEAccess_SpeechDiag and CivBEAccess_SpeechDiag.install then pcall(CivBEAccess_SpeechDiag.install) end
            if CivBEAccess_SpeechDiag then CivBEAccess_SpeechDiag.setContext("AdvancedSetup", "AdvancedSetupAccess", nil) end
            pcall(SetupFlowDiag.stageReached, "AdvancedSetup")
        end
        _announceScreen()
    else
        _shown = false
        if ContextPtr and ContextPtr.ClearUpdate then
            pcall(function() ContextPtr:ClearUpdate() end)
        end
        Input.pop("AdvancedSetup")
        Input.uninstall(_origInput)
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
