-- CivBEAccess_CovertOpsAccess.lua
-- Accessibility layer for the Covert Operations panel (espionage screen).
--
-- Supports 2 primary modes wired through Screen.new:
--
-- MODE_AGENTS (default, Screen.new top-level)
--   Up / Down        — cycle through agents
--   Enter            — select agent and enter MODE_CITIES
--   Slash            — re-read current agent (base Slash handler)
--   Escape           — close screen (base Escape handler)
--   Announcement:    "(Agent name). Rank: (rank). Status: (alive/dead/traveling). City: (assignment)."
--
-- MODE_CITIES (after agent selection, handled via onUp/onDown/onLeft/onRight/onExtraKey)
--   Up / Down        — cycle through cities
--   Enter            — confirm assignment → return to MODE_AGENTS
--   Left / Right     — toggle black market Buy/Sell
--   Escape           — close screen (base Escape handler)
--   Announcement:    "(City name). City N of M."
--
-- MODE_PROJECTS (National Security Projects, entered via onExtraKey P key)
--   Up / Down        — cycle through projects
--   Enter            — confirm selection → return to MODE_AGENTS
--   Escape           — close screen (base Escape handler)
--   Announcement:    "(Project name). Unlocked: yes/no."
--
-- Loaded by CovertOpsPanel.lua via be_injector.py.

if CivBEAccess_CovertOpsAccess then return end
CivBEAccess_CovertOpsAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_PluralRules")
include("CivBEAccess_Nav")
include("CivBEAccess_Shared")
include("CivBEAccess_WorldMapAnnounce")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_ScreenBase")
TRACE_LOAD("CovertOps")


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
local function _alwaysNav(_) return true end

-- ── Modes ─────────────────────────────────────────────────────────────────────
local MODE_AGENTS    = "agents"
local MODE_CITIES    = "cities"
local MODE_PROJECTS  = "projects"

-- ── State ─────────────────────────────────────────────────────────────────────
local _mode          = MODE_AGENTS
local _agentIdx      = 1
local _cityIdx       = 1
local _projectIdx    = 1
local _selectedAgent = nil
local _blackMarketIdx = 1
local _isBuying      = true
local _agents        = {}   -- cached for current open

-- ── Data helpers ──────────────────────────────────────────────────────────────

local function _player()
    local ok, p = pcall(function() return Players[Game.GetActivePlayer()] end)
    return ok and p or nil
end

local function _getAgents()
    local p = _player()
    if not p then return {} end
    local ok, agents = pcall(function() return p:GetCovertAgents() end)
    if not ok then return {} end
    -- Filter out dead agents
    local live = {}
    for _, a in ipairs(agents) do
        local okD, dead = pcall(function() return a:IsDead() end)
        if not (okD and dead) then
            live[#live + 1] = a
        end
    end
    return live
end

local function _getCities()
    -- All cities on the map that belong to any known player (incl. own).
    local p = _player()
    if not p then return {} end
    local cities = {}
    local ok = pcall(function()
        for i = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
            local other = Players[i]
            if other and other:IsEverAlive() then
                for city in other:Cities() do
                    cities[#cities + 1] = city
                end
            end
        end
    end)
    return ok and cities or {}
end

local function _getProjects()
    local projects = {}
    local ok = pcall(function()
        if GameInfo.NationalSecurityProjects then
            for projectInfo in GameInfo.NationalSecurityProjects() do
                projects[#projects + 1] = projectInfo
            end
        end
    end)
    return ok and projects or {}
end

local function _getBlackMarketResources()
    local p = _player()
    if not p then return {} end
    local resources = {}
    local ok = pcall(function()
        local team = Teams[p:GetTeam()]
        for resourceInfo in GameInfo.Resources() do
            if resourceInfo.AvailableOnBlackMarket and team:IsResourceRevealed(resourceInfo.ID) then
                resources[#resources + 1] = resourceInfo
            end
        end
    end)
    return ok and resources or {}
end

local function _rankName(rank)
    local names = { "Recruit", "Agent", "Field Agent", "Spy", "Senior Spy", "Master Spy" }
    return names[rank + 1] or ("Rank " .. tostring(rank))
end

local function _agentStatus(agent)
    local ok, status = pcall(function()
        if agent:IsDoingCounterIntelligence() then return "counter-intelligence" end
        if agent:IsRunningBlackMarket() then return "running black market" end
        if agent:IsEstablishingBlackMarket() then return "establishing black market" end
        local city = agent:GetCity()
        if city then
            local turns = nil
            pcall(function() turns = agent:GetTurnsUntilTravel() end)
            local cityName = ""
            pcall(function() cityName = city:GetName() end)
            if turns and turns > 0 then
                local turnWord = PluralRules.select(turns) == "one" and "turn" or "turns"
                return "traveling to " .. cityName .. " in " .. tostring(turns) .. " " .. turnWord
            end
            return "assigned to " .. cityName
        end
        if agent:CanTravel() then return "at HQ, ready" end
        return "at HQ"
    end)
    return (ok and status) or "unknown status"
end

local function _formatAgent(agent, idx, total)
    if not agent then return "No agents." end
    local ok, msg = pcall(function()
        local name   = Locale.ConvertTextKey(agent:GetName())
        local rank   = _rankName(agent:GetRank())
        local status = _agentStatus(agent)
        return string.format("%s. %s. %s. Agent %d of %d.", name, rank, status, idx, total)
    end)
    return (ok and msg) or "Agent info unavailable."
end

local function _speakCity(city, idx, total)
    if not city then
        Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "no_cities_available" })
        return
    end
    local ok, msg = pcall(function()
        local name = city:GetName()
        local owner = Players[city:GetOwner()]
        local ownerName = ""
        if owner then
            pcall(function() ownerName = Locale.Lookup(owner:GetNameKey()) end)
        end
        local intrigue = 0
        pcall(function() intrigue = city:GetIntrigue() end)
        local parts = { name }
        if ownerName ~= "" then table.insert(parts, ownerName) end
        if intrigue and intrigue > 0 then
            table.insert(parts, "intrigue " .. tostring(intrigue))
        end
        return table.concat(parts, ". ") .. string.format(". City %d of %d.", idx, total)
    end)
    Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "dynamic", payload = { expr = (ok and msg) or "City info unavailable." } })
