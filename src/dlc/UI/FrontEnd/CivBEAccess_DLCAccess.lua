-- CivBEAccess_DLCAccess.lua
-- Keyboard access for the DLC / Premium Content screen.
-- Injected into assets\UI\FrontEnd\PremiumContentMenu.lua.
--
-- Controls:
--   Up/Down  -- cycle through DLC entries; each move speaks name + enabled state
--   Enter    -- toggle the focused DLC on/off
--   S / A    -- save (Accept): apply changes and close
--   Escape   -- cancel: discard changes and close
if CivBEAccess_DLCAccess then return end
CivBEAccess_DLCAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Input")
include("CivBEAccess_Keys")

local g_focus = 1

-- ── DLC list helpers ──────────────────────────────────────────────────────────

local function _count()
    return g_DLCState and #g_DLCState or 0
end

local function _speakFocus()
    local n = _count()
    if n == 0 then
        Speech.announce("overlay_event", { overlayId = "dlcaccess", eventId = "no_dlc_found" })
        return
    end
    local entry = g_DLCState[g_focus]
    if not entry then return end
    local state = entry.Active and "enabled" or "disabled"
    Speech.announce("overlay_event", { overlayId = "dlcaccess", eventId = "dynamic", payload = { expr = entry.Description .. ": " .. state .. "." } })
end

local function _moveFocus(delta)
    local n = _count()
    if n == 0 then return end
    g_focus = ((g_focus - 1 + delta) % n) + 1
    _speakFocus()
end

local function _toggleFocus()
    local entry = g_DLCState and g_DLCState[g_focus]
    if not entry then return end
    entry.Active = not entry.Active
    local state = entry.Active and "enabled" or "disabled"
    Speech.announce("overlay_event", { overlayId = "dlcaccess", eventId = "dynamic", payload = { expr = entry.Description .. ": " .. state .. "." } })
    -- The visual Enable/Disable buttons are separate controls; we can't update
    -- their hide state without access to their closures.  The change IS tracked
    -- in g_DLCState and will be applied by OnOK when the user saves.
    print("ACCESSIBILITY: DLC toggled: " .. entry.Description .. " -> " .. state)
end

-- ── Opening announcement ──────────────────────────────────────────────────────

local function _announceScreen()
    local n = _count()
    if n == 0 then
        Speech.announce("overlay_event", { overlayId = "dlcaccess", eventId = "dlc_no_packages_found_escape_to_cancel" }, { queued = true })
        return
    end
    local parts = {}
    for _, entry in ipairs(g_DLCState) do
        local state = entry.Active and "on" or "off"
        table.insert(parts, entry.Description .. " " .. state)
    end
    Speech.announce("overlay_event", {
        overlayId = "dlcaccess",
        eventId = "speech_line",
        payload = { text = table.concat(parts, ". ") .. ". Up and Down to browse, Enter to toggle, S to save, Escape to cancel." },
    }, { queued = true })
end

-- ── Key handler ───────────────────────────────────────────────────────────────

local function _onKey(key)
    if     KeyIsUp(key)    then _moveFocus(-1)
    elseif KeyIsDown(key)  then _moveFocus(1)
    elseif KeyIsEnter(key) then _toggleFocus()
    elseif KeyIsEsc(key)   then
        local ok, err = pcall(OnCancel)
        if not ok then
            print("ACCESSIBILITY: ERROR DLC OnCancel: " .. tostring(err))
        end
    else
        -- S key (83) or A key (65) = save/accept.
        if key == 83 or key == 65 then
            local ok, err = pcall(OnOK)
            if not ok then
                print("ACCESSIBILITY: ERROR DLC OnOK: " .. tostring(err))
            end
        end
    end
end

-- ── ShowHideHandler wrapper ───────────────────────────────────────────────────

local _origShowHide = ShowHideHandler
function ShowHideHandler(bIsHide, bIsInit)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, bIsHide, bIsInit)
        if not ok then
            print("ACCESSIBILITY: ERROR DLC ShowHideHandler: " .. tostring(err))
        end
    end
    if not bIsHide then
        -- RefreshDLC() has been called by the original handler; g_DLCState is populated.
        g_focus = 1
        Input.install("FrontEnd.DLC")
        Input.push(_onKey, "DLC")
        _announceScreen()
    else
        Input.pop("DLC")
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
