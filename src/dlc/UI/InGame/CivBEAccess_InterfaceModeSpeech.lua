-- CivBEAccess_InterfaceModeSpeech.lua
-- Announces gameplay interface modes where the accessibility layer skips WorldView routing.
if CivBEAccess_InterfaceModeSpeech then return end
CivBEAccess_InterfaceModeSpeech = true

include("CivBEAccess_Speech")

pcall(function()
    Events.InterfaceModeChanged.Add(function(_oldMode, newMode)
        if not InterfaceModeTypes or newMode == nil then return end
        if newMode == InterfaceModeTypes.INTERFACEMODE_MOVE_CITY then
            Speech.say(
                "Move aquatic city project. Hover or move the mouse to an adjacent valid coast hex, "
                .. "click to confirm, or use the game plot controls shown on screen. "
                .. "Escape cancels.",
                false
            )
        end
    end)
end)

print("ACCESSIBILITY: InterfaceModeSpeech loaded.")
