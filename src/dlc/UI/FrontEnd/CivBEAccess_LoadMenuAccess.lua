-- CivBEAccess_LoadMenuAccess.lua
-- Arrow-key navigation for the Load Game screen.
-- Injected into assets\DLC\Expansion1\UI\FrontEnd\LoadMenu.lua via be_injector.py
-- after the last line so all globals (g_FileList, SetSelected, OnStartButton,
-- OnBack, GetDisplayName) are already defined.
if CivBEAccess_LoadMenuAccess then return end
CivBEAccess_LoadMenuAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Input")
include("CivBEAccess_Keys")

-- ShowHideHandler reference captured before we redefine it.
local _origShowHide = ShowHideHandler

-- ── Save count ────────────────────────────────────────────────────────────────
local function _count()
    if g_ShowCloudSaves then
        return Steam.GetMaxCloudSaves()
    end
    return #g_FileList
end

-- ── Save label with optional turn number ──────────────────────────────────────
local function _labelAt(i)
    if g_ShowCloudSaves then
        return "Cloud save " .. tostring(i)
    end
    local file = g_FileList[i]
    if not file then return "Save " .. tostring(i) end
    return GetDisplayName(file)
end

local function _speakSelected()
    if g_iSelected == -1 then
        Speech.announce("overlay_event", { overlayId = "load_menu_access", eventId = "no_save_selected" })
        return
    end
    local name = _labelAt(g_iSelected)
    -- Attempt to read turn number from save header for context.
    if not g_ShowCloudSaves then
        local ok, header = pcall(PreGame.GetFileHeader, g_FileList[g_iSelected])
        if ok and header and header.TurnNumber then
            Speech.announce("overlay_event", { overlayId = "load_menu_access", eventId = "dynamic", payload = { expr = name .. ". Turn " .. tostring(header.TurnNumber) .. "." } })
            return
        end
    end
    Speech.announce("overlay_event", { overlayId = "load_menu_access", eventId = "dynamic", payload = { expr = name } })
end

-- ── List navigation ───────────────────────────────────────────────────────────
local function _moveSelection(delta)
    local n = _count()
    if n == 0 then
        Speech.announce("overlay_event", { overlayId = "load_menu_access", eventId = "no_saves" })
        return
    end
    local cur = g_iSelected
    if cur == -1 then
        -- Nothing selected yet: start at top or bottom depending on direction.
        cur = (delta > 0) and 1 or n
    else
        cur = cur + delta
        if cur < 1 then cur = n end
        if cur > n then cur = 1 end
    end
    SetSelected(cur)
    _speakSelected()
end

-- ── Key handler ───────────────────────────────────────────────────────────────
local function _onKey(key)
    if KeyIsUp(key) then
        _moveSelection(-1)
    elseif KeyIsDown(key) then
        _moveSelection(1)
    elseif KeyIsEnter(key) then
        if g_iSelected ~= -1 then
            local ok, err = pcall(OnStartButton)
            if not ok then
                print("ACCESSIBILITY: ERROR LoadMenu OnStartButton: " .. tostring(err))
            end
        else
            Speech.announce("overlay_event", { overlayId = "load_menu_access", eventId = "no_save_selected_press_down_arrow_to_browse_saves" })
        end
    elseif KeyIsEsc(key) then
        -- Mirror the original InputHandler: close delete-confirm dialog if open,
        -- otherwise go back.
        if Controls.DeleteConfirm:IsHidden() then
            pcall(OnBack)
        else
            Controls.DeleteConfirm:SetHide(true)
        end
    end
end

-- ── ShowHideHandler wrapper ───────────────────────────────────────────────────
-- The original ShowHideHandler calls SetupFileButtonList() which populates
-- g_FileList before we announce the save count.
function ShowHideHandler(isHide)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, isHide)
        if not ok then
            print("ACCESSIBILITY: ERROR LoadMenu ShowHideHandler: " .. tostring(err))
        end
    end
    if not isHide then
        Input.install("FrontEnd.LoadMenu")
        Input.push(_onKey, "LoadMenu")
        local n = _count()
        if n == 0 then
            Speech.announce("overlay_event", { overlayId = "load_menu_access", eventId = "load_game_no_saves_found" }, { queued = true })
        else
            Speech.announce("overlay_event", {
                overlayId = "load_menu_access",
                eventId = "speech_line",
                payload = { text = "Load game. " .. tostring(n) .. " saves. Up and down to browse." },
            }, { queued = true })
        end
    else
        Input.pop("LoadMenu")
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
