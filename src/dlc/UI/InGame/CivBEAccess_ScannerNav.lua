-- CivBEAccess_ScannerNav.lua
-- Map scanner state machine only. Data via ScannerContext; Speech owns all language.
if CivBEAccess_ScannerNav then return end
CivBEAccess_ScannerNav = true
ScannerNav = {}

local Nav = ScannerNav

include("CivBEAccess_Shared")
include("CivBEAccess_ScannerContext")
include("CivBEAccess_Speech")
include("CivBEAccess_TypeAheadSearch")

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

local function cursorXY()
    if not MapCursor or not MapCursor.softCursorXY then return 0, 0 end
    local ox, oy = MapCursor.softCursorXY()
    if ox == nil or oy == nil then return 0, 0 end
    return ox, oy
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

Nav.state = {
    categoryIndex = 1,
    subcategoryIndex = 1,
    itemIndex = 1,
    instanceIndex = 1,
    filter = "",
    _preJumpX = nil,
    _preJumpY = nil,
}

local function _state() return Nav.state end

function Nav.getCurrentView()
    if ScannerContext and ScannerContext.getFilteredView then
        return ScannerContext.getFilteredView(Nav.state)
    end
    return nil
end

local function _rebuild()
    if ScannerContext and ScannerContext.invalidate then
        ScannerContext.invalidate()
    end
    _state().subcategoryIndex = 1
    _state().itemIndex = 1
    _state().instanceIndex = 1
    _state().filter = ""
end

function Nav.getState()
    local view = Nav.getCurrentView() or {}
    if view.categoryIndex then _state().categoryIndex = view.categoryIndex end
    if view.subcategoryIndex then _state().subcategoryIndex = view.subcategoryIndex end
    if view.itemIndex then _state().itemIndex = view.itemIndex end
    if view.instanceIndex then _state().instanceIndex = view.instanceIndex end
    return {
        categoryIndex = view.categoryIndex or _state().categoryIndex,
        categoryCount = view.categoryCount or 0,
        categoryId = view.categoryId,
        subcategoryIndex = view.subcategoryIndex or _state().subcategoryIndex,
        subcategoryCount = view.subcategoryCount or 0,
        subcategoryId = view.subcategoryId,
        subcategoryCountItems = view.subcategoryCountItems,
        itemIndex = view.itemIndex or _state().itemIndex,
        itemCount = view.itemCount or 0,
        instanceIndex = view.instanceIndex or _state().instanceIndex,
        instanceCount = view.instanceCount or 0,
        filter = _state().filter,
        searchMode = Nav.isSearchMode(),
        searchBuffer = Nav.getSearchBuffer(),
        currentNode = view.currentNode,
    }
end

function Nav.emit(event)
    if not event then return end
    if event.selection == nil then
        event.selection = Nav.getState()
    end
    if event.node and ScannerContext and ScannerContext.resolveInstance then
        local resolved = ScannerContext.resolveInstance(event.node.nodeId)
        if resolved then event.node = resolved end
    end
    if not Speech or not Speech.announce then return end
    local kind = event.kind or "scanner_nav"
    local opts = {}
    if event.interrupt == true then
        opts.interrupt = true
    else
        opts.queued = true
    end
    Speech.announce(kind, event, opts)
end

local function _emitNav(action, extra)
    extra = extra or {}
    extra.kind = "scanner_nav"
    extra.action = action
    Nav.emit(extra)
end

local _searchMode = false
local _searchBuf = ""
local _taSearch = nil

function Nav.isSearchMode() return _searchMode end

function Nav.getSearchBuffer() return _searchBuf end

function Nav.onActivate()
    _rebuild()
end

function Nav.init()
    Nav.onActivate()
end

function Nav.announcePosition()
    _emitNav("announce_position", { interrupt = true })
end

function Nav.searchStart()
    _searchMode = true
    _searchBuf = ""
    _taSearch = TypeAheadSearch and TypeAheadSearch.new() or nil
    Nav.emit({ kind = "scanner_search", level = "start" })
end

function Nav.searchChar(ch)
    if not ch or ch == "" then return end
    _searchBuf = _searchBuf .. ch
    if _taSearch then _taSearch:addChar(ch) end
    Nav.emit({ kind = "scanner_search", level = "buffer", buffer = _searchBuf })
end

function Nav.searchBackspace()
    if #_searchBuf > 0 then
        _searchBuf = _searchBuf:sub(1, -2)
        if _taSearch then _taSearch:removeChar() end
        Nav.emit({
            kind = "scanner_search",
            level = "buffer",
            buffer = _searchBuf,
            empty = _searchBuf == "",
        })
    end
end

function Nav.searchApply()
    _searchMode = false
    _state().filter = _searchBuf
    _state().itemIndex = 1
    _state().instanceIndex = 1

    local searchState = {
        categoryIndex = _state().categoryIndex,
        subcategoryIndex = _state().subcategoryIndex,
        itemIndex = _state().itemIndex,
        instanceIndex = _state().instanceIndex,
        filter = "",
    }
    local unfiltered = ScannerContext and ScannerContext.getFilteredView(searchState)
    local allItems = (unfiltered and unfiltered.items) or {}

    if _taSearch and _searchBuf ~= "" then
        local firstMatch = nil
        safe(function()
            _taSearch:search(
                #allItems,
                function(i)
                    local item = allItems[i]
                    return item and (item.filterKey or item.itemId) or nil
                end,
                function(i)
                    if firstMatch == nil then firstMatch = i end
                    _state().itemIndex = i
                end
            )
        end)
        local total = _taSearch and _taSearch:resultCount() or 0
        if total > 0 and firstMatch then
            _state().instanceIndex = 1
            Nav.emit({
                kind = "scanner_search",
                level = "applied",
                buffer = _searchBuf,
                resultCount = total,
            })
            _emitNav("cycle_item")
            _taSearch = nil
            return
        end
        _taSearch = nil
    end

    view = Nav.getCurrentView()
    local items = view and view.items or {}
    Nav.emit({
        kind = "scanner_search",
        level = "applied",
        buffer = _searchBuf,
        resultCount = #items,
    })
    if #items > 0 then _emitNav("cycle_item") end
