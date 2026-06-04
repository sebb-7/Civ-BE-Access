-- CivBEAccess_UnitTruth.lua
-- Canonical reconciliation: raw unit state, visibility, engine legality (no speech/UI/scanner).
if CivBEAccess_UnitTruth then return end
CivBEAccess_UnitTruth = {}

local Truth = CivBEAccess_UnitTruth

local _generation = 0

function Truth.bumpGeneration()
    _generation = _generation + 1
end

function Truth.getGeneration()
    return _generation
end

include("WorldVisibility")
include("CivBEAccess_Unit")

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

local function _activePlayer(activePlayer)
    if activePlayer ~= nil then return activePlayer end
    return safe(function() return Game.GetActivePlayer() end, -1)
end

local function _activeTeam(activePlayer, activeTeam)
    if activeTeam ~= nil then return activeTeam end
    local pid = _activePlayer(activePlayer)
    if pid == nil or pid < 0 or not Players or not Players[pid] then return nil end
    return safe(function() return Players[pid]:GetTeam() end, nil)
end

local function _resolvePlot(unit, plot)
    if plot then return plot end
    if unit and unit.GetPlot then
        local ok, p = pcall(function() return unit:GetPlot() end)
        if ok and p then return p end
    end
    if UI and UI.GetSelectionPlot then
        local ok, p = pcall(function() return UI.GetSelectionPlot() end)
        if ok and p then return p end
    end
    return nil
end

local function _plotIndices(plot, unit)
    local indices = {}
    local seen = {}
    local function add(p)
        if not p then return end
        local pi = p.GetPlotIndex and safe(function() return p:GetPlotIndex() end, nil)
        if pi == nil or seen[pi] then return end
        seen[pi] = true
        indices[#indices + 1] = pi
    end
    add(plot)
    if unit and unit.GetPlot then
        local ok, p = pcall(function() return unit:GetPlot() end)
        if ok then add(p) end
    end
    if #indices == 0 then indices[1] = 0 end
    table.sort(indices)
    return indices
end

local function _rawLabelKey(action)
    if not action then return nil end
    if action.TextKey and action.TextKey ~= "" then return action.TextKey end
    return action.Type
end

local function _derivedState(unit)
    local sleeping = false
    if unit.IsReadyToMove then
        local ok, ready = pcall(function() return unit:IsReadyToMove() end)
        sleeping = ok and ready == false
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
        automated = unit.IsAutomated and safe(function() return unit:IsAutomated() end, false) or false,
        embarked = unit.IsEmbarked and safe(function() return unit:IsEmbarked() end, false) or false,
        fortified = unit.IsFortified and safe(function() return unit:IsFortified() end, false) or false,
        trade = unit.IsTrade and safe(function() return unit:IsTrade() end, false) or false,
        sleeping = sleeping,
        orbitalActive = orbitalActive,
        orbitalTurnsUntil = orbitalTurns,
        canPromote = unit.CanPromote and safe(function() return unit:CanPromote() end, false) or false,
    }
end

local function _visibilityState(unit, plot, activePlayer)
    if not unit or not WorldVisibility then
        return { hidden = true }
    end
    local owner = safe(function() return unit:GetOwner() end, nil)
    local vis = WorldVisibility.filterUnit(activePlayer, unit)
    if vis then return vis end
    if owner == activePlayer then
        return {
            hidden = false,
            visibility = WorldVisibility.VISIBLE,
            ownerId = owner,
        }
    end
    if plot and WorldVisibility.filterPlot then
        local ps = WorldVisibility.filterPlot(activePlayer, plot)
        if ps then
            return {
                hidden = ps.hidden == true,
                visibility = ps.visibility,
                plotIndex = ps.plotIndex,
                x = ps.x,
                y = ps.y,
            }
        end
    end
    return { hidden = true }
end

local function _probeAction(iAction, action, plotIndex, player, landmark)
    local pi = plotIndex or 0
    local visible, executable = false, false
    if landmark and player and player.CanHandleLandmarkAction then
        local ok, can = pcall(function() return player:CanHandleLandmarkAction(iAction, pi) end)
        if ok and can then
            visible = true
            executable = true
        end
    end
    if not visible then
        local okV, vis = pcall(Game.CanHandleAction, iAction, pi, true)
        visible = okV and vis == true
        if visible then
            local okE, can = pcall(Game.CanHandleAction, iAction, pi, false)
            executable = okE and can == true
        end
    end
    if not visible then return nil end
    return {
        index = iAction,
        type = action.Type,
        plotIndex = pi,
        visible = true,
        executable = executable,
        landmark = landmark == true,
        rawLabelKey = _rawLabelKey(action),
    }
