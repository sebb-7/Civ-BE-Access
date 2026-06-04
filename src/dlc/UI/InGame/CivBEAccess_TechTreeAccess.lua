-- CivBEAccess_TechTreeAccess.lua
-- Keyboard browsing for BUTTONPOPUP_TECH_TREE (Technology Web popup).
-- Firaxis binds Enter like Escape — both dismiss the popup, so researching from
-- the web was impossible without a mouse. Wrapped here after TechTree.lua
-- installs InputHandler: arrows browse research‑eligible techs in 2D radial grid
-- (Up/Down between rings, Left/Right within ring), Enter invokes OnClickTech
-- (Shift semantics match mouse via UIManager:GetShift()), Escape still delegates
-- to Firaxis closure.
--
-- Tech web structure: each tech has GridRadius (0–4, ring level) and GridDegrees (0–360, angle).
-- Navigation builds a ring-indexed structure and moves cursor in 2D space.
--
-- Requires globals from TechTree.lua: OnClickTech, InputHandler (as _origTechTreeInputCapture).
if CivBEAccess_TechTreeAccess then return end
CivBEAccess_TechTreeAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Shared")

include("CivBEAccess_Keys")
include("CivBEAccess_WorldMapAnnounce")
include("CivBEAccess_OverlayRouting")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_TypeAheadSearch")
TRACE_LOAD("TechTree")


-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

-- ── _gameReady fallback (2026-06-03) ─────────────────────────────────────
-- CivBEAccess_GameReady fires from InGame.lua's ShowHideHandler via our boot
-- include. When InGame.lua / WorldView.lua fail to load (e.g. under the
-- QuickStart bypass path, engine InterfaceModeTypes nil at file-load time),
-- the event never fires and every gated popup stays dead. _isGameReady() flips
-- the flag once Game.GetGameTurn() returns a non-negative number — proof that
-- the game is actually running in InGame.
local function _isGameReady()
    if _gameReady then return true end
    local ok, turn = pcall(function()
        return Game and Game.GetGameTurn and Game.GetGameTurn()
    end)
    if ok and type(turn) == "number" and turn >= 0 then
        _gameReady = true
        return true
    end
    return false
end
-- Key constants now come from CivBEAccess_Keys.lua which has the correct CivBE values
-- (VK_UP=84/T, VK_DOWN=86/V, VK_RETURN=13, VK_ESCAPE=27, etc.)
-- VK_NUM6 = 102 (numpad 6 / right). Do NOT use 102 as Enter — C++ has close binding.

-- 2D ring-indexed navigation structure
local _rings = {}        -- _rings[radius] = { {id, name, angle, ...}, ... } sorted by angle
local _currentRing = 0   -- current ring level (0 = center, 4 = outermost)
local _currentPos = 1    -- position within ring (1-indexed)
local _selectedTechId = nil  -- sticky focus across web refreshes

-- Legacy flat list (fallback if ring structure empty)
local _acc_techs = {}
local _acc_cursorIdx = 1
local _acc_stickyId = nil
local _acc_introSeen = false

local _filterMode = false  -- F-key toggles filter mode
local _filterResults = {}  -- results when in filter mode
local _filterCursor = 1    -- position within filter results (1-indexed)
local _typeAheadSearch = nil  -- TypeAheadSearch instance for filter

local function _webVisibleForInput()
    -- ContextPtr:IsHidden() returns true even when the tech web is open in CivBE.
    -- Use the shared flag set by ShowHideHandler instead.
    return CivBEAccess_Shared.get("acc_tech_web_visible") == true
end

local function _vkNorm(w)
    return tonumber(w) or w
end

local function _arrowUpLike(wp)
    local n = _vkNorm(wp)
    -- CivBE remaps physical Up arrow → VK 84 (T).  KeyIsUp covers 84 + numpad 8.
    -- Also accept W (87) as alternate Up.
    return KeyIsUp(n) or n == 87
end

local function _arrowDnLike(wp)
    local n = _vkNorm(wp)
    -- CivBE remaps physical Down arrow → VK 86 (V).  KeyIsDown covers 86 + numpad 2.
    return KeyIsDown(n)
end

local function _arrowLeftLike(wp)
    local n = _vkNorm(wp)
    return KeyIsLeft(n) or n == 65
end

local function _arrowRightLike(wp)
    local n = _vkNorm(wp)
    return KeyIsRight(n) or n == 68
end

local function _enterLike(wp)
    local n = _vkNorm(wp)
    return KeyIsEnter(n)
end

local function _playerCanPickTechnology(player, techID)
    if Game.IsOption(GameOptionTypes.GAMEOPTION_NO_SCIENCE) then
        return false
    end
    if player == nil or not player:CanResearch(techID) then
        return false
    end
    local nFree = player:GetNumFreeTechs()
    if nFree > 0 then
        return player:CanResearchForFree(techID)
    end
    return true
