-- CivBEAccess_MapCursor.lua
-- Map cursor: position, hex movement, tile readout, surveyor, bookmarks.
-- All public functions return true if they produced speech (consumed the key).
if MapCursor then return end
MapCursor = {}

include("CivBEAccess_Speech")

-- ── Cursor position ───────────────────────────────────────────────────────────
-- nil = follow the mouse-over hex on the first move.
local _cx, _cy = nil, nil

local function _plotFromMouse()
    local ok, hex = pcall(function() return UI.GetMouseOverHex() end)
    if not ok or hex == nil then return nil end
    local plot = Map.GetPlot(hex)
    if plot then _cx, _cy = plot:GetX(), plot:GetY() end
    return plot
end

function MapCursor.invalidate()   _cx, _cy = nil, nil end

function MapCursor.setPlot(plot)
    if not plot then MapCursor.invalidate(); return end
    _cx, _cy = plot:GetX(), plot:GetY()
end

local function _ensureCursorPlot()
    if _cx ~= nil and _cy ~= nil then
        local p = Map.GetPlot(_cx, _cy)
        if p then return p end
    end
    -- Try mouse-over hex (sighted co-op use or prior hover).
    local mp = _plotFromMouse()
    if mp then return mp end
    -- Fall back to selected unit so a keyboard-only player can move the cursor
    -- immediately after loading without having to mouse-over the map first.
    local ok, uPlot = pcall(function()
        local unit = UI.GetHeadSelectedUnit()
        if not unit then return nil end
        local x, y = unit:GetX(), unit:GetY()
        local p = Map.GetPlot(x, y)
        if p then _cx, _cy = x, y end
        return p
    end)
    if ok and uPlot then return uPlot end
    -- Fall back to capital city.
    local ok2, capPlot = pcall(function()
        local player = Players[Game.GetActivePlayer()]
        local cap = player and player.GetCapitalCity and player:GetCapitalCity()
        local p = cap and cap:Plot()
        if p then _cx, _cy = p:GetX(), p:GetY() end
        return p
    end)
    if ok2 and capPlot then return capPlot end
    return nil
end

function MapCursor.currentPlot()
    return _ensureCursorPlot()
end

