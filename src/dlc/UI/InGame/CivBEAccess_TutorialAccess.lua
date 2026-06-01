-- CivBEAccess_TutorialAccess.lua
-- Injected after navigation accessors in TutorialPopup.lua (Expansion1 + base).
--
-- Requires globals from TutorialPopup.lua:
--   Proceed, HideWindow
--   _acc_tutorial_title, _acc_tutorial_step (existing)
--   _acc_nav_visible_step_count, _acc_nav_step_text, _acc_nav_protip
--
-- Interaction model (Screen base):
--   Up / Down / Left / Right — move focus across title, step lines, pro tip, Continue
--   Enter     — read focused item; on Continue, runs Proceed()
--   Escape    — HideWindow() / dismiss tutorial (owned by base via engineClose)
if CivBEAccess_TutorialAccess then return end
CivBEAccess_TutorialAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_ScreenBase")

local SCREEN_ID = "Tutorial"

-- Table required before `function CivBETutorialNav.foo()` syntax (TutorialWrap indexes this).
CivBETutorialNav = CivBETutorialNav or {}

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

-- Number of focusable slots in the popup right now.
--   slot 1                          → title
--   slots 2 .. 1+vs                 → step lines (vs visible)
--   slot 2+vs (if pro tip present)  → tip
--   slot proc_sl (last)             → Continue button
local function _proceed_slot()
    local vs = _visible_steps()
    local has_pt = (_protip_text() ~= "")
    return 2 + vs + (has_pt and 1 or 0)
end

-- ── Engine close ──────────────────────────────────────────────────────────────
local function _engineClose()
    if type(HideWindow) == "function" then
        pcall(HideWindow)
    end
end

-- ── Format focused slot for speech ───────────────────────────────────────────
local function _format_slot(idx)
    local vs = _visible_steps()
    local pt = _protip_text()
    local has_pt = (pt ~= "")
    local proc_sl = _proceed_slot()

    if idx == 1 then
        local t = (_acc_tutorial_title and _acc_tutorial_title()) or ""
        if t == "" then t = "Tutorial." end
        return "Title. " .. t
    end

    if idx <= 1 + vs then
        local si = idx - 1
        local body = ""
        if _accessor_ok() then
            body = _acc_nav_step_text(si) or ""
        elseif si == vs and _acc_tutorial_step then
            body = _acc_tutorial_step() or ""
        end
        if body == "" then body = "Step " .. tostring(si) .. "." end
        return "Step " .. tostring(si) .. " of " .. tostring(vs) .. ". " .. body
    end

    if has_pt and idx == 2 + vs then
        return "Tip. " .. pt
    end

    if idx == proc_sl then
        return "Continue. Press Enter to advance the tutorial. Press Escape to close."
    end

    return (_acc_tutorial_title and _acc_tutorial_title()) or "Tutorial."
end

-- ── Screen instance ───────────────────────────────────────────────────────────
local _screen = Screen.new({
    name             = SCREEN_ID,
    titleText        = "Tutorial",
    capturesAllInput = true,
    engineClose      = _engineClose,
    buildItems       = function(self)
        return _proceed_slot()
    end,
    formatFocused = function(self)
        return _format_slot(self:focus())
    end,
    selectFocused = function(self)
        -- Enter on Continue runs Proceed(); on any other slot, re-reads it.
        if self:focus() == _proceed_slot() then
            if type(Proceed) == "function" then
                pcall(Proceed)
            end
            return
        end
        self:speakFocused()
    end,
})

-- ── Compatibility shims used by CivBEAccess_TutorialWrap ─────────────────────
-- TutorialWrap calls these by name; we keep the same surface so the wrap file
-- (which is shared with the legacy code path) keeps working without edits.

function CivBETutorialNav.describe_focus()
    if not _screen._pushed then return "" end
    return _format_slot(_screen:focus())
end

function CivBETutorialNav.reset_focus()
    if _screen._pushed then _screen:setFocus(1) end
end

function CivBETutorialNav.after_proceed()
    -- After Proceed() ran and revealed a new step, focus the last visible step.
    if _screen._pushed then
        local vs = _visible_steps()
        _screen:setFocus(1 + vs)
    end
end

function CivBETutorialNav.pushHandler()
    _screen:open()
end

function CivBETutorialNav.popHandler()
    _screen:close()
end

print("CivBEAccess dev: TutorialAccess loaded (Screen base).")
