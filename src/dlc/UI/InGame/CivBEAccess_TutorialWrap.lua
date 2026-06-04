-- CivBEAccess_TutorialWrap.lua
-- Wraps ShowWindow and Proceed to announce tutorial content.
-- Loaded by a SECOND injection in Expansion1's TutorialPopup.lua, at the
-- Controls.ProceedButton:RegisterCallback line — AFTER ShowWindow (line 112),
-- Proceed (line 144), and HideWindow (line 81) are all defined.
--
-- TutorialAccess.lua (first injection) handles keyboard. This file handles
-- speech. The split exists because Expansion1 defines the functions after the
-- first injection point.
if not CivBEAccess_TutorialAccess then return end   -- safety: only if keyboard mod loaded
if CivBEAccess_TutorialWrap then return end
CivBEAccess_TutorialWrap = true

include("CivBEAccess_Speech")

local SCREEN_ID = "Tutorial"

local function _sq(text)
    Speech.announce("overlay_event", { overlayId = "tutorial_wrap", eventId = "speech_line", payload = { text = text } }, { queued = true, screenId = SCREEN_ID })
end

-- PlanetfallNav lives in WorldView's Lua context (not TutorialPopup's context).
local function _planetfallHeal()
    pcall(function()
        if LuaEvents and LuaEvents.AccPlanetfallRefresh then
            LuaEvents.AccPlanetfallRefresh("tutorial")
        end
    end)
end

local function _announce()
    if CivBETutorialNav and CivBETutorialNav.describe_focus then
        _sq(CivBETutorialNav.describe_focus())
        return
    end
    local title = _acc_tutorial_title and _acc_tutorial_title() or ""
    if title == "" then return end
    local step  = _acc_tutorial_step and _acc_tutorial_step() or ""
    local text  = title
    if step ~= "" then text = text .. ". " .. step end
    _sq(text)
end

local _origShow = ShowWindow
function ShowWindow()
    _origShow()
    if CivBETutorialNav and CivBETutorialNav.reset_focus then
        CivBETutorialNav.reset_focus()
    end
    if CivBETutorialNav and CivBETutorialNav.pushHandler then
        CivBETutorialNav.pushHandler()
    end
    _planetfallHeal()
    _announce()
end

local _hid = HideWindow
function HideWindow()
    if CivBETutorialNav and CivBETutorialNav.popHandler then
        CivBETutorialNav.popHandler()
    end
    _hid()
    _planetfallHeal()
end

local _origProceed = Proceed
function Proceed()
    _origProceed()
    if CivBETutorialNav and CivBETutorialNav.after_proceed then
        CivBETutorialNav.after_proceed()
    end
    _planetfallHeal()
    _announce()
end
Controls.ProceedButton:RegisterCallback(Mouse.eLClick, Proceed)

print("CivBEAccess dev: TutorialWrap applied (speech screen v=2).")
