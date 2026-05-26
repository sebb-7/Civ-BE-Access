-- CivBEAccess_DiplomacyStateAccess.lua
-- Accessibility layer for the Diplomacy State Machine (Expansion1).
-- Hooks LuaEvents.DiplomacyUI_StateChanged to announce each state transition.
-- Injects into DiplomacyState_Actions.lua context via be_injector.py.
--
-- On state change: announces leader name + new state panel name.
-- On show (Actions state): reads available action buttons.
-- Arrow key navigation through the action list is handled by wrapping AddAction
-- and maintaining a mod-side list.
--
-- Key map (active in Diplomacy screen):
--   Up/Down    — cycle through the action list
--   Enter      — select/activate focused action
--   Escape     — handled by original InputHandler (closes / goes back)
--   Slash      — re-read current state and focused action

if CivBEAccess_DiplomacyStateAccess then return end
CivBEAccess_DiplomacyStateAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_Shared")
include("CivBEAccess_HandlerStack")
TRACE_LOAD("DiplomacyState")

-- ── State name lookup ──────────────────────────────────────────────────────────
-- Maps g_diplomacyUIStates numeric IDs → readable names.
-- Values are the same as the constants in DiplomacyUIUtilities.lua.
local STATE_NAMES = {
    [1] = "Actions",
    [2] = "Traits",
    [3] = "Agreements",
    [4] = "All Services",
    [5] = "All Services",
    [6] = "Relationship",
    [7] = "Confrontation",
    [8] = "Affinity",
    [9] = "War",
}

-- ── Action list (rebuilt each time Actions state shows) ───────────────────────
local _actions = {}    -- { text = string, state = number, enabled = boolean }
local _focus   = 1     -- currently focused action index (1-based)
local _visible = false

-- ── Wrap AddAction to capture the action list ────────────────────────────────
-- AddAction is defined in DiplomacyState_Actions.lua (injected before us).
local _origAddAction = AddAction
function AddAction(actionString, state, enabled)
    -- Let original build the UI button
    if _origAddAction then _origAddAction(actionString, state, enabled) end
    -- Capture for our navigation list
    local ok, text = pcall(Locale.ConvertTextKey, actionString)
    _actions[#_actions + 1] = {
        text    = (ok and text) or actionString,
        state   = state,
        enabled = (enabled == nil) and true or enabled,
    }
end

