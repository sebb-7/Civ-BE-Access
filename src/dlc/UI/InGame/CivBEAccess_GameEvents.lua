-- CivBEAccess_GameEvents.lua
-- Wires gameplay and UI events to announce unit selection, construction,
-- city capture, and alert messages.
-- Loaded by CivBEAccess_InGame_Boot.lua via include("CivBEAccess_GameEvents").
if CivBEAccess_GameEvents then return end
CivBEAccess_GameEvents = true

-- Set early so unit-selection handlers can clear menu state before WorldView loads.
_acc_unit_actions     = _acc_unit_actions or {}
_acc_action_cursor    = _acc_action_cursor or 0
_acc_action_menu_open = _acc_action_menu_open or false
_acc_menu_depth       = _acc_menu_depth or "root"
_acc_menu_group_idx   = _acc_menu_group_idx or 1

include("CivBEAccess_Speech")
pcall(function() include("CivBEAccess_MapCursor") end)

local function _logDev(msg)
    if Speech and Speech.logDev then Speech.logDev("GAMEEVENT " .. tostring(msg))
    else print("CivBEAccess dev: GAMEEVENT " .. tostring(msg)) end
end

-- ── Tick helper ──────────────────────────────────────────────────────────────
-- Returns Win32 GetTickCount() when the proxy is installed, 0 otherwise.
-- Debounce logic treats 0 as "proxy absent — skip debounce."
local function _tick()
    if CivBEAccess and CivBEAccess.GetTickCount then
        return CivBEAccess.GetTickCount()
    end
    return 0
end

-- ── Unit selection (debounced when the same unit is re-selected rapidly) ─────
local _lastSelTick   = 0
local _lastSelKey    = nil
local _DEBOUNCE_MS   = 300

local function _selectionKey(playerID, unitID)
    return tostring(playerID or -1) .. ":" .. tostring(unitID or -1)
end

local function _onUnitSelectionChanged(playerID, unitID, hexX, hexY, bSelected, bEditable)
    if not bSelected then
        if _acc_unit_actions then _acc_unit_actions = {} end
        if _acc_action_cursor then _acc_action_cursor = 0 end
        if _acc_action_menu_open then _acc_action_menu_open = false end
        if _acc_menu_depth then _acc_menu_depth = "root" end
        if _acc_menu_group_idx then _acc_menu_group_idx = 1 end
        if _acc_action_groups then _acc_action_groups = {} end
        _lastSelKey = nil
        return
    end
    if playerID ~= Game.GetActivePlayer() then return end

    local selKey = _selectionKey(playerID, unitID)
    local now = _tick()
    if now > 0 then
        if _lastSelTick > 0 and (now - _lastSelTick) < _DEBOUNCE_MS and selKey == _lastSelKey then
            return
        end
        _lastSelTick = now
        _lastSelKey = selKey
    end

    if CivBEAccess_BaseMenu and CivBEAccess_BaseMenu.dismissWithoutSpeech then
        CivBEAccess_BaseMenu.dismissWithoutSpeech()
    end

    -- Invalidate legacy globals cleared by CivBEAccess_WorldViewAccess / injector scripts.
    if _acc_unit_actions  then _acc_unit_actions  = {} end
    if _acc_action_cursor then _acc_action_cursor = 0  end
    if _acc_action_menu_open then _acc_action_menu_open = false end
    if _acc_menu_depth then _acc_menu_depth = "root" end
    if _acc_menu_group_idx then _acc_menu_group_idx = 1 end
    if _acc_action_groups then _acc_action_groups = {} end

    local ok, err = pcall(function()
        local player = Players[playerID]
        local unit   = player and player:GetUnitByID(unitID)
        if not unit then return end

        pcall(function()
            if MapCursor and MapCursor.setPlot then
                MapCursor.setPlot(unit:GetPlot())
            end
        end)

        -- Unit name from GameInfo
        local typeRow = GameInfo.Units[unit:GetUnitType()]
        local name    = typeRow and Locale.ConvertTextKey(typeRow.Description) or "Unit"

        -- Movement remaining
        local moves    = unit:MovesLeft()
        local maxMoves = unit:MaxMoves()

        -- Health (only mention if damaged).
        -- CivBE stores current HP as GetMaxHitPoints() - GetDamage().
        local maxHp = unit.GetMaxHitPoints and unit:GetMaxHitPoints() or 0
        local dmg   = unit.GetDamage       and unit:GetDamage()       or 0
        local hp    = maxHp - dmg

        local msg = name
        if moves ~= nil and maxMoves ~= nil then
            if moves == 0 then
                msg = msg .. ". No moves"
            elseif moves < maxMoves then
                msg = msg .. ". " .. tostring(moves) .. " of " .. tostring(maxMoves) .. " moves"
            end
        end
        if hp ~= nil and maxHp ~= nil and hp < maxHp then
            msg = msg .. ". " .. tostring(hp) .. "/" .. tostring(maxHp) .. " HP"
        end

        Speech.speakInterrupt(msg)
    end)
    if not ok then
        _logDev("ERROR UnitSelectionChanged: " .. tostring(err))
    end
