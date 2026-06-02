-- CivBEAccess_Targeting.lua
-- Generic keyboard targeting state machine for unit actions.
if CivBEAccess_Targeting then return end
CivBEAccess_Targeting = {}

include("CivBEAccess_Speech")
include("CivBEAccess_MapCursor")
include("CivBEAccess_Keys")

local Targeting = CivBEAccess_Targeting

local _state = nil

local function _log(msg)
    if Speech and Speech.logDev then Speech.logDev("TARGET " .. tostring(msg))
    else print("CivBEAccess dev: TARGET " .. tostring(msg)) end
end

function Targeting.dismissQuiet()
    _state = nil
end

local function _selectedUnit()
    if UI and UI.GetHeadSelectedUnit then
        return UI.GetHeadSelectedUnit()
    end
    return nil
end

local function _unitIdentity(unit)
    if not unit then return nil end
    local owner = nil
    local id = nil
    pcall(function() owner = unit:GetOwner() end)
    pcall(function() id = unit:GetID() end)
    if owner == nil or id == nil then return nil end
    return { owner = owner, id = id }
end

local function _resolveUnit(identity)
    if not identity or not Players or not Players[identity.owner] then return nil end
    local player = Players[identity.owner]
    if player.GetUnitByID then
        local ok, unit = pcall(function() return player:GetUnitByID(identity.id) end)
        if ok then return unit end
    end
    return nil
end

local function _unitPlot(unit)
    if not unit then return nil end
    if unit.Plot then
        local ok, plot = pcall(function() return unit:Plot() end)
        if ok and plot then return plot end
    end
    if unit.GetX and unit.GetY and Map and Map.GetPlot then
        local ok, plot = pcall(function() return Map.GetPlot(unit:GetX(), unit:GetY()) end)
        if ok then return plot end
    end
    return nil
end

local function _targetPlot()
    if not _state or not Map or not Map.GetPlot then return nil end
    return Map.GetPlot(_state.x, _state.y)
end

local function _describePlot(plot)
    if MapCursor and MapCursor.describePlot then
        local ok, msg = pcall(MapCursor.describePlot, plot)
        if ok and msg and msg ~= "" then return msg end
    end
    if plot then
        return "Target " .. tostring(plot:GetX()) .. ", " .. tostring(plot:GetY()) .. "."
    end
    return "Target unavailable."
end

local function _enterCursor(plot)
    if plot and MapCursor and MapCursor.setPlot then
        MapCursor.setPlot(plot)
    end
    if plot and UI and UI.LookAt then
        local ok, err = pcall(function() UI.LookAt(plot, 0) end)
        if not ok then
            _log("ERROR LookAt " .. tostring(err))
        end
    end
end

local function _preview()
    if not _state then return false end
    local plot = _targetPlot()
    if not plot then
        Speech.speakInterrupt("Target unavailable.")
        return true
    end
    local unit = _resolveUnit(_state.unit)
    local ok, msg = pcall(function()
        if _state.preview then
            return _state.preview(unit, plot, _state)
        end
        return _describePlot(plot)
    end)
    if not ok then
        _log("ERROR preview " .. tostring(msg))
        Speech.speakInterrupt("Preview unavailable.")
    else
        Speech.speakInterrupt((msg and msg ~= "") and msg or _describePlot(plot))
    end
    _log("preview " .. tostring(_state.kind) .. " xy=" .. tostring(_state.x) .. "," .. tostring(_state.y))
    return true
end

local function _commit(queue)
    if not _state then return false end
    local state = _state
    local unit = _resolveUnit(state.unit)
    local plot = _targetPlot()
    _state = nil
    if not unit then
        Speech.speakInterrupt("Source unit unavailable.")
        _log("commit refused no-source")
        return true
    end
    if not plot then
        Speech.speakInterrupt("Target unavailable.")
        _log("commit refused no-target")
        return true
    end
    local ok, err = pcall(function()
        if state.commit then
            state.commit(unit, plot, queue, state)
        elseif state.kind == "move" or state.kind == "ranged" then
            if UI and UI.LocationSelect then
                UI.LocationSelect(plot, false, false, false)
            end
            local interfaceMode = UI and UI.GetInterfaceMode and UI.GetInterfaceMode() or nil
            local missionType = GameInfoTypes.MISSION_MOVE_TO
            if interfaceMode ~= nil and GameInfo and GameInfo.InterfaceModes then
                local modeRow = GameInfo.InterfaceModes[interfaceMode]
                if modeRow and modeRow.Mission and GameInfoTypes[modeRow.Mission] then
                    missionType = GameInfoTypes[modeRow.Mission]
                end
            end
            if state.kind == "ranged" and missionType == GameInfoTypes.MISSION_MOVE_TO then
                missionType = GameInfoTypes.MISSION_RANGE_ATTACK
            end
            local canDo = true
            if UI and UI.CanDoInterfaceMode and interfaceMode ~= nil then
                canDo = UI.CanDoInterfaceMode(interfaceMode) == true
            end
            if not canDo then
                error("interface mode cannot execute mission")
            end
            local bShift = queue == true
            Game.SelectionListGameNetMessage(
                GameMessageTypes.GAMEMESSAGE_PUSH_MISSION,
                missionType,
                plot:GetX(), plot:GetY(), 0, false, bShift)
            if InterfaceModeTypes and UI and UI.SetInterfaceMode then
                UI.SetInterfaceMode(InterfaceModeTypes.INTERFACEMODE_SELECTION)
            end
        elseif state.actionIndex then
            Game.HandleAction(state.actionIndex)
            if UI and UI.LocationSelect then
                UI.LocationSelect(plot, false, false, false)
            end
        end
    end)
    if not ok then
        _log("ERROR commit " .. tostring(err))
        Speech.speakInterrupt("Could not commit target.")
        return true
    end
    local line = state.commitSpeech or state.label or "Ordered"
    if state.kind == "move" and (not state.commitSpeech or state.commitSpeech == "") then
        line = "Move ordered"
    elseif state.kind == "ranged" and (not state.commitSpeech or state.commitSpeech == "") then
        line = "Attack ordered"
    end
    Speech.speakInterrupt(line .. ".")
    _log("commit " .. tostring(state.kind) .. " queue=" .. tostring(queue == true))
    return true
