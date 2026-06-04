-- ScannerContext: deterministic sort, single fog gate, Nav bridge.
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

print("\n[ScannerContext static contract]")

local ctxSrc = readFile("src/dlc/UI/InGame/CivBEAccess_ScannerContext.lua")
expect("no Speech in ScannerContext", not ctxSrc:find("Speech", 1, true))
expect("no Text.key in ScannerContext", not ctxSrc:find("Text%.key", 1, true))
expect("uses filterPlot", ctxSrc:find("WorldVisibility.filterPlot", 1, true) ~= nil)
expect("getDataset defined", ctxSrc:find("function Ctx.getDataset", 1, true) ~= nil)
expect("getFilteredView defined", ctxSrc:find("function Ctx.getFilteredView", 1, true) ~= nil)
expect("resolveInstance defined", ctxSrc:find("function Ctx.resolveInstance", 1, true) ~= nil)

local scannerSrc = readFile("src/dlc/UI/InGame/CivBEMap_Scanner.lua")
expect("scanner uses _plotExtra not _plotPayload", scannerSrc:find("_plotExtra", 1, true) ~= nil)
expect("scanner has no _plotPayload", not scannerSrc:find("_plotPayload", 1, true))

local intentSrc = readFile("src/dlc/UI/InGame/CivBEMap_ScannerIntent.lua")
expect("Intent backend has no filterPlot", not intentSrc:find("WorldVisibility.filterPlot", 1, true))

print("\n[ScannerContext runtime mocks]")

function include(name)
    if name == "WorldVisibility" then dofile("src/dlc/UI/Shared/WorldVisibility.lua") end
    if name == "CivBEMap_Scanner" then end
    if name == "CivBEMap_Recommendations" then dofile("src/dlc/UI/InGame/CivBEMap_Recommendations.lua") end
    if name == "CivBEMap_ScannerCore" then dofile("src/dlc/UI/InGame/CivBEMap_ScannerCore.lua") end
    if name == "CivBEMap_ScannerIntent" then dofile("src/dlc/UI/InGame/CivBEMap_ScannerIntent.lua") end
end

dofile("src/dlc/UI/Shared/WorldVisibility.lua")

CivBEMap_Scanner = {
    categoryBuilders = function()
        return {
            {
                categoryId = "alpha",
                build = function()
                    return {
                        {
                            subcategoryId = "sub_b",
                            count = 1,
                            items = {
                                {
                                    itemId = "item_z",
                                    filterKey = "item_z",
                                    instances = {
                                        { nodeId = "node:z", x = 2, y = 2, payload = { plotIndex = 20 } },
                                    },
                                },
                            },
                        },
                        {
                            subcategoryId = "sub_a",
                            count = 1,
                            items = {
                                {
                                    itemId = "item_a",
                                    filterKey = "item_a",
                                    instances = {
                                        { nodeId = "node:a", x = 1, y = 1, payload = { plotIndex = 10 } },
                                    },
                                },
                            },
                        },
                    }
                end,
            },
            {
                categoryId = "beta",
                build = function()
                    return {
                        {
                            subcategoryId = "all",
                            count = 1,
                            items = {
                                {
                                    itemId = "hidden_plot",
                                    filterKey = "hidden_plot",
                                    instances = {
                                        { nodeId = "node:hidden", x = 9, y = 9, payload = { plotIndex = 99 } },
                                    },
                                },
                            },
                        },
                    }
                end,
            },
        }
    end,
}

dofile("src/dlc/UI/InGame/CivBEAccess_ScannerContext.lua")

local TEAM = 1
local P0 = 0

Game = { GetActivePlayer = function() return P0 end }

Players = { [P0] = { GetTeam = function() return TEAM end } }

local function mockPlot(opts)
    opts = opts or {}
    return {
        _visible = opts.visible ~= false,
        GetX = function(self) return opts.x or 0 end,
        GetY = function(self) return opts.y or 0 end,
        GetPlotIndex = function() return opts.index or 0 end,
        IsVisible = function(self, team) return self._visible and team == TEAM end,
        IsRevealed = function(self, team) return team == TEAM end,
        GetTerrainType = function() return 0 end,
        GetFeatureType = function() return -1 end,
        GetImprovementType = function() return -1 end,
        GetResourceType = function() return -1 end,
        GetOwner = function() return -1 end,
        GetPlotCity = function() return nil end,
        GetNumUnits = function() return 0 end,
    }
end

Map = {
    GetPlot = function(x, y)
        if x == 1 and y == 1 then return mockPlot({ index = 10, x = 1, y = 1 }) end
        if x == 2 and y == 2 then return mockPlot({ index = 20, x = 2, y = 2 }) end
        if x == 9 and y == 9 then return mockPlot({ index = 99, x = 9, y = 9, visible = false }) end
        return nil
    end,
    GetPlotByIndex = function(idx)
        if idx == 10 then return mockPlot({ index = 10, x = 1, y = 1 }) end
        if idx == 20 then return mockPlot({ index = 20, x = 2, y = 2 }) end
        if idx == 99 then return mockPlot({ index = 99, x = 9, y = 9, visible = false }) end
        return nil
    end,
}

ScannerContext.invalidate()
local d1 = ScannerContext.getDataset()
local d2 = ScannerContext.getDataset()
expect("dataset cache stable node count", #d1.nodes == #d2.nodes)

local ids = {}
for _, n in ipairs(d1.nodes) do
    ids[#ids + 1] = (n.categoryId or "") .. "|" .. (n.subcategoryId or "")
        .. "|" .. (n.itemId or "") .. "|" .. tostring(n.plotIndex or -1) .. "|" .. (n.nodeId or "")
end
local ids2 = {}
ScannerContext.invalidate()
for _, n in ipairs(ScannerContext.getDataset().nodes) do
    ids2[#ids2 + 1] = (n.categoryId or "") .. "|" .. (n.subcategoryId or "")
        .. "|" .. (n.itemId or "") .. "|" .. tostring(n.plotIndex or -1) .. "|" .. (n.nodeId or "")
end
expect("deterministic ordering across rebuilds", table.concat(ids, ",") == table.concat(ids2, ","))
expect("alpha sub_a before sub_b", ids[1]:find("sub_a", 1, true) ~= nil)
expect("fogged beta node dropped", function()
    for _, n in ipairs(d1.nodes) do
        if n.nodeId == "node:hidden" then return false end
    end
    return true
end)

local view = ScannerContext.getFilteredView({
    categoryIndex = 1,
    subcategoryIndex = 1,
    itemIndex = 1,
    instanceIndex = 1,
    filter = "",
})
expect("filtered view has currentNode", view.currentNode and view.currentNode.nodeId == "node:a")

local resolved = ScannerContext.resolveInstance("node:a")
expect("resolveInstance returns canonical node", resolved and resolved.nodeId == "node:a")

expect("filtered items sorted by itemId", function()
    local v = ScannerContext.getFilteredView({
        categoryIndex = 1, subcategoryIndex = 2, itemIndex = 1, instanceIndex = 1, filter = "",
    })
    local items = v.items or {}
    for i = 2, #items do
        if (items[i - 1].itemId or "") > (items[i].itemId or "") then return false end
    end
    return #items >= 1
end)

print(string.format("\n[ScannerContext] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
