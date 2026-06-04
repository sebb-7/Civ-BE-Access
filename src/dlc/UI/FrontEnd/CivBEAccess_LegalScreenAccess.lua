-- Auto-dismisses the legal screen after 0.5 s and announces the transition.
-- Loaded by the DLC override of LegalScreen.lua.
if CivBEAccess_LegalScreenAccess then return end
CivBEAccess_LegalScreenAccess = true

include("CivBEAccess_Speech")

local _elapsed = 0

ContextPtr:SetUpdate(function(dTime)
    _elapsed = _elapsed + dTime
	if _elapsed > 0.5 then
		-- Speak after dequeue/hide: Tolk overlapping an active legal ForgeUI popup correlated
		-- with native EXCEPTION_ACCESS_VIOLATION during boot.
        ContextPtr:ClearUpdate()
        UIManager:DequeuePopup(ContextPtr)
        ContextPtr:SetHide(true)
        ContextPtr:SetUpdate(function(_dt)
            ContextPtr:ClearUpdate()
            Speech.announce("overlay_event", { overlayId = "legal_screen_access", eventId = "starting_game" }, { queued = true })
        end)
	end
end)
