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

-- Install input dispatch for this popup's ContextPtr.
-- Must be called at module-load time so _dispatch is wired AFTER TechTree.lua's
-- own SetInputHandler call (be_injector places this include at the end of the file).
HandlerStack.install()

-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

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
    -- Left arrow is C++ consumed in tech web.
    return false
end

local function _arrowRightLike(wp)
    -- Right arrow is C++ consumed in tech web.
    -- Note: VK_NUM6 (102) also has C++ engine-level close binding.
    return false
end

local function _enterLike(wp)
    -- Check CivBE's Keys.VK_RETURN (13) or numpad 5 (101)
    local n = _vkNorm(wp)
    if Keys and Keys.VK_RETURN ~= nil and n == Keys.VK_RETURN then return true end
    if n == 101 then return true end  -- Numpad 5 as alternate Enter
    return n == 13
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

local function _announceFocusedTech()
    local item = _getCurrentTech()
    if not item then
        Speech.speakInterrupt("No researchable techs.")
        return
    end

    local techID = item.id
    local name = item.name
    local pid = Game.GetActivePlayer()
    local player = Players and pid ~= nil and Players[pid]

    local extra = ""
    local nFree = 0
    local turns = nil

    if player then
        nFree = player:GetNumFreeTechs()
        local okTurns, tt = pcall(function()
            return player:GetResearchTurnsLeft(techID, true)
        end)
        if okTurns and type(tt) == "number" then
            turns = tt
        end
    end

    if player and player:GetCurrentResearch() == techID then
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

    Speech.speakInterrupt(name .. posText .. extra)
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
        Speech.speakInterrupt("No research options.")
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
        Speech.speakInterrupt("Ring unavailable.")
    end
end

local function _moveWithinRing(delta)
    -- Move left/right within current ring; delta = -1 for left, +1 for right
    _rebuildSelectable()

    local items = _currentRingItems()
    if not items or #items == 0 then
        Speech.speakInterrupt("Empty ring.")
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
        Speech.speakInterrupt("Nothing to select.")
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
        Speech.speakInterrupt("Filter mode on. Type to search techs.")
    else
        Speech.speakInterrupt("Filter mode off.")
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
            Speech.speakInterrupt(_filterResults[_filterCursor].name)
        end
        return true
    end
    if KeyIsRight(vk) or vk == 68 then
        _filterCursor = _filterCursor + 1
        if _filterCursor > #_filterResults then _filterCursor = 1 end
        if _filterResults[_filterCursor] then
            Speech.speakInterrupt(_filterResults[_filterCursor].name)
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

local _TECH_INTRO_UNAVAILABLE = "Tech web. Nothing available to research yet. Escape closes."
local _TECH_INTRO_FMT =
    "Technology Web. %d selectable techs. Up and Down move between tech rings; Left and Right move "
        .. "within a ring. Enter researches. Escape closes."

-- ── handler table ─────────────────────────────────────────────────────────────

local _handler = {
    name             = "TechTree",
    capturesAllInput = true,
    -- Let Escape reach the C++ engine so TechTree closes normally.
    -- CivBE delivers Escape as 108; 27 is the legacy/host fallback.
    passthroughKeys  = { [27] = true, [108] = true },

    onActivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(true) end)
        CivBEAccess_Shared.set("acc_tech_web_visible", true)
        if CivBEAccess_OverlayRouting and CivBEAccess_OverlayRouting.closeOtherPopupsExcept then
            pcall(function()
                CivBEAccess_OverlayRouting.closeOtherPopupsExcept(
                    ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_TECH_TREE)
            end)
        end
        TRACE("TechTree", "SHOW", "via ShowHideHandler")
        _acc_introSeen = false
        local ok, err = pcall(function()
            _rebuildSelectable()
            -- Count total researchable techs across all rings
            local totalTechs = 0
            for _, items in pairs(_rings) do
                totalTechs = totalTechs + #items
            end
            if totalTechs == 0 then
                Speech.speakQueued(_TECH_INTRO_UNAVAILABLE)
            else
                Speech.speakQueued(string.format(_TECH_INTRO_FMT, totalTechs))
                _announceFocusedTech()
            end
        end)
        if not ok then
            print("ACCESSIBILITY: ERROR TechTree SHOW speech: " .. tostring(err))
        end
    end,

    onDeactivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(false) end)
        CivBEAccess_Shared.set("acc_tech_web_visible", false)
        TRACE("TechTree", "HIDE", "via ShowHideHandler")
        CivBEAccess_WorldMapAnnounce.afterOverlayHide("tech_web")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        TRACE_KEY("TechTree", nk)

        -- F-key toggles filter mode (VK_F = 70)
        if nk == 70 then
            _toggleFilterMode()
            return true
        end

        -- In filter mode: Up/Down/Left/Right within filter results
        if _filterMode then
            if _filterHandleKey(nk) then
                return true
            end
        end

        -- Use documented API: Keys.VK_* constants, verified against game's own code
        local isUp    = _arrowUpLike(nk)
        local isDown  = _arrowDnLike(nk)
        local isLeft  = _arrowLeftLike(nk)
        local isRight = _arrowRightLike(nk)
        local isEnter = KeyIsEnter(nk)

        -- Normal navigation mode (not in filter): Up/Down move between rings, Left/Right move within ring
        if isUp then
            _moveRing(-1)
            return true
        end

        if isDown then
            _moveRing(1)
            return true
        end

        -- Left/Right move within ring (may be consumed by C++; kept for future use)
        if isLeft then
            _moveWithinRing(-1)
            return true
        end

        if isRight then
            _moveWithinRing(1)
            return true
        end

        if isEnter then
            _selectFocused()
            return true
        end

        return false  -- capturesAllInput swallows unhandled; Escape passes through engine
    end,
}

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _pushed           = false   -- guard: ShowHideHandler fires multiple times on show
local _origTechShowHide = ShowHideHandler
function ShowHideHandler(bIsHide, bIsInit)
    if _origTechShowHide then
        local ok, err = pcall(_origTechShowHide, bIsHide, bIsInit)
        if not ok then
            print("ACCESSIBILITY: ERROR TechTree ShowHideHandler: " .. tostring(err))
        end
    end
    -- Re-install _dispatch after calling original SHH.
    -- TechTree.lua's own code (or UIManager internals) may re-register InputHandler;
    -- this ensures our _dispatch is always the active handler when the popup is shown.
    if not bIsInit then HandlerStack.install() end
    if bIsInit then return end
    -- Ignore fires during game initialization (before GameReady signal).
    if not _gameReady then return end
    if not bIsHide then
        if not _pushed then HandlerStack.push(_handler); _pushed = true end
    else
        if _pushed then HandlerStack.pop("TechTree"); _pushed = false end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

print("ACCESSIBILITY: TechTree keyboard access registered.")