end

function Targeting.enter(config)
    config = config or {}
    if CivBEAccess_BaseMenu and CivBEAccess_BaseMenu.dismissWithoutSpeech then
        CivBEAccess_BaseMenu.dismissWithoutSpeech()
    end
    local unit = config.unit or _selectedUnit()
    if not unit then
        Speech.speakInterrupt("No unit selected.")
        return true
    end
    local identity = _unitIdentity(unit)
    if not identity then
        Speech.speakInterrupt("Selected unit cannot be targeted.")
        return true
    end
    local plot = config.plot or _unitPlot(unit)
    if not plot then
        Speech.speakInterrupt("Source tile unavailable.")
        return true
    end
    _state = {
        kind = config.kind or "target",
        label = config.label or "Targeting",
        unit = identity,
        x = plot:GetX(),
        y = plot:GetY(),
        actionIndex = config.actionIndex,
        preview = config.preview,
        commit = config.commit,
        commitSpeech = config.commitSpeech,
    }
    if config.actionIndex and (config.kind == "move" or config.kind == "ranged") then
        pcall(function() Game.HandleAction(config.actionIndex) end)
    end
    _enterCursor(plot)
    if CivBEAccess_BaseMenu and CivBEAccess_BaseMenu.playSound then
        CivBEAccess_BaseMenu.playSound("target")
    end
    Speech.speakInterrupt((_state.label or "Targeting") .. ".")
    _log("enter " .. tostring(_state.kind)
        .. " source=" .. tostring(identity.owner) .. ":" .. tostring(identity.id))
    return true
end

function Targeting.cancel()
    if not _state then return false end
    local kind = _state.kind
    _log("cancel " .. tostring(kind))
    _state = nil
    if kind == "move" then
        Speech.speakInterrupt("Move cancelled.")
    elseif kind == "ranged" then
        Speech.speakInterrupt("Attack cancelled.")
    else
        Speech.speakInterrupt("Targeting cancelled.")
    end
    return true
end

function Targeting.isActive()
    return _state ~= nil
end

function Targeting.preview()
    return _preview()
end

local function _moveCursor(dir)
    if not _state then return false end
    local plot = _targetPlot()
    if not plot then
        Speech.speakInterrupt("Target unavailable.")
        return true
    end
    local nextPlot = Map.PlotDirection(plot:GetX(), plot:GetY(), dir)
    if not nextPlot then
        Speech.speakInterrupt("Edge of map.")
        return true
    end
    _state.x, _state.y = nextPlot:GetX(), nextPlot:GetY()
    _enterCursor(nextPlot)
    Speech.speakInterrupt(_describePlot(nextPlot))
    -- Mirror the world cursor's coordinate auto-announce in target mode.
    -- _acc_announce_coords is the global toggled by Alt+K in WorldViewAccess
    -- (same InGame Lua state). Queued so it follows the terrain readout
    -- instead of cutting it off.
    if _acc_announce_coords then
        Speech.speakQueued(tostring(nextPlot:GetX()) .. ", " .. tostring(nextPlot:GetY()))
    end
    _log("cursor " .. tostring(_state.kind) .. " xy=" .. tostring(_state.x) .. "," .. tostring(_state.y))
    return true
end

function Targeting.handleKey(wParam, mods)
    if not _state then return false end
    mods = mods or {}
    local keySpace = Keys and Keys.VK_SPACE or 32
    local nk = KeyNorm(wParam)

    -- Escape via KeyIsEsc (103 on this keyboard); Enter via KeyIsEnter (102).
    -- The old `nk == 13` Enter check matched the M key (vk=13) and is gone.
    if KeyIsEsc(nk) then return Targeting.cancel() end
    if nk == keySpace or nk == 32 then return _preview() end
    if KeyIsEnter(nk) then return _commit(mods.shift == true) end

    local shift = mods.shift == true
    local dir = nil
    if     KeyIsHexNW(nk, shift) then dir = DirectionTypes.DIRECTION_NORTHWEST
    elseif KeyIsHexNE(nk, shift) then dir = DirectionTypes.DIRECTION_NORTHEAST
    elseif KeyIsHexW(nk)         then dir = DirectionTypes.DIRECTION_WEST
    elseif KeyIsHexE(nk)         then dir = DirectionTypes.DIRECTION_EAST
    elseif KeyIsHexSW(nk, shift) then dir = DirectionTypes.DIRECTION_SOUTHWEST
    elseif KeyIsHexSE(nk, shift) then dir = DirectionTypes.DIRECTION_SOUTHEAST
    end
    if dir then return _moveCursor(dir) end
    return false
end

-- Test seam: only the offline harness should ever call this. Lets a test
-- bootstrap a targeting state without exercising the full Targeting.enter
-- path (which needs a real player / unit / plot graph that the polyfill
-- does not provide).
function Targeting._setStateForTests(s)
    _state = s
end

print("CivBEAccess dev: targeting framework loaded.")