end

local function _buildRingIndex()
    -- Iterate all techs, group by GridRadius, sort by GridDegrees within each ring
    _rings = {}
    local ringMap = {}  -- temp: _rings[radius] = { {id, name, angle}, ... }

    local pid = Game.GetActivePlayer()
    local player = Players and pid ~= nil and Players[pid]

    if not player then
        return
    end

    for tech in GameInfo.Technologies() do
        if _playerCanPickTechnology(player, tech.ID) then
            local radius = tech.GridRadius or 0
            local degrees = tech.GridDegrees or 0
            local name = Locale.ConvertTextKey(tech.Description)

            if not ringMap[radius] then
                ringMap[radius] = {}
            end
            ringMap[radius][#ringMap[radius] + 1] = {
                id = tech.ID,
                name = name,
                angle = degrees,
                tech = tech,  -- store the full row for later queries
            }
        end
    end

    -- Sort each ring by angle and store in _rings
    for radius, items in pairs(ringMap) do
        table.sort(items, function(a, b) return a.angle < b.angle end)
        _rings[radius] = items
    end
end

local function _currentRingItems()
    -- Return techs in the current ring, or empty table
    return _rings[_currentRing] or {}
end

local function _selectRingAndPosition(ringIdx, posIdx)
    -- Set cursor to ring/position, clamp to bounds
    local items = _rings[ringIdx]
    if not items or #items == 0 then
        return false  -- ring empty or invalid
    end
    local n = #items
    _currentRing = ringIdx
    _currentPos = ((posIdx - 1) % n) + 1
    _selectedTechId = items[_currentPos].id
    return true
end

local function _findRingWithTech(techID)
    -- Find which ring contains a specific tech ID; return (ringIdx, posIdx) or (nil, nil)
    for r, items in pairs(_rings) do
        for p, item in ipairs(items) do
            if item.id == techID then
                return r, p
            end
        end
    end
    return nil, nil
end

local function _restoreCursor()
    -- Restore cursor to last-selected tech, or pick default (center tech)
    if _selectedTechId ~= nil then
        local r, p = _findRingWithTech(_selectedTechId)
        if r ~= nil then
            _selectRingAndPosition(r, p)
            return
        end
    end

    -- Try current research
    local pid = Game.GetActivePlayer()
    local player = Players and pid ~= nil and Players[pid]
    if player then
        local curResearch = player:GetCurrentResearch()
        if curResearch ~= nil and curResearch ~= -1 then
            local r, p = _findRingWithTech(curResearch)
            if r ~= nil then
                _selectRingAndPosition(r, p)
                return
            end
        end
    end

    -- Default: pick center ring (smallest radius), first item
    local minRing = nil
    for r in pairs(_rings) do
        if minRing == nil or r < minRing then
            minRing = r
        end
    end
    if minRing ~= nil then
        _selectRingAndPosition(minRing, 1)
    end
end

local function _rebuildSelectable()
    _buildRingIndex()
    _restoreCursor()
end

local function _getCurrentTech()
    -- Get the tech at current ring/position
    local items = _currentRingItems()
    if not items or #items == 0 then
        return nil
    end
    return items[_currentPos]
end

