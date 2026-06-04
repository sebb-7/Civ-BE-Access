-- CivBEAccess_ActionCollector.lua
-- Action menu records via UnitTruth engine legality (no direct Unit legality).
if CivBEAccess_ActionCollector then return end
CivBEAccess_ActionCollector = {}

local AC = CivBEAccess_ActionCollector

include("CivBEAccess_Unit")
include("CivBEAccess_UnitTruth")

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

function AC.resolveTruth(unit)
    if not unit or not CivBEAccess_UnitTruth or not CivBEAccess_UnitTruth.resolve then
        return nil
    end
    local activePlayer = safe(function() return Game.GetActivePlayer() end, -1)
    local activeTeam = nil
    if activePlayer >= 0 and Players and Players[activePlayer] then
        activeTeam = safe(function() return Players[activePlayer]:GetTeam() end, nil)
    end
    local plot = safe(function() return unit:GetPlot() end, nil)
    return CivBEAccess_UnitTruth.resolve(unit, plot, activePlayer, activeTeam)
end

function AC.collect(unit)
    local truth = AC.resolveTruth(unit)
    if not truth then return {} end
    return CivBEAccess_UnitTruth.actionRecords(truth)
end

print("CivBEAccess dev: CivBEAccess_ActionCollector loaded.")
