-- CivBEAccess_UnitActions.lua
-- Unit selection, action registry, direct commands, and movement dispatcher.
if CivBEAccess_UnitActions then return end
CivBEAccess_UnitActions = {}

include("CivBEAccess_Speech")
include("CivBEAccess_BaseMenu")
include("CivBEAccess_MapCursor")
include("CivBEAccess_Targeting")
include("CivBEAccess_ActionCollector")
include("CivBEAccess_Unit")

local UnitActions = CivBEAccess_UnitActions
local Menu = CivBEAccess_BaseMenu
local Targeting = CivBEAccess_Targeting

local _pendingMove = nil

local ALT_TYPES = {
    SENTRY  = { "MISSION_ALERT" },
    SLEEP   = { "MISSION_FORTIFY", "MISSION_SLEEP" },
    WAKE    = { "COMMAND_WAKE", "MISSION_WAKE", "COMMAND_CANCEL", "COMMAND_STOP_AUTOMATION" },
    SKIP    = { "MISSION_SKIP" },
    HEAL    = { "MISSION_HEAL" },
    RANGED  = { "INTERFACEMODE_RANGE_ATTACK", "INTERFACEMODE_AIRSTRIKE" },
    MOVE_TO = { "INTERFACEMODE_MOVE_TO" },
    LAUNCH  = { "INTERFACEMODE_LAUNCH_ORBITAL_UNIT" },
    ORBITAL_STRIKE = { "INTERFACEMODE_ORBITAL_ATTACK", "INTERFACEMODE_CITY_ORBITAL_ATTACK" },
    PILLAGE = { "MISSION_PILLAGE" },
    UPGRADE = { "COMMAND_UPGRADE" },
}

UnitActions.ALT_TYPES = ALT_TYPES

local function _log(msg)
    if Speech and Speech.logDev then Speech.logDev("UNIT " .. tostring(msg))
    else print("CivBEAccess dev: UNIT " .. tostring(msg)) end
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
    return owner, id
end

local function _samePending(owner, id, x, y, dir)
    return _pendingMove
        and _pendingMove.owner == owner
        and _pendingMove.id == id
        and _pendingMove.x == x
        and _pendingMove.y == y
        and _pendingMove.dir == dir
end

local function _clearPendingMove()
    _pendingMove = nil
end

local function _hasEnemyUnit(plot, activeID)
    if not plot or not plot.GetNumUnits then return false end
    local n = plot:GetNumUnits()
    if not n or n < 1 then return false end
    for i = 0, n - 1 do
        local unit = plot:GetUnit(i)
        if unit and unit.GetOwner and unit:GetOwner() ~= activeID then
            return true
        end
    end
    return false
end

local function _canMoveInto(unit, plot)
    if not unit or not plot then return true, nil end
    if plot.IsImpassable and plot:IsImpassable() then
        return false, "impassable"
    end
    if unit.CanMoveInto then
        local ok, can = pcall(function() return unit:CanMoveInto(plot, false, false, false) end)
        if ok and not can then return false, "cannot_enter" end
    end
    return true, nil
end

function UnitActions.buildActionRecords()
    if CivBEAccess_ActionCollector and CivBEAccess_ActionCollector.collect then
        return CivBEAccess_ActionCollector.collect(_selectedUnit())
    end
    return {}
end

