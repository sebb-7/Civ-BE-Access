-- CivBEAccess_DiplomacyStateAccess.lua
-- Accessibility layer for the Diplomacy State Machine (Expansion1).
-- Hooks LuaEvents.DiplomacyUI_StateChanged to announce each state transition.
-- Injects into DiplomacyState_Actions.lua context via be_injector.py.
--
-- ARCHITECTURE NOTE: DiplomacyState_Actions.lua has NO InputHandler registered
-- and is NOT queued via UIManager:QueuePopup. Key events go to the InGame/WorldView
-- Lua context, NOT to this context. Navigation keys are forwarded here by WorldView
-- via LuaEvents.CivBEAccess_NavKey when this overlay is active.
--
-- Key map (navigation via LuaEvent bridge from WorldView):
--   Up/Down    — cycle through the action list
--   Enter      — select/activate focused action
--   Escape     — handled by InGame context / C++ (closes / goes back)
--   Slash      — re-read current state and focused action

if CivBEAccess_DiplomacyStateAccess then return end
CivBEAccess_DiplomacyStateAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_Shared")
include("CivBEAccess_WorldMapAnnounce")
include("CivBEAccess_HandlerStack")
TRACE_LOAD("DiplomacyState")

-- NOTE: This context does not receive key events (no QueuePopup).
-- HandlerStack.install() is deferred to ShowHideHandler to avoid double-call
-- during popup initialization (second SetInputHandler call corrupts the list).

-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

-- ── State name lookup ──────────────────────────────────────────────────────────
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
-- Suppression flag: true during onActivate settle time to prevent double announce.
-- _onStateChanged fires when popup opens AND _announceCurrentState fires via SetUpdate;
-- this flag prevents the first _onStateChanged from also announcing.
local _suppressStateChange = false

