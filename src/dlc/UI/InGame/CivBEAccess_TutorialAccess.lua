-- CivBEAccess_TutorialAccess.lua
-- Injected after _acc_tutorial_step() in Expansion1 TutorialPopup.lua (before first include).
--
-- Requires globals from TutorialPopup.lua:
--   Proceed, HideWindow
--   _acc_tutorial_title, _acc_tutorial_step (existing)
--   _acc_nav_visible_step_count, _acc_nav_step_text, _acc_nav_protip (add snippet to TutorialPopup.lua)
--
-- Interaction model (aligned with front-end CivBEAccess_* menus):
--   Up / Down — move focus across title, each visible step line, optional pro tip, Continue
--   Enter     — read focused item with Speech; on Continue, runs Proceed()
--   Escape    — HideWindow() / dismiss tutorial
--
if CivBEAccess_TutorialAccess then return end
CivBEAccess_TutorialAccess = true

include("CivBEAccess_Speech")

-- Table required before `function CivBETutorialNav.foo()` syntax (TutorialWrap indexes this).
CivBETutorialNav = CivBETutorialNav or {}

-- ── Focus navigation ────────────────────────────────────────────────────────────

local nav_focus = 1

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

--- Last slot index for current tutorial panel layout.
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

local function _describe_focus_for_speech()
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

--- After Proceed(): land keyboard focus on the newest visible step row (still readable).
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
    Speech.speakQueued(_describe_focus_for_speech())
end

local function _activate()
    local proc_sl = _proceed_slot()
    if nav_focus == proc_sl then
        if type(Proceed) == "function" then
            Proceed()
        end
        return true
    end
    Speech.speakQueued(_describe_focus_for_speech())
    return true
end

-- Store the original InputHandler if it's already been set (shouldn't be at this injection point)
local _origInputHandler = (ContextPtr and ContextPtr.GetInputHandler and pcall(function() return ContextPtr:GetInputHandler() end)) or nil

function _onInput(uiMsg, wParam, lParam)
    if uiMsg ~= KeyEvents.KeyDown then
        -- Delegate non-KeyDown to original handler if it exists
        if type(_origInputHandler) == "function" then
            return _origInputHandler(uiMsg, wParam, lParam)
        end
        return false
    end

    local nk = tonumber(wParam) or -1

    if wParam == Keys.VK_ESCAPE then
        if type(HideWindow) == "function" then
            HideWindow()
        end
        return true
    end

    -- Up / Left: previous
    if wParam == Keys.VK_UP or wParam == Keys.VK_LEFT then
        _move(-1)
        return true
    end

    -- Down / Right: next
    if wParam == Keys.VK_DOWN or wParam == Keys.VK_RIGHT then
        _move(1)
        return true
    end

    -- Enter
    if nk == 13 or nk == 102 or wParam == Keys.VK_RETURN then
        return _activate()
    end

    -- Delegate unhandled keys to original handler
    if type(_origInputHandler) == "function" then
        return _origInputHandler(uiMsg, wParam, lParam)
    end

    return false
end

-- Defer SetInputHandler until after TutorialPopup defines its own (which will happen after this injection)
-- We'll wrap it later in TutorialWrap
function CivBETutorialNav.install_handler()
    ContextPtr:SetInputHandler(_onInput)
end

print("CivBEAccess dev: TutorialAccess loaded.")