local function _executeRecord(rec)
    if not rec then return false end
    _clearPendingMove()
    if not (rec.canExecute or rec.canDo) then
        Speech.announce("action_denied", { rawLabelKey = rec.rawLabelKey, actionType = rec.actionType })
        _log("refused " .. tostring(rec.type))
        return true
    end
    if rec.type == "INTERFACEMODE_MOVE_TO" then
        Targeting.enter({
            kind = "move",
            labelKind = "move_target",
            actionIndex = rec.index,
            commitKind = "move_ordered",
        })
        -- Route subsequent keys to Targeting.handleKey. Without this the
        -- TargetSelector handler is never pushed, so arrows/Enter go to the
        -- world cursor instead of the target cursor (move never commits).
        if _acc_wv_pushTarget then _acc_wv_pushTarget() end
        return true
    end
    if rec.type == "INTERFACEMODE_RANGE_ATTACK" or rec.type == "INTERFACEMODE_AIRSTRIKE" then
        Targeting.enter({
            kind = "ranged",
            labelKind = "attack_target",
            actionIndex = rec.index,
            commitKind = "attack_ordered",
            rawLabelKey = rec.rawLabelKey,
        })
        if _acc_wv_pushTarget then _acc_wv_pushTarget() end
        return true
    end
    if rec.type == "INTERFACEMODE_LAUNCH_ORBITAL_UNIT"
            or rec.type == "INTERFACEMODE_ORBITAL_ATTACK"
            or rec.type == "INTERFACEMODE_CITY_ORBITAL_ATTACK" then
        Targeting.enter({
            kind = "interface",
            labelKind = "targeting",
            actionIndex = rec.index,
            commitKind = "targeting",
            rawLabelKey = rec.rawLabelKey,
        })
        if _acc_wv_pushTarget then _acc_wv_pushTarget() end
        return true
    end
    if rec.landmark and rec.plotIndex ~= nil then
        local player = Players[Game.GetActivePlayer()]
        if player and player.HandleLandmarkAction then
            local okLM, errLM = pcall(function()
                player:HandleLandmarkAction(rec.index, rec.plotIndex)
            end)
            if okLM then
                Speech.announce("action_ok", { rawLabelKey = rec.rawLabelKey, actionType = rec.actionType })
                _log("landmark " .. tostring(rec.plotIndex))
                return true
            end
            _log("ERROR landmark " .. tostring(errLM))
        end
    end
    local ok, err = pcall(function() Game.HandleAction(rec.index) end)
    if not ok then
        _log("ERROR execute " .. tostring(rec.type) .. ": " .. tostring(err))
        Speech.announce("action_fail", { rawLabelKey = rec.rawLabelKey, actionType = rec.actionType })
    else
        Speech.announce("action_ok", { rawLabelKey = rec.rawLabelKey, actionType = rec.actionType })
        _log("execute " .. tostring(rec.type))
    end
    return true
end

