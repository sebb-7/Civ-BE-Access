-- CivBEAccess_GameEvents.lua
-- Side effects for unit selection (menus, cursor). All gameplay speech routes through EventStream.
if CivBEAccess_GameEvents then return end
CivBEAccess_GameEvents = true

_acc_unit_actions     = _acc_unit_actions or {}
_acc_action_cursor    = _acc_action_cursor or 0
_acc_action_menu_open = _acc_action_menu_open or false
_acc_menu_depth       = _acc_menu_depth or "root"
_acc_menu_group_idx   = _acc_menu_group_idx or 1

pcall(function() include("CivBEAccess_MapCursor") end)

local function _logDev(msg)
    if Speech and Speech.logDev then Speech.logDev("GAMEEVENT " .. tostring(msg))
    else print("CivBEAccess dev: GAMEEVENT " .. tostring(msg)) end
end

local function _clearUnitActionState()
    if _acc_unit_actions then _acc_unit_actions = {} end
    if _acc_action_cursor then _acc_action_cursor = 0 end
    if _acc_action_menu_open then _acc_action_menu_open = false end
    if _acc_menu_depth then _acc_menu_depth = "root" end
    if _acc_menu_group_idx then _acc_menu_group_idx = 1 end
    if _acc_action_groups then _acc_action_groups = {} end
end

local function _onUnitSelectionChanged(playerID, unitID, hexX, hexY, bSelected, bEditable)
    if not bSelected then
        _clearUnitActionState()
        if EventStream and EventStream.clearSelectionDedupe then EventStream.clearSelectionDedupe() end
        return
    end
    if playerID ~= Game.GetActivePlayer() then return end

    if CivBEAccess_BaseMenu and CivBEAccess_BaseMenu.dismissWithoutSpeech then
        CivBEAccess_BaseMenu.dismissWithoutSpeech()
    end
    _clearUnitActionState()

    local ok, err = pcall(function()
        local player = Players[playerID]
        local unit   = player and player:GetUnitByID(unitID)
        if not unit then return end

        pcall(function()
            if MapCursor and MapCursor.setPlot then
                MapCursor.setPlot(unit:GetPlot())
            end
        end)

        if EventStream and EventStream.onUnitSelectionChanged then
            EventStream.onUnitSelectionChanged(playerID, unitID, hexX, hexY, bSelected, bEditable)
        end
    end)
    if not ok then
        _logDev("ERROR UnitSelectionChanged: " .. tostring(err))
    end
end

pcall(function() Events.UnitSelectionChanged.Add(_onUnitSelectionChanged) end)

pcall(function()
    include("CivBEAccess_EventStream")
    include("CivBEAccess_EventSpeech")
    if EventStream and EventStream.installHooks then
        EventStream.installHooks()
    end
end)

print("CivBEAccess dev: GameEvents loaded (EventStream gateway).")
