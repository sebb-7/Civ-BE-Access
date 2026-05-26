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
-- PlanetfallNav lives in WorldView's Lua context (not TutorialPopup's context).
-- Fire a cross-context LuaEvent instead of calling AccPlanetfallRefreshPlots directly.
local function _planetfallHeal()
    pcall(function()
        if LuaEvents and LuaEvents.AccPlanetfallRefresh then
            LuaEvents.AccPlanetfallRefresh("tutorial")
        end
    end)
end

-- Announce current title + step.
-- _acc_tutorial_title() and _acc_tutorial_step() close over the file-scope
-- locals m_TutorialInfo and m_CurrentStepInfo from TutorialPopup.lua.
local function _announce()
    local title = _acc_tutorial_title()
    if title == "" then return end      -- popup closed or no info; nothing to say
    local step  = _acc_tutorial_step()
    local text  = title
    if step ~= "" then text = text .. ". " .. step end
    Speech.speakQueued(text)
end

-- Wrap ShowWindow: fires when popup first appears.
-- _origShow is captured now that ShowWindow is defined.
local _origShow = ShowWindow
function ShowWindow()
    _origShow()
    if CivBETutorialNav and CivBETutorialNav.reset_focus then
        CivBETutorialNav.reset_focus()
    end
    _planetfallHeal()
    _announce()
end

local _hid = HideWindow
function HideWindow()
    _hid()
    _planetfallHeal()
end

-- Wrap Proceed: fires when user advances to next step.
-- After _origProceed() returns, m_CurrentStepInfo reflects the new step.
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

print("CivBEAccess dev: TutorialWrap applied.")
