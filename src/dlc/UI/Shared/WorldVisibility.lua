-- WorldVisibility.lua
-- Single Fog-of-War filtering contract. All gameplay/accessibility ingestion must
-- treat filtered output as the only world state (no local vision re-checks elsewhere).
if WorldVisibility then return end
WorldVisibility = {}

local WV = WorldVisibility

WV.VISIBLE = "visible"
WV.PARTIAL = "partial"
WV.HIDDEN  = "hidden"

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

local function _playerTeam(playerId)
    if playerId == nil or playerId < 0 or not Players or not Players[playerId] then
        return nil
    end
    return safe(function() return Players[playerId]:GetTeam() end, nil)
end

local function _resolvePlot(plotOrIndex)
    if plotOrIndex == nil then return nil end
    if type(plotOrIndex) == "number" then
        if not Map or not Map.GetPlotByIndex then return nil end
        return safe(function() return Map.GetPlotByIndex(plotOrIndex) end, nil)
    end
    return plotOrIndex
end

--- @return "visible"|"partial"|"hidden"
function WV.plotVisibilityClass(playerId, plot)
    plot = _resolvePlot(plot)
    if not plot then return WV.HIDDEN end
    local team = _playerTeam(playerId)
    if team == nil then return WV.HIDDEN end
    if safe(function() return plot:IsVisible(team, false) end, false) then
        return WV.VISIBLE
    end
    if safe(function() return plot:IsRevealed(team, false) end, false) then
        return WV.PARTIAL
    end
    return WV.HIDDEN
end

function WV.isVisible(playerId, object)
    if object == nil then return false end
    if type(object) == "table" and object.hidden == true then return false end

    if type(object) == "table" and object.visibility then
        return object.visibility == WV.VISIBLE
    end

    local plot = _resolvePlot(object)
    if plot and plot.GetX then
        return WV.plotVisibilityClass(playerId, plot) == WV.VISIBLE
    end

    if object.GetX and object.GetY then
        plot = safe(function() return Map.GetPlot(object:GetX(), object:GetY()) end, nil)
        if plot then
            return WV.plotVisibilityClass(playerId, plot) == WV.VISIBLE
        end
    end

    if object.GetPlot then
        plot = safe(function() return object:GetPlot() end, nil)
        if plot then
            return WV.plotVisibilityClass(playerId, plot) == WV.VISIBLE
        end
    end

    return false
end

local function _terrainType(plot)
    local ti = GameInfo and GameInfo.Terrains and GameInfo.Terrains[plot:GetTerrainType()]
    return ti and ti.Type or nil
end

local function _featureType(plot)
    local fType = safe(function() return plot:GetFeatureType() end, nil)
    if fType == nil or not FeatureTypes or fType == FeatureTypes.NO_FEATURE then return nil end
    local fi = GameInfo and GameInfo.Features and GameInfo.Features[fType]
    return fi and fi.Type or nil
end

local function _unitRole(unit)
    local row = GameInfo and GameInfo.Units and GameInfo.Units[unit:GetUnitType()]
    if not row then return "unit" end
    local cs = safe(function() return unit:GetBaseCombatStrength() end, 0) or 0
    local rcs = safe(function() return unit:GetBaseRangedCombatStrength() end, 0) or 0
    if cs > 0 or rcs > 0 then return "military unit" end
    if row.CombatClass and row.CombatClass ~= "" then
        return tostring(row.CombatClass):lower():gsub("_", " ")
    end
    return "unit"
end

local function _enemyUnitIdentityVisible(playerId, plot, unit)
    if not plot or not unit then return false end
    if safe(function() return unit:GetOwner() == playerId end, false) then return true end
    if plot.IsVisibleEnemyUnit then
        return safe(function() return plot:IsVisibleEnemyUnit(playerId) end, false)
    end
    return WV.plotVisibilityClass(playerId, plot) == WV.VISIBLE
end

function WV.filterUnit(playerId, unit)
    if not unit then return nil end

    local owner = safe(function() return unit:GetOwner() end, nil)
    local plot = safe(function()
        if unit.GetPlot then return unit:GetPlot() end
        if unit.GetX and unit.GetY and Map and Map.GetPlot then
            return Map.GetPlot(unit:GetX(), unit:GetY())
        end
        return nil
    end, nil)

    local pclass = WV.plotVisibilityClass(playerId, plot)
    if pclass == WV.HIDDEN then return nil end

    if owner == playerId then
        local row = GameInfo and GameInfo.Units and GameInfo.Units[unit:GetUnitType()]
        local maxHp = safe(function() return unit:GetMaxHitPoints() end, 1)
        local dmg = safe(function() return unit:GetDamage() end, 0)
        return {
            visibility = WV.VISIBLE,
            ownerId = owner,
            unitId = safe(function() return unit:GetID() end, nil),
            unitTypeId = safe(function() return unit:GetUnitType() end, nil),
            nameKey = row and row.Description or nil,
            hp = maxHp - dmg,
            maxHp = maxHp,
            combat = safe(function() return unit:GetBaseCombatStrength() end, 0),
        }
    end

    if pclass == WV.PARTIAL then return nil end

    if not _enemyUnitIdentityVisible(playerId, plot, unit) then
        return {
            visibility = WV.PARTIAL,
            role = _unitRole(unit),
        }
    end

    local row = GameInfo and GameInfo.Units and GameInfo.Units[unit:GetUnitType()]
    local maxHp = safe(function() return unit:GetMaxHitPoints() end, 1)
    local dmg = safe(function() return unit:GetDamage() end, 0)
    return {
        visibility = WV.VISIBLE,
        ownerId = owner,
        unitId = safe(function() return unit:GetID() end, nil),
        unitTypeId = safe(function() return unit:GetUnitType() end, nil),
        nameKey = row and row.Description or nil,
        hp = maxHp - dmg,
        maxHp = maxHp,
        combat = safe(function() return unit:GetBaseCombatStrength() end, 0),
    }