end

local function _buildLegality(unit, plot, activePlayer, plotIndices)
    local actions = {}
    local seen = {}
    local player = Players and Players[activePlayer]
    if not unit or not GameInfoActions then
        return { plotIndices = plotIndices, actions = actions }
    end

    local function _add(entry)
        if not entry then return end
        local key = tostring(entry.index) .. ":" .. tostring(entry.plotIndex)
            .. ":" .. (entry.landmark and "lm" or "ga")
        if seen[key] then return end
        seen[key] = true
        actions[#actions + 1] = entry
    end

    for iAction = 0, #GameInfoActions, 1 do
        local action = GameInfoActions[iAction]
        if action and action.Visible then
            for _, pi in ipairs(plotIndices) do
                _add(_probeAction(iAction, action, pi, player, false))
                _add(_probeAction(iAction, action, pi, player, true))
            end
        end
    end

    table.sort(actions, function(a, b)
        if a.index ~= b.index then return a.index < b.index end
        if a.plotIndex ~= b.plotIndex then return a.plotIndex < b.plotIndex end
        if a.landmark ~= b.landmark then return (not a.landmark) and b.landmark end
        return (a.type or "") < (b.type or "")
    end)

    return { plotIndices = plotIndices, actions = actions }
end

local function _buildActionMask(legality)
    local byIndex = {}
    local byType = {}
    local orderedTypes = {}
    local seenTypes = {}
    local executableCount, visibleCount = 0, 0

    for _, entry in ipairs(legality.actions or {}) do
        visibleCount = visibleCount + 1
        local idx = entry.index
        local prev = byIndex[idx]
        if not prev or (entry.executable and not prev.executable) then
            byIndex[idx] = {
                visible = entry.visible,
                executable = entry.executable,
                plotIndex = entry.plotIndex,
                type = entry.type,
                landmark = entry.landmark,
            }
        end
        local t = entry.type
        if t then
            local tp = byType[t]
            if not tp or (entry.executable and not tp.executable) then
                byType[t] = {
                    visible = entry.visible,
                    executable = entry.executable,
                    index = idx,
                }
            end
            if not seenTypes[t] then
                seenTypes[t] = true
                orderedTypes[#orderedTypes + 1] = t
            end
        end
    end

    for _, state in pairs(byIndex) do
        if state.executable then executableCount = executableCount + 1 end
    end

    table.sort(orderedTypes)

    return {
        byIndex = byIndex,
        byType = byType,
        orderedTypes = orderedTypes,
        visibleCount = visibleCount,
        executableCount = executableCount,
    }
end

local function _mergeSnapshot(raw, derived, actionMask, visibilityState, opts)
    if not raw then return nil end
    local snap = {}
    for k, v in pairs(raw) do snap[k] = v end
    snap.statusFlags = {
        automated = derived.automated,
        embarked = derived.embarked,
        fortified = derived.fortified,
        trade = derived.trade,
        sleeping = derived.sleeping,
    }
    snap.canPromote = derived.canPromote == true
    snap.orbital = {
        active = derived.orbitalActive,
        turnsUntil = derived.orbitalTurnsUntil,
    }
    snap.actionsAvailable = actionMask.executableCount
    snap.actionTypes = actionMask.orderedTypes
    snap.visibility = visibilityState.visibility
    if visibilityState.unitId then snap.unitId = visibilityState.unitId end
    if visibilityState.nameKey and not snap.nameKey then snap.nameKey = visibilityState.nameKey end
    if visibilityState.role then snap.role = visibilityState.role end
    if visibilityState.hp then snap.hp = visibilityState.hp end
    if visibilityState.maxHp then snap.maxHp = visibilityState.maxHp end
    if visibilityState.combat then snap.combat = visibilityState.combat end
    if opts and opts.stackIndex then snap.stackIndex = opts.stackIndex end
    if opts and opts.stackSize then snap.stackSize = opts.stackSize end
    if opts and opts.includePlot and visibilityState.plotIndex then
        snap.plot = {
            plotIndex = visibilityState.plotIndex,
            x = visibilityState.x,
            y = visibilityState.y,
            visibility = visibilityState.visibility,
            hidden = visibilityState.hidden,
        }
    elseif opts and opts.includePlot and raw.plotIndex then
        snap.plot = {
            plotIndex = raw.plotIndex,
            x = raw.x,
            y = raw.y,
            visibility = visibilityState.visibility,
            hidden = visibilityState.hidden == true,
        }
    end
    return snap
end

function Truth.resolve(unit, plot, activePlayer, activeTeam, opts)
    if not unit then return nil end
    opts = opts or {}
    activePlayer = _activePlayer(activePlayer)
    activeTeam = _activeTeam(activePlayer, activeTeam)
    plot = _resolvePlot(unit, plot)

    local owner = safe(function() return unit:GetOwner() end, nil)
    local derived = _derivedState(unit)
    local visibilityState = _visibilityState(unit, plot, activePlayer)

    if visibilityState.hidden then
        return {
            snapshot = nil,
            raw = nil,
            legality = { plotIndices = {}, actions = {} },
            actionMask = {
                byIndex = {},
                byType = {},
                orderedTypes = {},
                visibleCount = 0,
                executableCount = 0,
            },
            derivedState = derived,
            visibilityState = visibilityState,
            ownerId = owner,
            activePlayer = activePlayer,
            activeTeam = activeTeam,
            truthGeneration = _generation,
        }
    end

    local raw = CivBEAccess_Unit.rawSnapshot(unit, opts)
    if raw and plot and plot.GetPlotIndex then
        raw.plotIndex = safe(function() return plot:GetPlotIndex() end, raw.plotIndex)
        raw.x = safe(function() return plot:GetX() end, raw.x)
        raw.y = safe(function() return plot:GetY() end, raw.y)
    end

    local plotIndices = _plotIndices(plot, unit)
    local legality = _buildLegality(unit, plot, activePlayer, plotIndices)
    local actionMask = _buildActionMask(legality)

    if owner ~= activePlayer then
        local snap = _mergeSnapshot(raw, derived, actionMask, visibilityState, opts)
        if visibilityState.visibility ~= WorldVisibility.VISIBLE then
            snap = {
                visibility = visibilityState.visibility,
                role = visibilityState.role,
                nameKey = visibilityState.nameKey,
                ownerId = visibilityState.ownerId,
            }
        end
        return {
            snapshot = snap,
            raw = raw,
            legality = legality,
            actionMask = actionMask,
            derivedState = derived,
            visibilityState = visibilityState,
            ownerId = owner,
            activePlayer = activePlayer,
            activeTeam = activeTeam,
            truthGeneration = _generation,
        }
    end

    if opts.includePlot and plot and WorldVisibility.filterPlot and activePlayer >= 0 then
        local ps = WorldVisibility.filterPlot(activePlayer, plot)
        if ps then
            visibilityState.plotSnap = ps
            visibilityState.plotIndex = ps.plotIndex
            visibilityState.x = ps.x
            visibilityState.y = ps.y
        end
    end

    local snapshot = _mergeSnapshot(raw, derived, actionMask, visibilityState, opts)
    if visibilityState.plotSnap and opts.includePlot then
        snapshot.plot = visibilityState.plotSnap
    end

    return {
        snapshot = snapshot,
        raw = raw,
        legality = legality,
        actionMask = actionMask,
        derivedState = derived,
        visibilityState = visibilityState,
        ownerId = owner,
        activePlayer = activePlayer,
        activeTeam = activeTeam,
        truthGeneration = _generation,
    }
end

function Truth.actionRecords(truth)
    local records = {}
    if not truth or not truth.legality then return records end
    local seen = {}
    for _, entry in ipairs(truth.legality.actions or {}) do
        local id = "game-action-" .. tostring(entry.index) .. "-p" .. tostring(entry.plotIndex)
        if entry.landmark then id = id .. "-lm" end
        if not seen[id] then
            seen[id] = true
            records[#records + 1] = {
                id = id,
                index = entry.index,
                actionType = entry.type,
                type = entry.type,
                rawLabelKey = entry.rawLabelKey,
                canExecute = entry.executable,
                canDo = entry.executable,
                landmark = entry.landmark,
                plotIndex = entry.plotIndex,
            }
        end
    end
    table.sort(records, function(a, b)
        return (a.rawLabelKey or a.type or "") < (b.rawLabelKey or b.type or "")
    end)
    return records
end

print("CivBEAccess dev: CivBEAccess_UnitTruth loaded.")
