-- CivBEMap_Scanner.lua
-- Hierarchical map-object snapshot browser for CivBE-Access (separate from surveyor).
-- Filename uses CivBEMap_ prefix so Havok/VFS indexing does not alias CivBEAccess_* stems.

if CivBEMap_Scanner_Module then return end
CivBEMap_Scanner_Module = true

include("CivBEAccess_Shared")
include("WorldVisibility")
include("CivBEMap_Recommendations")
include("CivBEMap_ScannerCore")
include("CivBEMap_ScannerIntent")
include("CivBEAccess_Keys")
TRACE_LOAD("Scanner")

CivBEMap_Scanner = CivBEMap_Scanner or {}

-- ── helpers ──────────────────────────────────────────────────────────────────

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

-- Raw scanner payloads (unordered); WorldVisibility is applied in ScannerContext only.
local function _rawUnitPayload(_playerId, unit)
    if not unit then return nil end
    local row = GameInfo and GameInfo.Units and GameInfo.Units[unit:GetUnitType()]
    local maxHp = safe(function() return unit:GetMaxHitPoints() end, 1)
    local dmg = safe(function() return unit:GetDamage() end, 0)
    return {
        unitId = safe(function() return unit:GetID() end, nil),
        unitTypeId = safe(function() return unit:GetUnitType() end, nil),
        nameKey = row and row.Description or nil,
        hp = maxHp - dmg,
        maxHp = maxHp,
        combat = safe(function() return unit:GetBaseCombatStrength() end, 0),
        ownerId = safe(function() return unit:GetOwner() end, nil),
    }
end

local function _cityPayload(city)
    return {
        cityId = safe(function() return city:GetID() end, nil),
        nameKey = city.GetNameKey and city:GetNameKey() or nil,
        population = safe(function() return city:GetPopulation() end, 0),
        productionUnitId = safe(function() return city:GetProductionUnit() end, nil),
        productionBuildingId = safe(function() return city:GetProductionBuilding() end, nil),
        productionKey = city.GetProductionNameKey and city:GetProductionNameKey() or nil,
        turnsLeft = safe(function() return city:GetProductionTurnsLeft() end, nil),
    }
end

local function _plotExtra(plot, extra)
    if not plot then return nil end
    extra = extra or {}
    extra.plotIndex = safe(function() return plot:GetPlotIndex() end, nil)
    return extra
end

local function _makeNode(nodeId, x, y, payload)
    return { nodeId = nodeId, x = x or 0, y = y or 0, payload = payload or {} }
end

local function _placeholder(reasonId)
    return _makeNode("placeholder", 0, 0, { reasonId = reasonId })
end

local function _nameKeyForUnit(unit)
    local row = GameInfo.Units and GameInfo.Units[unit:GetUnitType()]
    return (row and row.Description) or "unit"
end

