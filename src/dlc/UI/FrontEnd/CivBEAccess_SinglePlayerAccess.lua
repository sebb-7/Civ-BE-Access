-- CivBEAccess_SinglePlayerAccess.lua
-- Arrow-key + Enter navigation for the Single Player screen.
-- Injected into assets\DLC\Expansion1\UI\FrontEnd\SinglePlayer.lua via be_injector.py
-- after Initialize() so all Firaxis handler functions are already defined.
if CivBEAccess_SinglePlayerAccess then return end
CivBEAccess_SinglePlayerAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Input")
include("CivBEAccess_Keys")
include("CivBEAccess_Shared")

-- Vanilla Play Now calls Events.SerialEventStartGame() directly from this
-- context WITHOUT hiding SinglePlayer first (unlike Setup Game -> PreGame -> OnStart).
-- If our Input dispatch is still registered, the next FrontEnd bulk teardown can
-- fault the same way as PreGame (luaL_unref on a dying lua_State). Tear down our
-- hooks before SerialEventStartGame on every Play Now path (keyboard + mouse).
local _vanillaPlayNow = StartGameClick
local _origInputEarly  = InputHandler

local function _teardownSinglePlayerInput()
    if ContextPtr and ContextPtr.ClearUpdate then
        pcall(function() ContextPtr:ClearUpdate() end)
    end
    Input.pop("SinglePlayer")
    Input.uninstall(_origInputEarly)
end

local function _safePlayNow()
    TRACE("SinglePlayer", "PLAY_NOW", "teardown_input_before_SerialEventStartGame")
    _teardownSinglePlayerInput()
    local ok, err = pcall(_vanillaPlayNow)
    if not ok then
        print("ACCESSIBILITY: ERROR SinglePlayer Play Now: " .. tostring(err))
    end
end

function StartGameClick()
    _safePlayNow()
end

-- Handler references captured at include-time.
-- Hardcoded labels — never Controls:GetText() (native AV during UI load).
local _items = {
    { id = "StartGameButton",   fn = _safePlayNow,         label = "Play Now" },
    { id = "SeededStartButton", fn = OnSeededStartClicked, label = "Setup Game" },
    { id = "LoadGameButton",    fn = LoadGameClick,        label = "Load Game" },
    { id = "BackButton",        fn = BackButtonClick,      label = "Back" },
}

local g_focus = 1

local function _normKey(k)
	return tonumber(k) or k
end

local function _label(item)
    return item.label
end

local function _speakFocus()
    local item = _items[g_focus]
    if item then Speech.announce("overlay_event", { overlayId = "single_player_access", eventId = "dynamic", payload = { expr = _label(item) } }) end
end

local function _moveFocus(delta)
    local n = #_items
    g_focus = ((g_focus - 1 + delta) % n) + 1
    _speakFocus()
end

local function _activate()
    local item = _items[g_focus]
    if not item then return end
    local ok, err = pcall(item.fn)
    if not ok then
        print("ACCESSIBILITY: ERROR SinglePlayer activate [" .. item.id .. "]: " .. tostring(err))
    end
end

local function _onKey(key, mods)
	local k = _normKey(key)
	if KeyIsUp(k) then _moveFocus(-1); return true end
	if KeyIsDown(k) then _moveFocus(1); return true end
	if KeyIsEnter(k) then _activate(); return true end
	if KeyIsEsc(k) then pcall(BackButtonClick); return true end
	return false
end

local function _deferAfterShow(fn)
    if ContextPtr and ContextPtr.SetUpdate and ContextPtr.ClearUpdate then
        ContextPtr:SetUpdate(function(_dt)
            ContextPtr:ClearUpdate()
            fn()
        end)
    else
        fn()
    end
end

-- Wrap ShowHideHandler so our Input handler is installed/removed each time
-- the screen shows/hides.  The original is already registered at this point.
local _origInput    = _origInputEarly   -- same capture as Play Now teardown
local _origShowHide = ShowHideHandler
function ShowHideHandler(bIsHide, bIsInit)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, bIsHide, bIsInit)
        if not ok then
            print("ACCESSIBILITY: ERROR SinglePlayer ShowHideHandler: " .. tostring(err))
        end
    end
    if not bIsHide then
        _deferAfterShow(function()
            g_focus = 1
            Input.install("FrontEnd.SinglePlayer")
            Input.push(_onKey, "SinglePlayer")
            Speech.announce("overlay_event", { overlayId = "single_player_access", eventId = "single_player" }, { queued = true })
        end)
    else
        if ContextPtr and ContextPtr.ClearUpdate then
            pcall(function() ContextPtr:ClearUpdate() end)
        end
        Input.pop("SinglePlayer")
        Input.uninstall(_origInput)
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

-- Mouse path: vanilla registered StartGameClick before our include; re-bind so
-- Play Now also runs teardown (keyboard uses _safePlayNow via _items).
if Controls and Controls.StartGameButton and Controls.StartGameButton.RegisterCallback then
    pcall(function()
        Controls.StartGameButton:RegisterCallback(Mouse.eLClick, StartGameClick)
    end)
end

print("CIVBEACCESS_TRACE: [SinglePlayer] LOAD v=2 play-now-teardown-before-start")
