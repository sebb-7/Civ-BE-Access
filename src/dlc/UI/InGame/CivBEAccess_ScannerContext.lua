-- CivBEAccess_ScannerContext.lua
-- Single deterministic gate: backends → fog → sort → hierarchy. No speech/input.
if CivBEAccess_ScannerContext then return end
CivBEAccess_ScannerContext = true
ScannerContext = {}

local Ctx = ScannerContext

include("WorldVisibility")
include("CivBEMap_Scanner")

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

local _cache = nil
local _cachePlayerId = nil
local _cacheEpoch = 0

local function _activePlayerId()
    return safe(function() return Game.GetActivePlayer() end, -1)
end

local function _plotAt(x, y)
    if not Map or not Map.GetPlot then return nil end
    return safe(function() return Map.GetPlot(x, y) end, nil)
end

local function _plotIndexFor(node)
    if node.plotIndex ~= nil then return node.plotIndex end
    if node.payload and node.payload.plotIndex ~= nil then
        return node.payload.plotIndex
    end
    local plot = _plotAt(node.x, node.y)
    if plot and plot.GetPlotIndex then
        return safe(function() return plot:GetPlotIndex() end, nil)
    end
    return nil
end

local function _unitAtPlot(playerId, plot, payload)
    if not plot or not plot.GetNumUnits then return nil end
    local n = safe(function() return plot:GetNumUnits() end, 0) or 0
    local wantId = payload and payload.unitId
    for i = 0, n - 1 do
        local u = safe(function() return plot:GetUnit(i) end, nil)
        if u then
            if wantId == nil then return u end
            if safe(function() return u:GetID() end, nil) == wantId then
                return u
            end
        end
    end
    return nil
end

local function _sortKey(a, b)
    if a.categoryId ~= b.categoryId then
        return (a.categoryId or "") < (b.categoryId or "")
    end
    if a.subcategoryId ~= b.subcategoryId then
        return (a.subcategoryId or "") < (b.subcategoryId or "")
    end
    if a.itemId ~= b.itemId then
        return (a.itemId or "") < (b.itemId or "")
    end
    local pa = _plotIndexFor(a) or -1
    local pb = _plotIndexFor(b) or -1
    if pa ~= pb then return pa < pb end
    return (a.nodeId or "") < (b.nodeId or "")
end

local function _applyFog(playerId, node)
    if not node or not node.nodeId then return nil end
    if node.nodeId == "placeholder" then return node end

    if node.nodeId:find("^recommendation:", 1) then
        local plotIndex = _plotIndexFor(node)
        local plot = plotIndex and Map and Map.GetPlotByIndex
            and safe(function() return Map.GetPlotByIndex(plotIndex) end, nil)
        if not plot or not WorldVisibility or not WorldVisibility.filterPlot then
            return nil
        end
        local snap = WorldVisibility.filterPlot(playerId, plot)
        if not snap or snap.hidden or snap.visibility ~= WorldVisibility.VISIBLE then
            return nil
        end
        if CivBEMap_ScannerIntent and CivBEMap_ScannerIntent.ValidateEntry then
            local entry = {
                plotIndex = plotIndex,
                payload = node.payload,
            }
            if not CivBEMap_ScannerIntent.ValidateEntry(entry, playerId, nil) then
                return nil
            end
        end
        node.plotIndex = plotIndex
        return node
    end

    if node.nodeId == "unit" or node.nodeId == "enemy_unit" or node.nodeId == "neutral_unit" then
        local plot = _plotAt(node.x, node.y)
        local unit = _unitAtPlot(playerId, plot, node.payload)
        if not unit or not WorldVisibility or not WorldVisibility.filterUnit then
            return nil
        end
        local filtered = WorldVisibility.filterUnit(playerId, unit)
        if not filtered then return nil end
        if node.nodeId ~= "unit" and filtered.visibility ~= WorldVisibility.VISIBLE then
            return nil
        end
        for k, v in pairs(filtered) do
            node.payload[k] = v
        end
        node.plotIndex = _plotIndexFor(node)
        return node
    end

    if node.nodeId == "city" then
        local plot = _plotAt(node.x, node.y)
        if not plot then return nil end
        local city = safe(function() return plot:GetPlotCity() end, nil)
        if not city or not WorldVisibility or not WorldVisibility.filterCity then
            return nil
        end
        local fc = WorldVisibility.filterCity(playerId, city)
        if not fc or fc.hidden then return nil end
        if fc.visibility == WorldVisibility.HIDDEN then return nil end
        node.plotIndex = _plotIndexFor(node)
        return node
    end

    local plot = _plotAt(node.x, node.y)
    if not plot or not WorldVisibility or not WorldVisibility.filterPlot then
        return nil
    end
    local snap = WorldVisibility.filterPlot(playerId, plot)
    if not snap or snap.hidden or snap.visibility ~= WorldVisibility.VISIBLE then
        return nil
    end
    node.plotIndex = snap.plotIndex or _plotIndexFor(node)
    return node
