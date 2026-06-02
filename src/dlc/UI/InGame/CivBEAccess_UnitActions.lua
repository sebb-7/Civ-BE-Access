-- CivBEAccess_UnitActions.lua
-- Unit selection, action registry, direct commands, and movement dispatcher.
if CivBEAccess_UnitActions then return end
CivBEAccess_UnitActions = {}

include("CivBEAccess_Speech")
include("CivBEAccess_BaseMenu")
include("CivBEAccess_MapCursor")
include("CivBEAccess_Targeting")

local UnitActions = CivBEAccess_UnitActions
local Menu = CivBEAccess_BaseMenu
local Targeting = CivBEAccess_Targeting

local _pendingMove = nil

local ACTION_GROUP_ORDER = {
    "Movement and targeting",
    "Orders",
    "Commands",
    "Promotions",
    "Other",
}

local ALT_TYPES = {
    SENTRY  = { "MISSION_ALERT" },
    SLEEP   = { "MISSION_FORTIFY", "MISSION_SLEEP" },
    WAKE    = { "COMMAND_WAKE", "MISSION_WAKE", "COMMAND_CANCEL", "COMMAND_STOP_AUTOMATION" },
    SKIP    = { "MISSION_SKIP" },
    HEAL    = { "MISSION_HEAL" },
    RANGED  = { "INTERFACEMODE_RANGE_ATTACK", "INTERFACEMODE_AIRSTRIKE" },
    MOVE_TO = { "INTERFACEMODE_MOVE_TO" },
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

local function _unitName(unit)
    if not unit then return "Unit" end
    local row = nil
    pcall(function() row = GameInfo.Units[unit:GetUnitType()] end)
    if row and row.Description then return Locale.Lookup(row.Description) end
    return "Unit"
end

local function _plotDescription(plot)
    if MapCursor and MapCursor.describePlot then
        local ok, msg = pcall(MapCursor.describePlot, plot)
        if ok and msg and msg ~= "" then return msg end
    end
    return "Tile"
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
        return false, "Impassable."
    end
    if unit.CanMoveInto then
        local ok, can = pcall(function() return unit:CanMoveInto(plot, false, false, false) end)
        if ok and not can then return false, "Cannot enter tile." end
    end
    return true, nil
end

local function _actionLabel(action)
    if not action then return "Action" end
    if action.TextKey and action.TextKey ~= "" then
        return Locale.ConvertTextKey(action.TextKey)
    end
    return action.Type or "Action"
end

local function _actionGroup(action)
    local t = (action and action.Type) or ""
    if string.sub(t, 1, 14) == "INTERFACEMODE_" or t == "MISSION_MOVE_TO" then
        return "Movement and targeting"
    elseif string.sub(t, 1, 8) == "MISSION_" then
        return "Orders"
    elseif string.sub(t, 1, 8) == "COMMAND_" then
        return "Commands"
    elseif action and action.SubType == ActionSubTypes.ACTIONSUBTYPE_PROMOTION then
        return "Promotions"
    end
    return "Other"
end

local function _actionRecord(iAction, action)
    local okVisible, visible = pcall(Game.CanHandleAction, iAction, 0, 1)
    if not okVisible then
        _log("ERROR action visible " .. tostring(iAction) .. ": " .. tostring(visible))
        return nil
    end
    if not visible then return nil end
    local okCan, canDo = pcall(Game.CanHandleAction, iAction)
    if not okCan then
        _log("ERROR action canDo " .. tostring(iAction) .. ": " .. tostring(canDo))
        canDo = false
    end
    return {
        id = "game-action-" .. tostring(iAction),
        index = iAction,
        type = action.Type,
        label = _actionLabel(action),
        group = _actionGroup(action),
        canDo = canDo == true,
        action = action,
    }
end

function UnitActions.buildActionRecords()
    local unit = _selectedUnit()
    if not unit then return {} end
    local records = {}
    local bHasMoves = true
    local bIsAutomated = false
    pcall(function() bHasMoves = unit:MovesLeft() > 0 end)
    pcall(function() bIsAutomated = unit:IsAutomated() end)
    for iAction = 0, #GameInfoActions, 1 do
        local action = GameInfoActions[iAction]
        if action and action.Visible then
            local show = (bHasMoves and not bIsAutomated)
                or action.Type == "COMMAND_CANCEL"
                or action.Type == "COMMAND_STOP_AUTOMATION"
                or action.SubType == ActionSubTypes.ACTIONSUBTYPE_PROMOTION
            if show then
                local rec = _actionRecord(iAction, action)
                if rec then records[#records + 1] = rec end
            end
        end
    end
    return records
end

local function _executeRecord(rec)
    if not rec then return false end
    _clearPendingMove()
    if not rec.canDo then
        Speech.speakInterrupt(rec.label .. ". Not available.")
        _log("refused " .. tostring(rec.type))
        return true
    end
    if rec.type == "INTERFACEMODE_MOVE_TO" then
        Targeting.enter({
            kind = "move",
            label = "Move target",
            actionIndex = rec.index,
            commitSpeech = "Move ordered",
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
            label = rec.label or "Attack target",
            actionIndex = rec.index,
            commitSpeech = "Attack ordered",
        })
        if _acc_wv_pushTarget then _acc_wv_pushTarget() end
        return true
    end
    local ok, err = pcall(function() Game.HandleAction(rec.index) end)
    if not ok then
        _log("ERROR execute " .. tostring(rec.type) .. ": " .. tostring(err))
        Speech.speakInterrupt(rec.label .. ". Failed.")
    else
        Speech.speakInterrupt(rec.label .. ".")
        _log("execute " .. tostring(rec.type))
    end
    return true
end

local function _recordsByGroup(records, groupName)
    local out = {}
    for _, rec in ipairs(records) do
        if rec.group == groupName then out[#out + 1] = rec end
    end
    return out
end

function UnitActions.openActionMenu()
    local records = UnitActions.buildActionRecords()
    if #records == 0 then
        Speech.speakInterrupt("No actions available.")
        return true
    end
    local items = {}
    for _, groupName in ipairs(ACTION_GROUP_ORDER) do
        local groupRecords = _recordsByGroup(records, groupName)
        for _, rec in ipairs(groupRecords) do
            items[#items + 1] = Menu.item(rec.label, function()
                return _executeRecord(rec)
            end, {
                id = rec.id,
                disabled = not rec.canDo,
                disabledReason = "Not available.",
                meta = rec,
            })
        end
    end
    Menu.open({
        id = "unit-actions",
        items = items,
        label = "Actions",
        speakDescription = false,
        helpText = ""
            .. "Flat action list opened with Tab. "
            .. "Up and Down browse. Enter activates. Escape steps back.",
    })
    _log("menu flat records=" .. tostring(#records))
    return true
end

local function _findActionByTypes(types)
    for _, typ in ipairs(types) do
        for iAction = 0, #GameInfoActions, 1 do
            local action = GameInfoActions[iAction]
            if action and action.Type == typ then
                local rec = _actionRecord(iAction, action)
                if rec then return rec end
            end
        end
    end
    return nil
end

function UnitActions.executeFirstActionOfTypes(types)
    local unit = _selectedUnit()
    if not unit then
        Speech.speakInterrupt("No unit selected.")
        return true
    end
    local rec = _findActionByTypes(types)
    if not rec then
        Speech.speakInterrupt("No matching action.")
        _log("refused no-matching-action")
        return true
    end
    return _executeRecord(rec)
end

function UnitActions.renameSelectedUnit()
    local unit = _selectedUnit()
    if not unit then
        Speech.speakInterrupt("No unit selected.")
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
        Speech.speakInterrupt("Rename unavailable.")
        return true
    end
    Speech.speakInterrupt("Rename unit.")
    _log("rename")
    return true
end

function UnitActions.speakSelectedUnitInfo()
    local unit = _selectedUnit()
    if not unit then return false end
    local parts = { _unitName(unit) }
    local hm = unit.GetMaxHitPoints and unit:GetMaxHitPoints() or 0
    local dmg = unit.GetDamage and unit:GetDamage() or 0
    local hp = hm - dmg
    if hm > 0 then parts[#parts + 1] = tostring(hp) .. " of " .. tostring(hm) .. " HP" end
    local ml = unit.MovesLeft and unit:MovesLeft()
    local mm = unit.MaxMoves and unit:MaxMoves()
    if ml and mm then parts[#parts + 1] = tostring(ml) .. " of " .. tostring(mm) .. " moves" end
    if unit.IsAutomated and unit:IsAutomated() then parts[#parts + 1] = "automated" end
    if unit.IsEmbarked and unit:IsEmbarked() then parts[#parts + 1] = "embarked" end
    if unit.IsFortified and unit:IsFortified() then parts[#parts + 1] = "fortified" end
    if unit.IsHasPromotion and GameInfo and GameInfo.UnitPromotions then
        local promos = {}
        for i = 0, #GameInfo.UnitPromotions, 1 do
            local promo = GameInfo.UnitPromotions[i]
            if promo and promo.Description and unit:IsHasPromotion(i) then
                promos[#promos + 1] = Locale.Lookup(promo.Description)
            end
        end
        if #promos > 0 then parts[#parts + 1] = "Promotions: " .. table.concat(promos, ", ") end
    end
    Speech.speakInterrupt(table.concat(parts, ". ") .. ".")
    return true
end

function UnitActions.recenterSelectedUnit()
    local unit = _selectedUnit()
    if not unit then
        Speech.speakInterrupt("No unit selected.")
        return true
    end
    local plot = nil
    if unit.Plot then pcall(function() plot = unit:Plot() end) end
    if not plot and unit.GetX and unit.GetY and Map and Map.GetPlot then
        pcall(function() plot = Map.GetPlot(unit:GetX(), unit:GetY()) end)
    end
    if not plot then
        Speech.speakInterrupt("Unit location unavailable.")
        return true
    end
    MapCursor.setPlot(plot)
    pcall(function() UI.LookAt(plot, 0) end)
    Speech.speakInterrupt(_unitName(unit) .. ". " .. _plotDescription(plot))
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
    local cname = city.GetNameKey and Locale.Lookup(city:GetNameKey()) or "City"
    local cid = nil
    pcall(function() cid = city:GetID() end)
    if cid == nil then
        Speech.speakInterrupt("City unavailable.")
        return true
    end
    Menu.open({
        id = "city-actions",
        label = cname,
        speakDescription = false,
        helpText = "City menu on Enter. F1 repeats this help.",
        items = {
            Menu.item("Choose production", function()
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
                Speech.speakInterrupt(ok and "Production." or "Production unavailable.")
                return true
            end),
            Menu.item("City screen", function()
                Menu.dismissWithoutSpeech()
                local opened = false
                if UI and UI.SelectCity then
                    opened = pcall(function() UI.SelectCity(city) end) or opened
                end
                if not opened and UI and UI.SetHeadSelectedCity then
                    opened = pcall(function() UI.SetHeadSelectedCity(city) end) or opened
                end
                Speech.speakInterrupt(opened and "City screen." or "City screen unavailable.")
                return true
            end),
            Menu.item("City info", function()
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
            Menu.item("Citizen management", function()
                Speech.speakInterrupt("Citizen management opens from the city screen.")
                return true
            end),
            Menu.item("Exit", function()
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
            Speech.speakInterrupt(_unitName(units[1]) .. " selected.")
            return true
        end
        return MapCursor.activateTile()
    end
    local items = {}
    for _, unit in ipairs(units) do
        items[#items + 1] = Menu.item(_unitName(unit), function()
            _selectUnit(unit)
            Speech.speakInterrupt(_unitName(unit) .. " selected.")
            Menu.close()
            return true
        end)
    end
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
        Speech.speakInterrupt("No unit selected.")
        return true
    end
    if DomainTypes and unit.GetDomainType and unit:GetDomainType() == DomainTypes.DOMAIN_AIR then
        Speech.speakInterrupt("Air units use targeting actions.")
        return true
    end
    if unit.MovesLeft and unit:MovesLeft() <= 0 then
        Speech.speakInterrupt("Out of movement.")
        return true
    end
    local x = unit.GetX and unit:GetX()
    local y = unit.GetY and unit:GetY()
    if x == nil or y == nil then
        Speech.speakInterrupt("Unit location unavailable.")
        return true
    end
    local target = Map.PlotDirection(x, y, dir)
    if not target then
        Speech.speakInterrupt("Edge of map.")
        return true
    end
    local can, reason = _canMoveInto(unit, target)
    if not can then
        _clearPendingMove()
        Speech.speakInterrupt(reason or "Cannot move there.")
        _log("move refused " .. tostring(reason))
        return true
    end
    local owner, id = _unitIdentity(unit)
    local tx, ty = target:GetX(), target:GetY()
    local activeID = Game.GetActivePlayer()
    if _hasEnemyUnit(target, activeID) and not _samePending(owner, id, tx, ty, dir) then
        _pendingMove = { owner = owner, id = id, x = tx, y = ty, dir = dir }
        Speech.speakInterrupt("Enemy tile. " .. _plotDescription(target) .. ". Press the same direction again to attack.")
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
        Speech.speakInterrupt("Move failed.")
        return true
    end
    local moves = unit.MovesLeft and unit:MovesLeft() or nil
    local suffix = moves and (" " .. tostring(moves) .. " moves remaining.") or ""
    Speech.speakInterrupt(_plotDescription(target) .. "." .. suffix)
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
                Speech.speakInterrupt(_unitName(list[idx]) .. " selected.")
                _log("cycle owned")
                return true
            end
        end
        Speech.speakInterrupt("No owned units found.")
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
        Speech.speakInterrupt(delta >= 0 and "Next unit." or "Previous unit.")
        _log("cycle orders")
        return true
    end
    Speech.speakInterrupt("Unit cycling unavailable.")
    return true
end

function UnitActions.enterMoveTargetMode()
    return UnitActions.executeFirstActionOfTypes(ALT_TYPES.MOVE_TO)
end

function UnitActions.enterRangedTargetMode()
    return UnitActions.executeFirstActionOfTypes(ALT_TYPES.RANGED)
end

print("CivBEAccess dev: Unit action dispatcher loaded.")
