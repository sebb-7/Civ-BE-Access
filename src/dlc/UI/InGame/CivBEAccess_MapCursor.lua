-- CivBEAccess_MapCursor.lua
-- Cursor position and input glue only (data via Scanner/Unit; speech via Speech).
if MapCursor then return end
MapCursor = {}

include("CivBEAccess_Speech")
pcall(include, "CivBEMap_Scanner")
pcall(include, "CivBEAccess_Unit")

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

function MapCursor.describePlot(plot)
    if CivBEMap_Scanner and CivBEMap_Scanner.plotIndex then
        return CivBEMap_Scanner.plotIndex(plot)
    end
    return { x = 0, y = 0, entities = {} }
end

local function _announceGlance(plot)
    if not plot or not CivBEMap_Scanner or not CivBEMap_Scanner.plotIndex then return end
    Speech.announce("plot_glance", {
        snap = CivBEMap_Scanner.plotIndex(plot),
        announceCoords = _acc_announce_coords == true,
    })
    pcall(function() UI.LookAt(plot, 0) end)
end

-- ── Movement ──────────────────────────────────────────────────────────────────
function MapCursor.moveDirection(dir)
    local plot = _ensureCursorPlot()
    if not plot then
        Speech.announce("no_cursor_tile")
        return true
    end
    local nextPlot = Map.PlotDirection(plot:GetX(), plot:GetY(), dir)
    if not nextPlot then
        Speech.announce("edge_of_map")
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
    if CivBEAccess_Unit and CivBEAccess_Unit.stackOnPlot then
        Speech.announce("tile_units", CivBEAccess_Unit.stackOnPlot(plot))
    else
        Speech.announce("tile_units", { totalOnTile = 0, units = {} })
    end
    return true
end

function MapCursor.readYields()
    local plot = _ensureCursorPlot()
    if not plot then return false end
    if CivBEMap_Scanner and CivBEMap_Scanner.plotYields then
        Speech.announce("plot_yields", CivBEMap_Scanner.plotYields(plot))
    end
    return true
end

function MapCursor.readCombat()
    local plot = _ensureCursorPlot()
    if not plot then return false end
    if CivBEMap_Scanner and CivBEMap_Scanner.plotCombat then
        Speech.announce("plot_combat", CivBEMap_Scanner.plotCombat(plot))
    end
    return true
end

-- ── City tiers (1-4 number keys on a city tile) ───────────────────────────────
function MapCursor.cityTier(tier)
    local plot = _ensureCursorPlot()
    if not plot then return false end
    if CivBEMap_Scanner and CivBEMap_Scanner.cityOnPlot then
        Speech.announce("city_tier", CivBEMap_Scanner.cityOnPlot(plot, tier))
    end
    return true
end

function MapCursor.readTurn()
    if CivBEMap_Scanner and CivBEMap_Scanner.playerTurn then
        Speech.announce("player_turn", CivBEMap_Scanner.playerTurn())
    end
    return true
end

function MapCursor.readResearch()
    if CivBEMap_Scanner and CivBEMap_Scanner.playerResearch then
        Speech.announce("player_research", CivBEMap_Scanner.playerResearch())
    else
        Speech.announce("no_player")
    end
    return true
end

function MapCursor.readEnergy()
    if CivBEMap_Scanner and CivBEMap_Scanner.playerEnergy then
        Speech.announce("player_energy", CivBEMap_Scanner.playerEnergy())
    else
        Speech.announce("no_player")
    end
    return true
end

function MapCursor.readHealth()
    if CivBEMap_Scanner and CivBEMap_Scanner.playerHealth then
        Speech.announce("player_health", CivBEMap_Scanner.playerHealth())
    else
        Speech.announce("no_player")
    end
    return true
end

function MapCursor.readCulture()
    if CivBEMap_Scanner and CivBEMap_Scanner.playerCulture then
        Speech.announce("player_culture", CivBEMap_Scanner.playerCulture())
    else
        Speech.announce("no_player")
    end
    return true
end

function MapCursor.readAffinity()
    if CivBEMap_Scanner and CivBEMap_Scanner.playerAffinities then
        Speech.announce("player_affinities", CivBEMap_Scanner.playerAffinities())
    else
        Speech.announce("no_player")
    end
    return true
end

