-- CivBEAccess_Text.lua
-- Thin shim over AccessibilityTextService for legacy includes.
if CivBEAccess_Text then return end
CivBEAccess_Text = {}

include("CivBEAccess_AccessibilityTextService")

local Text = CivBEAccess_Text
local ATS = AccessibilityTextService

function Text.sanitizeForSpeech(raw)
    return ATS.PrepareForSpeech(raw, {
        localize = false,
        semantic = true,
    })
end

print("CivBEAccess dev: Text shim loaded (AccessibilityTextService).")
