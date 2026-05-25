-- DLC override of the base game LegalScreen.lua.
-- Preserves base game click handler, then adds accessibility auto-dismiss.
Controls.ContinueButton:RegisterCallback(Mouse.eLClick, function()
    UIManager:DequeuePopup(ContextPtr)
end)

include("CivBEAccess_LegalScreenAccess")
