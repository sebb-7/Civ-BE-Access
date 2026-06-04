-- CivBEAccess_UnitUpgradeAccess.lua
-- Keyboard navigation for the Unit Upgrade popup.
-- Injected into UnitUpgradePopup.lua after Initialize().
-- SELECT_UNIT:  arrow keys browse units with pending upgrades; Enter selects.
-- UPGRADE_UNIT: arrow keys browse available perks; Enter applies; Escape ignores.
if CivBEAccess_UnitUpgradeAccess then return end
CivBEAccess_UnitUpgradeAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Keys")
include("CivBEAccess_ScreenBase")

local _POPUP_TYPE = ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_UNIT_UPGRADE"]

local _items   = {}   -- { name, upgrade, perk } in UPGRADE mode; { name, unit } in SELECT mode
local _inUpgradeMode = false   -- true once a unit has been selected

-- ── State constants exposed via injected accessors ────────────────────────────
local STATE_SELECT  = 1
local STATE_UPGRADE = 2
local STATE_VIEW    = 3

-- ── Helpers ───────────────────────────────────────────────────────────────────
local function _perkName(perk)
    local row = GameInfo.UnitPerks and GameInfo.UnitPerks[perk.ID]
    if row and row.Description then
        return Locale.ConvertTextKey(row.Description)
    end
    return "Perk " .. tostring(perk.ID)
end

local function _unitName(unit)
    return Locale.ConvertTextKey(unit.Name or unit.Description or "Unit")
end

local function _upgradeName(upgrade)
    if upgrade.Description then
        return Locale.ConvertTextKey(upgrade.Description)
    end
    return "Upgrade"
end

-- ── Build item lists ──────────────────────────────────────────────────────────
local function _buildPerkList(unit)
    _items = {}
    if not unit then return end
    local nextLevel = unit.NextLevel or 1
    local upgrades  = unit.Upgrades and unit.Upgrades[nextLevel]
    if not upgrades then return end
    for _, upgrade in pairs(upgrades) do
        if upgrade.IsPurchasable then
            for _, perk in ipairs(upgrade.Perks or {}) do
                if not perk.HasPerk then
                    local name = _perkName(perk) .. " (" .. _upgradeName(upgrade) .. ")"
                    table.insert(_items, { name = name, upgrade = upgrade, perk = perk })
                end
            end
        end
    end
end

local function _buildUnitList()
    _items = {}
    local allUnits = nil
    if _acc_upgrade_all_units then
        local ok, err = pcall(function() allUnits = _acc_upgrade_all_units() end)
        if not ok then print("ACCESSIBILITY: ERROR UnitUpgrade _acc_upgrade_all_units: " .. tostring(err)) end
    end
    if not allUnits then return end
    for _, unit in ipairs(allUnits) do
        if unit.HasPendingUpgrade and not unit.IsIgnored then
            table.insert(_items, { name = _unitName(unit), unit = unit })
        end
    end
end

