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
include("CivBEAccess_ScreenBase")
TRACE_LOAD("MilOverview")


-- Game-ready guard: suppress ShowHideHandler fires that occur during game
-- initialization (before "Game loaded. World view active." is announced).
-- CivBE sometimes shows/hides overlay contexts during the load sequence.
local _gameReady = false
pcall(function() LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end) end)

-- ── _gameReady fallback (2026-06-03) ─────────────────────────────────────
-- CivBEAccess_GameReady fires from InGame.lua's ShowHideHandler via our boot
-- include. When InGame.lua / WorldView.lua fail to load (e.g. under the
-- QuickStart bypass path, engine InterfaceModeTypes nil at file-load time),
-- the event never fires and every gated popup stays dead. _isGameReady() flips
-- the flag once Game.GetGameTurn() returns a non-negative number — proof that
-- the game is actually running in InGame.
local function _isGameReady()
    if _gameReady then return true end
    local ok, turn = pcall(function()
        return Game and Game.GetGameTurn and Game.GetGameTurn()
    end)
    if ok and type(turn) == "number" and turn >= 0 then
        _gameReady = true
        return true
    end
    return false
end
local g_units = {}   -- list of cached unit snapshots; rebuilt on show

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

-- ── Screen instance ───────────────────────────────────────────────────────────

-- Grid state: row owned by Screen (focus), col owned here.
local g_col = 1

local function _engineClose()
    if type(OnClose) == "function" then pcall(OnClose) end
end

local function _formatFocused(self)
    local n = self:itemCount()
    if n == 0 then return "No units." end
    local row = self:focus()
    local u   = g_units[row]
    if not u then
        return string.format("Unit no longer available, row %d of %d.", row, n)
    end
    local col = COL_DEFS[g_col]
    local ok, val = pcall(col.fn, u)
    if not ok then val = "error" end
    return string.format("%s, row %d of %d, column %d of %d.",
        tostring(val), row, n, g_col, #COL_DEFS)
end

local _screen = Screen.new({
    name          = "MilOverview",
    titleText     = "Military overview",
    afterHideKey  = "mil_overview",
    engineClose   = _engineClose,
    buildItems    = function(self)
        local ok, err = pcall(_buildUnits)
        if not ok then print("ACCESSIBILITY: ERROR MilOverview buildUnits: " .. tostring(err)) end
        g_col = 1
        return #g_units
    end,
    formatFocused = _formatFocused,
    onLeft = function(self)
        g_col = ((g_col - 2) % #COL_DEFS) + 1
        self:speakFocused()
    end,
    onRight = function(self)
        g_col = (g_col % #COL_DEFS) + 1
        self:speakFocused()
    end,
    selectFocused = function(self)
        local u = g_units[self:focus()]
        if not u then return end
        local ok, err = pcall(function()
            UI.LookAt(Map.GetPlot(u.x, u.y), 0)
            Events.SerialEventUnitFlagSelected(u.owner, u.id)
        end)
        if not ok then print("ACCESSIBILITY: ERROR MilOverview jump: " .. tostring(err)) end
        Speech.announce("overlay_event", { overlayId = "military_overview_access", eventId = "jumped_to_u_name" })
    end,
    onTeardown = function(self) g_units = {} end,
})

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _origShow = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origShow then
        local ok, err = pcall(_origShow, bIsHide, bInitState)
        if not ok then print("ACCESSIBILITY: ERROR MilOverview ShowHideHandler: " .. tostring(err)) end
    end
    if not bInitState then HandlerStack.install() end
    if bInitState or not _isGameReady() then return end
    if not bIsHide then _screen:open() else _screen:close() end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("MilOverview", "INIT", "registered (Screen base)")
