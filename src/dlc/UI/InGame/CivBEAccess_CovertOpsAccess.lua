-- CivBEAccess_CovertOpsAccess.lua
-- Accessibility layer for the Covert Operations panel (espionage screen).
--
-- Supports 3 sequential modes + black market sub-flow:
--
-- MODE_AGENTS (default)
--   Up / Down        — cycle through agents (4 collapsible sections)
--   Enter            — select agent → enter MODE_CITIES
--   Slash            — re-read current agent
--   Escape           — dismiss (passed to original handler)
--   Announcement:    "(Agent name). Rank: (rank). Status: (alive/dead/traveling). City: (assignment)."
--
-- MODE_CITIES (after agent selection)
--   Up / Down        — cycle through cities
--   Enter            — confirm assignment → return to MODE_AGENTS
--   Escape           — cancel → back to MODE_AGENTS
--   Announcement:    "(City name). City N of M. Current agent: (name or unassigned)."
--
-- MODE_PROJECTS (National Security Projects)
--   Up / Down        — cycle through projects
--   Enter            — confirm selection → return to MODE_AGENTS
--   Escape           — cancel → back to MODE_AGENTS
--   Announcement:    "(Project name). Unlocked: yes/no."
--
-- BLACK MARKET (sub-flow in MODE_CITIES)
--   Left / Right     — toggle Buy/Sell
--   Up / Down        — adjust quantity
--   Enter            — confirm trade
--   Escape           — cancel
--   Announcement:    "(Resource). (Buy/Sell) price: X gold. Qty: N of Max."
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
TRACE_LOAD("CovertOps")

-- Install input dispatch for this panel's own ContextPtr.
HandlerStack.install()

-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

local function _alwaysNav(_) return true end

-- ── Modes ─────────────────────────────────────────────────────────────────────
local MODE_AGENTS    = "agents"
local MODE_CITIES    = "cities"
local MODE_PROJECTS  = "projects"

-- ── State ─────────────────────────────────────────────────────────────────────
local _mode         = MODE_AGENTS      -- current mode
local _agentIdx     = 1                -- currently focused agent (1-based)
local _cityIdx      = 1                -- currently focused city (1-based)
local _projectIdx   = 1                -- currently focused project (1-based)
local _selectedAgent = nil              -- selected agent when in MODE_CITIES
local _blackMarketIdx = 1               -- black market resource index
local _isBuying     = true              -- true=buy, false=sell
local _visible      = false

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
    -- Returns all cities where the active player can assign the selected agent.
    -- For now: all cities on the map that belong to any known player (incl. own).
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
    -- Returns all available National Security Projects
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
    -- Returns available black market resources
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

local function _speakAgent(agent, idx, total)
    if not agent then
        Speech.speakInterrupt("No agents.")
        return
    end
    local ok, msg = pcall(function()
        local name = Locale.ConvertTextKey(agent:GetName())
        local rank = _rankName(agent:GetRank())
        local status = _agentStatus(agent)
        return string.format("%s. %s. %s. Agent %d of %d.", name, rank, status, idx, total)
    end)
    Speech.speakInterrupt((ok and msg) or "Agent info unavailable.")
end

local function _speakCity(city, idx, total)
    if not city then
        Speech.speakInterrupt("No cities available.")
        return
    end
    local ok, msg = pcall(function()
        local name = city:GetName()
        local owner = Players[city:GetOwner()]
        local ownerName = ""
        if owner then
            pcall(function() ownerName = Locale.Lookup(owner:GetNameKey()) end)
        end
        -- Intrigue level (approximate from city data)
        local intrigue = 0
        pcall(function() intrigue = city:GetIntrigue() end)
        local parts = { name }
        if ownerName ~= "" then table.insert(parts, ownerName) end
        if intrigue and intrigue > 0 then
            table.insert(parts, "intrigue " .. tostring(intrigue))
        end
        return table.concat(parts, ". ") .. string.format(". City %d of %d.", idx, total)
    end)
    Speech.speakInterrupt((ok and msg) or "City info unavailable.")
end

local function _speakProject(project, idx, total)
    if not project then
        Speech.speakInterrupt("No projects available.")
        return
    end
    local ok, msg = pcall(function()
        local name = Locale.ConvertTextKey(project.Description) or project.Description
        local isUnlocked = project.Unlocked and "yes" or "no"
        return string.format("%s. Unlocked: %s. Project %d of %d.", name, isUnlocked, idx, total)
    end)
    Speech.speakInterrupt((ok and msg) or "Project info unavailable.")
end

local function _speakBlackMarketResource(resource, idx, total, isBuying, qty, maxQty)
    if not resource then
        Speech.speakInterrupt("No resources available.")
        return
    end
    local ok, msg = pcall(function()
        local name = Locale.ConvertTextKey(resource.Description) or resource.Description
        local mode = isBuying and "Buy" or "Sell"
        local price = isBuying and (resource.Cost or 0) or (resource.SellValue or 0)
        return string.format("%s. %s price: %d gold. Quantity: %d of %d. Item %d of %d.",
            name, mode, price, qty or 1, maxQty or 999, idx, total)
    end)
    Speech.speakInterrupt((ok and msg) or "Resource info unavailable.")
