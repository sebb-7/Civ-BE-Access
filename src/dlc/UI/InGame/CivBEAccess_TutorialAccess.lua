-- CivBEAccess_TutorialAccess.lua
-- Injected after navigation accessors in TutorialPopup.lua (Expansion1 + base).
--
-- Requires globals from TutorialPopup.lua:
--   Proceed, HideWindow
--   _acc_tutorial_title, _acc_tutorial_step (existing)
--   _acc_nav_visible_step_count, _acc_nav_step_text, _acc_nav_protip
--
-- Interaction model:
--   Up / Down / Left / Right — move focus across title, step lines, pro tip, Continue
--   Enter     — read focused item; on Continue, runs Proceed()
--   Escape    — HideWindow() / dismiss tutorial
if CivBEAccess_TutorialAccess then return end
CivBEAccess_TutorialAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_HandlerStack")

local SCREEN_ID = "Tutorial"

-- Table required before `function CivBETutorialNav.foo()` syntax (TutorialWrap indexes this).
CivBETutorialNav = CivBETutorialNav or {}

local nav_focus = 1
local _pushed = false

local function _sq(text)
    Speech.speakQueued(text, SCREEN_ID)
end

local function _accessor_ok()
    return type(_acc_nav_visible_step_count) == "function"
        and type(_acc_nav_step_text) == "function"
        and type(_acc_nav_protip) == "function"
end

local function _visible_steps()
    local vs = 1
    if _accessor_ok() then
        vs = tonumber(_acc_nav_visible_step_count()) or 1
    end
    if vs < 1 then vs = 1 end
    return vs
end

local function _protip_text()
    if _accessor_ok() then
        return _acc_nav_protip() or ""
    end
    return ""
end

local function _proceed_slot()
    local vs = _visible_steps()
    local pt = _protip_text()
    local has_pt = (pt ~= "")
    return 2 + vs + (has_pt and 1 or 0)
end

local function _clamp_focus()
    local hi = _proceed_slot()
    if nav_focus < 1 then nav_focus = 1 end
    if nav_focus > hi then nav_focus = hi end
end

function CivBETutorialNav.describe_focus()
    local vs = _visible_steps()
    local pt = _protip_text()
    local has_pt = (pt ~= "")
    local proc_sl = _proceed_slot()

    if nav_focus == 1 then
        local t = (_acc_tutorial_title and _acc_tutorial_title()) or ""
        if t == "" then t = "Tutorial." end
        return "Title. " .. t
    end

    if nav_focus <= 1 + vs then
        local si = nav_focus - 1
        local body = ""
        if _accessor_ok() then
            body = _acc_nav_step_text(si) or ""
        elseif si == vs and _acc_tutorial_step then
            body = _acc_tutorial_step() or ""
        end
        if body == "" then body = "Step " .. tostring(si) .. "." end
        return "Step " .. tostring(si) .. " of " .. tostring(vs) .. ". " .. body
    end

    if has_pt and nav_focus == 2 + vs then
        return "Tip. " .. pt
    end

    if nav_focus == proc_sl then
        return "Continue. Press Enter to advance the tutorial. Press Escape to close."
    end

    return (_acc_tutorial_title and _acc_tutorial_title()) or "Tutorial."
end

function CivBETutorialNav.reset_focus()
    nav_focus = 1
    _clamp_focus()
end

function CivBETutorialNav.after_proceed()
    local vs = _visible_steps()
    nav_focus = 1 + vs
    _clamp_focus()
end

local function _move(delta)
    nav_focus = nav_focus + delta
    local hi = _proceed_slot()
    if nav_focus < 1 then nav_focus = hi end
    if nav_focus > hi then nav_focus = 1 end
    _sq(CivBETutorialNav.describe_focus())
end

local function _activate()
    local proc_sl = _proceed_slot()
    if nav_focus == proc_sl then
        if type(Proceed) == "function" then
            Proceed()
        end
        return true
    end
    _sq(CivBETutorialNav.describe_focus())
    return true
end

local _handler = {
    name             = SCREEN_ID,
    capturesAllInput = true,

    onActivate = function()
        Speech.silenceAll()
        Speech.setActiveScreen(SCREEN_ID)
    end,

    onDeactivate = function()
        Speech.clearActiveScreen(SCREEN_ID)
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        if KeyIsEsc(nk) then
            if type(HideWindow) == "function" then
                pcall(HideWindow)
            end
            return true
        end

        if KeyIsUp(nk) or KeyIsLeft(nk) then
            _move(-1)
            return true
        end

        if KeyIsDown(nk) or KeyIsRight(nk) then
            _move(1)
            return true
        end

        if KeyIsEnter(nk) then
            return _activate()
        end

        return false
    end,
}

function CivBETutorialNav.pushHandler()
    if _pushed then return end
    HandlerStack.install()
    HandlerStack.push(_handler)
    _pushed = true
end

function CivBETutorialNav.popHandler()
    if not _pushed then return end
    HandlerStack.pop(SCREEN_ID)
    _pushed = false
end

print("CivBEAccess dev: TutorialAccess loaded (HandlerStack v=2).")
