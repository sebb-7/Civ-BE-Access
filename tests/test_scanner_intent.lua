-- Scanner intent layer: fog gate, ID-only nodes, speech separation.
local _pass, _fail = 0, 0
local function expect(msg, cond)
    if cond then _pass = _pass + 1; print("  PASS  " .. msg)
    else _fail = _fail + 1; print("  FAIL  " .. msg) end
end

local function readFile(path)
    local f = io.open(path, "r")
    if not f then return "" end
    local s = f:read("*a")
    f:close()
    return s
end

print("\n[ScannerIntent static contract]")

local intentSrc = readFile("src/dlc/UI/InGame/CivBEMap_ScannerIntent.lua")
expect("no Text.key in ScannerIntent", not intentSrc:find("Text%.key", 1, true))
expect("no Locale in ScannerIntent", not intentSrc:find("Locale", 1, true))
expect("no GameInfo.Description in ScannerIntent", not intentSrc:find("GameInfo%.Description", 1, true))
expect("Intent backend does not apply filterPlot", not intentSrc:find("WorldVisibility.filterPlot", 1, true))
expect("registers backend", intentSrc:find("registerBackend", 1, true) ~= nil)
expect("category intent", intentSrc:find('category = "intent"', 1, true) ~= nil)

local recSrc = readFile("src/dlc/UI/InGame/CivBEMap_Recommendations.lua")
expect("Recommendations has no Text.key", not recSrc:find("Text%.key", 1, true))
expect("uses GetRecommendedFoundCityPlots", recSrc:find("GetRecommendedFoundCityPlots", 1, true) ~= nil)
expect("uses GetRecommendedWorkerPlots", recSrc:find("GetRecommendedWorkerPlots", 1, true) ~= nil)

print("\n[ScannerIntent runtime mocks]")

function include(_) end

dofile("src/dlc/UI/Shared/WorldVisibility.lua")
dofile("src/dlc/UI/InGame/CivBEMap_Recommendations.lua")
dofile("src/dlc/UI/InGame/CivBEMap_ScannerCore.lua")
dofile("src/dlc/UI/InGame/CivBEMap_ScannerIntent.lua")

local TEAM = 1
local P0 = 0
local PLOT_IDX = 42

OptionsManager = {
    IsNoTileRecommendations = function() return false end,
}

Game = { GetActivePlayer = function() return P0 end }

UI = {
    CanSelectionListFound = function() return true end,
    CanSelectionListWork = function() return true end,
}

local visiblePlot = {
    _visible = true,
    _x = 5,
    _y = 7,
    GetX = function(self) return self._x end,
    GetY = function(self) return self._y end,
    GetPlotIndex = function() return PLOT_IDX end,
    IsVisible = function(self, team) return self._visible and team == TEAM end,
    IsRevealed = function(self, team) return team == TEAM end,
    GetTerrainType = function() return 0 end,
    GetFeatureType = function() return -1 end,
    GetImprovementType = function() return -1 end,
    GetResourceType = function(_, _) return -1 end,
    GetOwner = function() return -1 end,
    GetPlotCity = function() return nil end,
    GetNumUnits = function() return 0 end,
}

local fogPlot = {
    _visible = false,
    _revealed = true,
    _x = 1,
    _y = 2,
    GetX = function(self) return self._x end,
    GetY = function(self) return self._y end,
    GetPlotIndex = function() return 99 end,
    IsVisible = function() return false end,
    IsRevealed = function(_, team) return team == TEAM end,
    GetTerrainType = function() return 0 end,
    GetFeatureType = function() return -1 end,
    GetImprovementType = function() return -1 end,
    GetResourceType = function() return -1 end,
    GetOwner = function() return -1 end,
    GetPlotCity = function() return nil end,
    GetNumUnits = function() return 0 end,
}

Map = {
    GetPlotByIndex = function(idx)
        if idx == PLOT_IDX then return visiblePlot end
        if idx == 99 then return fogPlot end
        return nil
    end,
}

Players = {
    [P0] = {
        GetTeam = function() return TEAM end,
        IsTurnActive = function() return true end,
        GetNumCities = function() return 1 end,
        CanFound = function(_, x, y) return x == 5 and y == 7 end,
        GetRecommendedFoundCityPlots = function()
            return { visiblePlot, fogPlot }
        end,
        GetRecommendedWorkerPlots = function()
            return {
                { plot = visiblePlot, buildType = 3 },
                { plot = fogPlot, buildType = 4 },
            }
        end,
    },
}

local entries = CivBEMap_ScannerIntent.Scan(P0, TEAM)
expect("Scan returns table", type(entries) == "table")
expect("Scan includes fogged settler (fog in Context)", #entries == 3)

local hasSettler, hasWorker = false, false
for _, e in ipairs(entries) do
    expect("entry has nodeId", e.nodeId ~= nil)
    expect("category intent", e.category == "intent")
    expect("no label fields in payload", e.payload.label == nil and e.payload.nameKey == nil)
    if e.payload.kind == "settler" then
        hasSettler = true
        expect("settler nodeId prefix", e.nodeId:find("^recommendation:settler:", 1) ~= nil)
        expect("settler plotIndex", e.plotIndex == PLOT_IDX)
    end
    if e.payload.kind == "worker" and e.plotIndex == PLOT_IDX then
        hasWorker = true
        expect("worker raw buildType", e.payload.buildType == 3)
        expect("worker nodeId prefix", e.nodeId:find("^recommendation:worker:", 1) ~= nil)
        local encoded = tostring(e)
        expect("worker scan has no Farm string", not encoded:find("Farm", 1, true))
    end
end
expect("visible settler present", hasSettler)
expect("visible worker present", hasWorker)

local settlerEntry = entries[1]
for _, e in ipairs(entries) do
    if e.payload.kind == "settler" then settlerEntry = e break end
end
expect("ValidateEntry accepts live settler", CivBEMap_ScannerIntent.ValidateEntry(settlerEntry, P0, TEAM))

Players[P0].CanFound = function() return false end
expect("ValidateEntry rejects invalid CanFound", not CivBEMap_ScannerIntent.ValidateEntry(settlerEntry, P0, TEAM))
Players[P0].CanFound = function(_, x, y) return x == 5 and y == 7 end

expect("ScannerCore registered intent backend", function()
    local cats = CivBEMap_ScannerCore.categoryEntries({})
    for _, c in ipairs(cats) do
        if c.categoryId == "intent" then return true end
    end
    return false
end)

print(string.format("\n[ScannerIntent] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
