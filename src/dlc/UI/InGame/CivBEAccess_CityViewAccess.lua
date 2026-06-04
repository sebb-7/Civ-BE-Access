-- CivBEAccess_CityViewAccess.lua
-- Accessibility layer for the city view screen.
-- Announces city stats on entry; adds keyboard navigation and 5-panel browsing.
--
-- Key map:
--   Left/Right arrow  — cycle to previous/next city (re-announces summary)
--   Up/Down arrow     — cycle through info panels (1-5)
--   1-5               — jump directly to a panel
--   Slash             — re-announce current panel
--   S                 — enter specialist assignment mode
--
-- Panels:
--   1. Summary  — name, population, HP, defense
--   2. Production — item being built, turns remaining
--   3. Yields   — per-turn: food, production, energy, science, culture, health
--   4. Affinity — Purity / Harmony / Supremacy levels and progress
--   5. Growth   — turns to next citizen, citizen focus, trade routes
--
-- Loaded by CityView.lua via be_injector.py (injected after all Firaxis functions).

if CivBEAccess_CityViewAccess then return end
CivBEAccess_CityViewAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_PluralRules")
include("CivBEAccess_Shared")
include("CivBEAccess_WorldMapAnnounce")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_ScreenBase")
TRACE_LOAD("CityView")

-- Locale-aware singular/plural helper using PluralRules.
local function _nTurns(n)
    return tostring(n) .. " " .. (PluralRules.select(n) == "one" and "turn" or "turns")
end

-- ── Panel system ──────────────────────────────────────────────────────────────
local PANEL_COUNT = 5

-- ── Specialist navigation ──────────────────────────────────────────────────────
-- When focused on a specialist view, Up/Down cycle through specialist slots.
local _specialistMode = false   -- true when in specialist cycling mode
local _currentBuildingID = nil  -- building ID being examined
local _currentSlotIndex = 1     -- current specialist slot (1-based)

local PANEL_NAMES = {
    [1] = "Summary",
    [2] = "Production",
    [3] = "Yields",
    [4] = "Affinity",
    [5] = "Growth",
}

-- ── Specialist helpers ────────────────────────────────────────────────────────

local function _getSpecialistYields(city, specialistType)
    if not city or not specialistType then return {} end
    local ok, msg = pcall(function()
        local parts = {}
        local yieldDefs = {
            { key = "YIELD_FOOD",       idx = 0, label = "food" },
            { key = "YIELD_PRODUCTION", idx = 1, label = "production" },
            { key = "YIELD_ENERGY",     idx = 2, label = "energy" },
            { key = "YIELD_SCIENCE",    idx = 3, label = "science" },
            { key = "YIELD_CULTURE",    idx = 4, label = "culture" },
        }
        for _, y in ipairs(yieldDefs) do
            local yType = YieldTypes and YieldTypes[y.key]
            local v = nil
            if yType ~= nil then
                local okY, vv = pcall(function() return city:GetSpecialistYield(specialistType, yType) end)
                if okY and vv and vv > 0 then v = math.floor(vv) end
            end
            if v and v > 0 then
                table.insert(parts, tostring(v) .. " " .. y.label)
            end
        end
        return parts
    end)
    return (ok and msg) or {}
end

local function _getSpecialistName(specialistType)
    if not specialistType then return "empty" end
    local ok, name = pcall(function()
        local info = GameInfo.Specialists and GameInfo.Specialists[specialistType]
        if info and info.Description then
            return Locale.ConvertTextKey(info.Description)
        end
        return specialistType
    end)
    return (ok and name) or specialistType
end

