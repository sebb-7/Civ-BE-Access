-- CivBEAccess_PrologueAccess.lua
-- Announces prologue/intro text from the opening screen.
-- Hooks into the FrontEnd context early to catch the prologue before it completes.

if CivBEAccess_PrologueAccess then return end
CivBEAccess_PrologueAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Shared")

TRACE_LOAD("PrologueAccess")

local _announced = false

-- Try to hook early into any prologue/intro screen.
-- This is called during FrontEnd boot, before most overlays.
local function _checkPrologue()
    if _announced then return end

    -- Look for common prologue UI elements
    local prologueText = nil

    -- Check for PrologueScreen or similar
    pcall(function()
        if Controls and Controls.PrologueText then
            local text = Controls.PrologueText:GetText()
            if text and text ~= "" then
                prologueText = text
            end
        end
    end)

    -- Check for any label-like control that might contain prologue
    pcall(function()
        if Controls and Controls.MainText then
            local text = Controls.MainText:GetText()
            if text and text ~= "" and text:len() > 20 then  -- prologue text is usually longer
                prologueText = text
            end
        end
    end)

    if prologueText and prologueText ~= "" then
        _announced = true
        TRACE("PrologueAccess", "ANNOUNCE", "text_len=" .. tostring(#prologueText))
        Speech.announce("overlay_event", { overlayId = "prologue_access", eventId = "dynamic", payload = { expr = prologueText } })
    end
end

-- Register a periodic check for prologue
pcall(function()
    if ContextPtr and ContextPtr:SetUpdate then
        local updateFn = function()
            _checkPrologue()
            -- Only check for a few frames to avoid overhead
            if _announced then
                ContextPtr:ClearUpdate()
            end
        end
        ContextPtr:SetUpdate(updateFn)
    end
end)

print("CivBEAccess dev: PrologueAccess loaded.")