local function _groupInstances(list, keyFn)
    local byKey, order = {}, {}
    for _, node in ipairs(list) do
        local key = keyFn(node)
        if not byKey[key] then
            byKey[key] = {}
            order[#order + 1] = key
        end
        byKey[key][#byKey[key] + 1] = node
    end
    local items = {}
    for _, key in ipairs(order) do
        items[#items + 1] = { itemId = key, filterKey = key, instances = byKey[key] }
    end
    return items
end

local function hexDirection(x1, y1, x2, y2)
    local dx = x2 - x1
    local dy = y2 - y1
    if dx == 0 and dy == 0 then return "here" end
    local angle_fn = math.atan2 or function(dy_, dx_)
        return math.atan(dy_, dx_)
    end
    local angle = angle_fn(dy, dx) * 180 / math.pi
    angle = (angle + 360) % 360
    local dirs = {"east", "northeast", "north", "northwest", "west", "southwest", "south", "southeast"}
    local idx = math.floor((angle + 22.5) / 45) % 8 + 1
    return dirs[idx]
end

local function hexDist(x1, y1, x2, y2)
    return safe(function() return Map.PlotDistance(x1, y1, x2, y2) end, 0)
end

local function cursorXY()
    if not MapCursor or not MapCursor.softCursorXY then return 0, 0 end
    local ox, oy = MapCursor.softCursorXY()
    if ox == nil or oy == nil then return 0, 0 end
    return ox, oy
end

-- CivBE key remapping: arrows are QWERTY codes, PgUp/PgDn are O/R
local VK_PRIOR = 79   -- O key; Page Up (Windows was 33)
local VK_NEXT  = 82   -- R key; Page Down (Windows was 34)
local VK_HOME  = 36   -- unchanged
local VK_END   = 35   -- unchanged
local VK_BACK  = 8    -- unchanged
local VK_RET   = 13   -- unchanged
local VK_ESC   = 27   -- unchanged
local VK_SPACE = 32   -- unchanged
local VK_F     = (Keys and Keys.F) or 70

local function vkEq(a, b)
    local ta = tonumber(a) or a
    local tb = tonumber(b) or b
    return ta == tb
end

-- Navigation keys may arrive as Keys.* userdata or bare VK integers; accept both (CivBE UIManager modifiers stay on WorldView side).
local function priorLike(key)
    -- Check local constant (79/O in CivBE), legacy Windows code (33), and Keys object
    return vkEq(key, VK_PRIOR)
        or vkEq(key, 79)  -- O key (CivBE PgUp)
        or (Keys and Keys.VK_PRIOR and vkEq(key, Keys.VK_PRIOR))
        or (Keys and Keys.PRIOR and vkEq(key, Keys.PRIOR))
end

local function nextLike(key)
    -- Check local constant (82/R in CivBE), legacy Windows code (34), and Keys object
    return vkEq(key, VK_NEXT)
        or vkEq(key, 82)  -- R key (CivBE PgDn)
        or (Keys and Keys.VK_NEXT and vkEq(key, Keys.VK_NEXT))
        or (Keys and Keys.NEXT and vkEq(key, Keys.NEXT))
end

local function homeLike(key)
    return vkEq(key, VK_HOME)
        or vkEq(key, 36)
        or (Keys and Keys.VK_HOME and vkEq(key, Keys.VK_HOME))
        or (Keys and Keys.HOME and vkEq(key, Keys.HOME))
end

local function endLike(key)
    return vkEq(key, VK_END)
        or vkEq(key, 35)
        or (Keys and Keys.VK_END and vkEq(key, Keys.VK_END))
        or (Keys and Keys.END and vkEq(key, Keys.END))
end

local function activePlayerAndTeam()
    local iActive = safe(function() return Game.GetActivePlayer() end, -1)
    if iActive == nil or iActive < 0 then return nil, nil end
    local pActive = Players[iActive]
    if not pActive then return nil, nil end
    local team = safe(function() return pActive:GetTeam() end, -1)
    return pActive, team, iActive
end

-- ── world index (plot / player facts only; no speech) ────────────────────────

function CivBEMap_Scanner.plotIndex(plot)
    local playerId = safe(function() return Game.GetActivePlayer() end, -1)
    if WorldVisibility and WorldVisibility.filterPlot then
        return WorldVisibility.filterPlot(playerId, plot)
    end
    return { plotIndex = nil, x = 0, y = 0, entities = {}, terrainType = nil, hidden = true }
end

function CivBEMap_Scanner.plotYields(plot)
    if not plot then return { yields = {}, health = 0 } end
    local playerId = safe(function() return Game.GetActivePlayer() end, -1)
    if WorldVisibility and WorldVisibility.plotVisibilityClass(playerId, plot) ~= WorldVisibility.VISIBLE then
        return { yields = {}, health = 0 }
    end
    return safe(function()
        local yields = {}
        local defs = {
            {0, "food"}, {1, "production"}, {2, "energy"}, {3, "science"}, {4, "culture"},
        }
        for _, y in ipairs(defs) do
            local v = plot:CalculateYield(y[1], true)
            if v and v > 0 then yields[#yields + 1] = { amount = v, kind = y[2] } end
        end
        local health = plot.GetHealth and plot:GetHealth() or 0
        return { yields = yields, health = health or 0 }
    end, { yields = {}, health = 0 })
end

function CivBEMap_Scanner.plotCombat(plot)
    if not plot then return {} end
    local playerId = safe(function() return Game.GetActivePlayer() end, -1)
    if WorldVisibility and WorldVisibility.plotVisibilityClass(playerId, plot) ~= WorldVisibility.VISIBLE then
        return {}
    end
    return safe(function()
        return {
            hills = plot.IsHills and plot:IsHills() or false,
            defenseModifier = plot.GetDefenseModifier and plot:GetDefenseModifier() or 0,
            moveCost = plot.GetMovesCost and plot:GetMovesCost() or nil,
            impassable = plot.IsImpassable and plot:IsImpassable() or false,
        }
    end, {})
end

function CivBEMap_Scanner.cityOnPlot(plot, tier)
    if not plot then return nil end
    local city = plot:GetPlotCity()
    if not city then return nil end
    local playerId = safe(function() return Game.GetActivePlayer() end, -1)
    if WorldVisibility and WorldVisibility.filterCity then
        local fc = WorldVisibility.filterCity(playerId, city)
        if not fc or fc.hidden then return nil end
        if fc.visibility == WorldVisibility.PARTIAL then
            return {
                nameKey = fc.nameKey,
                population = nil,
                capital = fc.capital,
                tier = math.max(1, math.min(4, tier or 1)),
            }
        end
    end
    tier = math.max(1, math.min(4, tier or 1))
    return safe(function()
        local pop = city.GetPopulation and city:GetPopulation()
        local data = {
            nameKey = city.GetNameKey and city:GetNameKey() or nil,
            population = pop and math.floor(pop) or nil,
            capital = city.IsCapital and city:IsCapital() or false,
            tier = tier,
            productionKey = nil,
            foodDelta = nil,
            energy = nil,
            science = nil,
            culture = nil,
            hp = nil,
            maxHp = nil,
        }
        if tier >= 2 then
            local prod = city.GetProductionNameKey and city:GetProductionNameKey()
            if prod and prod ~= "" then data.productionKey = prod end
            data.foodDelta = city.FoodDifference and city:FoodDifference() or nil
        end
        if tier >= 3 then
            if city.GetYieldRateTimes100 then
                data.energy = math.floor((city:GetYieldRateTimes100(YieldTypes and YieldTypes.YIELD_ENERGY or 2) or 0) / 100)
                data.science = math.floor((city:GetYieldRateTimes100(YieldTypes and YieldTypes.YIELD_SCIENCE or 3) or 0) / 100)
            end
        end
        if tier >= 4 then
            if city.GetYieldRateTimes100 then
                data.culture = math.floor((city:GetYieldRateTimes100(YieldTypes and YieldTypes.YIELD_CULTURE or 4) or 0) / 100)
            end
            local hp = city.GetMaxHitPoints and city:GetMaxHitPoints()
            local ch = city.GetDamage and city:GetDamage()
            if hp and ch then data.hp = hp - ch; data.maxHp = hp end
        end
        return data
    end, nil)
end

function CivBEMap_Scanner.playerTurn()
    local turn = safe(function() return Game.GetGameTurn() end, nil)
    return { turn = turn }
end

function CivBEMap_Scanner.playerResearch()
    local pActive = select(1, activePlayerAndTeam())
    if not pActive then return { active = false } end
    return safe(function()
        local curTech = pActive:GetCurrentResearch()
        if not curTech or curTech == -1 then return { active = false } end
        local tech = GameInfo.Technologies[curTech]
        if not tech then return { active = false } end
        return {
            active = true,
            techKey = tech.Description,
            techType = tech.Type,
            turnsLeft = pActive:GetResearchTurnsLeft(curTech, true),
        }
    end, { active = false })
end

function CivBEMap_Scanner.playerEnergy()
    local pActive = select(1, activePlayerAndTeam())
    if not pActive then return { known = false } end
    return safe(function()
        if YieldTypes and pActive.GetTotalYieldRate then
            return { known = true, perTurn = math.floor(pActive:GetTotalYieldRate(YieldTypes.YIELD_ENERGY) or 0) }
        end
        return { known = false }
    end, { known = false })
end

function CivBEMap_Scanner.playerHealth()
    local pActive = select(1, activePlayerAndTeam())
    if not pActive then return { known = false } end
    return safe(function()
        local total = 0
        for city in pActive:Cities() do
            local hp = city.GetMaxHitPoints and city:GetMaxHitPoints()
            local dmg = city.GetDamage and city:GetDamage()
            if hp and dmg then total = total + (hp - dmg) end
        end
        return { known = true, total = total }
    end, { known = false })
end

function CivBEMap_Scanner.playerCulture()
    local pActive = select(1, activePlayerAndTeam())
    if not pActive then return { known = false } end
    return safe(function()
        if YieldTypes and pActive.GetTotalYieldRate then
            return { known = true, perTurn = math.floor(pActive:GetTotalYieldRate(YieldTypes.YIELD_CULTURE) or 0) }
        end
        return { known = false }
    end, { known = false })
end

function CivBEMap_Scanner.playerAffinities()
    local pActive = select(1, activePlayerAndTeam())
    if not pActive then return { entries = {} } end
    return safe(function()
        local entries = {}
        for _, aff in ipairs({ "AFFINITY_PURITY", "AFFINITY_HARMONY", "AFFINITY_SUPREMACY" }) do
            local affType = GameInfoTypes[aff]
            if affType then
                local lvl = pActive:GetAffinityLevel(affType)
                if lvl and lvl > 0 then
                    entries[#entries + 1] = {
                        id = aff,
                        level = lvl,
                        value = pActive:GetAffinity(affType),
                    }
                end
            end
        end
        return { entries = entries }
    end, { entries = {} })
end

function CivBEMap_Scanner.capitalPlot()
    local pActive = select(1, activePlayerAndTeam())
    if not pActive then return nil end
    return safe(function()
        local cap = pActive:GetCapitalCity()
        return cap and cap:Plot() or nil
    end, nil)
end

function CivBEMap_Scanner.distanceToCapital(plot)
    if not plot then return { known = false } end
    local capPlot = CivBEMap_Scanner.capitalPlot()
    if not capPlot then return { known = false } end
    return safe(function()
        return {
            known = true,
            tiles = Map.PlotDistance(plot:GetX(), plot:GetY(), capPlot:GetX(), capPlot:GetY()),
        }
    end, { known = false })
end

local function _eachPlotXY(cx, cy, radius, fn)
    for dX = -radius, radius do
        for dY = -radius, radius do
            local p = Map.PlotXYWithRangeCheck(cx, cy, dX, dY, radius)
            if p then fn(p) end
        end
    end
end

function CivBEMap_Scanner.surveyorYieldTotals(cx, cy, radius)
    local playerId = safe(function() return Game.GetActivePlayer() end, -1)
    local totals = { 0, 0, 0, 0, 0 }
    _eachPlotXY(cx, cy, radius, function(p)
        if WorldVisibility.plotVisibilityClass(playerId, p) ~= WorldVisibility.VISIBLE then return end
        for i = 0, 4 do
            totals[i + 1] = totals[i + 1] + (p:CalculateYield(i, true) or 0)
        end
    end)
    local yields = {}
    for i, v in ipairs(totals) do
        if v > 0 then yields[#yields + 1] = { yieldIndex = i - 1, total = v } end
    end
    return { radius = radius, yields = yields }
end

function CivBEMap_Scanner.surveyorResourceCounts(cx, cy, radius)
    local playerId = safe(function() return Game.GetActivePlayer() end, -1)
    local counts = {}
    _eachPlotXY(cx, cy, radius, function(p)
        if WorldVisibility.plotVisibilityClass(playerId, p) ~= WorldVisibility.VISIBLE then return end
        local rType = p:GetResourceType(Game.GetActiveTeam())
        if rType ~= nil and ResourceTypes and rType ~= ResourceTypes.NO_RESOURCE then
            local ri = GameInfo.Resources[rType]
            if ri then
                local key = ri.Type or tostring(rType)
                counts[key] = (counts[key] or 0) + 1
            end
        end
    end)
    local entries = {}
    for resourceType, count in pairs(counts) do
        entries[#entries + 1] = { resourceType = resourceType, count = count }
    end
    table.sort(entries, function(a, b) return a.resourceType < b.resourceType end)
    return { radius = radius, resources = entries }
end

function CivBEMap_Scanner.surveyorTerrainCounts(cx, cy, radius)
    local playerId = safe(function() return Game.GetActivePlayer() end, -1)
    local counts = {}
    _eachPlotXY(cx, cy, radius, function(p)
        local snap = WorldVisibility.filterPlot(playerId, p)
        if snap.hidden then return end
        if snap.terrainType then
            counts[snap.terrainType] = (counts[snap.terrainType] or 0) + 1
        end
        if snap.featureType then
            counts[snap.featureType] = (counts[snap.featureType] or 0) + 1
        end
    end)
    local entries = {}
    for terrainType, count in pairs(counts) do
        entries[#entries + 1] = { terrainType = terrainType, count = count }
    end
    table.sort(entries, function(a, b) return a.terrainType < b.terrainType end)
    return { radius = radius, terrain = entries }
end

function CivBEMap_Scanner.surveyorUnitCounts(cx, cy, radius, ownOnly)
    local activeID = Game.GetActivePlayer()
    local counts = {}
    _eachPlotXY(cx, cy, radius, function(p)
        local n = p:GetNumUnits()
        for i = 0, n - 1 do
            local u = p:GetUnit(i)
            if u then
                local isOwn = (u:GetOwner() == activeID)
                if isOwn == ownOnly then
                    if WorldVisibility and WorldVisibility.filterUnit then
                        local payload = WorldVisibility.filterUnit(activeID, u)
                        if payload and payload.visibility == WorldVisibility.VISIBLE and payload.nameKey then
                            counts[payload.nameKey] = (counts[payload.nameKey] or 0) + 1
                        end
                    end
                end
            end
        end
    end)
    local entries = {}
    for nameKey, count in pairs(counts) do
        entries[#entries + 1] = { nameKey = nameKey, count = count }
    end
    table.sort(entries, function(a, b) return (a.nameKey or "") < (b.nameKey or "") end)
    return { radius = radius, ownOnly = ownOnly == true, units = entries }
end

function CivBEMap_Scanner.surveyorCities(cx, cy, radius)
    local playerId = safe(function() return Game.GetActivePlayer() end, -1)
    local cities = {}
    _eachPlotXY(cx, cy, radius, function(p)
        local city = p:GetPlotCity()
        if city then
            local fc = WorldVisibility.filterCity(playerId, city)
            if fc and not fc.hidden and fc.nameKey then
                cities[#cities + 1] = {
                    nameKey = fc.nameKey,
                    distance = Map.PlotDistance(cx, cy, p:GetX(), p:GetY()),
                }
            end
        end
    end)
    table.sort(cities, function(a, b) return a.distance < b.distance end)
    return { radius = radius, cities = cities }
end

-- ── builders (only invoked from _rebuild; every game touch in pcall) ───────

local function buildMyUnits()
    local pActive = select(1, activePlayerAndTeam())
    local buckets = { military = {}, civilian = {}, orbital = {}, automated = {} }
    if not pActive then
        return {
            {
                subcategoryId = "none",
                count = 0,
                items = {
                    { itemId = "no_player", filterKey = "no_player", instances = { _placeholder("no_player") } },
                },
            },
        }
    end
    local iActive = select(3, activePlayerAndTeam())
    for unit in pActive:Units() do
        safe(function()
            local payload = _rawUnitPayload(iActive, unit)
            if not payload then return end
            local node = _makeNode("unit", unit:GetX(), unit:GetY(), payload)
            if safe(function() return unit:IsOrbitalUnit() end, false) then
                buckets.orbital[#buckets.orbital + 1] = node
            elseif safe(function() return unit:IsAutomated() end, false) then
                buckets.automated[#buckets.automated + 1] = node
            elseif safe(function() return unit:IsCombatUnit() end, false) then
                buckets.military[#buckets.military + 1] = node
            else
                buckets.civilian[#buckets.civilian + 1] = node
            end
        end)
    end
    local subcats = {}
    local function addSubcat(subcategoryId, list)
        if #list > 0 then
            subcats[#subcats + 1] = {
                subcategoryId = subcategoryId,
                count = #list,
                items = _groupInstances(list, function(n) return n.payload.nameKey or n.payload.role or "unit" end),
            }
        end
    end
    addSubcat("military", buckets.military)
    addSubcat("civilian", buckets.civilian)
    addSubcat("orbital", buckets.orbital)
    addSubcat("automated", buckets.automated)
    if #subcats == 0 then
        subcats[1] = {
            subcategoryId = "none",
            count = 0,
            items = {
                { itemId = "no_units", filterKey = "no_units", instances = { _placeholder("no_units") } },
            },
        }
    end
    return subcats
end

local function buildMyCities()
    local pActive = select(1, activePlayerAndTeam())
    local all, byPop, byProd = {}, {}, {}
    if not pActive then
        return {
            {
                subcategoryId = "all",
                count = 0,
                items = {
                    { itemId = "no_player", filterKey = "no_player", instances = { _placeholder("no_player") } },
                },
            },
        }
    end
    for city in pActive:Cities() do
        safe(function()
            local payload = _cityPayload(city)
            local node = _makeNode("city", city:GetX(), city:GetY(), payload)
            all[#all + 1] = node
            byPop[#byPop + 1] = node
            byProd[#byProd + 1] = node
        end)
    end
    local function citiesToItems(list)
        local items = {}
        for _, node in ipairs(list) do
            local key = node.payload.nameKey or ("city_" .. tostring(node.payload.cityId))
            items[#items + 1] = { itemId = key, filterKey = key, instances = { node } }
        end
        return items
    end
    return {
        { subcategoryId = "all", count = #all, items = citiesToItems(all) },
        { subcategoryId = "by_population", count = #byPop, items = citiesToItems(byPop) },
        { subcategoryId = "by_production", count = #byProd, items = citiesToItems(byProd) },
    }
end

local function buildResources()
    local buckets = { strategic = {}, bonus = {}, alien = {} }
    local _, _, iActive = activePlayerAndTeam()
    local nPlots = safe(function() return Map.GetNumPlots() end, 0) or 0
    for i = 0, nPlots - 1 do
        safe(function()
            local plot = Map.GetPlotByIndex(i)
            if not plot then return end
            local rType = plot:GetResourceType(Game.GetActiveTeam())
            if rType ~= nil and ResourceTypes and rType ~= ResourceTypes.NO_RESOURCE then
                local res = GameInfo.Resources[rType]
                local cls = res and res.ResourceClassType or ""
                local payload = _plotExtra(plot, {
                    resourceType = res and res.Type or tostring(rType),
                    resourceClass = cls,
                    resourceQuantity = safe(function() return plot:GetNumResource() end, 1),
                })
                if not payload then return end
                local node = _makeNode("resource", plot:GetX(), plot:GetY(), payload)
                if cls == "RESOURCECLASS_STRATEGIC" or cls == "RESOURCECLASS_LUXURY" then
                    buckets.strategic[#buckets.strategic + 1] = node
                elseif cls == "RESOURCECLASS_BONUS" then
                    buckets.bonus[#buckets.bonus + 1] = node
                else
                    buckets.alien[#buckets.alien + 1] = node
                end
            end
        end)
    end
    local subcats = {}
    local function addR(subcategoryId, list)
        subcats[#subcats + 1] = {
            subcategoryId = subcategoryId,
            count = #list,
            items = #list > 0 and _groupInstances(list, function(n) return n.payload.resourceType or "resource" end) or {
                { itemId = "none", filterKey = "none", instances = { _placeholder("none") } },
            },
        }
    end
    addR("strategic", buckets.strategic)
    addR("bonus", buckets.bonus)
    addR("alien", buckets.alien)
    return subcats
end

local function buildStations()
    local all = {}
    local _, _, iActive = activePlayerAndTeam()
    local nPlots = safe(function() return Map.GetNumPlots() end, 0) or 0
    for i = 0, nPlots - 1 do
        safe(function()
            local plot = Map.GetPlotByIndex(i)
            if not plot then return end
            if not safe(function() return plot:IsStation() end, false) then return end
            local st = safe(function() return Game.GetStationByID(plot:GetPlotIndex()) end, nil)
            local nameKey = nil
            if st and st.GetNameKey then nameKey = st:GetNameKey() end
            local payload = _plotExtra(plot, {
                stationId = plot:GetPlotIndex(),
                nameKey = nameKey,
            })
            if not payload then return end
            all[#all + 1] = _makeNode("station", plot:GetX(), plot:GetY(), payload)
        end)
    end
    if #all == 0 then
        return {
            {
                subcategoryId = "all",
                count = 0,
                items = {
                    { itemId = "no_stations", filterKey = "no_stations", instances = { _placeholder("no_stations") } },
                },
            },
        }
    end
    local items = {}
    for _, node in ipairs(all) do
        local key = node.payload.nameKey or ("station_" .. tostring(node.payload.stationId))
        items[#items + 1] = { itemId = key, filterKey = key, instances = { node } }
    end
    return { { subcategoryId = "all", count = #all, items = items } }
end

local function buildEnemyUnits()
    local pActive, teamActive, iActive = activePlayerAndTeam()
    local byPlayer, order = {}, {}
    local maxMaj = safe(function() return GameDefines.MAX_MAJOR_CIVS end, 64) or 64
    if not pActive or teamActive == nil then
        return {
            {
                subcategoryId = "none",
                count = 0,
                items = {
                    { itemId = "no_player", filterKey = "no_player", instances = { _placeholder("no_player") } },
                },
            },
        }
    end
    for iPlayer = 0, maxMaj - 1 do
        safe(function()
            local p = Players[iPlayer]
            if not p or not p:IsAlive() or iPlayer == iActive then return end
            local atWar = safe(function() return Teams[teamActive]:IsAtWar(p:GetTeam()) end, false)
            if not atWar then return end
            local playerId = "player_" .. tostring(iPlayer)
            if not byPlayer[playerId] then
                byPlayer[playerId] = {}
                order[#order + 1] = playerId
            end
            for unit in p:Units() do
                safe(function()
                    local payload = _rawUnitPayload(iActive, unit)
                    if not payload then return end
                    payload.playerId = iPlayer
                    byPlayer[playerId][#byPlayer[playerId] + 1] = _makeNode("enemy_unit", unit:GetX(), unit:GetY(), payload)
                end)
            end
        end)
    end
    local subcats = {}
    for _, playerId in ipairs(order) do
        local list = byPlayer[playerId]
        subcats[#subcats + 1] = {
            subcategoryId = playerId,
            count = #list,
            items = _groupInstances(list, function(n) return n.payload.nameKey or "unit" end),
        }
    end
    if #subcats == 0 then
        subcats[1] = {
            subcategoryId = "none",
            count = 0,
            items = {
                { itemId = "no_enemies", filterKey = "no_enemies", instances = { _placeholder("no_enemies") } },
            },
        }
    end
    return subcats
end

local function buildImprovements()
    local all = {}
    local _, _, iActive = activePlayerAndTeam()
    local nPlots = safe(function() return Map.GetNumPlots() end, 0) or 0
    for i = 0, nPlots - 1 do
        safe(function()
            local plot = Map.GetPlotByIndex(i)
            if not plot then return end
            local impID = plot:GetImprovementType()
            if impID and impID >= 0 and GameInfo.Improvements and GameInfo.Improvements[impID] then
                local imp = GameInfo.Improvements[impID]
                local payload = _plotExtra(plot, {
                    improvementType = imp.Type,
                    hasMiasma = safe(function() return plot.HasMiasma and plot:HasMiasma() end, false),
                })
                if not payload then return end
                all[#all + 1] = _makeNode("improvement", plot:GetX(), plot:GetY(), payload)
            end
        end)
    end
    if #all == 0 then
        return {
            {
                subcategoryId = "none",
                count = 0,
                items = {
                    { itemId = "no_improvements", filterKey = "no_improvements", instances = { _placeholder("no_improvements") } },
                },
            },
        }
    end
    return {
        {
            subcategoryId = "all",
            count = #all,
            items = _groupInstances(all, function(n) return n.payload.improvementType or "improvement" end),
        },
    }
end

local function buildExpeditionSites()
    local all = {}
    local pActive, _, iActive = activePlayerAndTeam()
    if pActive and pActive.GetRecommendedExpeditionPlots then
        local ok, plots = pcall(function() return pActive:GetRecommendedExpeditionPlots() end)
        if ok and plots then
            for _, plot in ipairs(plots) do
                safe(function()
                    if not plot then return end
                    local payload = _plotExtra(plot, { recommended = true })
                    if not payload then return end
                    all[#all + 1] = _makeNode("expedition_site", plot:GetX(), plot:GetY(), payload)
                end)
            end
        end
    end
    if #all == 0 then
        local nPlots = safe(function() return Map.GetNumPlots() end, 0) or 0
        for i = 0, nPlots - 1 do
            safe(function()
                local plot = Map.GetPlotByIndex(i)
                if not plot then return end
                local impID = plot:GetImprovementType()
                if not impID or impID < 0 or not GameInfo.Improvements then return end
                local imp = GameInfo.Improvements[impID]
                local impType = imp and imp.Type or ""
                if impType == "" then return end
                if not (string.find(impType, "EXPEDITION", 1, true)
                    or string.find(impType, "ARTIFACT", 1, true)
                    or string.find(impType, "RUIN", 1, true)
                    or string.find(impType, "LANDMARK", 1, true)) then
                    return
                end
                local payload = _plotExtra(plot, { improvementType = impType })
                if not payload then return end
                all[#all + 1] = _makeNode("expedition_site", plot:GetX(), plot:GetY(), payload)
            end)
        end
    end
    if #all == 0 then
        return {
            {
                subcategoryId = "all",
                count = 0,
                items = {
                    { itemId = "no_expeditions", filterKey = "no_expeditions", instances = { _placeholder("no_expeditions") } },
                },
            },
        }
    end
    local items = {}
    for _, node in ipairs(all) do
        local key = node.payload.improvementType or ("expedition_" .. tostring(node.x) .. "_" .. tostring(node.y))
        items[#items + 1] = { itemId = key, filterKey = key, instances = { node } }
    end
    return { { subcategoryId = "all", count = #all, items = items } }
end

local function buildOrbitalCoverage()
    local all = {}
    local pActive, _, iActive = activePlayerAndTeam()
    if pActive and pActive.GetOrbitalCoveragePlots then
        local ok, plots = pcall(function() return pActive:GetOrbitalCoveragePlots() end)
        if ok and plots then
            for _, plot in ipairs(plots) do
                safe(function()
                    if not plot then return end
                    local payload = _plotExtra(plot, {})
                    if not payload then return end
                    all[#all + 1] = _makeNode("orbital_coverage", plot:GetX(), plot:GetY(), payload)
                end)
            end
        end
    end
    if #all == 0 then
        return {
            {
                subcategoryId = "all",
                count = 0,
                items = {
                    { itemId = "no_coverage", filterKey = "no_coverage", instances = { _placeholder("no_coverage") } },
                },
            },
        }
    end
    local items = {}
    for _, node in ipairs(all) do
        local key = "coverage_" .. tostring(node.x) .. "_" .. tostring(node.y)
        items[#items + 1] = { itemId = key, filterKey = key, instances = { node } }
    end
    return { { subcategoryId = "all", count = #all, items = items } }
end

local function buildOrbitalInfluence()
    local all = {}
    local nPlots = safe(function() return Map.GetNumPlots() end, 0) or 0
    local _, teamActive, iActive = activePlayerAndTeam()
    for i = 0, nPlots - 1 do
        safe(function()
            local plot = Map.GetPlotByIndex(i)
            if not plot then return end
            local lvl = 0
            if plot.GetOrbitalInfluenceLevel then
                lvl = safe(function() return plot:GetOrbitalInfluenceLevel(teamActive) end, 0) or 0
            elseif plot.HasOrbitalInfluence then
                lvl = safe(function() return plot:HasOrbitalInfluence(teamActive) and 1 or 0 end, 0)
            end
            if not lvl or lvl <= 0 then return end
            local payload = _plotExtra(plot, { influenceLevel = lvl })
            if not payload then return end
            all[#all + 1] = _makeNode("orbital_influence", plot:GetX(), plot:GetY(), payload)
        end)
    end
    if #all == 0 then
        return {
            {
                subcategoryId = "all",
                count = 0,
                items = {
                    { itemId = "no_influence", filterKey = "no_influence", instances = { _placeholder("no_influence") } },
                },
            },
        }
    end
    local items = {}
    for _, node in ipairs(all) do
        local key = "influence_" .. tostring(node.x) .. "_" .. tostring(node.y)
        items[#items + 1] = { itemId = key, filterKey = key, instances = { node } }
    end
    return { { subcategoryId = "all", count = #all, items = items } }
end

local function buildNeutralUnits()
    local byType, typeOrder = {}, {}
    local _, teamActive, iActive = activePlayerAndTeam()
    local maxCivs = safe(function() return GameDefines.MAX_PLAYERS end, nil)
        or safe(function() return GameDefines.MAX_MAJOR_CIVS end, 64) or 64
    if teamActive == nil then
        return {
            {
                subcategoryId = "none",
                count = 0,
                items = {
                    { itemId = "no_player", filterKey = "no_player", instances = { _placeholder("no_player") } },
                },
            },
        }
    end
    for iPlayer = 0, maxCivs - 1 do
        safe(function()
            local p = Players[iPlayer]
            if not p or not p:IsAlive() or iPlayer == iActive then return end
            if p.IsMinorCiv and p:IsMinorCiv() then return end
            if safe(function() return Teams[teamActive]:IsAtWar(p:GetTeam()) end, false) then return end
            for unit in p:Units() do
                safe(function()
                    local payload = _rawUnitPayload(iActive, unit)
                    if not payload then return end
                    local key = payload.nameKey or _nameKeyForUnit(unit)
                    local node = _makeNode("neutral_unit", unit:GetX(), unit:GetY(), payload)
                    if not byType[key] then
                        byType[key] = {}
                        typeOrder[#typeOrder + 1] = key
                    end
                    byType[key][#byType[key] + 1] = node
                end)
            end
        end)
    end
    local subcats = {}
    for _, key in ipairs(typeOrder) do
        local list = byType[key]
        subcats[#subcats + 1] = {
            subcategoryId = key,
            count = #list,
            items = { { itemId = key, filterKey = key, instances = list } },
        }
    end
    if #subcats == 0 then
        subcats[1] = {
            subcategoryId = "none",
            count = 0,
            items = {
                { itemId = "no_neutral", filterKey = "no_neutral", instances = { _placeholder("no_neutral") } },
            },
        }
    end
    return subcats
end

--- Category registry for CivBEAccess_ScannerContext (raw builders; fog/sort in Context).
function CivBEMap_Scanner.categoryBuilders()
    local base = {
        { categoryId = "my_units", build = buildMyUnits },
        { categoryId = "my_cities", build = buildMyCities },
        { categoryId = "resources", build = buildResources },
        { categoryId = "stations", build = buildStations },
        { categoryId = "enemy_units", build = buildEnemyUnits },
        { categoryId = "improvements", build = buildImprovements },
        { categoryId = "expedition_sites", build = buildExpeditionSites },
        { categoryId = "orbital_coverage", build = buildOrbitalCoverage },
        { categoryId = "orbital_influence", build = buildOrbitalInfluence },
        { categoryId = "neutral_units", build = buildNeutralUnits },
    }
    if CivBEMap_ScannerCore and CivBEMap_ScannerCore.categoryEntries then
        return CivBEMap_ScannerCore.categoryEntries(base)
    end
    return base
end

function CivBEMap_ScannerHandleKey(ctrl, shift, alt, wParam)
    if CivBEAccess_ScannerHandler and CivBEAccess_ScannerHandler.handleKey then
        return CivBEAccess_ScannerHandler.handleKey(ctrl, shift, alt, wParam)
    end
    return false
end

print("CivBEAccess dev: CivBEMap_Scanner loaded.")
