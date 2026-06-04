-- CivBEAccess_Unit.lua
-- Raw unit snapshots and tile stack indexing only (no legality, no speech).
if CivBEAccess_Unit then return end
CivBEAccess_Unit = {}

local Unit = CivBEAccess_Unit

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

local function _unitNameKey(unit)
    if not unit then return nil end
    local row = nil
    pcall(function() row = GameInfo.Units[unit:GetUnitType()] end)
    if row and row.Description then return row.Description end
    return nil
end

local function _unitTypeId(unit)
    if not unit then return nil end
    local ok, t = pcall(function() return unit:GetUnitType() end)
    return ok and t or nil
end

local function _unitId(unit)
    if not unit or not unit.GetID then return nil end
    local ok, id = pcall(function() return unit:GetID() end)
    return ok and id or nil
end

local function _promotionNameKeys(unit)
    local out = {}
    if not unit or not unit.IsHasPromotion or not GameInfo or not GameInfo.UnitPromotions then
        return out
    end
    for i = 0, #GameInfo.UnitPromotions, 1 do
        local promo = GameInfo.UnitPromotions[i]
        if promo and promo.Description then
            local ok, has = pcall(function() return unit:IsHasPromotion(i) end)
            if ok and has then out[#out + 1] = promo.Description end
        end
    end
    table.sort(out)
    return out
end

function Unit.rawSnapshot(unit, opts)
    if not unit then return nil end
    opts = opts or {}

    local maxHp = unit.GetMaxHitPoints and unit:GetMaxHitPoints() or 0
    local dmg = unit.GetDamage and unit:GetDamage() or 0
    local hp = maxHp - dmg
    local ml = unit.MovesLeft and unit:MovesLeft() or nil
    local mm = unit.MaxMoves and unit:MaxMoves() or nil
    local str, rstr = 0, 0
    if unit.GetBaseCombatStrength then
        pcall(function() str = unit:GetBaseCombatStrength() or 0 end)
    end
    if unit.GetBaseRangedCombatStrength then
        pcall(function() rstr = unit:GetBaseRangedCombatStrength() or 0 end)
    end

    local orbitalActive, orbitalTurns = false, nil
    if unit.IsOrbitalUnit then
        local ok, isOrb = pcall(function() return unit:IsOrbitalUnit() end)
        orbitalActive = ok and isOrb == true
        if orbitalActive and unit.GetTurnsUntilAction then
            pcall(function() orbitalTurns = unit:GetTurnsUntilAction() end)
        end
    end

    return {
        id = _unitId(unit),
        ownerId = safe(function() return unit:GetOwner() end, nil),
        nameKey = _unitNameKey(unit),
        unitTypeId = _unitTypeId(unit),
        hp = hp,
        maxHp = maxHp,
        moves = ml,
        maxMoves = mm,
        combat = str,
        ranged = rstr,
        orbital = { active = orbitalActive, turnsUntil = orbitalTurns },
        promotionNameKeys = _promotionNameKeys(unit),
        x = safe(function() return unit:GetX() end, nil),
        y = safe(function() return unit:GetY() end, nil),
        stackIndex = opts.stackIndex,
        stackSize = opts.stackSize,
    }
end

function Unit.snapshot(unit, opts)
    if not CivBEAccess_UnitTruth then
        pcall(include, "CivBEAccess_UnitTruth")
    end
    if CivBEAccess_UnitTruth and CivBEAccess_UnitTruth.resolve then
        local truth = CivBEAccess_UnitTruth.resolve(unit, nil, nil, nil, opts)
        return truth and truth.snapshot
    end
    return Unit.rawSnapshot(unit, opts)
end

function Unit.stackOnPlot(plot, activePlayerId)
    if not plot or not plot.GetNumUnits then
        return {
            totalOnTile = 0,
            ownedCount = 0,
            foreignCount = 0,
            foreignVisibleCount = 0,
            units = {},
            foreignUnits = {},
        }
    end

    if not CivBEAccess_UnitTruth then
        pcall(include, "CivBEAccess_UnitTruth")
    end

    activePlayerId = activePlayerId or safe(function() return Game.GetActivePlayer() end, -1)
    local team = nil
    if Players and Players[activePlayerId] then
        team = safe(function() return Players[activePlayerId]:GetTeam() end, nil)
    end

    local totalRaw = safe(function() return plot:GetNumUnits() end, 0) or 0
    local ownedRefs = {}
    local foreignVisible = {}
    local foreignTotal = 0

    for i = 0, totalRaw - 1 do
        local u = safe(function() return plot:GetUnit(i) end, nil)
        if u then
            local isOwned = safe(function() return u:GetOwner() == activePlayerId end, false)
            if isOwned then
                ownedRefs[#ownedRefs + 1] = u
            else
                foreignTotal = foreignTotal + 1
                if CivBEAccess_UnitTruth and CivBEAccess_UnitTruth.resolve then
                    local truth = CivBEAccess_UnitTruth.resolve(u, plot, activePlayerId, team)
                    local snap = truth and truth.snapshot
                    if snap and (snap.nameKey or snap.role) then
                        foreignVisible[#foreignVisible + 1] = snap
                    end
                end
            end
        end
    end

    local units = {}
    local ownedCount = #ownedRefs
    for idx, u in ipairs(ownedRefs) do
        local snap = Unit.snapshot(u, { stackIndex = idx, stackSize = ownedCount })
        if snap then units[#units + 1] = snap end
    end

    return {
        totalOnTile = totalRaw,
        ownedCount = ownedCount,
        foreignCount = foreignTotal,
        foreignVisibleCount = #foreignVisible,
        units = units,
        foreignUnits = foreignVisible,
    }
end

function Unit.ownedUnitsOnPlot(plot, activePlayerId)
    activePlayerId = activePlayerId or safe(function() return Game.GetActivePlayer() end, -1)
    local out = {}
    if not plot or not plot.GetNumUnits then return out end
    for i = 0, plot:GetNumUnits() - 1 do
        local u = plot:GetUnit(i)
        if u and u.GetOwner and u:GetOwner() == activePlayerId then
            out[#out + 1] = u
        end
    end
    return out
end

function Unit.pickerEntry(unit, index, total)
    return {
        index = index,
        total = total,
        nameKey = _unitNameKey(unit),
        unitTypeId = _unitTypeId(unit),
        id = _unitId(unit),
    }
end

function Unit.selectionContext(unit, plot)
    local ctx = {
        stackIndex = 1,
        stackSize = 1,
        ownedOnTile = 1,
        totalOnTile = 1,
        foreignOnTile = 0,
        foreignVisibleOnTile = 0,
    }
    if not plot or not plot.GetNumUnits then return ctx end

    local active = safe(function() return Game.GetActivePlayer() end, -1)
    local stack = Unit.stackOnPlot(plot, active)
    ctx.totalOnTile = stack.totalOnTile
    ctx.foreignOnTile = stack.foreignCount
    ctx.foreignVisibleOnTile = stack.foreignVisibleCount
    ctx.ownedOnTile = stack.ownedCount
    ctx.stackSize = stack.ownedCount > 0 and stack.ownedCount or 1

    if unit then
        for idx, u in ipairs(Unit.ownedUnitsOnPlot(plot, active)) do
            if u == unit then
                ctx.stackIndex = idx
                break
            end
        end
    end
    return ctx
end

print("CivBEAccess dev: Unit module loaded.")
