if CivBEAccess_MainMenu then return end
CivBEAccess_MainMenu = true

print("CIVBEACCESS_TRACE: [MainMenu] LOAD v=2 boot-defer-dlc")

include("CivBEAccess_Speech")
include("CivBEAccess_Input")
include("CivBEAccess_Keys")

local _BUTTONS = {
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
local _HANDLERS = {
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
	if Keys ~= nil then
		if k == Keys.VK_RETURN then return true end
		if Keys.RETURN ~= nil and k == Keys.RETURN then return true end
	end
	local n = tonumber(k)
	return n ~= nil and (n == 13 or n == 102)
end

local _LABELS = {
    -- Hardcoded: Controls.*:GetText() during main-menu show triggers native AV in
    -- ButtonControl::GetText when ActivateAllowedDLC has rebuilt ForgeUI (pcall cannot catch it).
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

local function SpeakFocus()
    local id = _BUTTONS[g_focus]
    if id then
        Speech.speakInterrupt(GetButtonLabel(id))
    end
end

local function MoveFocus(delta)
    local n = #_BUTTONS
    g_focus = ((g_focus - 1 + delta) % n) + 1
    SpeakFocus()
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
		Speech.speakQueued("Civilization Beyond Earth. Accessibility ready.")
	end
	SpeakFocus()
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
	Input.install()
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
			_deferFrames(OnMainMenuInstallInput, 3)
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