end

pcall(function() Events.UnitSelectionChanged.Add(_onUnitSelectionChanged) end)

-- ── Build finished ────────────────────────────────────────────────────────────
-- Fires when a building or wonder completes in a city the active player owns.
local function _onBuildFinished(playerID, cityID, buildingType, plotX, plotY, bGold)
    if playerID ~= Game.GetActivePlayer() then return end
    local ok, err = pcall(function()
        local player   = Players[playerID]
        local city     = player and player:GetCityByID(cityID)
        local cityName = city and city:GetName() or ""

        local row     = GameInfo.Buildings[buildingType]
        local builtName = row and Locale.ConvertTextKey(row.Description) or "Building"

        local msg = builtName .. " complete"
        if cityName ~= "" then msg = msg .. " in " .. cityName end
        Speech.speakQueued(msg)
    end)
    if not ok then
        _logDev("ERROR BuildFinished: " .. tostring(err))
    end
end

pcall(function() GameEvents.BuildFinished.Add(_onBuildFinished) end)

-- ── City capture ──────────────────────────────────────────────────────────────
-- Fires when the active player captures a city.
local function _onCityCaptureComplete(ownerID, plotX, plotY, playerID, cityID, bCapital, bConquest)
    if playerID ~= Game.GetActivePlayer() then return end
    local ok, err = pcall(function()
        local player   = Players[playerID]
        local city     = player and player:GetCityByID(cityID)
        local cityName = city and city:GetName() or "city"
        Speech.speakQueued("Captured " .. cityName)
    end)
    if not ok then
        _logDev("ERROR CityCaptureComplete: " .. tostring(err))
    end
end

pcall(function() GameEvents.CityCaptureComplete.Add(_onCityCaptureComplete) end)

-- ── Gameplay alert messages ───────────────────────────────────────────────────
-- Announces in-game alert popups (low funds, unit needs orders, etc.).
local function _onGameplayAlert(message)
    if not message or message == "" then return end
    local ok, err = pcall(function()
        -- message may be a raw text key or already-localised string
        local text = Locale.ConvertTextKey(message)
        if not text or text == "" then text = message end
        Speech.speakQueued(text)
    end)
    if not ok then
        _logDev("ERROR GameplayAlertMessage: " .. tostring(err))
    end
end

pcall(function() Events.GameplayAlertMessage.Add(_onGameplayAlert) end)