local function _buildSpecialistSlotAnnouncement(city, buildingID, slotIndex)
    if not city then return "No city selected." end
    local ok, msg = pcall(function()
        local numSlots = city:GetNumSpecialistsAllowedByBuilding(buildingID)
        if not numSlots or numSlots < 1 then return "No specialist slots." end

        local specialist = city:GetSpecialistInSlot(buildingID, slotIndex)
        local specialistName = _getSpecialistName(specialist)

        local parts = {"Slot " .. tostring(slotIndex) .. " of " .. tostring(numSlots)}
        table.insert(parts, specialistName)

        if specialist then
            local yields = _getSpecialistYields(city, specialist)
            if #yields > 0 then
                for _, y in ipairs(yields) do
                    table.insert(parts, y)
                end
            else
                table.insert(parts, "no yields")
            end
        end

        return table.concat(parts, ": ")
    end)
    return (ok and msg) or "Specialist slot unavailable."
end

-- ── City stat builders ────────────────────────────────────────────────────────

local function _city()
    local ok, c = pcall(function() return UI.GetHeadSelectedCity() end)
    return ok and c or nil
end

local function _player()
    local ok, p = pcall(function() return Players[Game.GetActivePlayer()] end)
    return ok and p or nil
end

local function _loc(key, ...)
    if not key or key == "" then return "" end
    local ok, s = pcall(Locale.ConvertTextKey, key, ...)
    return (ok and s) or key
end

-- Panel 1 — Summary
local function _buildSummary(city)
    if not city then return "City screen." end
    local ok, msg = pcall(function()
        local parts = {}

        local nm = (city.GetNameKey and Locale.Lookup(city:GetNameKey()))
                   or (city.GetName and city:GetName())
                   or "City"
        if city.IsCapital and city:IsCapital() then nm = nm .. ", capital" end
        table.insert(parts, nm)

        local pop = city.GetPopulation and city:GetPopulation()
        if pop then table.insert(parts, "population " .. tostring(math.floor(pop))) end

        -- Defense (city HP)
        local maxHp  = city.GetMaxHitPoints and city:GetMaxHitPoints()
        local dmg    = city.GetDamage       and city:GetDamage()
        if maxHp then
            local curHp = maxHp - (dmg or 0)
            if dmg and dmg > 0 then
                table.insert(parts, tostring(curHp) .. " of " .. tostring(maxHp) .. " HP")
            else
                table.insert(parts, "full HP " .. tostring(maxHp))
            end
        end

        -- Health (empire health contribution)
        local health = nil
        if city.GetNetHappiness then
            local okH, h = pcall(function() return city:GetNetHappiness() end)
            if okH and h then health = h end
        end
        if health then
            local label = health >= 0 and ("+" .. tostring(health) .. " health") or (tostring(health) .. " health")
            table.insert(parts, label)
        end

        return table.concat(parts, ". ") .. "."
    end)
    return (ok and msg) or "City summary unavailable."
end

-- Panel 2 — Production
local function _buildProduction(city)
    if not city then return "No city selected." end
    local ok, msg = pcall(function()
        local parts = {}
        local prodKey = city.GetProductionNameKey and city:GetProductionNameKey()
        if prodKey and prodKey ~= "" then
            local prodName = Locale.Lookup(prodKey)
            if prodName and prodName ~= "" then
                table.insert(parts, prodName)
                local turns = city.GetProductionTurnsLeft and city:GetProductionTurnsLeft()
                if turns and turns > 0 and turns < 9999 then
                    table.insert(parts, _nTurns(turns))
                end
                -- Production rate
                local rate = nil
                if city.GetCurrentProductionDifference then
                    local okR, r = pcall(function() return city:GetCurrentProductionDifference(false, true) end)
                    if okR and r then rate = math.floor(r) end
                end
                if rate then table.insert(parts, tostring(rate) .. " production per turn") end
            else
                table.insert(parts, "Nothing queued")
            end
        else
            table.insert(parts, "Nothing queued")
        end
        return table.concat(parts, ". ") .. "."
    end)
    return (ok and msg) or "Production info unavailable."
end