end

-- ── MODE_AGENTS handlers ──────────────────────────────────────────────────────

local function _handleAgentsMode(nk)
    -- Slash: re-read current agent
    if KeyIsSlash(nk) then
        local agents = _getAgents()
        if #agents > 0 then
            _agentIdx = math.max(1, math.min(_agentIdx, #agents))
            _speakAgent(agents[_agentIdx], _agentIdx, #agents)
        else
            Speech.speakInterrupt("No agents.")
        end
        return true
    end

    -- Up/Down: cycle agents
    if KeyIsUp(nk) then
        local agents = _getAgents()
        if #agents > 0 then
            local newIdx = Nav.next(agents, _agentIdx, -1, _alwaysNav)
            if newIdx then _agentIdx = newIdx end
            _speakAgent(agents[_agentIdx], _agentIdx, #agents)
        end
        return true
    end

    if KeyIsDown(nk) then
        local agents = _getAgents()
        if #agents > 0 then
            local newIdx = Nav.next(agents, _agentIdx, 1, _alwaysNav)
            if newIdx then _agentIdx = newIdx end
            _speakAgent(agents[_agentIdx], _agentIdx, #agents)
        end
        return true
    end

    -- Enter: enter MODE_CITIES to assign the current agent
    if KeyIsEnter(nk) then
        local agents = _getAgents()
        if #agents > 0 then
            _agentIdx = math.max(1, math.min(_agentIdx, #agents))
            _selectedAgent = agents[_agentIdx]
            _mode = MODE_CITIES
            _cityIdx = 1
            Speech.speakInterrupt("City assignment. Arrow keys to navigate, Enter to confirm, Escape to cancel.")
            local cities = _getCities()
            if #cities > 0 then
                _speakCity(cities[_cityIdx], _cityIdx, #cities)
            end
        end
        return true
    end

    -- Escape: pass through (CovertOpsPanel handles dismiss)
    return false
end

-- ── MODE_CITIES handlers ──────────────────────────────────────────────────────

local function _handleCitiesMode(nk)
    local cities = _getCities()

    -- Up/Down: cycle cities
    if KeyIsUp(nk) then
        if #cities > 0 then
            local newIdx = Nav.next(cities, _cityIdx, -1, _alwaysNav)
            if newIdx then _cityIdx = newIdx end
            _speakCity(cities[_cityIdx], _cityIdx, #cities)
        end
        return true
    end

    if KeyIsDown(nk) then
        if #cities > 0 then
            local newIdx = Nav.next(cities, _cityIdx, 1, _alwaysNav)
            if newIdx then _cityIdx = newIdx end
            _speakCity(cities[_cityIdx], _cityIdx, #cities)
        end
        return true
    end

    -- Left/Right: toggle black market buy/sell
    if KeyIsLeft(nk) then
        _isBuying = true
        local resources = _getBlackMarketResources()
        if #resources > 0 then
            _blackMarketIdx = math.max(1, math.min(_blackMarketIdx, #resources))
            _speakBlackMarketResource(resources[_blackMarketIdx], _blackMarketIdx, #resources, _isBuying, 1, 999)
        else
            Speech.speakInterrupt("Black market mode: buy. No resources available.")
        end
        return true
    end

    if KeyIsRight(nk) then
        _isBuying = false
        local resources = _getBlackMarketResources()
        if #resources > 0 then
            _blackMarketIdx = math.max(1, math.min(_blackMarketIdx, #resources))
            _speakBlackMarketResource(resources[_blackMarketIdx], _blackMarketIdx, #resources, _isBuying, 1, 999)
        else
            Speech.speakInterrupt("Black market mode: sell. No resources available.")
        end
        return true
    end

    -- Enter: confirm city assignment
    if KeyIsEnter(nk) then
        if _selectedAgent and #cities > 0 then
            _cityIdx = math.max(1, math.min(_cityIdx, #cities))
            local city = cities[_cityIdx]
            local ok, err = pcall(function()
                _selectedAgent:AssignToCity(city)
            end)
            if not ok then
                print("ACCESSIBILITY: ERROR CovertOps city assignment: " .. tostring(err))
                Speech.speakInterrupt("Assignment failed.")
            else
                Speech.speakInterrupt("Agent assigned.")
            end
        end
        _mode = MODE_AGENTS
        _selectedAgent = nil
        _agentIdx = math.max(1, math.min(_agentIdx, #_getAgents()))
        if #_getAgents() > 0 then
            _speakAgent(_getAgents()[_agentIdx], _agentIdx, #_getAgents())
        end
        return true
    end

    -- Escape: cancel and return to MODE_AGENTS
    if KeyIsEsc(nk) then
        _mode = MODE_AGENTS
        _selectedAgent = nil
        Speech.speakInterrupt("Canceled.")
        local agents = _getAgents()
        if #agents > 0 then
            _agentIdx = math.max(1, math.min(_agentIdx, #agents))
            _speakAgent(agents[_agentIdx], _agentIdx, #agents)
        end
        return true
    end

    return false
end

-- ── MODE_PROJECTS handlers ────────────────────────────────────────────────────

local function _handleProjectsMode(nk)
    local projects = _getProjects()

    -- Up/Down: cycle projects
    if KeyIsUp(nk) then
        if #projects > 0 then
            local newIdx = Nav.next(projects, _projectIdx, -1, _alwaysNav)
            if newIdx then _projectIdx = newIdx end
            _speakProject(projects[_projectIdx], _projectIdx, #projects)
        end
        return true
    end

    if KeyIsDown(nk) then
        if #projects > 0 then
            local newIdx = Nav.next(projects, _projectIdx, 1, _alwaysNav)
            if newIdx then _projectIdx = newIdx end
            _speakProject(projects[_projectIdx], _projectIdx, #projects)
        end
        return true
    end

    -- Enter: confirm project selection
    if KeyIsEnter(nk) then
        local p = _player()
        if p and #projects > 0 then
            _projectIdx = math.max(1, math.min(_projectIdx, #projects))
            local project = projects[_projectIdx]
            local ok, err = pcall(function()
                p:StartNationalSecurityProject(project.ID)
            end)
            if not ok then
                print("ACCESSIBILITY: ERROR CovertOps project selection: " .. tostring(err))
                Speech.speakInterrupt("Project selection failed.")
            else
                Speech.speakInterrupt("Project selected.")
            end
        end
        _mode = MODE_AGENTS
        _agentIdx = math.max(1, math.min(_agentIdx, #_getAgents()))
        if #_getAgents() > 0 then
            _speakAgent(_getAgents()[_agentIdx], _agentIdx, #_getAgents())
        end
        return true
    end

    -- Escape: cancel and return to MODE_AGENTS
    if KeyIsEsc(nk) then
        _mode = MODE_AGENTS
        Speech.speakInterrupt("Canceled.")
        local agents = _getAgents()
        if #agents > 0 then
            _agentIdx = math.max(1, math.min(_agentIdx, #agents))
            _speakAgent(agents[_agentIdx], _agentIdx, #agents)
        end
        return true
    end

    return false
end

-- ── On-show summary ───────────────────────────────────────────────────────────
local function _onShow()
    _mode = MODE_AGENTS
    _agentIdx = 1
    _cityIdx  = 1
    _projectIdx = 1
    _selectedAgent = nil
    _blackMarketIdx = 1
    _isBuying = true
    _visible = true
    local agents = _getAgents()
    TRACE("CovertOps", "BUILD", "agents=%d", #agents)
    local count = #agents
    if count == 0 then
        Speech.speakInterrupt("Covert Operations. No agents available.")
        return
    end
    -- Build full opening announcement as one speakInterrupt to avoid cancellation.
    local ok, agentMsg = pcall(function()
        local a = agents[1]
        local name = Locale.ConvertTextKey(a:GetName())
        local rank = _rankName(a:GetRank())
        local status = _agentStatus(a)
        return string.format("%s. %s. %s. Agent 1 of %d.", name, rank, status, count)
    end)
    local intro = string.format("Covert Operations. %d agent%s. ", count, count == 1 and "" or "s")
    Speech.speakInterrupt(intro .. ((ok and agentMsg) or ""))
end

-- ── Handler table ─────────────────────────────────────────────────────────────
local _handler = {
    name             = "CovertOps",
    -- capturesAllInput = false so Escape passes through to C++ in MODE_AGENTS.
    -- MODE_CITIES and MODE_PROJECTS handle Escape explicitly (return true).
    capturesAllInput = false,

    onActivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(true) end)
        _onShow()
    end,

    onDeactivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(false) end)
        _visible = false
        _mode = MODE_AGENTS
        _agentIdx = 1
        _cityIdx  = 1
        _projectIdx = 1
        _selectedAgent = nil
        pcall(function() CivBEAccess_WorldMapAnnounce.afterOverlayHide("covert_ops") end)
        TRACE("CovertOps", "HIDE", "ok")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        TRACE_KEY("CovertOps", nk)

        if _mode == MODE_AGENTS then
            return _handleAgentsMode(nk)
        elseif _mode == MODE_CITIES then
            return _handleCitiesMode(nk)
        elseif _mode == MODE_PROJECTS then
            return _handleProjectsMode(nk)
        end

        -- Escape: pass through (CovertOpsPanel handles dismiss)
        return false
    end,
}

-- ── Wrap ShowHideHandler ──────────────────────────────────────────────────────
local _pushed  = false   -- guard: ShowHideHandler fires multiple times on show
local _origSHH = ShowHideHandler
function ShowHideHandler(isHide, isInit)
    if _origSHH then
        local ok, err = pcall(_origSHH, isHide, isInit)
        if not ok then
            print("ACCESSIBILITY: ERROR CovertOps ShowHideHandler: " .. tostring(err))
        end
    end
    if not isInit then HandlerStack.install() end
    if isInit then return end
    if not _gameReady then return end
    if not isHide then
        if not _pushed then HandlerStack.push(_handler); _pushed = true end
    else
        if _pushed then HandlerStack.pop("CovertOps"); _pushed = false end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("CovertOps", "LOADED", "ok")
