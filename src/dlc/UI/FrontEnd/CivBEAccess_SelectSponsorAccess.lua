-- CivBEAccess_SelectSponsorAccess.lua
-- Arrow-key navigation for the Select Sponsor (civilization) screen.
-- Injected into assets\DLC\Expansion1\UI\FrontEnd\GameSetup\SelectSponsor.lua.
--
-- Controls:
--   Up/Down  -- move through the sponsor list (Random + all civs)
--   Enter    -- select focused sponsor AND proceed to the next loadout step
if CivBEAccess_SelectSponsorAccess then return end
CivBEAccess_SelectSponsorAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Input")
include("CivBEAccess_Keys")
pcall(include, "CivBEAccess_SetupFlowDiag")
pcall(include, "CivBEAccess_SpeechDiag")

local _RANDOM_ID = (type(ID_EXPLICITLY_RANDOM) ~= "nil") and ID_EXPLICITLY_RANDOM or -1

local g_focus = 1
local _pushed = false
local _suppressShowIntro = false
local _introSeq = 0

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

local function _cancelIntro()
    _introSeq = _introSeq + 1
end

local function _releaseInput()
    if ContextPtr and ContextPtr.ClearUpdate then
        pcall(function() ContextPtr:ClearUpdate() end)
    end
    if _pushed then
        Input.pop("SelectSponsor")
        _pushed = false
    end
    Input.uninstall(_origInput)
end

local function _count()
    local sponsors = _acc_sponsors()
    return 1 + #sponsors
end

local function _traitAndBonusTextFor(sponsor)
    if sponsor == nil then return "", "" end
    local traits = ""
    local q      = (_acc_traits_query and _acc_traits_query()) or nil
    if q then
        local okT, traitTextOrErr = pcall(function()
            local traitHelp = nil
            for row in q(sponsor.Personality) do
                traitHelp = row.Help
            end
            if traitHelp ~= nil then return Locale.Lookup(traitHelp) end
            return ""
        end)
        if okT and traitTextOrErr ~= nil and traitTextOrErr ~= "" then
            traits = traitTextOrErr
        elseif not okT and Speech.logDev then
            Speech.logDev("ACCESSIBILITY sponsor trait query failed: "
                .. tostring(traitTextOrErr))
        end
    end
    local extra = ""
    local okW, wrapErr = pcall(function()
        for row in GameInfo.Civilization_Start_In_Water() do
            if row.CivilizationType == sponsor.Type then
                extra = Locale.Lookup("TXT_KEY_SPONSOR_MENU_WATER_START") or ""
                break
            end
        end
    end)
    if not okW and Speech.logDev then
        Speech.logDev("ACCESSIBILITY sponsor water query failed: "
            .. tostring(wrapErr))
    end
    return traits, extra
end