-- Panel 3 — Yields
local function _buildYields(city)
    if not city then return "No city selected." end
    local ok, msg = pcall(function()
        local yieldDefs = {
            { key = "YIELD_FOOD",       idx = 0, label = "food" },
            { key = "YIELD_PRODUCTION", idx = 1, label = "production" },
            { key = "YIELD_ENERGY",     idx = 2, label = "energy" },
            { key = "YIELD_SCIENCE",    idx = 3, label = "science" },
            { key = "YIELD_CULTURE",    idx = 4, label = "culture" },
        }
        local parts = {}
        for _, y in ipairs(yieldDefs) do
            local yType = YieldTypes and YieldTypes[y.key]
            local v = nil
            if yType ~= nil and city.GetYieldRateTimes100 then
                local okY, vv = pcall(function() return city:GetYieldRateTimes100(yType) end)
                if okY and vv then v = math.floor(vv / 100) end
            elseif city.GetYieldRate then
                local okY, vv = pcall(function() return city:GetYieldRate(y.idx) end)
                if okY and vv then v = math.floor(vv) end
            end
            if v then
                table.insert(parts, tostring(v) .. " " .. y.label)
            end
        end
        -- Health per turn
        if city.GetHealthChange then
            local okH, h = pcall(function() return city:GetHealthChange() end)
            if okH and h then
                local hl = h >= 0 and ("+" .. tostring(h)) or tostring(h)
                table.insert(parts, hl .. " health")
            end
        end
        if #parts == 0 then return "No yields available." end
        return table.concat(parts, ". ") .. " per turn."
    end)
    return (ok and msg) or "Yields unavailable."
end

-- Panel 4 — Affinity
local function _buildAffinity()
    local p = _player()
    if not p then return "No player." end
    local ok, msg = pcall(function()
        local parts = {}
        local affinityTypes = {
            { id = "AFFINITY_PURITY",    name = "Purity" },
            { id = "AFFINITY_HARMONY",   name = "Harmony" },
            { id = "AFFINITY_SUPREMACY", name = "Supremacy" },
        }
        for _, aff in ipairs(affinityTypes) do
            local affType = GameInfoTypes and GameInfoTypes[aff.id]
            if affType then
                local okLvl, lvl = pcall(function() return p:GetAffinityLevel(affType) end)
                local okVal, val = pcall(function() return p:GetAffinity(affType) end)
                local level = (okLvl and lvl) or 0
                if level > 0 then
                    local progress = (okVal and val) and (" (" .. tostring(math.floor(val)) .. ")") or ""
                    table.insert(parts, aff.name .. " level " .. tostring(level) .. progress)
                end
            end
        end
        if #parts == 0 then return "No affinity progress yet." end
        return table.concat(parts, ". ") .. "."
    end)
    return (ok and msg) or "Affinity info unavailable."
end

-- Panel 5 — Growth / Citizens
local function _buildGrowth(city)
    if not city then return "No city selected." end
    local ok, msg = pcall(function()
        local parts = {}

        -- Turns until new citizen
        if city.GetFoodTurnsLeft then
            local okT, t = pcall(function() return city:GetFoodTurnsLeft() end)
            if okT and t and t < 9999 then
                table.insert(parts, "new citizen in " .. _nTurns(t))
            end
        end

        -- Population
        local pop = city.GetPopulation and city:GetPopulation()
        if pop then table.insert(parts, tostring(math.floor(pop)) .. " citizens") end

        -- Trade routes
        if city.GetNumTradeRoutesFromCity then
            local okTR, tr = pcall(function() return city:GetNumTradeRoutesFromCity() end)
            if okTR and tr and tr > 0 then
                table.insert(parts, tostring(tr) .. (tr == 1 and " trade route" or " trade routes"))
            end
        end

        if #parts == 0 then return "Growth info unavailable." end
        return table.concat(parts, ". ") .. "."
    end)
    return (ok and msg) or "Growth info unavailable."
end