-- ── Tile announcement (terrain + feature + improvement + resource + city + units) ──
function MapCursor.describePlot(plot)
    if not plot then return "Tile" end
    local ok, msg = pcall(function()
        local parts = {}

        -- Terrain
        local ti = GameInfo.Terrains[plot:GetTerrainType()]
        if ti then table.insert(parts, Locale.Lookup(ti.Description)) end

        -- Feature
        local fType = plot:GetFeatureType()
        if fType ~= nil and FeatureTypes and fType ~= FeatureTypes.NO_FEATURE then
            local fi = GameInfo.Features[fType]
            if fi then table.insert(parts, Locale.Lookup(fi.Description)) end
        end

        -- Improvement
        local imp = plot:GetImprovementType()
        if imp and imp >= 0 and GameInfo.Improvements and GameInfo.Improvements[imp] then
            local ii = GameInfo.Improvements[imp]
            if ii and ii.Description then
                table.insert(parts, Locale.Lookup(ii.Description))
            end
        end

        -- Resource
        local rType = plot:GetResourceType(Game.GetActiveTeam())
        if rType ~= nil and ResourceTypes and rType ~= ResourceTypes.NO_RESOURCE then
            local ri = GameInfo.Resources[rType]
            if ri then table.insert(parts, Locale.Lookup(ri.Description)) end
        end

        -- City on this tile
        local city = plot:GetPlotCity()
        if city then
            local cname = city.GetNameKey and Locale.Lookup(city:GetNameKey()) or "City"
            table.insert(parts, cname)
        end

        -- Territorial ownership (for tiles not owned by the active player)
        local ownerID = plot:GetOwner()
        if ownerID and ownerID >= 0 then
            local activeID = Game.GetActivePlayer()
            if ownerID ~= activeID and Players[ownerID] then
                local okD, desc = pcall(function()
                    return Locale.Lookup(Players[ownerID]:GetCivilizationDescription())
                end)
                if okD and desc and desc ~= "" then
                    table.insert(parts, desc .. " territory")
                end
            end
        end

        -- Units on tile
        local n = plot:GetNumUnits()
        if n and n > 0 then
            local uparts = {}
            for i = 0, n - 1 do
                local u = plot:GetUnit(i)
                if u then
                    local row = GameInfo.Units[u:GetUnitType()]
                    if row and row.Description then
                        table.insert(uparts, Locale.Lookup(row.Description))
                    end
                end
            end
            if #uparts > 0 then
                table.insert(parts, table.concat(uparts, ", "))
            end
        end

        return (#parts > 0) and table.concat(parts, ". ") or "Tile"
    end)
    if ok and msg and msg ~= "" then return msg end
    if not ok then
        print("CivBEAccess dev: ERROR MapCursor.describePlot: " .. tostring(msg))
    end
    return "Tile"
end

local function _announceGlance(plot)
    if not plot then return end
    local msg = MapCursor.describePlot(plot)
    Speech.speakInterrupt(msg or "Tile.")
    pcall(function() UI.LookAt(plot, 0) end)
end

-- ── Movement ──────────────────────────────────────────────────────────────────
function MapCursor.moveDirection(dir)
    local plot = _ensureCursorPlot()
    if not plot then
        Speech.speakInterrupt("No tile under cursor.")
        return true
    end
    local nextPlot = Map.PlotDirection(plot:GetX(), plot:GetY(), dir)
    if not nextPlot then
        Speech.speakInterrupt("Edge of map.")
        return true
    end
    _cx, _cy = nextPlot:GetX(), nextPlot:GetY()
    _announceGlance(nextPlot)
    return true
end

-- ── Tile read keys ────────────────────────────────────────────────────────────
function MapCursor.readUnitsOnTile()
    local plot = _ensureCursorPlot()
    if not plot then return false end
    local n = plot:GetNumUnits()
    if n < 1 then
        Speech.speakInterrupt("No units on this tile.")
        return true
    end
    local parts = {}
    for i = 0, n - 1 do
        local u = plot:GetUnit(i)
        if u then
            local row = GameInfo.Units[u:GetUnitType()]
            local name = (row and row.Description and Locale.Lookup(row.Description)) or "Unit"
            local hpm = u.GetMaxHitPoints and u:GetMaxHitPoints() or 0
            local dmg = u.GetDamage and u:GetDamage() or 0
            local hp = hpm - dmg
            local ml  = u:MovesLeft()
            local s   = name
            -- Combat / ranged strength
            local str = 0
            if u.GetBaseCombatStrength then
                local okS, sv = pcall(function() return u:GetBaseCombatStrength() end)
                if okS and sv then str = sv end
            end
            local rstr = 0
            if u.GetBaseRangedCombatStrength then
                local okR, rv = pcall(function() return u:GetBaseRangedCombatStrength() end)
                if okR and rv then rstr = rv end
            end
            if str > 0 then
                s = s .. ", strength " .. tostring(str)
                if rstr > 0 then s = s .. " melee, " .. tostring(rstr) .. " ranged" end
            elseif rstr > 0 then
                s = s .. ", ranged strength " .. tostring(rstr)
            end
            -- HP (only when damaged)
            if hp and hpm and hp < hpm then
                s = s .. ", " .. tostring(hp) .. " of " .. tostring(hpm) .. " HP"
            end
            -- Promotions
            if u.GetNumPromotions then
                local okP, np = pcall(function() return u:GetNumPromotions() end)
                if okP and np and np > 0 then
                    s = s .. ", " .. tostring(np) .. (np == 1 and " promotion" or " promotions")
                end
            end
            -- Moves remaining
            if ml and ml > 0 then
                s = s .. ", " .. tostring(ml) .. " moves"
            end
            table.insert(parts, s)
        end
    end
    Speech.speakInterrupt(table.concat(parts, ". ") .. ".")
    return true
end

function MapCursor.readYields()
    local plot = _ensureCursorPlot()
    if not plot then return false end
    local ok, msg = pcall(function()
        local parts = {}
        -- CivBE plot yield indices: 0=Food 1=Production 2=Energy 3=Science 4=Culture
        local yields = {
            {0, "food"}, {1, "production"}, {2, "energy"}, {3, "science"}, {4, "culture"},
        }
        for _, y in ipairs(yields) do
            local v = plot:CalculateYield(y[1], true)
            if v and v > 0 then
                table.insert(parts, tostring(v) .. " " .. y[2])
            end
        end
        local health = plot.GetHealth and plot:GetHealth()
        if health and health > 0 then
            table.insert(parts, tostring(health) .. " health")
        end
        return (#parts > 0) and table.concat(parts, ", ") or "No yields"
    end)
    Speech.speakInterrupt((ok and msg) or "Yield read failed.")
    return true
end

function MapCursor.readCombat()
    local plot = _ensureCursorPlot()
    if not plot then return false end
    local ok, msg = pcall(function()
        local parts = {}
        if plot.IsHills and plot:IsHills() then
            table.insert(parts, "Hills")
        end
        if plot.GetDefenseModifier then
            local d = plot:GetDefenseModifier()
            if d and d ~= 0 then
                table.insert(parts, "Defense modifier " .. tostring(d) .. "%")
            end
        end
        if plot.GetMovesCost then
            local mc = plot:GetMovesCost()
            if mc then table.insert(parts, "Move cost " .. tostring(mc)) end
        end
        if plot.IsImpassable and plot:IsImpassable() then
            table.insert(parts, "Impassable")
        end
        return (#parts > 0) and table.concat(parts, ". ") or "No combat detail"
    end)
    Speech.speakInterrupt((ok and msg) or "Combat read failed.")
    return true
end

-- ── City tiers (1-4 number keys on a city tile) ───────────────────────────────
function MapCursor.cityTier(tier)
    local plot = _ensureCursorPlot()
    if not plot then return false end
    local city = plot:GetPlotCity()
    if not city then return false end
    local t = math.max(1, math.min(4, tier or 1))
    local ok, msg = pcall(function()
        local nm  = city.GetNameKey and Locale.Lookup(city:GetNameKey()) or "City"
        local pop = city.GetPopulation and city:GetPopulation()
        local line = nm
        if pop then line = line .. ", population " .. tostring(math.floor(pop)) end
        if city.IsCapital and city:IsCapital() then line = line .. ", capital" end
        if t >= 2 then
            -- Production + growth
            local prod = city.GetProductionNameKey and city:GetProductionNameKey()
            if prod and prod ~= "" then
                line = line .. ". Building " .. Locale.Lookup(prod)
            end
            local food = city.FoodDifference and city:FoodDifference()
            if food then
                if food > 0 then
                    line = line .. ". +" .. tostring(food) .. " food per turn"
                elseif food < 0 then
                    line = line .. ". " .. tostring(food) .. " food per turn"
                end
            end
        end
        if t >= 3 then
            -- Energy + science (CivBE replaces gold/research)
            local en = city.GetYieldRateTimes100
                       and city:GetYieldRateTimes100(YieldTypes and YieldTypes.YIELD_ENERGY or 2) or nil
            if en then line = line .. ". " .. tostring(math.floor(en / 100)) .. " energy" end
            local sc = city.GetYieldRateTimes100
                       and city:GetYieldRateTimes100(YieldTypes and YieldTypes.YIELD_SCIENCE or 3) or nil
            if sc then line = line .. ". " .. tostring(math.floor(sc / 100)) .. " science" end
        end
        if t >= 4 then
            -- Culture + health
            local cu = city.GetYieldRateTimes100
                       and city:GetYieldRateTimes100(YieldTypes and YieldTypes.YIELD_CULTURE or 4) or nil
            if cu then line = line .. ". " .. tostring(math.floor(cu / 100)) .. " culture" end
            local hp = city.GetMaxHitPoints and city:GetMaxHitPoints()
            local ch = city.GetDamage and city:GetDamage()
            if hp and ch then
                line = line .. ". " .. tostring(hp - ch) .. " of " .. tostring(hp) .. " HP"
            end
        end
        return line .. "."
    end)
    Speech.speakInterrupt((ok and msg) or "City.")
    return true
end

-- ── Empire-wide readouts (T R G H P F I keys) ────────────────────────────────
function MapCursor.readTurn()
    local ok, turn = pcall(function() return Game.GetGameTurn() end)
    if ok and turn then
        Speech.speakInterrupt("Turn " .. tostring(turn) .. ".")
        return true
    end
    Speech.speakInterrupt("Turn unknown.")
    return true
end

function MapCursor.readResearch()
    local player = Players[Game.GetActivePlayer()]
    if not player then
        Speech.speakInterrupt("No player.")
        return true
    end
    local ok, curTech = pcall(function() return player:GetCurrentResearch() end)
    if ok and curTech and curTech ~= -1 then
        local tech = GameInfo.Technologies[curTech]
        if tech then
            local name = Locale.ConvertTextKey(tech.Description) or tech.Type
            local okTurns, turns = pcall(function()
                return player:GetResearchTurnsLeft(curTech, true)
            end)
            if okTurns and turns and turns > 0 then
                Speech.speakInterrupt("Researching " .. name .. ". " .. tostring(turns) .. " turns.")
            else
                Speech.speakInterrupt("Researching " .. name .. ".")
            end
            return true
        end
    end
    Speech.speakInterrupt("No active research.")
    return true
end

function MapCursor.readEnergy()
    local player = Players[Game.GetActivePlayer()]
    if not player then
        Speech.speakInterrupt("No player.")
        return true
    end
    local ok, energy = pcall(function()
        if YieldTypes and player.GetTotalYieldRate then
            return math.floor(player:GetTotalYieldRate(YieldTypes.YIELD_ENERGY) or 0)
        end
        return nil
    end)
    if ok and energy then
        Speech.speakInterrupt("Energy per turn: " .. tostring(energy) .. ".")
        return true
    end
    Speech.speakInterrupt("Energy unknown.")
    return true
end

function MapCursor.readHealth()
    local player = Players[Game.GetActivePlayer()]
    if not player then
        Speech.speakInterrupt("No player.")
        return true
    end
    local ok, totalHealth = pcall(function()
        local total = 0
        for city in player:Cities() do
            local hp = city.GetMaxHitPoints and city:GetMaxHitPoints()
            local dmg = city.GetDamage and city:GetDamage()
            if hp and dmg then
                total = total + (hp - dmg)
            end
        end
        return total
    end)
    if ok and totalHealth then
        Speech.speakInterrupt("Empire health: " .. tostring(totalHealth) .. " total.")
        return true
    end
    Speech.speakInterrupt("Health unknown.")
    return true
end

function MapCursor.readCulture()
    local player = Players[Game.GetActivePlayer()]
    if not player then
        Speech.speakInterrupt("No player.")
        return true
    end
    local ok, culture = pcall(function()
        if YieldTypes and player.GetTotalYieldRate then
            return math.floor(player:GetTotalYieldRate(YieldTypes.YIELD_CULTURE) or 0)
        end
        return nil
    end)
    if ok and culture then
        Speech.speakInterrupt("Culture per turn: " .. tostring(culture) .. ".")
        return true
    end
    Speech.speakInterrupt("Culture unknown.")
    return true
end

function MapCursor.readAffinity()
    local player = Players[Game.GetActivePlayer()]
    if not player then
        Speech.speakInterrupt("No player.")
        return true
    end
    local ok, parts = pcall(function()
        local p = {}
        -- CivBE affinities: Purity, Harmony, Supremacy
        local affinityTypes = { "AFFINITY_PURITY", "AFFINITY_HARMONY", "AFFINITY_SUPREMACY" }
        for _, aff in ipairs(affinityTypes) do
            local affType = GameInfoTypes[aff]
            if affType then
                local okLvl, lvl = pcall(function()
                    return player:GetAffinityLevel(affType)
                end)
                local okVal, val = pcall(function()
                    return player:GetAffinity(affType)
                end)
                if okLvl and lvl and lvl > 0 then
                    local affName = aff:gsub("AFFINITY_", ""):lower()
                    affName = affName:sub(1,1):upper() .. affName:sub(2)
                    local progress = ""
                    if okVal and val then
                        progress = " (" .. tostring(math.floor(val)) .. ")"
                    end
                    table.insert(p, affName .. " " .. tostring(lvl) .. progress)
                end
            end
        end
        return p
    end)
    if ok and parts and #parts > 0 then
        Speech.speakInterrupt("Affinities: " .. table.concat(parts, ". ") .. ".")
        return true
    end
    Speech.speakInterrupt("No affinity progress yet.")
    return true
end

-- ── Capital shortcuts ─────────────────────────────────────────────────────────
function MapCursor.jumpToCapital()
    local player = Players[Game.GetActivePlayer()]
    if not player then return false end
    local cap = player.GetCapitalCity and player:GetCapitalCity()
    if not cap then
        Speech.speakInterrupt("No capital city.")
        return true
    end
    local plot = cap:Plot()
    if not plot then return true end
    _cx, _cy = plot:GetX(), plot:GetY()
    Speech.speakInterrupt("Capital.")
    _announceGlance(plot)
    return true
end

function MapCursor.speakDistanceFromCapital()
    local plot  = _ensureCursorPlot()
    local player = Players[Game.GetActivePlayer()]
    if not plot or not player then return false end
    local cap = player.GetCapitalCity and player:GetCapitalCity()
    if not cap then
        Speech.speakInterrupt("No capital.")
        return true
    end
    local ok, d = pcall(function()
        return Map.PlotDistance(plot:GetX(), plot:GetY(), cap:GetX(), cap:GetY())
    end)
    Speech.speakInterrupt((ok and d) and (tostring(d) .. " tiles from capital.") or "Distance unavailable.")
    return true
end

-- ── Surveyor ──────────────────────────────────────────────────────────────────
local _surveyorRadius = 3   -- 1-5

function MapCursor.adjustSurveyorRadius(delta)
    _surveyorRadius = math.max(1, math.min(5, _surveyorRadius + delta))
    Speech.speakInterrupt("Radius " .. tostring(_surveyorRadius) .. ".")
    return true
end

-- Iterate all plots within _surveyorRadius of the cursor, call fn(plot).
local function _eachPlotInRange(fn)
    local plot = _ensureCursorPlot()
    if not plot then return false end
    local r  = _surveyorRadius
    local cx, cy = plot:GetX(), plot:GetY()
    for dX = -r, r do
        for dY = -r, r do
            local p = Map.PlotXYWithRangeCheck(cx, cy, dX, dY, r)
            if p then fn(p) end
        end
    end
    return true
end

function MapCursor.surveyorYields()
    if not _ensureCursorPlot() then return false end
    local totals = {0, 0, 0, 0, 0}   -- food prod energy science culture
    _eachPlotInRange(function(p)
        for i = 0, 4 do
            totals[i + 1] = totals[i + 1] + (p:CalculateYield(i, true) or 0)
        end
    end)
    local labels = {"food", "production", "energy", "science", "culture"}
    local parts = {}
    for i, v in ipairs(totals) do
        if v > 0 then table.insert(parts, tostring(v) .. " " .. labels[i]) end
    end
    local msg = "Radius " .. _surveyorRadius .. ": "
        .. ((#parts > 0) and table.concat(parts, ", ") or "no yields")
    Speech.speakInterrupt(msg)
    return true
end

function MapCursor.surveyorResources()
    if not _ensureCursorPlot() then return false end
    local counts = {}
    _eachPlotInRange(function(p)
        local rType = p:GetResourceType(Game.GetActiveTeam())
        if rType ~= nil and ResourceTypes and rType ~= ResourceTypes.NO_RESOURCE then
            local ri = GameInfo.Resources[rType]
            if ri then
                local name = Locale.Lookup(ri.Description)
                counts[name] = (counts[name] or 0) + 1
            end
        end
    end)
    local parts = {}
    for name, cnt in pairs(counts) do
        table.insert(parts, tostring(cnt) .. " " .. name)
    end
    table.sort(parts)
    local msg = "Radius " .. _surveyorRadius .. " resources: "
        .. ((#parts > 0) and table.concat(parts, ", ") or "none")
    Speech.speakInterrupt(msg)
    return true
end

function MapCursor.surveyorTerrain()
    if not _ensureCursorPlot() then return false end
    local counts = {}
    _eachPlotInRange(function(p)
        local ti = GameInfo.Terrains[p:GetTerrainType()]
        if ti then
            local name = Locale.Lookup(ti.Description)
            counts[name] = (counts[name] or 0) + 1
        end
        local fType = p:GetFeatureType()
        if fType ~= nil and FeatureTypes and fType ~= FeatureTypes.NO_FEATURE then
            local fi = GameInfo.Features[fType]
            if fi then
                local name = Locale.Lookup(fi.Description)
                counts[name] = (counts[name] or 0) + 1
            end
        end
    end)
    local parts = {}
    for name, cnt in pairs(counts) do
        table.insert(parts, tostring(cnt) .. " " .. name)
    end
    table.sort(parts)
    local msg = "Radius " .. _surveyorRadius .. ": "
        .. ((#parts > 0) and table.concat(parts, ", ") or "only open terrain")
    Speech.speakInterrupt(msg)
    return true
end

local function _surveyorUnitsImpl(ownOnly)
    if not _ensureCursorPlot() then return false end
    local activeID = Game.GetActivePlayer()
    local counts   = {}
    _eachPlotInRange(function(p)
        local n = p:GetNumUnits()
        for i = 0, n - 1 do
            local u = p:GetUnit(i)
            if u then
                local isOwn = (u:GetOwner() == activeID)
                if isOwn == ownOnly then
                    local row = GameInfo.Units[u:GetUnitType()]
                    if row and row.Description then
                        local name = Locale.Lookup(row.Description)
                        counts[name] = (counts[name] or 0) + 1
                    end
                end
            end
        end
    end)
    local parts = {}
    for name, cnt in pairs(counts) do
        table.insert(parts, tostring(cnt) .. " " .. name)
    end
    table.sort(parts)
    local label = ownOnly and "own units" or "enemy units"
    local msg = "Radius " .. _surveyorRadius .. " " .. label .. ": "
        .. ((#parts > 0) and table.concat(parts, ", ") or "none")
    Speech.speakInterrupt(msg)
    return true
end

function MapCursor.surveyorOwnUnits()   return _surveyorUnitsImpl(true)  end
function MapCursor.surveyorEnemyUnits() return _surveyorUnitsImpl(false) end

function MapCursor.surveyorCities()
    local origin = _ensureCursorPlot()
    if not origin then return false end
    local ox, oy = origin:GetX(), origin:GetY()
    local cities = {}
    _eachPlotInRange(function(p)
        local city = p:GetPlotCity()
        if city then
            local name = city.GetNameKey and Locale.Lookup(city:GetNameKey()) or "City"
            local dist = Map.PlotDistance(ox, oy, p:GetX(), p:GetY())
            table.insert(cities, {name = name, dist = dist})
        end
    end)
    table.sort(cities, function(a, b) return a.dist < b.dist end)
    if #cities == 0 then
        Speech.speakInterrupt("No cities in radius " .. _surveyorRadius .. ".")
    else
        local parts = {}
        for _, c in ipairs(cities) do
            table.insert(parts, c.name .. " (" .. tostring(c.dist) .. ")")
        end
        Speech.speakInterrupt("Radius " .. _surveyorRadius .. " cities: " .. table.concat(parts, "; "))
    end
    return true
end

-- ── Bookmarks (session-only; 10 slots numbered 1–0) ──────────────────────────
local _bookmarks = {}   -- [slot] = {x, y}  (slot: 1–9 = keys 1–9, 10 = key 0)

function MapCursor.saveBookmark(slot)
    local plot = _ensureCursorPlot()
    if not plot then return false end
    _bookmarks[slot] = {x = plot:GetX(), y = plot:GetY()}
    Speech.speakInterrupt("Bookmark " .. tostring(slot == 10 and 0 or slot) .. " saved.")
    return true
end

function MapCursor.jumpBookmark(slot)
    local b = _bookmarks[slot]
    if not b then
        Speech.speakInterrupt("Bookmark " .. tostring(slot == 10 and 0 or slot) .. " not set.")
        return true
    end
    _cx, _cy = b.x, b.y
    local p = Map.GetPlot(_cx, _cy)
    if p then
        _announceGlance(p)
        pcall(function() UI.LookAt(p, 0) end)
    end
    return true
end

function MapCursor.speakVectorToBookmark(slot)
    local b = _bookmarks[slot]
    if not b then
        Speech.speakInterrupt("Bookmark " .. tostring(slot == 10 and 0 or slot) .. " not set.")
        return true
    end
    local plot = _ensureCursorPlot()
    if not plot then return false end
    local ok, d = pcall(function()
        return Map.PlotDistance(plot:GetX(), plot:GetY(), b.x, b.y)
    end)
    Speech.speakInterrupt(
        "Bookmark " .. tostring(slot == 10 and 0 or slot) .. ": "
            .. (ok and tostring(d) or "?") .. " tiles.")
    return true
end

-- ── Soft cursor XY (scanner / tooling; no speech) ─────────────────────────────
function MapCursor.softCursorXY()
    local plot = _ensureCursorPlot()
    if not plot then return nil, nil end
    local ok, x, y = pcall(function()
        return plot:GetX(), plot:GetY()
    end)
    if not ok then return nil, nil end
    return x, y
end

function MapCursor.softCursorJumpTo(x, y)
    if x == nil or y == nil then return false end
    local plot = nil
    local okP = pcall(function()
        plot = Map.GetPlot(x, y)
    end)
    if not okP or plot == nil then return false end
    _cx, _cy = x, y
    pcall(function() UI.LookAt(plot, 0) end)
    return true
end

-- ── Activate tile (Enter key) ─────────────────────────────────────────────────
function MapCursor.activateTile()
    local plot = _ensureCursorPlot()
    if not plot then return false end
    local ok, err = pcall(function() UI.LocationSelect(plot, false, false, false) end)
    if not ok then
        print("CivBEAccess dev: MapCursor.activateTile error: " .. tostring(err))
    end
    return true
end