-- ── State-change listener ─────────────────────────────────────────────────────
function _announceCurrentState()
    local ok, _ = pcall(function()
        local statesData = UI.GetDiplomacyUIStates()
        if not statesData or #statesData == 0 then return end
        local top = statesData[#statesData]
        local stateID = top.State
        local selectedPlayerID = top.SelectedPlayer

        local stateName = STATE_NAMES[stateID] or ("State " .. tostring(stateID))

        -- Leader name
        local leaderName = ""
        if selectedPlayerID ~= nil and selectedPlayerID >= 0 then
            pcall(function()
                leaderName = Locale.Lookup(Players[selectedPlayerID]:GetNameKey())
            end)
        end

        local prefix = leaderName ~= "" and (leaderName .. ". ") or ""
        local msg = prefix .. stateName .. "."

        TRACE("DiploState", "ACTIONS", "count=%d", #_actions)
        -- If we have an action list from this show cycle, announce first action
        if #_actions > 0 then
            local first = _actions[_focus]
            if first then
                msg = msg .. " " .. first.text
                if not first.enabled then msg = msg .. " (unavailable)" end
                msg = msg .. string.format(". %d of %d.", _focus, #_actions)
            end
        end

        Speech.speakInterrupt(msg)
    end)
    if not ok then
        Speech.speakInterrupt("Diplomacy.")
    end
end

-- Subscribe to state-changed event from DiplomacyUIUtilities (shared globals).
-- This fires on every navigation action within the diplomacy screen.
local function _onStateChanged(state, selectedPlayer)
    local stateName = STATE_NAMES[state] or ("State " .. tostring(state))
    local leaderName = ""
    if selectedPlayer ~= nil and selectedPlayer >= 0 then
        pcall(function()
            leaderName = Locale.Lookup(Players[selectedPlayer]:GetNameKey())
        end)
    end
    local prefix = leaderName ~= "" and (leaderName .. ". ") or ""
    Speech.speakInterrupt(prefix .. stateName .. ".")
    TRACE("DiplomacyState", "STATE", "id=%d name=%s player=%s", state, stateName, tostring(selectedPlayer))
end

pcall(function()
    LuaEvents.DiplomacyUI_StateChanged.Add(_onStateChanged)
end)

-- ── Input helpers ─────────────────────────────────────────────────────────────
local function _speakFocused()
    if #_actions == 0 then
        Speech.speakInterrupt("No actions available.")
        return
    end
    _focus = math.max(1, math.min(_focus, #_actions))
    local a = _actions[_focus]
    local msg = a.text
    if not a.enabled then msg = msg .. " (unavailable)" end
    msg = msg .. string.format(". %d of %d.", _focus, #_actions)
    Speech.speakInterrupt(msg)
end

local function _activateFocused()
    if #_actions == 0 then return end
    local a = _actions[_focus]
    if not a.enabled then
        Speech.speakInterrupt(a.text .. " not available.")
        return
    end
    -- Navigate to the selected state using the shared diplomacy API
    pcall(function()
        if PushDiplomacyUIState then
            PushDiplomacyUIState(a.state, m_selectedPlayer and m_selectedPlayer:GetID() or -1)
        end
    end)
end

-- ── Handler table ─────────────────────────────────────────────────────────────
local _handler = {
    name             = "DiplomacyState",
    capturesAllInput = true,

    onActivate = function(self)
        _visible = true
        -- Reset action list (AddAction calls happen after ShowHideHandler in the
        -- game code — use SetUpdate to read after frame completes).
        _actions = {}
        _focus   = 1
        local _waited = 0
        ContextPtr:SetUpdate(function(dt)
            _waited = _waited + dt
            if _waited >= 0.08 then
                ContextPtr:ClearUpdate()
                _announceCurrentState()
            end
        end)
    end,

    onDeactivate = function(self)
        _visible = false
        _actions = {}
        _focus   = 1
        TRACE("DiplomacyState", "HIDE", "ok")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        -- Slash: re-announce
        if KeyIsSlash(nk) then
            _announceCurrentState()
            return true
        end

        -- Up: previous action
        if KeyIsUp(nk) then
            if #_actions > 0 then
                _focus = _focus > 1 and (_focus - 1) or #_actions
                _speakFocused()
            end
            return true
        end

        -- Down: next action
        if KeyIsDown(nk) then
            if #_actions > 0 then
                _focus = _focus < #_actions and (_focus + 1) or 1
                _speakFocused()
            end
            return true
        end

        -- Enter: activate focused action
        if KeyIsEnter(nk) then
            _activateFocused()
            return true
        end

        -- Escape: pass through (original handler closes/backs out)
        return false
    end,
}

-- ── Wrap ShowHideHandler ──────────────────────────────────────────────────────
local _pushed = false   -- guard: ShowHideHandler can fire twice on open
local _origSHH = ShowHideHandler
function ShowHideHandler(isHide, isInit)
    if _origSHH then
        local ok, err = pcall(_origSHH, isHide, isInit)
        if not ok then
            print("ACCESSIBILITY: ERROR DiplomacyState ShowHideHandler: " .. tostring(err))
        end
    end
    if isInit then return end
    if not isHide then
        if not _pushed then
            HandlerStack.push(_handler)
            _pushed = true
        end
    else
        if _pushed then
            HandlerStack.pop("DiplomacyState")
            _pushed = false
        end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("DiplomacyState", "LOADED", "ok")