-- ── Transition: select a unit → UPGRADE_UNIT mode ────────────────────────────
local function _selectUnit(entry)
    local unit = entry.unit
    local ok, err = pcall(function()
        _acc_upgrade_do_set_unit(unit)
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR UnitUpgrade set unit: " .. tostring(err))
        return
    end
    _inUpgradeMode = true
    local ok2, err2 = pcall(_buildPerkList, unit)
    if not ok2 then
        print("ACCESSIBILITY: ERROR UnitUpgrade build perks: " .. tostring(err2))
    end
    local uname = _unitName(unit)
    local count  = #_items
    if count == 0 then
        Speech.announce("overlay_event", {
            overlayId = "unit_upgrade_access",
            eventId = "speech_line",
            payload = { text = "Upgrading " .. uname .. ". No perks available." },
        }, { queued = true })
    else
        Speech.announce("overlay_event", {
            overlayId = "unit_upgrade_access",
            eventId = "speech_line",
            payload = { text = "Upgrading " .. uname .. ". " .. tostring(count) .. " perks available." },
        }, { queued = true })
        _screen:rebuild()
        _screen:speakFocused()
    end
end

-- ── Apply a perk ──────────────────────────────────────────────────────────────
local function _applyPerk(entry)
    local ok, err = pcall(function()
        _acc_upgrade_do_pick(entry.upgrade, entry.perk)
        Speech.announce("overlay_event", { overlayId = "unit_upgrade_access", eventId = "applying_entry_name" }, { queued = true })
        OnAcceptPerk()
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR UnitUpgrade apply perk: " .. tostring(err))
    end
end

-- ── Engine close: state-aware ─────────────────────────────────────────────────
-- In UPGRADE mode Escape means "ignore perk", not "close popup".
-- In SELECT / VIEW mode Escape closes the popup.
local function _engineClose()
    local curState = STATE_SELECT
    if _acc_upgrade_state then
        local ok, v = pcall(_acc_upgrade_state)
        if ok then curState = v or STATE_SELECT end
    end
    if curState == STATE_UPGRADE then
        Speech.announce("overlay_event", { overlayId = "unit_upgrade_access", eventId = "upgrade_skipped" }, { queued = true })
        local ok, err = pcall(OnIgnorePerk)
        if not ok then print("ACCESSIBILITY: ERROR UnitUpgrade OnIgnorePerk: " .. tostring(err)) end
    else
        pcall(function() UIManager:DequeuePopup(ContextPtr) end)
    end
end

-- ── Screen instance ───────────────────────────────────────────────────────────
local function _formatFocused(self)
    if #_items == 0 then return "" end
    local e = _items[self:focus()]
    if not e then return "" end
    return tostring(self:focus()) .. " of " .. tostring(#_items) .. ". " .. (e.name or "")
end

_screen = Screen.new({
    name             = "UnitUpgrade",
    titleText        = "Unit upgrade",
    capturesAllInput = true,
    engineClose      = _engineClose,
    buildItems       = function(self)
        -- _items is populated externally (_buildUnitList / _buildPerkList);
        -- rebuild() just counts the current list.
        return #_items
    end,
    formatFocused = _formatFocused,
    selectFocused = function(self)
        local curState = STATE_SELECT
        if _acc_upgrade_state then
            local ok, v = pcall(_acc_upgrade_state)
            if ok then curState = v or STATE_SELECT end
        end
        if curState == STATE_UPGRADE then
            if self:focus() >= 1 and self:focus() <= #_items then
                _applyPerk(_items[self:focus()])
            end
        elseif curState == STATE_SELECT then
            if self:focus() >= 1 and self:focus() <= #_items and _items[self:focus()].unit then
                _selectUnit(_items[self:focus()])
            end
        end
    end,
})

-- ── Announce on popup show ────────────────────────────────────────────────────
-- SerialEventGameMessagePopup handler fires AFTER OnPopup (because our include
-- runs after Initialize() which is after Events.SerialEventGameMessagePopup.Add(OnPopup)).
local _pushed = false
local function _onUpgradePopup(popupInfo)
    if type(popupInfo) ~= "table" then return end
    if _POPUP_TYPE == nil or popupInfo.Type ~= _POPUP_TYPE then return end
    if _pushed then return end
    local ok, err = pcall(function()
        _inUpgradeMode = false
        -- OnPopup → ShowWindow → Reset → Refresh → m_allUnits populated by now.
        local ok2, err2 = pcall(_buildUnitList)
        if not ok2 then
            print("ACCESSIBILITY: ERROR UnitUpgrade build units: " .. tostring(err2))
        end
        local count = #_items
        if count == 0 then
            Speech.announce("overlay_event", { overlayId = "unit_upgrade_access", eventId = "unit_upgrade_no_units_available" }, { queued = true })
            return
        end
        _screen:open()
        _pushed = true
        -- If exactly one upgradeable unit, auto-select it.
        if count == 1 then
            _selectUnit(_items[1])
        end
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR UnitUpgrade show: " .. tostring(err))
    end
end
Events.SerialEventGameMessagePopup.Add(_onUpgradePopup)

-- Wrap OnClose/OnHide to track popup lifecycle and pop screen.
local _origOnClose = OnClose
function OnClose(...)
    _screen:close()
    _pushed = false
    if _origOnClose then return _origOnClose(...) end
end

-- Deferred install: avoid double-call during popup init (base file calls SetInputHandler
-- before our include; second call at load time corrupts the preprocessor list → crash).
-- CivBEAccess_GameReady fires from LoadScreenClose after all InGame UI is initialised.
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function()
        HandlerStack.install()
    end)
end)

print("ACCESSIBILITY: UnitUpgradeAccess loaded.")
