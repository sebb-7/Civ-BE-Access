-- CivBEAccess_SinglePlayerAccess.lua
-- Arrow-key + Enter navigation for the Single Player screen.
-- Injected into assets\DLC\Expansion1\UI\FrontEnd\SinglePlayer.lua via be_injector.py
-- after Initialize() so all Firaxis handler functions are already defined.
if CivBEAccess_SinglePlayerAccess then return end
CivBEAccess_SinglePlayerAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Input")
include("CivBEAccess_Keys")

-- Handler references captured at include-time.
-- Hardcoded labels — never Controls:GetText() (native AV during UI load).
local _items = {
    { id = "StartGameButton",   fn = StartGameClick,       label = "Play Now" },
    { id = "SeededStartButton", fn = OnSeededStartClicked, label = "Setup Game" },
    { id = "LoadGameButton",    fn = LoadGameClick,        label = "Load Game" },
    { id = "BackButton",        fn = BackButtonClick,      label = "Back" },
}

local g_focus = 1

local function _normKey(k)
	local nk = tonumber(k) or k
	-- Alternate Enter (Havok trace tn=102). Do not remap if caller passed the
	-- numeric key for VK_NUMPAD6 when that binding exists alongside 102.
	if nk == 102 and Keys and Keys.VK_NUMPAD6 and k == Keys.VK_NUMPAD6 then
		return nk
	end
	if nk == 102 then
		return Keys.VK_RETURN
	end
	return nk
end

local function _label(item)
    return item.label
end

local function _speakFocus()
    local item = _items[g_focus]
    if item then Speech.speakInterrupt(_label(item)) end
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
            Input.install()
            Input.push(_onKey, "SinglePlayer")
            Speech.speakQueued("Single Player. " .. _label(_items[g_focus]))
        end)
    else
        Input.pop("SinglePlayer")
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