local function _speakFocus()
    if g_focus == 1 then
        Speech.announce("overlay_event", { overlayId = "select_sponsor_access", eventId = "random_civilization" })
        return
    end
    local sponsors = _acc_sponsors()
    local entry    = sponsors[g_focus - 1]
    if not entry then
        Speech.announce("overlay_event", { overlayId = "select_sponsor_access", eventId = "unknown" })
        return
    end
    local sponsor = entry[2]
    local leader  = entry[1]
    local civName =
        Locale.Lookup((sponsor and sponsor.ShortDescription) or "") or ""

    local traitTxt, bonusTxt = _traitAndBonusTextFor(sponsor)
    local parts = { leader }
    if civName ~= "" then parts[#parts + 1] = civName end
    if traitTxt ~= "" then parts[#parts + 1] = traitTxt end
    if bonusTxt ~= "" then parts[#parts + 1] = bonusTxt end
    Speech.announce("overlay_event", { overlayId = "select_sponsor_access", eventId = "dynamic", payload = { expr = table.concat(parts, ". ") } })
end

local function _moveFocus(delta)
    local n = _count()
    if n == 0 then return end
    g_focus = ((g_focus - 1 + delta) % n) + 1
    _speakFocus()
end

local function _speakIntroCoalesced()
    _introSeq = _introSeq + 1
    local seq = _introSeq
    local function _speak()
        if seq ~= _introSeq or _suppressShowIntro then return end
        local n = _count() - 1
        Speech.announce("overlay_event", {
            overlayId = "select_sponsor_access",
            eventId = "speech_line",
            payload = { text = "Choose sponsor. " .. tostring(n) .. " civilizations plus Random. Up and down to browse." },
        }, { queued = true })
    end
    if ContextPtr and ContextPtr.SetUpdate and ContextPtr.ClearUpdate then
        ContextPtr:SetUpdate(function()
            if seq ~= _introSeq then return end
            ContextPtr:ClearUpdate()
            _speak()
        end)
    else
        _speak()
    end
end

local function _selectFocused()
    _suppressShowIntro = true
    _cancelIntro()

    local playerID = LoadoutUtils.GetPlayerID()
    if g_focus == 1 then
        PreGame.SetCivilization(playerID, _RANDOM_ID)
    else
        local sponsors = _acc_sponsors()
        local entry = sponsors[g_focus - 1]
        if not entry then return end
        PreGame.SetCivilization(playerID, entry[2].ID)
    end

    _releaseInput()

    _deferFrames(function()
        local ok, err = pcall(UpdateWindow)
        if not ok then
            print("ACCESSIBILITY: ERROR SelectSponsor UpdateWindow: " .. tostring(err))
        end
        pcall(LuaEvents.SponsorSelected)
        pcall(OnAcceptSelectedSponsor)
    end, 2)
end

local function _onKey(key)
    if     KeyIsUp(key)    then _moveFocus(-1)
    elseif KeyIsDown(key)  then _moveFocus(1)
    elseif KeyIsEnter(key) then
        if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
            pcall(SetupFlowDiag.recordEnter, {
                screen = "SelectSponsor",
                consumed = true,
                category = "Sponsor",
                selectionIndex = g_focus,
            })
        end
        _selectFocused()
        if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
            pcall(SetupFlowDiag.finishEnter, { selectionChanged = true })
        end
    end
end

local _origInput    = InputHandler   -- base handler, restored on hide so our dispatch isn't left dangling
local _origShowHide = ShowHideHandler
function ShowHideHandler(bIsHide)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, bIsHide)
        if not ok then
            print("ACCESSIBILITY: ERROR SelectSponsor ShowHideHandler: " .. tostring(err))
        end
    end
    if not bIsHide then
        if not _pushed then
            g_focus = 1
            _pushed = true
            -- Defer SetInputHandler a few frames: installing it synchronously while
            -- the FrontEnd setup screen is still constructing corrupts the
            -- process-wide UIManager input-preprocessor list (-> AddInputPreProcessor
            -- access-violation when the engine builds the InGame UI). Matches the
            -- deferred-install pattern used by SinglePlayer/MainMenu.
            _deferFrames(function()
                if not _pushed then return end
                Input.install("FrontEnd.SelectSponsor")
                Input.push(_onKey, "SelectSponsor")
            end, 3)
            if SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled() then
                if CivBEAccess_SpeechDiag and CivBEAccess_SpeechDiag.install then
                    pcall(CivBEAccess_SpeechDiag.install)
                end
                if CivBEAccess_SpeechDiag then
                    CivBEAccess_SpeechDiag.setContext("SelectSponsor", "SelectSponsorAccess", "Sponsor")
                end
                pcall(SetupFlowDiag.stageReached, "SelectSponsor")
                pcall(SetupFlowDiag.snapshotHandlerStack, "SelectSponsor_show")
            end
            if not _suppressShowIntro then
                _speakIntroCoalesced()
            end
            _suppressShowIntro = false
        end
    else
        _cancelIntro()
        _suppressShowIntro = false
        _releaseInput()
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

print("CIVBEACCESS_TRACE: [SelectSponsor] LOAD v=3 defer-select-no-esc-pop")
