-- CivBEAccess_MilitaryOverviewAccess.lua
-- Row/column keyboard navigation for the Military Overview (F3) screen.
-- TARGET FILE: assets/UI/InGame/Popups/MilitaryOverview.lua (base; no Expansion1 counterpart)
-- ShowHideHandler: ShowHideHandler(bIsHide, bInitState) — line 397
-- InputHandler:    InputHandler(uiMsg, wParam, lParam)   — line 56
if CivBEAccess_MilitaryOverviewAccess then return end
CivBEAccess_MilitaryOverviewAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_Shared")
include("CivBEAccess_OverlayRouting")
TRACE_LOAD("MilOverview")

local g_units = {}   -- list of cached unit snapshots; rebuilt on show
local g_row   = 1
local g_col   = 1

-- ── build unit list ───────────────────────────────────────────────────────────

local function _unitType(unit)
    local okOrb, isOrb = pcall(function() return unit:IsOrbitalUnit() end)
    if okOrb and isOrb then return "orbital" end
    local okCt, ct = pcall(function() return unit:GetUnitCombatType() end)
    if okCt and ct ~= nil and ct ~= -1 then return "military" end
    return "civilian"
end

local function _buildUnits()
    g_units = {}
    g_row   = 1
    g_col   = 1
    local pPlayer = Players and Game and Players[Game.GetActivePlayer()]
    if not pPlayer then return end
    local military, civilian, orbital = {}, {}, {}
    for unit in pPlayer:Units() do
        local ok, entry = pcall(function()
            return {
                owner  = unit:GetOwner(),
                id     = unit:GetID(),
                x      = unit:GetX(),
                y      = unit:GetY(),
                name   = Locale.Lookup(unit:GetNameKey()),
                str    = (unit.GetBaseCombatStrength and unit:GetBaseCombatStrength()) or 0,
                ranged = (unit.GetBaseRangedCombatStrength and unit:GetBaseRangedCombatStrength()) or 0,
                hp_cur = (unit.GetMaxHitPoints and unit.GetDamage)
                          and (unit:GetMaxHitPoints() - unit:GetDamage())
                          or nil,
                hp_max = unit.GetMaxHitPoints and unit:GetMaxHitPoints() or nil,
                moves  = unit:MovesLeft(),
                maxmv  = unit:MaxMoves(),
                utype  = _unitType(unit),
            }
        end)
        if ok and type(entry) == "table" then
            if entry.utype == "orbital" then
                orbital[#orbital + 1] = entry
            elseif entry.utype == "military" then
                military[#military + 1] = entry
            else
                civilian[#civilian + 1] = entry
            end
        end
    end
    for _, e in ipairs(military) do g_units[#g_units + 1] = e end
    for _, e in ipairs(civilian) do g_units[#g_units + 1] = e end
    for _, e in ipairs(orbital)  do g_units[#g_units + 1] = e end
    TRACE("MilOverview", "BUILD", "count=%d", #g_units)
end

-- ── column definitions ────────────────────────────────────────────────────────

local COL_DEFS = {
    {
        name = "Unit",
        fn = function(u) return u.name end,
    },
    {
        name = "Strength",
        fn = function(u)
            local parts = {}
            if u.str    and u.str    > 0 then parts[#parts + 1] = "melee "  .. tostring(u.str) end
            if u.ranged and u.ranged > 0 then parts[#parts + 1] = "ranged " .. tostring(u.ranged) end
            return #parts > 0 and table.concat(parts, ", ") or "no combat"
        end,
    },
    {
        name = "HP",
        fn = function(u)
            if u.hp_max and u.hp_cur then
                return tostring(u.hp_cur) .. " of " .. tostring(u.hp_max) .. " HP"
            end
            return "full health"
        end,
    },
    {
        name = "Moves",
        fn = function(u)
            return "moves " .. tostring(u.moves) .. " of " .. tostring(u.maxmv)
        end,
    },
    {
        name = "Type",
        fn = function(u) return u.utype end,
    },
}

-- ── navigation helpers ────────────────────────────────────────────────────────

local function _cell()
    if #g_units == 0 then return "No units." end
    local u   = g_units[g_row]
    local col = COL_DEFS[g_col]
    local ok, val = pcall(col.fn, u)
    if not ok then
        print("ACCESSIBILITY: ERROR MilOverview cell col=" .. g_col .. ": " .. tostring(val))
        val = "error"
    end
    return string.format("%s, row %d of %d, column %d of %d.",
        tostring(val), g_row, #g_units, g_col, #COL_DEFS)
end

local function _speak()
    Speech.say(_cell(), true)
    TRACE("MilOverview", "CELL", "row=%d col=%d", g_row, g_col)
end

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _origShow = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origShow then
        local ok, err = pcall(_origShow, bIsHide, bInitState)
        if not ok then
            print("ACCESSIBILITY: ERROR MilOverview ShowHideHandler: " .. tostring(err))
        end
    end
    if not bIsHide then
        if CivBEAccess_OverlayRouting and CivBEAccess_OverlayRouting.closeOtherPopupsExcept then
            pcall(function()
                CivBEAccess_OverlayRouting.closeOtherPopupsExcept(
                    ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_MILITARY_OVERVIEW)
            end)
        end
        local ok, err = pcall(_buildUnits)
        if not ok then
            print("ACCESSIBILITY: ERROR MilOverview buildUnits: " .. tostring(err))
        end
        TRACE("MilOverview", "SHOW", "units=%d", #g_units)
        if #g_units > 0 then
            Speech.say("Military overview. " .. tostring(#g_units) .. " units."
                .. " Up and Down for rows. Left and Right for columns. Enter to jump to unit.", false)
            _speak()
        else
            Speech.say("Military overview. No units.", false)
        end
    else
        TRACE("MilOverview", "HIDE", "ok")
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

-- ── input handler ─────────────────────────────────────────────────────────────

local _origInput = InputHandler
function InputHandler(uiMsg, wParam, lParam)
    if uiMsg ~= KeyEvents.KeyDown then
        if _origInput then return _origInput(uiMsg, wParam, lParam) end
        return false
    end

    TRACE_KEY("MilOverview", wParam)

    local nk = KeyNorm(wParam)

    -- Up: previous row
    if KeyIsUp(nk) then
        if #g_units == 0 then return true end
        g_row = ((g_row - 2) % #g_units) + 1
        _speak()
        return true
    end
    -- Down: next row
    if KeyIsDown(nk) then
        if #g_units == 0 then return true end
        g_row = (g_row % #g_units) + 1
        _speak()
        return true
    end
    -- Left: previous column
    if KeyIsLeft(nk) then
        g_col = ((g_col - 2) % #COL_DEFS) + 1
        _speak()
        return true
    end
    -- Right: next column
    if KeyIsRight(nk) then
        g_col = (g_col % #COL_DEFS) + 1
        _speak()
        return true
    end
    -- Slash: re-read current cell
    if KeyIsSlash(nk) then
        _speak()
        return true
    end
    -- Enter: jump to unit on world map
    if KeyIsEnter(nk) then
        if #g_units > 0 then
            local u = g_units[g_row]
            local ok, err = pcall(function()
                UI.LookAt(Map.GetPlot(u.x, u.y), 0)
                Events.SerialEventUnitFlagSelected(u.owner, u.id)
            end)
            if not ok then
                print("ACCESSIBILITY: ERROR MilOverview jump: " .. tostring(err))
            end
            Speech.say("Jumped to " .. u.name .. ".", true)
        end
        return true
    end

    if _origInput then return _origInput(uiMsg, wParam, lParam) end
    return false
end
ContextPtr:SetInputHandler(InputHandler)

TRACE("MilOverview", "INIT", "registered")