end

local function _speakProject(project, idx, total)
    if not project then
        Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "no_projects_available" })
        return
    end
    local ok, msg = pcall(function()
        local name = Locale.ConvertTextKey(project.Description) or project.Description
        local isUnlocked = project.Unlocked and "yes" or "no"
        return string.format("%s. Unlocked: %s. Project %d of %d.", name, isUnlocked, idx, total)
    end)
    Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "dynamic", payload = { expr = (ok and msg) or "Project info unavailable." } })
end

local function _speakBlackMarketResource(resource, idx, total, isBuying, qty, maxQty)
    if not resource then
        Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "no_resources_available" })
        return
    end
    local ok, msg = pcall(function()
        local name = Locale.ConvertTextKey(resource.Description) or resource.Description
        local mode = isBuying and "Buy" or "Sell"
        local price = isBuying and (resource.Cost or 0) or (resource.SellValue or 0)
        return string.format("%s. %s price: %d gold. Quantity: %d of %d. Item %d of %d.",
            name, mode, price, qty or 1, maxQty or 999, idx, total)
    end)
    Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "dynamic", payload = { expr = (ok and msg) or "Resource info unavailable." } })
end

-- ── Screen instance ───────────────────────────────────────────────────────────

local _screen = Screen.new({
    name         = "CovertOps",
    titleText    = "Covert operations",
    afterHideKey = "covert_ops",
    engineClose  = function()
        if type(OnClose) == "function" then pcall(OnClose) end
    end,

    buildItems = function(self)
        _mode          = MODE_AGENTS
        _agentIdx      = 1
        _cityIdx       = 1
        _projectIdx    = 1
        _selectedAgent = nil
        _blackMarketIdx = 1
        _isBuying      = true
        _agents        = _getAgents()
        TRACE("CovertOps", "BUILD", "agents=%d", #_agents)
        return #_agents
    end,

    formatFocused = function(self)
        local idx = self:focus()
        local a   = _agents[idx]
        return _formatAgent(a, idx, #_agents)
    end,

    -- Enter in MODE_AGENTS: select agent and enter city assignment.
    -- Enter in MODE_CITIES: confirm assignment and return to MODE_AGENTS.
    -- Enter in MODE_PROJECTS: confirm project and return to MODE_AGENTS.
    selectFocused = function(self)
        if _mode == MODE_AGENTS then
            local idx = self:focus()
            _agentIdx = idx
            _selectedAgent = _agents[idx]
            _mode = MODE_CITIES
            _cityIdx = 1
            Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "city_assignment_arrow_keys_to_navigate_enter_to_confirm" })
            local cities = _getCities()
            if #cities > 0 then
                _speakCity(cities[_cityIdx], _cityIdx, #cities)
            else
                Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "no_cities_available" })
            end
        elseif _mode == MODE_CITIES then
            local cities = _getCities()
            if _selectedAgent and #cities > 0 then
                _cityIdx = math.max(1, math.min(_cityIdx, #cities))
                local city = cities[_cityIdx]
                local ok, err = pcall(function() _selectedAgent:AssignToCity(city) end)
                if not ok then
                    print("ACCESSIBILITY: ERROR CovertOps city assignment: " .. tostring(err))
                    Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "assignment_failed" })
                else
                    Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "agent_assigned" })
                end
            end
            _mode = MODE_AGENTS
            _selectedAgent = nil
            _agents = _getAgents()
            self._count = #_agents
            _agentIdx = math.max(1, math.min(_agentIdx, #_agents))
            self._focus = _agentIdx
            if #_agents > 0 then
                Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "dynamic", payload = { expr = _formatAgent(_agents[_agentIdx], _agentIdx, #_agents) } })
            end
        elseif _mode == MODE_PROJECTS then
            local projects = _getProjects()
            local p = _player()
            if p and #projects > 0 then
                _projectIdx = math.max(1, math.min(_projectIdx, #projects))
                local project = projects[_projectIdx]
                local ok, err = pcall(function() p:StartNationalSecurityProject(project.ID) end)
                if not ok then
                    print("ACCESSIBILITY: ERROR CovertOps project selection: " .. tostring(err))
                    Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "project_selection_failed" })
                else
                    Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "project_selected" })
                end
            end
            _mode = MODE_AGENTS
            _agents = _getAgents()
            self._count = #_agents
            _agentIdx = math.max(1, math.min(_agentIdx, #_agents))
            self._focus = _agentIdx
            if #_agents > 0 then
                Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "dynamic", payload = { expr = _formatAgent(_agents[_agentIdx], _agentIdx, #_agents) } })
            end
        end
    end,

    -- Up/Down: mode-dependent navigation.
    onUp = function(self)
        if _mode == MODE_AGENTS then
            if #_agents > 0 then
                local newIdx = Nav.next(_agents, _agentIdx, -1, _alwaysNav)
                if newIdx then _agentIdx = newIdx end
                self._focus = _agentIdx
                Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "dynamic", payload = { expr = _formatAgent(_agents[_agentIdx], _agentIdx, #_agents) } })
            end
        elseif _mode == MODE_CITIES then
            local cities = _getCities()
            if #cities > 0 then
                local newIdx = Nav.next(cities, _cityIdx, -1, _alwaysNav)
                if newIdx then _cityIdx = newIdx end
                _speakCity(cities[_cityIdx], _cityIdx, #cities)
            end
        elseif _mode == MODE_PROJECTS then
            local projects = _getProjects()
            if #projects > 0 then
                local newIdx = Nav.next(projects, _projectIdx, -1, _alwaysNav)
                if newIdx then _projectIdx = newIdx end
                _speakProject(projects[_projectIdx], _projectIdx, #projects)
            end
        end
    end,

    onDown = function(self)
        if _mode == MODE_AGENTS then
            if #_agents > 0 then
                local newIdx = Nav.next(_agents, _agentIdx, 1, _alwaysNav)
                if newIdx then _agentIdx = newIdx end
                self._focus = _agentIdx
                Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "dynamic", payload = { expr = _formatAgent(_agents[_agentIdx], _agentIdx, #_agents) } })
            end
        elseif _mode == MODE_CITIES then
            local cities = _getCities()
            if #cities > 0 then
                local newIdx = Nav.next(cities, _cityIdx, 1, _alwaysNav)
                if newIdx then _cityIdx = newIdx end
                _speakCity(cities[_cityIdx], _cityIdx, #cities)
            end
        elseif _mode == MODE_PROJECTS then
            local projects = _getProjects()
            if #projects > 0 then
                local newIdx = Nav.next(projects, _projectIdx, 1, _alwaysNav)
                if newIdx then _projectIdx = newIdx end
                _speakProject(projects[_projectIdx], _projectIdx, #projects)
            end
        end
    end,

    -- Left/Right: black market toggle (in MODE_CITIES).
    onLeft = function(self)
        if _mode == MODE_CITIES then
            _isBuying = true
            local resources = _getBlackMarketResources()
            if #resources > 0 then
                _blackMarketIdx = math.max(1, math.min(_blackMarketIdx, #resources))
                _speakBlackMarketResource(resources[_blackMarketIdx], _blackMarketIdx, #resources, _isBuying, 1, 999)
            else
                Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "black_market_mode_buy_no_resources_available" })
            end
        else
            self:speakFocused()
        end
    end,

    onRight = function(self)
        if _mode == MODE_CITIES then
            _isBuying = false
            local resources = _getBlackMarketResources()
            if #resources > 0 then
                _blackMarketIdx = math.max(1, math.min(_blackMarketIdx, #resources))
                _speakBlackMarketResource(resources[_blackMarketIdx], _blackMarketIdx, #resources, _isBuying, 1, 999)
            else
                Speech.announce("overlay_event", { overlayId = "covert_ops_access", eventId = "black_market_mode_sell_no_resources_available" })
            end
        else
            self:speakFocused()
        end
    end,

    onTeardown = function(self)
        _agents        = {}
        _mode          = MODE_AGENTS
        _agentIdx      = 1
        _cityIdx       = 1
        _projectIdx    = 1
        _selectedAgent = nil
        TRACE("CovertOps", "HIDE", "ok")
    end,
})

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _origSHH = ShowHideHandler
function ShowHideHandler(isHide, isInit)
    if _origSHH then
        local ok, err = pcall(_origSHH, isHide, isInit)
        if not ok then
            print("ACCESSIBILITY: ERROR CovertOps ShowHideHandler: " .. tostring(err))
        end
    end
    if not isInit then HandlerStack.install() end
    if isInit or not _isGameReady() then return end
    if not isHide then _screen:open() else _screen:close() end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("CovertOps", "LOADED", "ok")
