-- Fog-of-war contract tests (offline mocks).
local _pass, _fail = 0, 0
local function expect(msg, cond)
    if cond then _pass = _pass + 1; print("  PASS  " .. msg)
    else _fail = _fail + 1; print("  FAIL  " .. msg) end
end

dofile("src/dlc/UI/Shared/WorldVisibility.lua")

local TEAM = 1
local P0 = 0
local ENEMY = 1

Players = {
    [P0] = { GetTeam = function() return TEAM end },
    [ENEMY] = { GetTeam = function() return 2 end },
}

GameInfo = GameInfo or {
    Terrains = { [0] = { Type = "TERRAIN_DESERT" } },
    Units = { [1] = { Description = "TXT_KEY_UNIT_SOLDIER" } },
    Features = {},
    Improvements = {},
    Resources = {},
}
FeatureTypes = FeatureTypes or { NO_FEATURE = -1 }
ResourceTypes = ResourceTypes or { NO_RESOURCE = -1 }

local function mockPlot(opts)
    opts = opts or {}
    return {
        _visible = opts.visible,
        _revealed = opts.revealed,
        _x = opts.x or 3,
        _y = opts.y or 4,
        GetX = function(self) return self._x end,
        GetY = function(self) return self._y end,
        GetPlotIndex = function() return 99 end,
        GetTerrainType = function() return 0 end,
        GetFeatureType = function() return FeatureTypes.NO_FEATURE end,
        GetImprovementType = function() return -1 end,
        GetResourceType = function() return ResourceTypes.NO_RESOURCE end,
        GetOwner = function() return -1 end,
        GetPlotCity = function() return nil end,
        GetNumUnits = function() return opts.unitCount or 0 end,
        GetUnit = function(_, i) return opts.units and opts.units[i] end,
        IsVisible = function(self, team, _)
            return self._visible == true and team == TEAM
        end,
        IsRevealed = function(self, team, _)
            return self._revealed == true and team == TEAM
        end,
        IsVisibleEnemyUnit = function(self, playerId)
            return self._enemyVisible == true and playerId == P0
        end,
    }
end

local function mockUnit(opts)
    opts = opts or {}
    return {
        GetOwner = function() return opts.owner or ENEMY end,
        GetID = function() return opts.id or 7 end,
        GetUnitType = function() return opts.typeId or 1 end,
        GetX = function() return opts.x or 3 end,
        GetY = function() return opts.y or 4 end,
        GetPlot = function() return opts.plot end,
        GetMaxHitPoints = function() return 100 end,
        GetDamage = function() return 0 end,
        GetBaseCombatStrength = function() return opts.combat or 10 end,
        GetBaseRangedCombatStrength = function() return 0 end,
    }
end

print("\n[WorldVisibility contract]")

local hiddenPlot = mockPlot({ revealed = false, visible = false })
local fogPlot = mockPlot({ revealed = true, visible = false })
expect("hidden plot -> hidden flag", WorldVisibility.filterPlot(P0, hiddenPlot).hidden == true)
expect("fog plot terrain only", function()
    local s = WorldVisibility.filterPlot(P0, fogPlot)
    return s.visibility == WorldVisibility.PARTIAL
        and s.terrainType == "TERRAIN_DESERT"
        and s.resourceType == nil
        and s.improvementType == nil
        and #s.entities == 0
end)

expect("hidden enemy unit -> nil", WorldVisibility.filterUnit(P0, mockUnit({ plot = hiddenPlot })) == nil)

local unseenEnemyPlot = mockPlot({ revealed = true, visible = true, _enemyVisible = false, unitCount = 0 })
expect("visible plot unseen enemy identity omitted from plot entities", function()
    local u = mockUnit({ owner = ENEMY, plot = unseenEnemyPlot })
    unseenEnemyPlot._units = { u }
    unseenEnemyPlot.GetUnit = function(_, i) return unseenEnemyPlot._units[i] end
    unseenEnemyPlot.GetNumUnits = function() return 1 end
    local snap = WorldVisibility.filterPlot(P0, unseenEnemyPlot)
    return #snap.entities == 0
end)

expect("visible enemy unit with identity", function()
    local p = mockPlot({ revealed = true, visible = true, _enemyVisible = true, unitCount = 1 })
    local u = mockUnit({ owner = ENEMY, plot = p })
    p._units = { u }
    p.GetUnit = function(_, i) return p._units[i] end
    local snap = WorldVisibility.filterUnit(P0, u)
    return snap and snap.visibility == WorldVisibility.VISIBLE and snap.nameKey ~= nil
end)

expect("isVisible false on hidden plot", WorldVisibility.isVisible(P0, hiddenPlot) == false)

print(string.format("\n[WorldVisibility] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
