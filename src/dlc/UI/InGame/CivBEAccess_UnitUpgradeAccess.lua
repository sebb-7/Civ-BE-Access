-- CivBEAccess_UnitUpgradeAccess.lua
-- Keyboard navigation for the Unit Upgrade popup.
-- Injected into UnitUpgradePopup.lua after Initialize().
-- SELECT_UNIT:  arrow keys browse units with pending upgrades; Enter selects.
-- UPGRADE_UNIT: arrow keys browse available perks; Enter applies; Escape ignores.
if CivBEAccess_UnitUpgradeAccess then return end
CivBEAccess_UnitUpgradeAccess = true

include("CivBEAccess_Speech")

local _items   = {}   -- { name, upgrade, perk } in UPGRADE mode; { name, unit } in SELECT mode
local _cursor  = 1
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
    _items  = {}
    _cursor = 1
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
    _items  = {}
    _cursor = 1
    local allUnits = _acc_upgrade_all_units and _acc_upgrade_all_units()
    if not allUnits then return end
    for _, unit in ipairs(allUnits) do
        if unit.HasPendingUpgrade and not unit.IsIgnored then
            table.insert(_items, { name = _unitName(unit), unit = unit })
        end
    end
end

local function _announce()
    if #_items == 0 then
        Speech.say("No options available.", true)
        return
    end
    if _cursor < 1 then _cursor = 1 end
    if _cursor > #_items then _cursor = #_items end
    local e   = _items[_cursor]
    local pos = tostring(_cursor) .. " of " .. tostring(#_items)
    Speech.say(pos .. ". " .. e.name, true)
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
        Speech.say("Upgrading " .. uname .. ". No perks available.", false)
    else
        Speech.say("Upgrading " .. uname .. ". " .. tostring(count) .. " perks available.", false)
        _announce()
    end
end

-- ── Apply a perk ──────────────────────────────────────────────────────────────
local function _applyPerk(entry)
    local ok, err = pcall(function()
        _acc_upgrade_do_pick(entry.upgrade, entry.perk)
        Speech.say("Applying " .. entry.name .. ".", false)
        OnAcceptPerk()
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR UnitUpgrade apply perk: " .. tostring(err))
    end
end

-- ── Replace OnInput ───────────────────────────────────────────────────────────
local _origInput = OnInput
function OnInput(uiMsg, wParam, lParam)
    if uiMsg ~= KeyEvents.KeyDown then
        return _origInput(uiMsg, wParam, lParam)
    end

    local state = _acc_upgrade_state and _acc_upgrade_state() or STATE_SELECT

    -- Arrow navigation (shared between SELECT and UPGRADE modes)
    if wParam == Keys.VK_UP or wParam == Keys.VK_LEFT then
        if #_items > 0 then
            _cursor = ((_cursor - 2) % #_items) + 1
            _announce()
        end
        return true
    elseif wParam == Keys.VK_DOWN or wParam == Keys.VK_RIGHT then
        if #_items > 0 then
            _cursor = (_cursor % #_items) + 1
            _announce()
        end
        return true
    end

    if state == STATE_UPGRADE then
        if wParam == Keys.VK_RETURN then
            if _cursor >= 1 and _cursor <= #_items then
                _applyPerk(_items[_cursor])
            end
            return true
        elseif wParam == Keys.VK_ESCAPE then
            Speech.say("Upgrade skipped.", false)
            pcall(OnIgnorePerk)
            return true
        end

    elseif state == STATE_SELECT then
        if wParam == Keys.VK_RETURN then
            if _cursor >= 1 and _cursor <= #_items and _items[_cursor].unit then
                _selectUnit(_items[_cursor])
            end
            return true
        elseif wParam == Keys.VK_ESCAPE then
            return _origInput(uiMsg, wParam, lParam)   -- Close()
        end

    elseif state == STATE_VIEW then
        if wParam == Keys.VK_ESCAPE then
            return _origInput(uiMsg, wParam, lParam)
        end
    end

    return false
end
ContextPtr:SetInputHandler(OnInput)

-- ── Announce on popup show ────────────────────────────────────────────────────
-- SerialEventGameMessagePopup handler fires AFTER OnPopup (because our include
-- runs after Initialize() which is after Events.SerialEventGameMessagePopup.Add(OnPopup)).
local function _onUpgradePopup(popupInfo)
    if type(popupInfo) ~= "table" then return end
    if popupInfo.Type ~= ButtonPopupTypes.BUTTONPOPUP_UNIT_UPGRADE then return end
    local ok, err = pcall(function()
        _inUpgradeMode = false
        -- OnPopup → ShowWindow → Reset → Refresh → m_allUnits populated by now.
        local ok2, err2 = pcall(_buildUnitList)
        if not ok2 then
            print("ACCESSIBILITY: ERROR UnitUpgrade build units: " .. tostring(err2))
        end
        local count = #_items
        if count == 0 then
            Speech.say("Unit upgrade. No units available.", false)
            return
        end
        -- If exactly one upgradeable unit, auto-select it.
        if count == 1 then
            _selectUnit(_items[1])
            return
        end
        Speech.say("Unit upgrade. " .. tostring(count) .. " units available.", false)
        _announce()
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR UnitUpgrade show: " .. tostring(err))
    end
end
Events.SerialEventGameMessagePopup.Add(_onUpgradePopup)

print("ACCESSIBILITY: UnitUpgradeAccess loaded.")