end

function WV.filterCity(playerId, city)
    if not city then return nil end
    local plot = safe(function() return city:Plot() end, nil)
    local pclass = WV.plotVisibilityClass(playerId, plot)
    if pclass == WV.HIDDEN then return { hidden = true } end

    local nameKey = safe(function()
        return city.GetNameKey and city:GetNameKey() or nil
    end, nil)

    if pclass == WV.PARTIAL then
        return {
            visibility = WV.PARTIAL,
            nameKey = nameKey,
            population = nil,
            capital = nil,
            tier = nil,
        }
    end

    local pop = safe(function() return city:GetPopulation() end, nil)
    return {
        visibility = WV.VISIBLE,
        nameKey = nameKey,
        population = pop and math.floor(pop) or nil,
        capital = safe(function() return city:IsCapital() end, false),
    }
end

function WV.filterPlot(playerId, plotOrIndex)
    local plot = _resolvePlot(plotOrIndex)
    if not plot then return { hidden = true, x = 0, y = 0, entities = {} } end

    local pclass = WV.plotVisibilityClass(playerId, plot)
    local x = safe(function() return plot:GetX() end, 0)
    local y = safe(function() return plot:GetY() end, 0)
    local plotIndex = safe(function() return plot:GetPlotIndex() end, nil)

    if pclass == WV.HIDDEN then
        return { hidden = true, x = x, y = y, plotIndex = plotIndex, entities = {} }
    end

    local snap = {
        hidden = false,
        visibility = pclass,
        plotIndex = plotIndex,
        x = x,
        y = y,
        terrainType = _terrainType(plot),
        featureType = nil,
        improvementType = nil,
        resourceType = nil,
        cityNameKey = nil,
        territoryOwnerId = nil,
        entities = {},
    }

    if pclass == WV.PARTIAL then
        snap.featureType = _featureType(plot)
        return snap
    end

    snap.featureType = _featureType(plot)
    local imp = safe(function() return plot:GetImprovementType() end, nil)
    if imp and imp >= 0 and GameInfo and GameInfo.Improvements and GameInfo.Improvements[imp] then
        snap.improvementType = GameInfo.Improvements[imp].Type
    end
    local team = _playerTeam(playerId)
    if team ~= nil then
        local rType = safe(function() return plot:GetResourceType(team) end, nil)
        if rType ~= nil and ResourceTypes and rType ~= ResourceTypes.NO_RESOURCE then
            local ri = GameInfo and GameInfo.Resources and GameInfo.Resources[rType]
            if ri then snap.resourceType = ri.Type end
        end
    end

    local city = safe(function() return plot:GetPlotCity() end, nil)
    if city then
        local fc = WV.filterCity(playerId, city)
        if fc and not fc.hidden and fc.visibility == WV.VISIBLE then
            snap.cityNameKey = fc.nameKey
        elseif fc and fc.visibility == WV.PARTIAL and fc.nameKey then
            snap.cityNameKey = fc.nameKey
        end
    end

    local ownerID = safe(function() return plot:GetOwner() end, nil)
    if ownerID and ownerID >= 0 then
        snap.territoryOwnerId = ownerID
    end

    local n = safe(function() return plot:GetNumUnits() end, 0) or 0
    if n > 0 then
        for i = 0, n - 1 do
            local u = safe(function() return plot:GetUnit(i) end, nil)
            if u then
                local ent = WV.filterUnit(playerId, u)
                if ent and ent.visibility ~= WV.HIDDEN and not ent.hidden then
                    snap.entities[#snap.entities + 1] = ent
                end
            end
        end
    end

    return snap
end

function WV.filterEntity(playerId, entity)
    if entity == nil then return nil end
    if type(entity) == "table" and entity.hidden == true then return entity end

    if entity.GetUnitType and entity.GetOwner then
        return WV.filterUnit(playerId, entity)
    end
    if entity.GetPopulation and entity.GetNameKey then
        return WV.filterCity(playerId, entity)
    end
    if entity.GetTerrainType or entity.GetX then
        return WV.filterPlot(playerId, entity)
    end
    if type(entity) == "table" and entity.terrainType ~= nil and entity.x ~= nil then
        if entity.visibility or entity.hidden ~= nil then
            return entity
        end
        local plot = nil
        if entity.plotIndex and Map and Map.GetPlotByIndex then
            plot = Map.GetPlotByIndex(entity.plotIndex)
        elseif entity.x and entity.y and Map and Map.GetPlot then
            plot = Map.GetPlot(entity.x, entity.y)
        end
        if plot then return WV.filterPlot(playerId, plot) end
    end
    return nil
end

print("CivBEAccess dev: WorldVisibility contract loaded.")