end

local function _flattenCategory(categoryId, subcats)
    local raw = {}
    for _, sub in ipairs(subcats or {}) do
        for _, item in ipairs(sub.items or {}) do
            for _, inst in ipairs(item.instances or {}) do
                raw[#raw + 1] = {
                    categoryId = categoryId,
                    subcategoryId = sub.subcategoryId,
                    itemId = item.itemId,
                    filterKey = item.filterKey or item.itemId,
                    nodeId = inst.nodeId,
                    x = inst.x or 0,
                    y = inst.y or 0,
                    payload = inst.payload or {},
                    plotIndex = inst.payload and inst.payload.plotIndex or nil,
                }
            end
        end
    end
    return raw
end

local function _instanceSortKey(inst)
    local pi = inst.plotIndex
    if pi == nil and inst.payload then pi = inst.payload.plotIndex end
    return pi or -1, inst.nodeId or ""
end

local function _sortInstances(instances)
    table.sort(instances, function(a, b)
        local pa, na = _instanceSortKey(a)
        local pb, nb = _instanceSortKey(b)
        if pa ~= pb then return pa < pb end
        return na < nb
    end)
end

local function _sortItems(items)
    table.sort(items, function(a, b)
        return (a.itemId or "") < (b.itemId or "")
    end)
    for _, item in ipairs(items) do
        if item.instances then _sortInstances(item.instances) end
    end
end

local function _sortSubcategories(subcategories)
    table.sort(subcategories, function(a, b)
        return (a.subcategoryId or "") < (b.subcategoryId or "")
    end)
    for _, sub in ipairs(subcategories) do
        if sub.items then _sortItems(sub.items) end
    end
end