-- ── Pure-format panel text (no Speech call) ───────────────────────────────────
-- Returns the announcement string for the given panel index (1-5).
-- Used by formatFocused so the base can assemble and speak the intro in one call.
local function _formatPanelText(panelIdx)
    local c = _city()
    local heading = "Panel " .. tostring(panelIdx) .. " of " .. tostring(PANEL_COUNT) .. ": " .. (PANEL_NAMES[panelIdx] or "Unknown") .. ". "
    local body = ""
    if panelIdx == 1 then
        body = _buildSummary(c)
    elseif panelIdx == 2 then
        body = _buildProduction(c)
    elseif panelIdx == 3 then
        body = _buildYields(c)
    elseif panelIdx == 4 then
        body = _buildAffinity()
    elseif panelIdx == 5 then
        body = _buildGrowth(c)
    end
    return heading .. body
end

-- ── Specialist mode functions ──────────────────────────────────────────────────

local function _moveSpecialistUp(city, buildingID)
    if not city then return false end
    local numSlots = city:GetNumSpecialistsAllowedByBuilding(buildingID)
    if not numSlots or numSlots < 1 then return false end

    if _currentSlotIndex > 1 then
        _currentSlotIndex = _currentSlotIndex - 1
    else
        _currentSlotIndex = numSlots  -- wrap to last slot
    end

    local ann = _buildSpecialistSlotAnnouncement(city, buildingID, _currentSlotIndex)
    Speech.announce("overlay_event", { overlayId = "city_view_access", eventId = "dynamic", payload = { expr = ann } })
    return true
end

local function _moveSpecialistDown(city, buildingID)
    if not city then return false end
    local numSlots = city:GetNumSpecialistsAllowedByBuilding(buildingID)
    if not numSlots or numSlots < 1 then return false end

    if _currentSlotIndex < numSlots then
        _currentSlotIndex = _currentSlotIndex + 1
    else
        _currentSlotIndex = 1  -- wrap to first slot
    end

    local ann = _buildSpecialistSlotAnnouncement(city, buildingID, _currentSlotIndex)
    Speech.announce("overlay_event", { overlayId = "city_view_access", eventId = "dynamic", payload = { expr = ann } })
    return true
end

local function _enterSpecialistMode(city, buildingID)
    if not city then return false end
    local numSlots = city:GetNumSpecialistsAllowedByBuilding(buildingID)
    if not numSlots or numSlots < 1 then
        Speech.announce("overlay_event", { overlayId = "city_view_access", eventId = "no_specialist_slots_in_this_building" })
        return true
    end

    _specialistMode = true
    _currentBuildingID = buildingID
    _currentSlotIndex = 1

    local ann = _buildSpecialistSlotAnnouncement(city, buildingID, _currentSlotIndex)
    Speech.announce("overlay_event", { overlayId = "city_view_access", eventId = "specialist_assignment_mode" })
    return true
end

local function _exitSpecialistMode()
    _specialistMode = false
    _currentBuildingID = nil
    _currentSlotIndex = 1
    Speech.announce("overlay_event", { overlayId = "city_view_access", eventId = "exited_specialist_mode" })
end

-- ── Screen base instance ───────────────────────────────────────────────────────

-- Forward declaration so engineClose can reference _screen.
local _screen