end

function Nav.searchCancel()
    _searchMode = false
    _searchBuf = ""
    _taSearch = nil
    Nav.emit({ kind = "scanner_search", level = "cancelled" })
end

function Nav.cycleCategory(delta)
    local view = Nav.getCurrentView()
    local n = (view and view.categoryCount) or 0
    if n <= 0 then
        _rebuild()
        _emitNav("cycle_category", { direction = delta })
        return
    end
    _state().categoryIndex = _state().categoryIndex + delta
    if _state().categoryIndex > n then _state().categoryIndex = 1 end
    if _state().categoryIndex < 1 then _state().categoryIndex = n end
    _rebuild()
    _emitNav("cycle_category", { direction = delta })
end

function Nav.cycleSubcategory(delta)
    local view = Nav.getCurrentView()
    local n = (view and view.subcategoryCount) or 0
    if n <= 0 then
        _rebuild()
        view = Nav.getCurrentView()
        n = (view and view.subcategoryCount) or 0
        if n <= 0 then
            _emitNav("cycle_subcategory", { direction = delta, empty = true })
            return
        end
    end
    _state().subcategoryIndex = _state().subcategoryIndex + delta
    if _state().subcategoryIndex > n then _state().subcategoryIndex = 1 end
    if _state().subcategoryIndex < 1 then _state().subcategoryIndex = n end
    _state().itemIndex = 1
    _state().instanceIndex = 1
    _emitNav("cycle_subcategory", { direction = delta })
end

function Nav.cycleItem(delta)
    local view = Nav.getCurrentView()
    local items = view and view.items or {}
    if #items == 0 then
        _emitNav("cycle_item", { direction = delta, empty = true })
        return
    end
    _state().itemIndex = _state().itemIndex + delta
    if _state().itemIndex > #items then _state().itemIndex = 1 end
    if _state().itemIndex < 1 then _state().itemIndex = #items end
    _state().instanceIndex = 1
    _emitNav("cycle_item", { direction = delta })
end

function Nav.cycleInstance(delta)
    local view = Nav.getCurrentView()
    local instCount = view and view.instanceCount or 0
    if instCount == 0 then
        _emitNav("cycle_instance", { direction = delta, empty = true })
        return
    end
    _state().instanceIndex = _state().instanceIndex + delta
    if _state().instanceIndex > instCount then _state().instanceIndex = 1 end
    if _state().instanceIndex < 1 then _state().instanceIndex = instCount end
    _emitNav("cycle_instance", { direction = delta })
end

function Nav.jump()
    local view = Nav.getCurrentView()
    local inst = view and view.currentNode
    if not inst then
        Nav.emit({ kind = "scanner_jump", level = "nothing" })
        return
    end
    if ScannerContext and ScannerContext.resolveInstance then
        inst = ScannerContext.resolveInstance(inst.nodeId) or inst
    end
    local cx, cy = cursorXY()
    _state()._preJumpX = cx
    _state()._preJumpY = cy
    if MapCursor and MapCursor.softCursorJumpTo then
        local moved = safe(function()
            return MapCursor.softCursorJumpTo(inst.x, inst.y)
        end, false)
        if moved then
            Nav.emit({ kind = "scanner_jump", level = "ok", node = inst })
            return
        end
    end
    safe(function()
        UI.LookAt(Map.GetPlot(inst.x, inst.y), 0)
    end)
    Nav.emit({ kind = "scanner_jump", level = "at", node = inst })
end

function Nav.distance()
    local view = Nav.getCurrentView()
    local inst = view and view.currentNode
    if not inst then
        Nav.emit({ kind = "scanner_distance", level = "nothing" })
        return
    end
    if ScannerContext and ScannerContext.resolveInstance then
        inst = ScannerContext.resolveInstance(inst.nodeId) or inst
    end
    local cx, cy = cursorXY()
    Nav.emit({
        kind = "scanner_distance",
        node = inst,
        fromX = cx,
        fromY = cy,
        toX = inst.x,
        toY = inst.y,
        tiles = hexDist(cx, cy, inst.x, inst.y),
        directionId = hexDirection(cx, cy, inst.x, inst.y),
    })
end

function Nav.returnCursor()
    if _state()._preJumpX == nil or _state()._preJumpY == nil then
        Nav.emit({ kind = "scanner_return", level = "none" })
        return
    end
    local px, py = _state()._preJumpX, _state()._preJumpY
    safe(function()
        if MapCursor and MapCursor.softCursorJumpTo then
            MapCursor.softCursorJumpTo(px, py)
        end
    end)
    Nav.emit({ kind = "scanner_return", level = "ok", x = px, y = py })
    _state()._preJumpX = nil
    _state()._preJumpY = nil
end

function Nav.tryConsumeBackspace()
    if _state()._preJumpX == nil then return false end
    Nav.returnCursor()
    return true
end

print("CivBEAccess dev: ScannerNav loaded.")
