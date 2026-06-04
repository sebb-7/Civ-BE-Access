-- CivBEMap_Recommendations.lua
-- Engine-facing recommendation index (IDs only; no UI strings).
if CivBEMap_Recommendations then return end
CivBEMap_Recommendations = {}
local Rec = CivBEMap_Recommendations

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

local _settlerIndex = {}
local _workerIndex = {}

local function _plotIndex(plot)
    if not plot or not plot.GetPlotIndex then return nil end
    return safe(function() return plot:GetPlotIndex() end, nil)
end

function Rec.allowed()
    if OptionsManager then
        if OptionsManager.IsNoTileRecommendations_Cached then
            if OptionsManager.IsNoTileRecommendations_Cached() then return false end
        elseif OptionsManager.IsNoTileRecommendations then
            if OptionsManager.IsNoTileRecommendations() then return false end
        end
    end
    local pid = safe(function() return Game.GetActivePlayer() end, -1)
    if pid == nil or pid < 0 then return false end
    local player = Players and Players[pid]
    if not player or not player.IsTurnActive or not player:IsTurnActive() then return false end
    return true
end

function Rec.canFoundAt(player, plot)
    if not player or not plot then return false end
    return safe(function() return player:CanFound(plot:GetX(), plot:GetY()) end, false)
end

function Rec.settlerPlots(player)
    _settlerIndex = {}
    if not player then return {} end
    if UI and UI.CanSelectionListFound and not UI.CanSelectionListFound() then return {} end
    if player.GetNumCities and player:GetNumCities() <= 0 then return {} end
    local plots = safe(function() return player:GetRecommendedFoundCityPlots() end, nil)
    if not plots then return {} end
    local out = {}
    for _, plot in ipairs(plots) do
        if plot then
            local pi = _plotIndex(plot)
            if pi ~= nil then
                _settlerIndex[pi] = true
                out[#out + 1] = { plot = plot, plotIndex = pi }
            end
        end
    end
    return out
end

function Rec.settlerContains(playerId, plotIndex)
    if plotIndex == nil then return false end
    return _settlerIndex[plotIndex] == true
end

function Rec.workerPlots(player)
    _workerIndex = {}
    if not player then return {} end
    if UI and UI.CanSelectionListWork and not UI.CanSelectionListWork() then return {} end
    local rows = safe(function() return player:GetRecommendedWorkerPlots() end, nil)
    if not rows then return {} end
    local out = {}
    for _, row in ipairs(rows) do
        local plot = row and row.plot
        if plot then
            local pi = _plotIndex(plot)
            local bt = row.buildType
            if pi ~= nil then
                local key = pi .. ":" .. tostring(bt or -1)
                _workerIndex[key] = true
                out[#out + 1] = { plot = plot, plotIndex = pi, buildType = bt }
            end
        end
    end
    return out
end

function Rec.workerContains(playerId, plotIndex, buildType)
    if plotIndex == nil then return false end
    local key = plotIndex .. ":" .. tostring(buildType or -1)
    return _workerIndex[key] == true
end

Recommendations = CivBEMap_Recommendations

print("CivBEAccess dev: CivBEMap_Recommendations loaded.")