local function _buildHierarchy(sortedNodes)
    local categories, catMap = {}, {}

    for _, node in ipairs(sortedNodes) do
        local catId = node.categoryId
        if not catMap[catId] then
            catMap[catId] = { categoryId = catId, subcategories = {}, _subMap = {} }
        end
        local cat = catMap[catId]
        local subId = node.subcategoryId
        if not cat._subMap[subId] then
            cat._subMap[subId] = {
                subcategoryId = subId,
                count = 0,
                items = {},
                _itemMap = {},
            }
            cat.subcategories[#cat.subcategories + 1] = cat._subMap[subId]
        end
        local sub = cat._subMap[subId]
        local itemId = node.itemId
        if not sub._itemMap[itemId] then
            sub._itemMap[itemId] = {
                itemId = itemId,
                filterKey = node.filterKey or itemId,
                instances = {},
            }
            sub.items[#sub.items + 1] = sub._itemMap[itemId]
        end
        local item = sub._itemMap[itemId]
        item.instances[#item.instances + 1] = {
            nodeId = node.nodeId,
            x = node.x,
            y = node.y,
            payload = node.payload,
            categoryId = node.categoryId,
            subcategoryId = node.subcategoryId,
            itemId = node.itemId,
            plotIndex = node.plotIndex,
        }
        sub.count = sub.count + 1
    end

    for catId, cat in pairs(catMap) do
        cat._subMap = nil
        _sortSubcategories(cat.subcategories)
        categories[#categories + 1] = cat
    end
    table.sort(categories, function(a, b)
        return (a.categoryId or "") < (b.categoryId or "")
    end)

    return categories
end

local function _collectRawNodes()
    local builders = CivBEMap_Scanner and CivBEMap_Scanner.categoryBuilders
        and CivBEMap_Scanner.categoryBuilders() or {}
    local all = {}
    for _, entry in ipairs(builders) do
        local catId = entry.categoryId
        local subcats = safe(function()
            return entry.build and entry.build() or {}
        end, {})
        for _, node in ipairs(_flattenCategory(catId, subcats)) do
            all[#all + 1] = node
        end
    end
    return all
end

function Ctx.invalidate(epoch)
    _cache = nil
    _cachePlayerId = nil
    if epoch ~= nil then
        _cacheEpoch = epoch
    else
        _cacheEpoch = _cacheEpoch + 1
    end
end

function Ctx.getEpoch()
    return _cacheEpoch
end

function Ctx.fingerprint()
    local ds = Ctx.getDataset()
    if not ds then return "e=" .. tostring(_cacheEpoch) .. "|empty" end
    local parts = { "e=" .. tostring(_cacheEpoch), "n=" .. tostring(#(ds.nodes or {})) }
    for _, catId in ipairs(ds.categoryIds or {}) do
        parts[#parts + 1] = catId
    end
    return table.concat(parts, "|")
end

function Ctx.getDataset()
    local playerId = _activePlayerId()
    if _cache and _cachePlayerId == playerId then
        return _cache
    end

    local raw = _collectRawNodes()
    local visible = {}
    for _, node in ipairs(raw) do
        local kept = _applyFog(playerId, node)
        if kept then
            visible[#visible + 1] = kept
        end
    end

    table.sort(visible, _sortKey)
    local categories = _buildHierarchy(visible)

    _cache = {
        nodes = visible,
        categories = categories,
        categoryIds = (function()
            local ids = {}
            for _, c in ipairs(categories) do
                ids[#ids + 1] = c.categoryId
            end
            return ids
        end)(),
    }
    _cachePlayerId = playerId
    return _cache
end

local function _clampIndex(idx, n)
    if n <= 0 then return 1 end
    if idx < 1 then return 1 end
    if idx > n then return n end
    return idx
end

local function _filterItems(items, filterText)
    local src = items or {}
    if not filterText or filterText == "" then
        local out = {}
        for _, item in ipairs(src) do out[#out + 1] = item end
        _sortItems(out)
        return out
    end
    local f = filterText:lower()
    local out = {}
    for _, item in ipairs(src) do
        local key = (item.filterKey or item.itemId or ""):lower()
        if key:find(f, 1, true) then
            out[#out + 1] = item
        end
    end
    _sortItems(out)
    return out
end

function Ctx.getFilteredView(state)
    state = state or {}
    local dataset = Ctx.getDataset()
    local categories = dataset.categories or {}
    local catCount = #categories

    local catIdx = _clampIndex(state.categoryIndex or 1, math.max(catCount, 1))
    local cat = categories[catIdx]
    local subcats = cat and cat.subcategories or {}
    local subCount = #subcats
    local subIdx = _clampIndex(state.subcategoryIndex or 1, math.max(subCount, 1))
    local sub = subcats[subIdx]

    local items = _filterItems(sub and sub.items or {}, state.filter or "")
    local itemCount = #items
    local itemIdx = _clampIndex(state.itemIndex or 1, math.max(itemCount, 1))
    local item = items[itemIdx]
    local instances = item and item.instances or {}
    local instCount = #instances
    local instIdx = _clampIndex(state.instanceIndex or 1, math.max(instCount, 1))
    local inst = instances[instIdx]

    return {
        dataset = dataset,
        categoryIndex = catIdx,
        subcategoryIndex = subIdx,
        itemIndex = itemIdx,
        instanceIndex = instIdx,
        categoryCount = catCount,
        categoryId = cat and cat.categoryId,
        subcategoryCount = subCount,
        subcategoryId = sub and sub.subcategoryId,
        subcategoryCountItems = sub and sub.count,
        itemCount = itemCount,
        instanceCount = instCount,
        filter = state.filter or "",
        items = items,
        item = item,
        currentNode = inst,
        subcategories = subcats,
    }
end

function Ctx.resolveInstance(nodeId)
    if not nodeId then return nil end
    local dataset = Ctx.getDataset()
    for _, node in ipairs(dataset.nodes or {}) do
        if node.nodeId == nodeId then
            return {
                nodeId = node.nodeId,
                x = node.x,
                y = node.y,
                payload = node.payload,
                categoryId = node.categoryId,
                subcategoryId = node.subcategoryId,
                itemId = node.itemId,
                plotIndex = node.plotIndex,
            }
        end
    end
    return nil
end

function Ctx.getCategoryIds()
    local dataset = Ctx.getDataset()
    return dataset.categoryIds or {}
end

print("CivBEAccess dev: CivBEAccess_ScannerContext loaded.")