-- ── Turn notifications ─────────────────────────────────────────────────────────
-- `Events.NotificationAdded` delivers UI notification rows faster than speech can play;
-- we pace playback on the InGame `OnUpdate` tick while chaining Firaxis behaviour.
do
    local NOTIF_GAP_MS       = 420
    local NOTIF_QUEUE_CAP    = 24
    local _notifFifo         = {}
    local _notifLastEmitTick = 0

    local function _enqueueNotifSpeak(line)
        if line == nil or line == "" then return end
        if #_notifFifo >= NOTIF_QUEUE_CAP then
            table.remove(_notifFifo, 1)
            print("ACCESSIBILITY: ERROR Notification speech queue full; dropping oldest.")
        end
        table.insert(_notifFifo, line)
    end

    local function _localeMaybe(s)
        if s == nil or s == "" then return nil end
        local text = Locale.ConvertTextKey(s)
        if text == nil or text == "" then return s end
        return text
    end

    local function _composeNotificationLine(strSummary, toolTip)
        local a = _localeMaybe(strSummary)
        local b = _localeMaybe(toolTip)
        if a and b and b ~= a then
            return a .. ". " .. b
        end
        if a then return a end
        if b then return b end
        return nil
    end

    local function _drainNotificationQueue()
        if #_notifFifo == 0 then return end
        local now = _tick()
        if now > 0 and _notifLastEmitTick > 0 and (now - _notifLastEmitTick) < NOTIF_GAP_MS then
            return
        end
        local raw = table.remove(_notifFifo, 1)
        if raw == nil or raw == "" then return end
        local spoken, speakErr = pcall(function()
            SpeakAccessible(raw, {
                interrupt = false,
                dedupe    = false,
                localize  = true,
            })
        end)
        if not spoken then
            _logDev("ERROR NotificationAdded SpeakAccessible: " .. tostring(speakErr))
            return
        end
        local tickAfter = _tick()
        _notifLastEmitTick = (tickAfter > 0) and tickAfter or (_notifLastEmitTick + NOTIF_GAP_MS)
    end

    local _firaxisInGameUpdate = OnUpdate

    --- When `ContextPtr:SetUpdate` is unavailable, enqueueing would strand lines — speak immediately instead.
    local _canPaceViaUpdate = ContextPtr ~= nil and type(ContextPtr.SetUpdate) == "function"
    local _warnedFiraxisOu  = false

    --- Firaxis: `(Id, type, toolTip, strSummary, iGameValue, iExtraGameData, ePlayer)`;
    --- some callers pass extra plot coordinates (`x`, `y`) — ignore via trailing params.
    local function _notificationHandler(_Id2, _ntype, toolTip2, strSummary2, _gv, _xd, ePlayer2, _x2, _y2)
        local okPid, pid = pcall(function() return Game.GetActivePlayer() end)
        if okPid and ePlayer2 ~= nil and tonumber(ePlayer2) ~= nil then
            if pid ~= nil and ePlayer2 ~= pid then return end
        end
        local line = _composeNotificationLine(strSummary2, toolTip2)
        if not line then return end
        if _canPaceViaUpdate then
            local okEnq, enqueueErr = pcall(_enqueueNotifSpeak, line)
            if not okEnq then
                _logDev("ERROR NotificationAdded enqueue: " .. tostring(enqueueErr))
            end
        else
            pcall(function()
                SpeakAccessible(line, { interrupt = false, dedupe = false, localize = true })
            end)
        end
    end

    local okHookNotify, hookErrNotify = pcall(function()
        Events.NotificationAdded.Add(_notificationHandler)
    end)
    if not okHookNotify then
        print("ACCESSIBILITY: ERROR NotificationAdded hook: " .. tostring(hookErrNotify))
    elseif _canPaceViaUpdate then
        --- Re-register Firaxis `OnUpdate` with a tail that drains paced notification speech.
        function OnUpdate(dt)
            if _firaxisInGameUpdate then
                local okU, errU = pcall(_firaxisInGameUpdate, dt)
                if not okU and not _warnedFiraxisOu then
                    _warnedFiraxisOu = true
                    print("ACCESSIBILITY: ERROR InGame OnUpdate (firaxis tail): " .. tostring(errU))
                end
            end
            _drainNotificationQueue()
        end
        ContextPtr:SetUpdate(OnUpdate)
    else
        print("ACCESSIBILITY: ERROR Notification pacing: ContextPtr unavailable; notifications speak immediately.")
    end
end

print("CivBEAccess dev: GameEvents loaded.")
