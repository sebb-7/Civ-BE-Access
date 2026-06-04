-- CivBEMap_ScannerIntent.lua
-- AI intent projection (settler / worker recommendations) for map scanner.
if CivBEMap_ScannerIntent then return end
CivBEMap_ScannerIntent = {}

local Intent = CivBEMap_ScannerIntent

include("CivBEMap_Recommendations")

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

local function _placeholder(reasonId)
    return {
        nodeId = "placeholder",
        x = 0,
        y = 0,
        payload = { reasonId = reasonId },
    }
end

local function _makeEntry(kind, subcategory, plot, plotIndex, buildType)
    local prefix = (kind == "settler") and "recommendation:settler:" or "recommendation:worker:"
    local nodeId = prefix .. tostring(plotIndex)
    return {
        nodeId = nodeId,
        plotIndex = plotIndex,
        category = "intent",
        subcategory = subcategory,
        payload = {
            kind = kind,
            buildType = buildType,
            plotIndex = plotIndex,
        },
        sortKey = plotIndex,
        x = safe(function() return plot:GetX() end, 0),
        y = safe(function() return plot:GetY() end, 0),
    }
end

function Intent.ValidateEntry(entry, activePlayer, activeTeam)
    if not entry then return false end
    local plotIndex = entry.plotIndex or (entry.payload and entry.payload.plotIndex)
    if plotIndex == nil then return false end
    if not Recommendations or not Recommendations.allowed or not Recommendations.allowed() then
        return false
    end
    local plot = Map and Map.GetPlotByIndex and Map.GetPlotByIndex(plotIndex)
    if not plot then return false end

    local payload = entry.payload or {}
    local player = Players and Players[activePlayer]
    if not player then return false end

    if payload.kind == "settler" then
        if not Recommendations.settlerContains(activePlayer, plotIndex) then
            return false
        end
        return Recommendations.canFoundAt(player, plot)
    end
    if payload.kind == "worker" then
        return Recommendations.workerContains(activePlayer, plotIndex, payload.buildType)
    end
    return false
end

function Intent.Scan(activePlayer, activeTeam)
    local entries = {}
    if not Recommendations or not Recommendations.allowed() then
        return entries
    end
    local player = Players and Players[activePlayer]
    if not player then return entries end

    if UI and UI.CanSelectionListFound and UI.CanSelectionListFound()
        and player.GetNumCities and player:GetNumCities() > 0 then
        for _, row in ipairs(Recommendations.settlerPlots(player)) do
            local plot = row.plot
            local plotIndex = row.plotIndex
            if plot and plotIndex ~= nil then
                if Recommendations.canFoundAt(player, plot)
                    and Recommendations.settlerContains(activePlayer, plotIndex) then
                    entries[#entries + 1] = _makeEntry(
                        "settler", "settler_sites", plot, plotIndex, nil)
                end
            end
        end
    end

    if UI and UI.CanSelectionListWork and UI.CanSelectionListWork() then
        for _, row in ipairs(Recommendations.workerPlots(player)) do
            local plot = row.plot
            local plotIndex = row.plotIndex
            if plot and plotIndex ~= nil then
                local bt = row.buildType
                if Recommendations.workerContains(activePlayer, plotIndex, bt) then
                    entries[#entries + 1] = _makeEntry(
                        "worker", "worker_actions", plot, plotIndex, bt)
                end
            end
        end
    end

    return entries
end

local function _nodesToSubcategory(subcategoryId, entries, itemKeyFn)
    if #entries == 0 then
        return {
            subcategoryId = subcategoryId,
            count = 0,
            items = {
                {
                    itemId = "none",
                    filterKey = "none",
                    instances = { _placeholder("no_" .. subcategoryId) },
                },
            },
        }
    end
    local byKey, order = {}, {}
    for _, entry in ipairs(entries) do
        local key = itemKeyFn(entry)
        if not byKey[key] then
            byKey[key] = {}
            order[#order + 1] = key
        end
        byKey[key][#byKey[key] + 1] = {
            nodeId = entry.nodeId,
            x = entry.x,
            y = entry.y,
            payload = entry.payload,
        }
    end
    local items = {}
    for _, key in ipairs(order) do
        items[#items + 1] = { itemId = key, filterKey = key, instances = byKey[key] }
    end
    return { subcategoryId = subcategoryId, count = #entries, items = items }
end

function Intent.build()
    local pid = safe(function() return Game.GetActivePlayer() end, -1)
    local team = nil
    if pid >= 0 and Players and Players[pid] then
        team = safe(function() return Players[pid]:GetTeam() end, nil)
    end
    local all = Intent.Scan(pid, team)
    local settler, worker = {}, {}
    for _, entry in ipairs(all) do
        if entry.subcategory == "settler_sites" then
            settler[#settler + 1] = entry
        else
            worker[#worker + 1] = entry
        end
    end
    return {
        _nodesToSubcategory("settler_sites", settler, function()
            return "settler_site"
        end),
        _nodesToSubcategory("worker_actions", worker, function(e)
            return "worker:" .. tostring(e.payload and e.payload.buildType or -1)
        end),
    }
end

Intent.categoryId = "intent"
Intent.category = "intent"
Intent.buildSubcategories = Intent.build

pcall(function()
    include("CivBEMap_ScannerCore")
    if CivBEMap_ScannerCore and CivBEMap_ScannerCore.registerBackend then
        CivBEMap_ScannerCore.registerBackend(Intent)
    end
end)

print("CivBEAccess dev: CivBEMap_ScannerIntent loaded.")
