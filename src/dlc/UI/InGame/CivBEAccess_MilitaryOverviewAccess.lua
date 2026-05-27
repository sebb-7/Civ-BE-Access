-- CivBEAccess_MilitaryOverviewAccess.lua
-- Row/column keyboard navigation for the Military Overview (F3) screen.
-- TARGET FILE: assets/UI/InGame/Popups/MilitaryOverview.lua (base; no Expansion1 counterpart)
-- Injected by be_injector.py at the end of the file. Runs in the popup's
-- own Lua context — never in InGame context.
-- ShowHideHandler: ShowHideHandler(bIsHide, bInitState)
if CivBEAccess_MilitaryOverviewAccess then return end
CivBEAccess_MilitaryOverviewAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_Shared")
include("CivBEAccess_OverlayRouting")
include("CivBEAccess_WorldMapAnnounce")
include("CivBEAccess_HandlerStack")
TRACE_LOAD("MilOverview")

-- Install input dispatch for this popup's ContextPtr.
HandlerStack.install()

-- Game-ready guard: suppress ShowHideHandler fires that occur during game
-- initialization (before "Game loaded. World view active." is announced).
-- CivBE sometimes shows/hides overlay contexts during the load sequence.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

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
    Speech.speakInterrupt(_cell())
    TRACE("MilOverview", "CELL", "row=%d col=%d", g_row, g_col)
end

-- ── handler table ─────────────────────────────────────────────────────────────

local _handler = {
    name             = "MilOverview",
    capturesAllInput = false,

    onActivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(true) end)
        local ok, err = pcall(_buildUnits)
        if not ok then
            print("ACCESSIBILITY: ERROR MilOverview buildUnits: " .. tostring(err))
        end
        TRACE("MilOverview", "ACTIVATE", "units=%d", #g_units)
        if #g_units > 0 then
            -- One speakInterrupt: title + first cell combined. Two separate calls
            -- (speakQueued then speakInterrupt) cause the queued part to be cancelled.
            Speech.speakInterrupt("Military overview. " .. tostring(#g_units) .. " units. " .. _cell())
        else
            Speech.speakInterrupt("Military overview. No units.")
        end
    end,

    onDeactivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(false) end)
        g_units = {}
        pcall(function() CivBEAccess_WorldMapAnnounce.afterOverlayHide("mil_overview") end)
        TRACE("MilOverview", "DEACTIVATE", "ok")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        TRACE_KEY("MilOverview", nk)
        -- Escape: pop handler (panel close is handled by game's own ShowHideHandler).
        if KeyIsEsc(nk) then HandlerStack.pop("MilOverview"); return true end
        -- Up: previous row
        if KeyIsUp(nk) then
            if #g_units == 0 then return false end
            g_row = ((g_row - 2) % #g_units) + 1
            _speak()
            return true
        end
        -- Down: next row
        if KeyIsDown(nk) then
            if #g_units == 0 then return false end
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
                Speech.speakInterrupt("Jumped to " .. u.name .. ".")
            end
            return true
        end

        return false
    end,
}

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _pushed   = false   -- guard: ShowHideHandler fires multiple times on show
local _origShow = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origShow then
        local ok, err = pcall(_origShow, bIsHide, bInitState)
        if not ok then
            print("ACCESSIBILITY: ERROR MilOverview ShowHideHandler: " .. tostring(err))
        end
    end
    -- Re-install _dispatch after calling original SHH in case original re-registered InputHandler.
    if not bInitState then HandlerStack.install() end
    if bInitState then return end
    -- Ignore fires that occur before the game is fully loaded (init-time noise).
    if not _gameReady then return end
    if not bIsHide then
        if not _pushed then
            HandlerStack.push(_handler)
            _pushed = true
        end
    else
        if _pushed then
            HandlerStack.pop("MilOverview")
            _pushed = false
        end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("MilOverview", "INIT", "registered")