function MapCursor.jumpToCapital()
    if CivBEMap_Scanner and CivBEMap_Scanner.capitalPlot then
        local plot = CivBEMap_Scanner.capitalPlot()
        if not plot then
            Speech.announce("no_capital_city")
            return true
        end
        _cx, _cy = plot:GetX(), plot:GetY()
        Speech.announce("capital")
        _announceGlance(plot)
        return true
    end
    return false
end

function MapCursor.speakDistanceFromCapital()
    local plot = _ensureCursorPlot()
    if not plot then return false end
    if CivBEMap_Scanner and CivBEMap_Scanner.distanceToCapital then
        Speech.announce("capital_distance", CivBEMap_Scanner.distanceToCapital(plot))
    end
    return true
end

-- ── Surveyor ──────────────────────────────────────────────────────────────────
local _surveyorRadius = 3   -- 1-5

function MapCursor.adjustSurveyorRadius(delta)
    _surveyorRadius = math.max(1, math.min(5, _surveyorRadius + delta))
    Speech.announce("surveyor_radius", { radius = _surveyorRadius })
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
    local plot = _ensureCursorPlot()
    if not plot or not CivBEMap_Scanner or not CivBEMap_Scanner.surveyorYieldTotals then return false end
    Speech.announce("surveyor_yields",
        CivBEMap_Scanner.surveyorYieldTotals(plot:GetX(), plot:GetY(), _surveyorRadius))
    return true
end

function MapCursor.surveyorResources()
    local plot = _ensureCursorPlot()
    if not plot or not CivBEMap_Scanner or not CivBEMap_Scanner.surveyorResourceCounts then return false end
    Speech.announce("surveyor_resources",
        CivBEMap_Scanner.surveyorResourceCounts(plot:GetX(), plot:GetY(), _surveyorRadius))
    return true
end

function MapCursor.surveyorTerrain()
    local plot = _ensureCursorPlot()
    if not plot or not CivBEMap_Scanner or not CivBEMap_Scanner.surveyorTerrainCounts then return false end
    Speech.announce("surveyor_terrain",
        CivBEMap_Scanner.surveyorTerrainCounts(plot:GetX(), plot:GetY(), _surveyorRadius))
    return true
end

local function _surveyorUnitsImpl(ownOnly)
    local plot = _ensureCursorPlot()
    if not plot or not CivBEMap_Scanner or not CivBEMap_Scanner.surveyorUnitCounts then return false end
    Speech.announce("surveyor_units",
        CivBEMap_Scanner.surveyorUnitCounts(plot:GetX(), plot:GetY(), _surveyorRadius, ownOnly))
    return true
end

function MapCursor.surveyorOwnUnits()   return _surveyorUnitsImpl(true)  end
function MapCursor.surveyorEnemyUnits() return _surveyorUnitsImpl(false) end

function MapCursor.surveyorCities()
    local plot = _ensureCursorPlot()
    if not plot or not CivBEMap_Scanner or not CivBEMap_Scanner.surveyorCities then return false end
    Speech.announce("surveyor_cities",
        CivBEMap_Scanner.surveyorCities(plot:GetX(), plot:GetY(), _surveyorRadius))
    return true
end

-- ── Bookmarks (session-only; 10 slots numbered 1–0) ──────────────────────────
local _bookmarks = {}   -- [slot] = {x, y}  (slot: 1–9 = keys 1–9, 10 = key 0)

function MapCursor.saveBookmark(slot)
    local plot = _ensureCursorPlot()
    if not plot then return false end
    _bookmarks[slot] = {x = plot:GetX(), y = plot:GetY()}
    Speech.announce("bookmark_saved", { slot = slot == 10 and 0 or slot })
    return true
end

function MapCursor.jumpBookmark(slot)
    local b = _bookmarks[slot]
    if not b then
        Speech.announce("bookmark_missing", { slot = slot == 10 and 0 or slot })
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
        Speech.announce("bookmark_missing", { slot = slot == 10 and 0 or slot })
        return true
    end
    local plot = _ensureCursorPlot()
    if not plot then return false end
    local tiles = nil
    pcall(function()
        tiles = Map.PlotDistance(plot:GetX(), plot:GetY(), b.x, b.y)
    end)
    Speech.announce("bookmark_vector", { slot = slot == 10 and 0 or slot, tiles = tiles })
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
