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

-- Called on every show (injector calls this after setting _acc_loadscreen_quote).
function _acc_announce_loadscreen_quote()
    if _acc_loadscreen_quote and _acc_loadscreen_quote ~= "" then
        Speech.say(_acc_loadscreen_quote, false)
    end
end

-- Announce on first load.
_acc_announce_loadscreen_quote()

-- Enter key: skip the advisor intro and prologue, go straight to the game.
ContextPtr:SetInputHandler(function(uiMsg, wParam, lParam)
    if uiMsg == KeyEvents.KeyDown and wParam == Keys.VK_RETURN then
        pcall(EndPrologue)
        return true
    end
    return false
end)

print("ACCESSIBILITY: LoadScreenAccess loaded.")
