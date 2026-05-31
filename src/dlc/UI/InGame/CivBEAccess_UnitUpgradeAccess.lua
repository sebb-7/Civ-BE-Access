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

local _POPUP_TYPE = ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_UNIT_UPGRADE"]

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

local function _announce()
    if #_items == 0 then
        Speech.speakInterrupt("No options available.")
        return
    end
    if _cursor < 1 then _cursor = 1 end
    if _cursor > #_items then _cursor = #_items end
    local e   = _items[_cursor]
    local pos = tostring(_cursor) .. " of " .. tostring(#_items)
    Speech.speakInterrupt(pos .. ". " .. e.name)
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
        Speech.speakQueued("Upgrading " .. uname .. ". No perks available.")
    else
        Speech.speakQueued("Upgrading " .. uname .. ". " .. tostring(count) .. " perks available.")
        _announce()
    end
end

-- ── Apply a perk ──────────────────────────────────────────────────────────────
local function _applyPerk(entry)
    local ok, err = pcall(function()
        _acc_upgrade_do_pick(entry.upgrade, entry.perk)
        Speech.speakQueued("Applying " .. entry.name .. ".")
        OnAcceptPerk()
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR UnitUpgrade apply perk: " .. tostring(err))
    end
end

-- ── Handler ───────────────────────────────────────────────────────────────────
local _handler = {
    name             = "UnitUpgrade",
    capturesAllInput = true,
    passthroughKeys  = {},
    handleKey        = function(self, nk, ctrl, shift, alt)
        local _curState = STATE_SELECT
        if _acc_upgrade_state then
            local ok, v = pcall(_acc_upgrade_state)
            if ok then _curState = v or STATE_SELECT
            else print("ACCESSIBILITY: ERROR UnitUpgrade _acc_upgrade_state: " .. tostring(v)) end
        end
        local state = _curState

        -- Arrow navigation (shared between SELECT and UPGRADE modes)
        if KeyIsUp(nk) or KeyIsLeft(nk) then
            if #_items > 0 then
                _cursor = ((_cursor - 2) % #_items) + 1
                _announce()
            end
            return true
        elseif KeyIsDown(nk) or KeyIsRight(nk) then
            if #_items > 0 then
                _cursor = (_cursor % #_items) + 1
                _announce()
            end
            return true
        end

        if state == STATE_UPGRADE then
            if KeyIsEnter(nk) then
                if _cursor >= 1 and _cursor <= #_items then
                    _applyPerk(_items[_cursor])
                end
                return true
            elseif KeyIsEsc(nk) then
                Speech.speakQueued("Upgrade skipped.")
                local ok, err = pcall(OnIgnorePerk)
                if not ok then print("ACCESSIBILITY: ERROR UnitUpgrade OnIgnorePerk: " .. tostring(err)) end
                return true
            end

        elseif state == STATE_SELECT then
            if KeyIsEnter(nk) then
                if _cursor >= 1 and _cursor <= #_items and _items[_cursor].unit then
                    _selectUnit(_items[_cursor])
                end
                return true
            elseif KeyIsEsc(nk) then
                HandlerStack.pop("UnitUpgrade")
                return false   -- pass through so engine Close() fires
            end

        elseif state == STATE_VIEW then
            if KeyIsEsc(nk) then
                HandlerStack.pop("UnitUpgrade")
                return false   -- pass through
            end
        end

        return false
    end,
}

-- ── Announce on popup show ────────────────────────────────────────────────────
-- SerialEventGameMessagePopup handler fires AFTER OnPopup (because our include
-- runs after Initialize() which is after Events.SerialEventGameMessagePopup.Add(OnPopup)).
local function _onUpgradePopup(popupInfo)
    if type(popupInfo) ~= "table" then return end
    if _POPUP_TYPE == nil or popupInfo.Type ~= _POPUP_TYPE then return end
    local ok, err = pcall(function()
        _inUpgradeMode = false
        -- OnPopup → ShowWindow → Reset → Refresh → m_allUnits populated by now.
        local ok2, err2 = pcall(_buildUnitList)
        if not ok2 then
            print("ACCESSIBILITY: ERROR UnitUpgrade build units: " .. tostring(err2))
        end
        local count = #_items
        if count == 0 then
            Speech.speakQueued("Unit upgrade. No units available.")
            return
        end
        HandlerStack.push(_handler)
        -- If exactly one upgradeable unit, auto-select it.
        if count == 1 then
            _selectUnit(_items[1])
            return
        end
        Speech.speakQueued("Unit upgrade. " .. tostring(count) .. " units available.")
        _announce()
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR UnitUpgrade show: " .. tostring(err))
    end
end
Events.SerialEventGameMessagePopup.Add(_onUpgradePopup)
-- Deferred install: avoid double-call during popup init (base file calls SetInputHandler
-- before our include; second call at load time corrupts the preprocessor list → crash).
-- CivBEAccess_GameReady fires from LoadScreenClose after all InGame UI is initialised.
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function()
        HandlerStack.install()
    end)
end)

print("ACCESSIBILITY: UnitUpgradeAccess loaded.")