-- ── Wrap AddAction to capture the action list ────────────────────────────────
local _origAddAction = AddAction
function AddAction(actionString, state, enabled)
    if _origAddAction then _origAddAction(actionString, state, enabled) end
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

        local leaderName = ""
        if selectedPlayerID ~= nil and selectedPlayerID >= 0 then
            pcall(function()
                leaderName = Locale.Lookup(Players[selectedPlayerID]:GetNameKey())
            end)
        end

        local prefix = leaderName ~= "" and (leaderName .. ". ") or ""
        local msg = prefix .. stateName .. "."

        -- Read the leader's greeting / response text from the UI control.
        -- Skip the default placeholder "Their response".
        local greetingText = ""
        pcall(function()
            if Controls and Controls.TheirResponse then
                local t = Controls.TheirResponse:GetText()
                if t and t ~= "" and t ~= "Their response" then
                    greetingText = t
                end
            end
        end)
        if greetingText ~= "" then
            msg = msg .. " " .. greetingText
        end

        TRACE("DiploState", "ACTIONS", "count=%d greeting=%s", #_actions, greetingText ~= "" and "yes" or "no")

        if #_actions > 0 then
            local first = _actions[_focus]
            if first then
                msg = msg .. " " .. first.text
                if not first.enabled then msg = msg .. " (unavailable)" end
                msg = msg .. string.format(". %d of %d.", _focus, #_actions)
            end
        end

        -- Use speakQueued: this is a state-change announcement, not user-triggered navigation.
        Speech.speakQueued(msg)
    end)
    if not ok then
        Speech.speakQueued("Diplomacy.")
    end
end

-- Subscribe to state-changed event from DiplomacyUIUtilities.
local function _onStateChanged(state, selectedPlayer)
    -- Suppress during onActivate settle window to prevent double announcement.
    if _suppressStateChange then
        TRACE("DiplomacyState", "STATE_SUPPRESSED", "suppress active, skipping")
        return
    end
    local stateName = STATE_NAMES[state] or ("State " .. tostring(state))
    local leaderName = ""
    if selectedPlayer ~= nil and selectedPlayer >= 0 then
        pcall(function()
            leaderName = Locale.Lookup(Players[selectedPlayer]:GetNameKey())
        end)
    end
    local prefix = leaderName ~= "" and (leaderName .. ". ") or ""
    local baseMsg = prefix .. stateName .. "."
    TRACE("DiplomacyState", "STATE", "id=%d name=%s player=%s", state, stateName, tostring(selectedPlayer))
    -- Defer by one frame so the game has time to update Controls.TheirResponse
    -- before we read it (DiplomacyUI_StateChanged fires before the label is updated).
    local _waited = 0
    ContextPtr:SetUpdate(function(dt)
        _waited = _waited + dt
        if _waited >= 0.05 then
            ContextPtr:ClearUpdate()
            local msg = baseMsg
            pcall(function()
                if Controls and Controls.TheirResponse then
                    local t = Controls.TheirResponse:GetText()
                    -- Skip if still showing placeholder text
                    if t and t ~= "" and t ~= "Their response" then
                        msg = msg .. " " .. t
                    end
                end
            end)
            Speech.speakQueued(msg)
        end
    end)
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
    pcall(function()
        if PushDiplomacyUIState then
            PushDiplomacyUIState(a.state, m_selectedPlayer and m_selectedPlayer:GetID() or -1)
        end
    end)
end

-- ── LuaEvent nav bridge ───────────────────────────────────────────────────────
-- DiplomacyState_Actions.lua has no InputHandler and is not queued as a popup.
-- WorldView (InGame context) receives all key events and forwards navigation keys
-- via LuaEvents.CivBEAccess_NavKey when _visible is true.
pcall(function()
    LuaEvents.CivBEAccess_NavKey.Add(function(keyName)
        if not _visible then return end

        if keyName == "up" then
            if #_actions > 0 then
                _focus = _focus > 1 and (_focus - 1) or #_actions
            end
            _speakFocused()
        elseif keyName == "down" then
            if #_actions > 0 then
                _focus = _focus < #_actions and (_focus + 1) or 1
            end
            _speakFocused()
        elseif keyName == "enter" then
            _activateFocused()
        elseif keyName == "slash" then
            _announceCurrentState()
        end
        -- "escape" is NOT handled here: WorldView passes it through to C++ engine.
    end)
end)

-- ── Handler table ─────────────────────────────────────────────────────────────
local _handler = {
    name             = "DiplomacyState",
    -- capturesAllInput = false: key events don't reach this context anyway.
    -- Handler is kept for onActivate/onDeactivate lifecycle (push/pop).
    capturesAllInput = false,

    onActivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(true) end)
        -- Signal WorldView to forward nav keys to us via CivBEAccess_NavKey.
        pcall(function() LuaEvents.CivBEAccess_ModalActive("DiplomacyState") end)
        _visible = true
        -- NOTE: do NOT reset _actions here. The base ShowHideHandler (_origSHH) runs
        -- before HandlerStack.push (which triggers onActivate), so AddAction calls have
        -- already fired. Resetting here clears them. Reset is done in ShowHideHandler
        -- before _origSHH runs instead (see below).
        _focus   = 1
        -- Suppress _onStateChanged during the settle window to prevent double announce.
        _suppressStateChange = true
        local _waited = 0
        ContextPtr:SetUpdate(function(dt)
            _waited = _waited + dt
            if _waited >= 0.08 then
                ContextPtr:ClearUpdate()
                _suppressStateChange = false
                _announceCurrentState()
            end
        end)
    end,

    onDeactivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(false) end)
        -- Tell WorldView we're done; stop key forwarding.
        pcall(function() LuaEvents.CivBEAccess_ModalActive("") end)
        _visible = false
        _actions = {}
        _focus   = 1
        _suppressStateChange = false
        pcall(function() CivBEAccess_WorldMapAnnounce.afterOverlayHide("diplomacy_state") end)
        TRACE("DiplomacyState", "HIDE", "ok")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        -- Navigation is handled via LuaEvent bridge (CivBEAccess_NavKey) from WorldView.
        -- This context does not receive key events (no InputHandler + no QueuePopup).
        -- handleKey is here for completeness but will not fire during normal use.
        return false
    end,
}

-- ── Wrap ShowHideHandler ──────────────────────────────────────────────────────
local _pushed = false   -- guard: ShowHideHandler can fire twice on open
local _origSHH = ShowHideHandler
function ShowHideHandler(isHide, isInit)
    -- Reset action list before base SHH runs so AddAction captures the fresh list.
    -- (Base SHH calls Initialize which calls AddAction; resetting in onActivate is too late.)
    if not isHide and not isInit then
        _actions = {}
        _focus   = 1
    end
    if _origSHH then
        local ok, err = pcall(_origSHH, isHide, isInit)
        if not ok then
            print("ACCESSIBILITY: ERROR DiplomacyState ShowHideHandler: " .. tostring(err))
        end
    end
    if not isInit then HandlerStack.install() end
    if isInit then return end
    if not _gameReady then return end
    -- Ignore fires during game initialization (before GameReady signal).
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
