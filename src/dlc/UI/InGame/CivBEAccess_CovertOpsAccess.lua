-- CivBEAccess_CovertOpsAccess.lua
-- Accessibility layer for the Covert Operations panel (espionage screen).
--
-- Key map (active when Covert Ops panel is visible):
--   Up / Down    — cycle through agents
--   Left / Right — cycle through assignable cities (when agent selected)
--   Enter        — assign selected agent to current city / confirm
--   Escape       — dismiss (passed to original handler)
--   Slash        — re-read current agent status
--
-- On show: announces agent count and reads first agent.
-- On city selection: announces city name, intrigue level, and available missions.
--
-- Loaded by CovertOpsPanel.lua via be_injector.py.

if CivBEAccess_CovertOpsAccess then return end
CivBEAccess_CovertOpsAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_PluralRules")
include("CivBEAccess_Nav")
include("CivBEAccess_Shared")
include("CivBEAccess_HandlerStack")
TRACE_LOAD("CovertOps")

local function _alwaysNav(_) return true end

-- ── State ─────────────────────────────────────────────────────────────────────
local _agentIdx = 1    -- currently focused agent (1-based)
local _cityIdx  = 1    -- currently focused city (1-based)
local _visible  = false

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

-- ── On-show summary ───────────────────────────────────────────────────────────
local function _onShow()
    _agentIdx = 1
    _cityIdx  = 1
    _visible  = true
    local agents = _getAgents()
    TRACE("CovertOps", "BUILD", "agents=%d", #agents)
    local count = #agents
    if count == 0 then
        Speech.speakInterrupt("Covert Operations. No agents available.")
        return
    end
    Speech.speakInterrupt(string.format("Covert Operations. %d agent%s.", count, count == 1 and "" or "s"))
    -- Read first agent after a brief pause (UI has to settle)
    _speakAgent(agents[1], 1, count)
end

-- ── Handler table ─────────────────────────────────────────────────────────────
local _handler = {
    name             = "CovertOps",
    capturesAllInput = true,

    onActivate = function(self)
        _onShow()
    end,

    onDeactivate = function(self)
        _visible = false
        _agentIdx = 1
        _cityIdx  = 1
        TRACE("CovertOps", "HIDE", "ok")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        TRACE_KEY("CovertOps", nk)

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

        -- Up/Down: cycle agents (Nav.next for wrap-around with skip support)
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

        -- Left/Right: cycle cities
        if KeyIsLeft(nk) then
            local cities = _getCities()
            if #cities > 0 then
                _cityIdx = _cityIdx > 1 and (_cityIdx - 1) or #cities
                _speakCity(cities[_cityIdx], _cityIdx, #cities)
            end
            return true
        end

        if KeyIsRight(nk) then
            local cities = _getCities()
            if #cities > 0 then
                _cityIdx = _cityIdx < #cities and (_cityIdx + 1) or 1
                _speakCity(cities[_cityIdx], _cityIdx, #cities)
            end
            return true
        end

        -- Escape: pass through (CovertOpsPanel handles dismiss)
        return false
    end,
}

-- ── Wrap ShowHideHandler ──────────────────────────────────────────────────────
local _origSHH = ShowHideHandler
function ShowHideHandler(isHide, isInit)
    if _origSHH then
        local ok, err = pcall(_origSHH, isHide, isInit)
        if not ok then
            print("ACCESSIBILITY: ERROR CovertOps ShowHideHandler: " .. tostring(err))
        end
    end
    if isInit then return end
    if not isHide then
        HandlerStack.push(_handler)
    else
        HandlerStack.pop("CovertOps")
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("CovertOps", "LOADED", "ok")
