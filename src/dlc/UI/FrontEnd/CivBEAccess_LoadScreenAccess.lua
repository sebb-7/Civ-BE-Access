-- CivBEAccess_LoadScreenAccess.lua
-- Reads and speaks the sponsor introduction quote on the LoadScreen,
-- and registers Enter to skip the prologue and go straight to the game.
--
-- Injected into Expansion1/UI/FrontEnd/LoadScreen.lua by be_injector.py,
-- inside OnInitScreen() after Controls.BackgroundText:LocalizeAndSetText(quote).
-- _acc_loadscreen_quote is set as a global by the injector just before include().
--
-- Re-show pattern: on subsequent calls to OnInitScreen, _acc_announce_loadscreen_quote
-- already exists, so the injector calls it directly without re-including this file.
if CivBEAccess_LoadScreenAccess then return end
CivBEAccess_LoadScreenAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")

-- Called on every show (injector calls this after setting _acc_loadscreen_quote).
function _acc_announce_loadscreen_quote()
    print("CIVBEACCESS_TRACE: [LoadScreen] SHOW quote announce begin")
    if _acc_loadscreen_quote and _acc_loadscreen_quote ~= "" then
        Speech.announce("overlay_event", { overlayId = "load_screen_access", eventId = "dynamic", payload = { expr = _acc_loadscreen_quote } }, { queued = true })
        print("CIVBEACCESS_TRACE: [LoadScreen] SHOW quote announced")
    else
        print("CIVBEACCESS_TRACE: [LoadScreen] SHOW no quote text")
    end
end

local function _installLoadScreenInput()
    ContextPtr:SetInputHandler(function(uiMsg, wParam, lParam)
        if uiMsg == KeyEvents.KeyDown and KeyIsEnter(tonumber(wParam) or wParam) then
            pcall(EndPrologue)
            return true
        end
        return false
    end)
end

-- Hotload includes this file before the screen is visible — defer ForgeUI/input work.
if ContextPtr and ContextPtr.SetUpdate and ContextPtr.ClearUpdate then
    ContextPtr:SetUpdate(function()
        ContextPtr:ClearUpdate()
        _installLoadScreenInput()
    end)
else
    _installLoadScreenInput()
end

print("CIVBEACCESS_TRACE: [LoadScreen] LOAD v=2 show-trace")