function UnitActions.openActionMenu()
    local records = UnitActions.buildActionRecords()
    if #records == 0 then
        Speech.announce("no_actions")
        return true
    end
    local items = {}
    for _, rec in ipairs(records) do
        items[#items + 1] = Menu.item(Speech.render("action_label", rec), function()
            return _executeRecord(rec)
        end, {
            id = rec.id,
            disabled = not rec.canDo,
            disabledReason = "Not available.",
            meta = rec,
        })
    end
    Menu.open({
        id = "unit-actions",
        items = items,
        label = "Actions",
        speakDescription = false,
        helpTextKey = "unit_actions_menu_help",
    })
    _log("menu flat records=" .. tostring(#records))
    return true
end

local function _findActionByTypes(types)
    local records = UnitActions.buildActionRecords()
    for _, typ in ipairs(types) do
        for _, rec in ipairs(records) do
            if rec.type == typ then return rec end
        end
    end
    return nil
end

function UnitActions.executeFirstActionOfTypes(types)
    local unit = _selectedUnit()
    if not unit then
        Speech.announce("no_unit")
        return true
    end
    local rec = _findActionByTypes(types)
    if not rec then
        Speech.announce("no_matching_action")
        _log("refused no-matching-action")
        return true
    end
    return _executeRecord(rec)
end

function UnitActions.renameSelectedUnit()
    local unit = _selectedUnit()
    if not unit then
        Speech.announce("no_unit")
        return true
    end
    local ok, err = pcall(function()
        Events.SerialEventGameMessagePopup({
            Type = ButtonPopupTypes.BUTTONPOPUP_RENAME_UNIT,
            Data1 = unit:GetID(),
            Data2 = -1,
            Data3 = -1,
            Option1 = false,
            Option2 = false,
        })
    end)
    if not ok then
        _log("ERROR rename popup: " .. tostring(err))
        Speech.announce("rename_unavailable")
        return true
    end
    Speech.announce("rename_unit")
    _log("rename")
    return true
end

function UnitActions.speakSelectedUnitInfo()
    local unit = _selectedUnit()
    if not unit then return false end
    Speech.announce("unit_dossier", CivBEAccess_Unit.snapshot(unit, { includePlot = true }))
    return true
end

function UnitActions.recenterSelectedUnit()
    local unit = _selectedUnit()
    if not unit then
        Speech.announce("no_unit")
        return true
    end
    local plot = nil
    if unit.Plot then pcall(function() plot = unit:Plot() end) end
    if not plot and unit.GetX and unit.GetY and Map and Map.GetPlot then
        pcall(function() plot = Map.GetPlot(unit:GetX(), unit:GetY()) end)
    end
    if not plot then
        Speech.announce("unit_location_unavailable")
        return true
    end
    MapCursor.setPlot(plot)
    pcall(function() UI.LookAt(plot, 0) end)
    local snap = CivBEAccess_Unit.snapshot(unit)
    if snap and CivBEMap_Scanner and CivBEMap_Scanner.plotIndex then
        snap.plot = CivBEMap_Scanner.plotIndex(plot)
        Speech.announce("unit_recenter", snap)
    end
    _log("recenter")
    return true
end

local function _selectUnit(unit)
    if not unit then return false end
    local ok = false
    if UI and UI.SelectUnit then
        ok = pcall(function() UI.SelectUnit(unit) end)
    end
    if not ok and UI and UI.LocationSelect and unit.Plot then
        local plot = unit:Plot()
        ok = pcall(function() UI.LocationSelect(plot, false, false, false) end)
    end
    return ok == true
end

function UnitActions.openCityMenu(city)
    if not city then return false end
    local nameKey = city.GetNameKey and city:GetNameKey() or nil
    local cid = nil
    pcall(function() cid = city:GetID() end)
    if cid == nil then
        Speech.announce("city_unavailable")
        return true
    end
    Menu.open({
        id = "city-actions",
        label = Speech.render("city_menu_title", { nameKey = nameKey }),
        speakDescription = false,
        helpTextKey = "city_menu_help",
        items = {
            Menu.item(Speech.render("city_menu_action", { actionId = "production" }), function()
                local ok, err = pcall(function()
                    Events.SerialEventGameMessagePopup({
                        Type = ButtonPopupTypes.BUTTONPOPUP_CHOOSEPRODUCTION,
                        Data1 = cid,
                        Data2 = -1,
                        Data3 = -1,
                        Option1 = false,
                        Option2 = false,
                    })
                end)
                if not ok then _log("production popup " .. tostring(err)) end
                Menu.dismissWithoutSpeech()
                Speech.announce("city_production", { ok = ok })
                return true
            end),
            Menu.item(Speech.render("city_menu_action", { actionId = "screen" }), function()
                Menu.dismissWithoutSpeech()
                local opened = false
                if UI and UI.SelectCity then
                    opened = pcall(function() UI.SelectCity(city) end) or opened
                end
                if not opened and UI and UI.SetHeadSelectedCity then
                    opened = pcall(function() UI.SetHeadSelectedCity(city) end) or opened
                end
                Speech.announce("city_screen", { opened = opened })
                return true
            end),
            Menu.item(Speech.render("city_menu_action", { actionId = "info" }), function()
                local plot = nil
                pcall(function() plot = city:Plot() end)
                if plot and MapCursor and MapCursor.setPlot then
                    MapCursor.setPlot(plot)
                end
                if MapCursor and MapCursor.cityTier then
                    MapCursor.cityTier(2)
                end
                return true
            end),
            Menu.item(Speech.render("city_menu_action", { actionId = "citizens" }), function()
                Speech.announce("city_citizen_hint")
                return true
            end),
            Menu.item(Speech.render("city_menu_action", { actionId = "exit" }), function()
                Menu.dismissWithoutSpeech()
                return true
            end),
        },
    })
    return true
end

function UnitActions.activateCursorTile()
    local plot = MapCursor.currentPlot and MapCursor.currentPlot()
    if not plot then return false end
    local activeID = Game.GetActivePlayer()
    local n = plot.GetNumUnits and plot:GetNumUnits() or 0
    if n <= 0 then
        local city = plot.GetPlotCity and plot:GetPlotCity()
        if city and city:GetOwner() == activeID then
            return UnitActions.openCityMenu(city)
        end
        return MapCursor.activateTile()
    end
    local units = {}
    for i = 0, n - 1 do
        local unit = plot:GetUnit(i)
        if unit and unit.GetOwner and unit:GetOwner() == activeID then
            units[#units + 1] = unit
        end
    end
    if #units == 0 then
        local city = plot.GetPlotCity and plot:GetPlotCity()
        if city and city:GetOwner() == activeID then
            return UnitActions.openCityMenu(city)
        end
        return MapCursor.activateTile()
    end
    if #units == 1 then
        if _selectUnit(units[1]) then
            Speech.announce("unit_selected", {
                snap = CivBEAccess_Unit.snapshot(units[1]),
                context = CivBEAccess_Unit.selectionContext(units[1], plot),
            })
            return true
        end
        return MapCursor.activateTile()
    end
    local items = {}
    for idx, unit in ipairs(units) do
        local entry = CivBEAccess_Unit.pickerEntry(unit, idx, #units)
        local label = Speech.render("picker_label", entry)
        items[#items + 1] = Menu.item(label, function()
            _selectUnit(unit)
            Speech.announce("unit_selected", {
                snap = CivBEAccess_Unit.snapshot(unit),
                context = CivBEAccess_Unit.selectionContext(unit, plot),
            })
            Menu.close()
            return true
        end)
    end
    Speech.announce("unit_picker_open", { count = #units })
    Menu.open({
        id = "unit-picker",
        label = "Unit picker",
        items = items,
    }, "unit-picker")
    return true
end

function UnitActions.directMove(dir)
    local unit = _selectedUnit()
    if not unit then
        Speech.announce("no_unit")
        return true
    end
    if DomainTypes and unit.GetDomainType and unit:GetDomainType() == DomainTypes.DOMAIN_AIR then
        Speech.announce("air_units_targeting")
        return true
    end
    if unit.MovesLeft and unit:MovesLeft() <= 0 then
        Speech.announce("out_of_movement")
        return true
    end
    local x = unit.GetX and unit:GetX()
    local y = unit.GetY and unit:GetY()
    if x == nil or y == nil then
        Speech.announce("unit_location_unavailable")
        return true
    end
    local target = Map.PlotDirection(x, y, dir)
    if not target then
        Speech.announce("edge_of_map")
        return true
    end
    local can, reason = _canMoveInto(unit, target)
    if not can then
        _clearPendingMove()
        Speech.announce("move_blocked", { reasonCode = reason })
        _log("move refused " .. tostring(reason))
        return true
    end
    local owner, id = _unitIdentity(unit)
    local tx, ty = target:GetX(), target:GetY()
    local activeID = Game.GetActivePlayer()
    if _hasEnemyUnit(target, activeID) and not _samePending(owner, id, tx, ty, dir) then
        _pendingMove = { owner = owner, id = id, x = tx, y = ty, dir = dir }
        local plotSnap = CivBEMap_Scanner and CivBEMap_Scanner.plotIndex and CivBEMap_Scanner.plotIndex(target)
        Speech.announce("move_enemy_confirm", { plot = plotSnap })
        _log("move confirm " .. tostring(tx) .. "," .. tostring(ty))
        return true
    end
    _clearPendingMove()
    local ok, err = pcall(function()
        Game.SelectionListGameNetMessage(
            GameMessageTypes.GAMEMESSAGE_PUSH_MISSION,
            GameInfoTypes.MISSION_MOVE_TO,
            tx, ty, 0, false, false)
    end)
    if not ok then
        _log("ERROR direct move: " .. tostring(err))
        Speech.announce("move_failed")
        return true
    end
    local moves = unit.MovesLeft and unit:MovesLeft() or nil
    local plotSnap = CivBEMap_Scanner and CivBEMap_Scanner.plotIndex and CivBEMap_Scanner.plotIndex(target)
    Speech.announce("move_ok", { plot = plotSnap, movesRemaining = moves })
    _log("move " .. tostring(tx) .. "," .. tostring(ty))
    return true
end

local function _doControlByNames(names)
    for _, name in ipairs(names) do
        local control = nil
        pcall(function() control = GameInfoTypes[name] end)
        if control then
            -- #region agent log
            pcall(function()
                local openfn = io and io.open
                if type(openfn) ~= "function" then return end
                local p = ""
                if os and type(os.getenv) == "function" then
                    p = os.getenv("USERPROFILE") or ""
                end
                if p == "" then return end
                local ts = 1
                if math and type(math.floor) == "function" and os and type(os.time) == "function" then
                    local okMs, ms = pcall(function()
                        return math.floor(os.time() * 1000)
                    end)
                    if okMs and type(ms) == "number" then ts = ms end
                end
                local f = openfn(p .. "\\Documents\\beyond earth\\.claude\\debug-77d226.log", "a")
                if not f then return end
                f:write(string.format(
                    '{"sessionId":"77d226","hypothesisId":"H_CTRL","location":"UnitActions:_doControlByNames","message":"attempt","timestamp":%d,"data":{"name":"%s"}}\n',
                    ts,
                    name:gsub('"', '')
                ))
                f:close()
            end)
            -- #endregion agent log
            local okCtrl = false
            pcall(function()
                Game.DoControl(control)
                okCtrl = true
            end)
            if okCtrl then return true end
        end
    end
    return false
end

function UnitActions.cycleUnits(delta, allOwned)
    _clearPendingMove()
    if allOwned then
        local player = Players[Game.GetActivePlayer()]
        if player and player.Units and UI and UI.SelectUnit then
            local list = {}
            for unit in player:Units() do
                list[#list + 1] = unit
            end
            table.sort(list, function(a, b)
                local aid = a.GetID and a:GetID() or 0
                local bid = b.GetID and b:GetID() or 0
                return aid < bid
            end)
            if #list > 0 then
                local current = _selectedUnit()
                local _, currentID = _unitIdentity(current)
                local idx = 1
                for i, unit in ipairs(list) do
                    local _, uid = _unitIdentity(unit)
                    if uid == currentID then idx = i; break end
                end
                idx = ((idx - 1 + delta) % #list) + 1
                _selectUnit(list[idx])
                pcall(function()
                    local plot = list[idx] and list[idx].GetPlot and list[idx]:GetPlot()
                    if plot and MapCursor and MapCursor.setPlot then
                        MapCursor.setPlot(plot)
                    end
                end)
                local plot = list[idx] and list[idx].GetPlot and list[idx]:GetPlot()
                local snap = CivBEAccess_Unit.snapshot(list[idx])
                Speech.announce("unit_selected", {
                    snap = CivBEAccess_Unit.snapshot(list[idx]),
                    context = CivBEAccess_Unit.selectionContext(list[idx], plot),
                })
                _log("cycle owned")
                return true
            end
        end
        Speech.announce("no_owned_units")
        return true
    end
    local names = nil
    if delta >= 0 then
        names = {
            "CONTROL_NEXTUNIT",
            "CONTROL_NEXT_UNIT",
            "CONTROL_NEXT_ACTIVE_UNIT",
            "CONTROL_NEXT_IDLE_UNIT",
            "CONTROL_NEXT_SELECTION",
            "CONTROL_NEXT_SELECTION_UNIT",
            "CONTROL_NEXT_READY_UNIT",
        }
    else
        names = {
            "CONTROL_PREVUNIT",
            "CONTROL_PREV_UNIT",
            "CONTROL_PREVIOUSUNIT",
            "CONTROL_PREVIOUS_UNIT",
            "CONTROL_PREVIOUS_IDLE_UNIT",
            "CONTROL_PREV_ACTIVE_UNIT",
        }
    end
    if _doControlByNames(names) then
        pcall(function()
            local u = _selectedUnit()
            local plot = u and u.GetPlot and u:GetPlot()
            if plot and MapCursor and MapCursor.setPlot then
                MapCursor.setPlot(plot)
            end
        end)
        local u = _selectedUnit()
        local plot = u and u.GetPlot and u:GetPlot()
        if u then
            local snap = CivBEAccess_Unit.snapshot(u)
            Speech.announce("unit_selected", {
                snap = CivBEAccess_Unit.snapshot(u),
                context = CivBEAccess_Unit.selectionContext(u, plot),
            })
        end
        _log("cycle orders")
        return true
    end
    Speech.announce("unit_cycling_unavailable")
    return true
end

function UnitActions.enterMoveTargetMode()
    return UnitActions.executeFirstActionOfTypes(ALT_TYPES.MOVE_TO)
end

function UnitActions.enterRangedTargetMode()
    return UnitActions.executeFirstActionOfTypes(ALT_TYPES.RANGED)
end

print("CivBEAccess dev: Unit action dispatcher loaded.")