_screen = Screen.new({
    name             = "CityView",
    titleText        = "City view",
    capturesAllInput = true,
    afterHideKey     = "city",

    -- Escape semantics (two-level):
    --   In specialist mode  → exit sub-mode, speak current panel; city stays open.
    --   In panel mode       → fire SerialEventExitCityScreen to close city screen.
    engineClose = function()
        if _specialistMode then
            _exitSpecialistMode()
            -- Speak the panel we landed on so the user knows where they are.
            _screen:speakFocused()
            return  -- city screen stays open
        end
        pcall(function() Events.SerialEventExitCityScreen() end)
    end,

    buildItems = function(self)
        _specialistMode    = false
        _currentBuildingID = nil
        _currentSlotIndex  = 1
        CivBEAccess_Shared.set("acc_city_screen_visible", true)
        return PANEL_COUNT  -- five fixed panels
    end,

    -- Returns the text for the currently focused thing.
    -- In panel mode: formatted panel text (heading + body).
    -- In specialist mode: specialist slot announcement.
    formatFocused = function(self)
        if _specialistMode then
            local c = _city()
            if c then
                return _buildSpecialistSlotAnnouncement(c, _currentBuildingID, _currentSlotIndex)
            end
            return "No city selected."
        end
        return _formatPanelText(self:focus())
    end,

    -- Up/Down: specialist cycling when in sub-mode; panel cycling otherwise.
    -- NOTE: the base has already called setFocus(focus - 1) before dispatching
    -- onUp. In specialist mode we undo that move and handle specialist navigation
    -- instead so focus stays pinned to the panel we were on.
    onUp = function(self)
        if _specialistMode then
            -- Undo the base's setFocus decrement — panel focus must not change.
            self:setFocus(self:focus() + 1)
            local c = _city()
            if c then _moveSpecialistUp(c, _currentBuildingID) end
            return
        end
        -- Panel mode: base already moved focus; just speak.
        self:speakFocused()
    end,

    onDown = function(self)
        if _specialistMode then
            -- Undo the base's setFocus increment.
            self:setFocus(self:focus() - 1)
            local c = _city()
            if c then _moveSpecialistDown(c, _currentBuildingID) end
            return
        end
        self:speakFocused()
    end,

    onLeft = function(self)
        _specialistMode = false
        self:setFocus(1)  -- reset to Summary panel on city change
        pcall(function() Game.DoControl(GameInfoTypes.CONTROL_PREVCITY) end)
        -- Don't speak here: SerialEventEnterCityScreen re-fires and our listener
        -- rebuilds and re-announces the panel for the new city.
    end,

    onRight = function(self)
        _specialistMode = false
        self:setFocus(1)
        pcall(function() Game.DoControl(GameInfoTypes.CONTROL_NEXTCITY) end)
    end,

    onExtraKey = function(self, nk, ctrl, shift, alt)
        -- Number keys 1-5 (keyboard row and numpad): jump to panel, exit specialist mode.
        local numKey = nil
        if nk >= 49 and nk <= 53  then numKey = nk - 48 end
        if nk >= 97 and nk <= 101 then numKey = nk - 96 end
        if numKey and numKey >= 1 and numKey <= PANEL_COUNT then
            _specialistMode = false
            self:setFocus(numKey)
            self:speakFocused()
            return true
        end

        -- S key: enter specialist mode for building 1.
        if Keys and nk == Keys.S then
            local c = _city()
            if c then
                _enterSpecialistMode(c, 1)
                return true
            end
        end

        return false
    end,

    onTeardown = function(self)
        CivBEAccess_Shared.set("acc_city_screen_visible", false)
        _specialistMode    = false
        _currentBuildingID = nil
        _currentSlotIndex  = 1
    end,
})

-- ── Hook city screen entry and exit via events ───────────────────────────────
-- NOTE: CityView.lua registers the original OnEnterCityScreen via
--   Events.SerialEventEnterCityScreen.Add(OnEnterCityScreen)
-- The .Add call captures the function reference directly, not the global name.
-- Reassigning the OnEnterCityScreen global does NOT intercept the event.
-- We must add our own listener so both the original and ours fire.

local function _onEnterCityScreen()
    HandlerStack.install()
    if HandlerStack.active_name() == "CityView" then
        -- Re-entry: the player cycled to a different city via Left/Right.
        -- Rebuild items (resets specialist state, marks visible) and re-announce
        -- the current panel for the new city.
        _screen:rebuild()
        _screen:speakFocused()
        return
    end
    _screen:open()
end

pcall(function()
    Events.SerialEventEnterCityScreen.Add(_onEnterCityScreen)
end)

pcall(function()
    Events.SerialEventExitCityScreen.Add(function()
        -- _screen:close() is idempotent (guarded by _pushed flag),
        -- so firing after engineClose already called it is safe.
        if HandlerStack.active_name() == "CityView" then
            _screen:close()
        end
    end)
end)

print("ACCESSIBILITY: CityViewAccess loaded.")
