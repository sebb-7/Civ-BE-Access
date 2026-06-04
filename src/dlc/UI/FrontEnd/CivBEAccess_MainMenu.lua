if CivBEAccess_MainMenu then return end
CivBEAccess_MainMenu = true

print("CIVBEACCESS_TRACE: [MainMenu] LOAD v=2 boot-defer-dlc")

include("CivBEAccess_Speech")
include("CivBEAccess_Input")
include("CivBEAccess_Keys")
-- QuickStart is a virtual top-of-menu entry that bypasses the broken vanilla
-- setup screens (PreGameScreen/SelectSponsor/SelectPlanet/AdvancedSetup teardown
-- crash). pcall the include so a load error here cannot brick the whole menu.
pcall(include, "CivBEAccess_QuickStart")

-- "QuickStartVirtual" is not a real vanilla Control — it's a synthetic menu
-- entry handled in _HANDLERS below. Placed first so it's the default focus on
-- menu show.
local _BUTTONS = {
    "QuickStartVirtual",
    "SinglePlayerButton",
    "MultiplayerButton",
    "ModsButton",
    "OptionsButton",
    "OtherButton",
    "DLCButton",
    "ExitButton",
}

-- Capture click handlers by direct reference at include()-time.
-- HavokScript does not expose _G, so name-based global lookup is not available.
-- include() runs after Initialize() so all handler functions are already defined.
local function _launchQuickStart()
    if CivBEAccess_QuickStart and CivBEAccess_QuickStart.begin then
        CivBEAccess_QuickStart.begin()
    else
        Speech.announce("overlay_event", { overlayId = "main_menu", eventId = "quick_start_unavailable_use_single_player" })
        print("ACCESSIBILITY: ERROR MainMenu QuickStart unavailable: include failed")
    end
end

local _HANDLERS = {
    QuickStartVirtual  = _launchQuickStart,
    SinglePlayerButton = SinglePlayerClick,
    MultiplayerButton  = MultiplayerClick,
    ModsButton         = ModsButtonClick,
    OptionsButton      = OptionsClick,
    OtherButton        = OtherClick,
    DLCButton          = OnDLCClick,
    ExitButton         = OnExitGame,
}

local g_focus = 1

local function ArrowUpLike(k)
	return KeyIsUp(tonumber(k) or -1)
end

local function ArrowDownLike(k)
	return KeyIsDown(tonumber(k) or -1)
end

local function EnterLike(k)
	local n = tonumber(k)
	return n ~= nil and KeyIsEnter(n)
end

local _LABELS = {
    -- Hardcoded: Controls.*:GetText() during main-menu show triggers native AV in
    -- ButtonControl::GetText when ActivateAllowedDLC has rebuilt ForgeUI (pcall cannot catch it).
    QuickStartVirtual  = "Accessible Quick Start",
    SinglePlayerButton = "Single Player",
    MultiplayerButton  = "Multiplayer",
    ModsButton         = "Mods",
    OptionsButton      = "Options",
    OtherButton        = "Other",
    DLCButton          = "DLC",
    ExitButton         = "Exit",
}

local function GetButtonLabel(id)
    return _LABELS[id] or id
end

local function SpeakFocus(announceOpts)
    local id = _BUTTONS[g_focus]
    if id then
        Speech.announce("overlay_event", {
            overlayId = "main_menu",
            eventId = "speech_line",
            payload = { text = GetButtonLabel(id) },
        }, announceOpts or {})
    end
end

local function MoveFocus(delta)
    local n = #_BUTTONS
    g_focus = ((g_focus - 1 + delta) % n) + 1
    SpeakFocus({ navigation = true })
end

local function ActivateFocus()
    local id = _BUTTONS[g_focus]
    if not id then return end
    local fn = _HANDLERS[id]
    if fn then
        local ok, err = pcall(fn)
        if not ok then
            print("ACCESSIBILITY: ERROR MainMenu activate [" .. id .. "]: " .. tostring(err))
        end
    else
        print("ACCESSIBILITY: ERROR MainMenu no handler for " .. tostring(id))
    end
end

local function OnKeyDown(key)
	if ArrowUpLike(key) then
		MoveFocus(-1)
		return true
	end
	if ArrowDownLike(key) then
		MoveFocus(1)
		return true
	end
	if EnterLike(key) then
		ActivateFocus()
		return true
	end
	return false
end

local g_menuInputActive = false

--- Defer work off the ShowHideHandler / UIManager::Update stack (native AV in GetText).
local function _deferFrames(fn, frameCount)
	local frames = frameCount or 1
	if ContextPtr and ContextPtr.SetUpdate and ContextPtr.ClearUpdate then
		local left = frames
		ContextPtr:SetUpdate(function(_dt)
			left = left - 1
			if left > 0 then
				return
			end
			ContextPtr:ClearUpdate()
			fn()
		end)
	else
		fn()
	end
end

local function OnMainMenuAnnounce(resume)
	g_focus = 1
	if not resume then
		Speech.announce("overlay_event", { overlayId = "main_menu", eventId = "civilization_beyond_earth_accessibility_ready" }, { queued = true })
		-- Defer first focus so it queues after the intro instead of interrupting it.
		_deferFrames(function() SpeakFocus({ queued = true }) end, 8)
	else
		SpeakFocus({ navigation = true })
	end
	if Speech.logDev then
		Speech.logDev("Main menu ready.")
	else
		print("CivBEAccess dev: Main menu ready.")
	end
end

local function OnMainMenuInstallInput()
	if g_menuInputActive then
		return
	end
	Input.install("FrontEnd.MainMenu")
	Input.push(OnKeyDown, "MainMenu")
	g_menuInputActive = true
end

local function OnMainMenuHide()
	if g_menuInputActive then
		Input.pop("MainMenu")
		g_menuInputActive = false
	end
end

local g_menuEverShown = false

local function OnMainMenuShowDeferred(bIsInit)
	-- ActivateAllowedDLC rebuilds ForgeUI — keep it off the same stack as input install.
	_deferFrames(function()
		if _orig_ShowHideHandler then
			local ok, err = pcall(_orig_ShowHideHandler, false, bIsInit)
			if not ok then
				print("ACCESSIBILITY: ERROR MainMenu ShowHideHandler: " .. tostring(err))
			end
		end
		local resume = g_menuEverShown
		_deferFrames(function()
			OnMainMenuAnnounce(resume)
			g_menuEverShown = true
			-- Install after deferred focus (8 frames) from OnMainMenuAnnounce.
			_deferFrames(OnMainMenuInstallInput, 11)
		end, 3)
	end, 1)
end

-- Never run vanilla ShowHide (ActivateAllowedDLC / ShowWindow) inside the show callback stack.
local _orig_ShowHideHandler = ShowHideHandler
function ShowHideHandler(bIsHide, bIsInit)
	if bIsHide then
		OnMainMenuHide()
		if _orig_ShowHideHandler then
			pcall(_orig_ShowHideHandler, true, bIsInit)
		end
		return
	end
	_deferFrames(function()
		OnMainMenuShowDeferred(bIsInit)
	end, 4)
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