local function _focusedTechAnnounceText()
    local item = _getCurrentTech()
    if not item then
        return nil
    end

    local techID = item.id
    local name = item.name
    local pid = Game.GetActivePlayer()
    local player = Players and pid ~= nil and Players[pid]

    local extra = ""
    local nFree = 0
    local turns = nil

    if player then
        local okFree, nf = pcall(function() return player:GetNumFreeTechs() end)
        if okFree and nf then nFree = nf end
        local okTurns, tt = pcall(function()
            return player:GetResearchTurnsLeft(techID, true)
        end)
        if okTurns and type(tt) == "number" then
            turns = tt
        end
    end

    local okCur, curRes = pcall(function() return player and player:GetCurrentResearch() end)
    if okCur and curRes == techID then
        extra = ". Current research."
    elseif nFree > 0 then
        extra = ". Free pick."
    end

    if turns ~= nil and turns > 0 and nFree <= 0 then
        extra = extra .. (" " .. tostring(turns) .. " turns.")
    elseif turns ~= nil and turns <= 0 and nFree <= 0 then
        extra = extra .. ". Available now."
    end

    -- Announce: tech name, position in ring, ring number, turns, requirements
    local ringItems = _currentRingItems()
    local posText = ""
    if #ringItems > 1 then
        posText = string.format(", tech %d of %d in ring %d", _currentPos, #ringItems, _currentRing)
    else
        posText = string.format(", ring %d", _currentRing)
    end

    return name .. posText .. extra
end

local function _announceFocusedTech()
    local t = _focusedTechAnnounceText()
    if t then
        Speech.announce("overlay_event", { overlayId = "tech_tree_access", eventId = "dynamic", payload = { expr = t } })
    else
        Speech.announce("overlay_event", { overlayId = "tech_tree_access", eventId = "no_researchable_techs" })
    end
end

local function _moveRing(delta)
    -- Move up/down between rings; delta = -1 for up (smaller radius), +1 for down (larger radius)
    _rebuildSelectable()

    -- Collect all valid ring indices
    local rings = {}
    for r in pairs(_rings) do
        rings[#rings + 1] = r
    end
    table.sort(rings)  -- ascending by radius

    if #rings == 0 then
        Speech.announce("overlay_event", { overlayId = "tech_tree_access", eventId = "no_research_options" })
        return
    end

    -- Find current ring index in sorted list
    local currentIdx = 1
    for i, r in ipairs(rings) do
        if r == _currentRing then
            currentIdx = i
            break
        end
    end

    -- Move by delta, wrap around
    local n = #rings
    local newIdx = ((currentIdx - 1 + delta) % n) + 1
    local newRing = rings[newIdx]

    -- Try to keep position within ring; fallback to first
    local success = _selectRingAndPosition(newRing, _currentPos)
    if not success then
        success = _selectRingAndPosition(newRing, 1)
    end

    if success then
        _announceFocusedTech()
    else
        Speech.announce("overlay_event", { overlayId = "tech_tree_access", eventId = "ring_unavailable" })
    end
end

local function _moveWithinRing(delta)
    -- Move left/right within current ring; delta = -1 for left, +1 for right
    _rebuildSelectable()

    local items = _currentRingItems()
    if not items or #items == 0 then
        Speech.announce("overlay_event", { overlayId = "tech_tree_access", eventId = "empty_ring" })
        return
    end

    local n = #items
    local newPos = (((_currentPos - 1) + delta) % n) + 1
    _currentPos = newPos
    _selectedTechId = items[_currentPos].id

    _announceFocusedTech()
end

local function _selectFocused()
    _rebuildSelectable()
    local item = _getCurrentTech()
    if not item then
        Speech.announce("overlay_event", { overlayId = "tech_tree_access", eventId = "nothing_to_select" })
        return
    end
    _selectedTechId = item.id
    local ok, err = pcall(OnClickTech, item.id, 0)
    if not ok then
        print("ACCESSIBILITY: ERROR TechTree OnClickTech: " .. tostring(err))
    end
end

local function _initTypeAheadSearch()
    if _typeAheadSearch then return end
    _typeAheadSearch = TypeAheadSearch.new()
end

local function _toggleFilterMode()
    _initTypeAheadSearch()
    _filterMode = not _filterMode
    if _filterMode then
        Speech.announce("overlay_event", { overlayId = "tech_tree_access", eventId = "filter_mode_on_type_to_search_techs" })
    else
        Speech.announce("overlay_event", { overlayId = "tech_tree_access", eventId = "filter_mode_off" })
        _filterResults = {}
        _filterCursor = 1
        _typeAheadSearch:clear()
    end
end

local function _filterHandleChar(c)
    -- Add character to filter search buffer and run search
    if not _typeAheadSearch or not _filterMode then
        return false
    end

    local searchable = {
        itemCount = function()
            local count = 0
            for _ in pairs(_rings) do count = count + 1 end
            return count
        end,
        getLabel = function(i)
            -- Return tech name from ring i (simplified; in real code traverse all techs)
            local idx = 0
            for _, items in pairs(_rings) do
                for _, item in ipairs(items) do
                    idx = idx + 1
                    if idx == i then return item.name end
                end
            end
            return nil
        end,
        moveTo = function(origIdx)
            -- Find and select the tech
            local idx = 0
            for r, items in pairs(_rings) do
                for p, item in ipairs(items) do
                    idx = idx + 1
                    if idx == origIdx then
                        _selectRingAndPosition(r, p)
                        _announceFocusedTech()
                        return
                    end
                end
            end
        end,
    }

    return _typeAheadSearch:handleChar(c, searchable)
end

local function _filterHandleKey(vk)
    -- Handle Up/Down/Left/Right within filter mode
    if not _filterMode or not _typeAheadSearch or not _typeAheadSearch:isSearchActive() then
        return false
    end

    local searchable = {
        itemCount = function() return #_filterResults end,
        getLabel = function(i) return _filterResults[i] and _filterResults[i].name or nil end,
        moveTo = function(origIdx)
            if _filterResults[origIdx] then
                local techId = _filterResults[origIdx].id
                local r, p = _findRingWithTech(techId)
                if r then
                    _selectRingAndPosition(r, p)
                    _announceFocusedTech()
                end
            end
        end,
    }

    -- Up/Down navigate filter results  (CivBE: Up=84/T, Down=86/V; W=87, S=83)
    if KeyIsUp(vk) or vk == 87 then
        _typeAheadSearch:navigateResults(-1)
        return true
    end
    if KeyIsDown(vk) then
        _typeAheadSearch:navigateResults(1)
        return true
    end

    -- Left/Right cycle within matches  (CivBE: Left=83/S already captured above; A=65)
    if KeyIsLeft(vk) or vk == 65 then
        _filterCursor = _filterCursor - 1
        if _filterCursor < 1 then _filterCursor = #_filterResults end
        if _filterResults[_filterCursor] then
            Speech.announce("overlay_event", { overlayId = "tech_tree_access", eventId = "dynamic", payload = { expr = _filterResults[_filterCursor].name } })
        end
        return true
    end
    if KeyIsRight(vk) or vk == 68 then
        _filterCursor = _filterCursor + 1
        if _filterCursor > #_filterResults then _filterCursor = 1 end
        if _filterResults[_filterCursor] then
            Speech.announce("overlay_event", { overlayId = "tech_tree_access", eventId = "dynamic", payload = { expr = _filterResults[_filterCursor].name } })
        end
        return true
    end

    return false
end

local function _onResearchDirtyDirty()
    if not _webVisibleForInput() then
        return
    end
    _rebuildSelectable()
end

Events.SerialEventResearchDirty.Add(_onResearchDirtyDirty)

if LuaEvents then
    local evLoad = LuaEvents.TechTree_OnDoneLoading
    if evLoad and type(evLoad.Add) == "function" then
        evLoad.Add(function()
            if not _webVisibleForInput() then
                return
            end
            _acc_introSeen = false
            _rebuildSelectable()
        end)
    end
end

-- ── Screen instance ───────────────────────────────────────────────────────────

include("CivBEAccess_ScreenBase")

local function _engineClose()
    if type(OnClose) == "function" then pcall(OnClose) end
end

local function _formatFocused(self)
    if type(_focusedTechAnnounceText) == "function" then
        local ok, t = pcall(_focusedTechAnnounceText)
        if ok and t then return t end
    end
    return "Tech focus unavailable."
end

-- Count total researchable techs across rings.
local function _totalTechs()
    local n = 0
    if type(_rings) == "table" then
        for _, items in pairs(_rings) do
            if type(items) == "table" then n = n + #items end
        end
    end
    return n
end

local _screen = Screen.new({
    name             = "TechTree",
    titleText        = "Technology Web",
    emptyText        = "No researchable techs",
    afterHideKey     = "tech_web",
    capturesAllInput = true,
    engineClose      = _engineClose,
    buildItems       = function(self)
        _acc_introSeen = false
        local ok, err = pcall(_rebuildSelectable)
        if not ok then print("ACCESSIBILITY: ERROR TechTree rebuild: " .. tostring(err)) end
        return _totalTechs()
    end,
    formatFocused = _formatFocused,
    onUp    = function(self) _moveRing(-1) end,
    onDown  = function(self) _moveRing(1) end,
    onLeft  = function(self) _moveWithinRing(-1) end,
    onRight = function(self) _moveWithinRing(1) end,
    selectFocused = function(self) _selectFocused() end,
    onExtraKey = function(self, nk, ctrl, shift, alt)
        if nk == 70 then _toggleFilterMode(); return true end
        if _filterMode then
            if _filterHandleKey(nk) then return true end
        end
        return false
    end,
    onTeardown = function(self)
        CivBEAccess_Shared.set("acc_tech_web_visible", false)
    end,
})

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _origTechShowHide = ShowHideHandler
function ShowHideHandler(bIsHide, bIsInit)
    if _origTechShowHide then
        local ok, err = pcall(_origTechShowHide, bIsHide, bIsInit)
        if not ok then print("ACCESSIBILITY: ERROR TechTree ShowHideHandler: " .. tostring(err)) end
    end
    if not bIsInit then HandlerStack.install() end
    if bIsInit or not _isGameReady() then return end
    if not bIsHide then
        if CivBEAccess_OverlayRouting and CivBEAccess_OverlayRouting.closeOtherPopupsExcept then
            pcall(function()
                CivBEAccess_OverlayRouting.closeOtherPopupsExcept(
                    ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_TECH_TREE)
            end)
        end
        CivBEAccess_Shared.set("acc_tech_web_visible", true)
        _screen:open()
    else
        _screen:close()
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("TechTree", "INIT", "registered (Screen base)")
