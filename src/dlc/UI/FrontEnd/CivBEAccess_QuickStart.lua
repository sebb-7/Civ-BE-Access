-- CivBEAccess_QuickStart.lua
-- Keyboard-driven game setup that bypasses the vanilla setup screens.
--
-- WHY THIS EXISTS: PreGameScreen / SelectSponsor / SelectPlanet / AdvancedSetup
-- crash during their FrontEnd→InGame teardown when our DLC is loaded
-- (deterministic luaL_unref UAF, ref 383, ScrollPanel button destructors).
-- 2026-06-03 isolation test confirmed our hide/teardown code is NOT the cause —
-- the act of registering 17 cross-state LuaEvents in those screens perturbs the
-- engine's state-destruction order at registration time. Cleaning up at hide
-- time does not undo the damage.
--
-- The bypass: open NO vanilla setup screen. Take the user's choices in a
-- keyboard wizard hosted in the main-menu lua_State, set PreGame.* fields
-- directly, and fire Events.SerialEventStartGame() from main menu. The broken
-- setup screens never construct, never tear down, never crash.
--
-- Stage 1 scope (this file): Sponsor + Planet + Difficulty + Start.
-- Loadout / map size / game speed / game options use sensible defaults
-- (random loadout, standard everything). Expand once the bypass is proven.

if CivBEAccess_QuickStart then return end
CivBEAccess_QuickStart = {}

include("CivBEAccess_Speech")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_ScreenBase")
include("CivBEAccess_Keys")

local TRACE_TAG = "QuickStart"
local function _trace(msg)
    print("CIVBEACCESS_TRACE: [" .. TRACE_TAG .. "] " .. tostring(msg))
end

_trace("LOAD v=1 bypass main-menu setup wizard")

-- ID_EXPLICITLY_RANDOM is the engine sentinel for "let the game pick" in
-- sponsor / loadout slots. Fall back to -1 (the constant's value in vanilla).
local ID_RANDOM = ID_EXPLICITLY_RANDOM or -1

-- Wizard state: the user's choices so far. Reset on .begin().
local _choices = nil

-- ── Data builders ────────────────────────────────────────────────────────────
-- Each returns an array of { label = string, value = anything }.
-- The first entry is always a "Random" entry.

local function _buildSponsors()
    local items = { { label = "Random sponsor", value = ID_RANDOM } }
    local sql = [[
        SELECT Civilizations.ID,
               Civilizations.ShortDescription,
               Leaders.Description AS LeaderDescription
        FROM   Civilizations, Leaders, Civilization_Leaders
        WHERE  Civilizations.Type = Civilization_Leaders.CivilizationType
          AND  Leaders.Type       = Civilization_Leaders.LeaderheadType
          AND  Civilizations.Playable = 1
    ]]
    local rows = {}
    for row in DB.Query(sql) do
        local leader = Locale.Lookup(row.LeaderDescription)
        local civ    = Locale.Lookup(row.ShortDescription)
        table.insert(rows, {
            label = leader .. ", " .. civ,
            sort  = leader,
            value = row.ID,
        })
    end
    table.sort(rows, function(a, b) return Locale.Compare(a.sort, b.sort) == -1 end)
    for _, r in ipairs(rows) do
        table.insert(items, { label = r.label, value = r.value })
    end
    return items
end

local function _buildPlanets()
    local items = { { label = "Random planet", value = nil } }
    local rows = {}
    -- GameInfo.MapScripts SQL filter mirrors SelectPlanet's available-maps query.
    -- Hidden=0 hides debug/unfinished maps; SupportsSinglePlayer=1 is required for
    -- a single-player game start.
    for row in GameInfo.MapScripts{ SupportsSinglePlayer = 1, Hidden = 0 } do
        -- Skip the FiraxisLive-gated maps the user doesn't own.
        local available = true
        if row.RequiresMy2K == 1 and FiraxisLive and FiraxisLive.IsConnected
            and not FiraxisLive.IsConnected() then
            available = false
        end
        if available and row.FiraxisLiveKey ~= nil
            and FiraxisLive and FiraxisLive.GetKeyValue then
            if FiraxisLive.GetKeyValue(row.FiraxisLiveKey) ~= 1 then
                available = false
            end
        end
        if available then
            -- Description first if available, else Name, else filename stem.
            local label = row.Description and Locale.ConvertTextKey(row.Description)
            if not label or label == "" then
                label = row.Name and Locale.ConvertTextKey(row.Name) or row.FileName
            end
            table.insert(rows, { label = label, sort = label, value = row.FileName })
        end
    end
    table.sort(rows, function(a, b) return Locale.Compare(a.sort, b.sort) == -1 end)
    for _, r in ipairs(rows) do
        table.insert(items, { label = r.label, value = r.value })
    end
    return items
end

local function _buildDifficulty()
    -- Difficulty has no "random" — engine always sets one. Default to "Standard"
    -- (the row with a moderate AIAggression / handicap). The user must pick.
    local items = {}
    local rows = {}
    for row in GameInfo.HandicapInfos() do
        local label = row.Description and Locale.ConvertTextKey(row.Description)
            or row.Type
        table.insert(rows, {
            label = label,
            sort  = row.ID or 0,
            value = row.ID,
        })
    end
    table.sort(rows, function(a, b) return (a.sort or 0) < (b.sort or 0) end)
    for _, r in ipairs(rows) do
        table.insert(items, { label = r.label, value = r.value })
    end
    return items
end

-- ── Game start ───────────────────────────────────────────────────────────────

local function _activePlayerID()
    if LoadoutUtils and LoadoutUtils.GetPlayerID then
        local ok, v = pcall(LoadoutUtils.GetPlayerID)
        if ok and type(v) == "number" then return v end
    end
    return 0
end

local function _startGame()
    local pid = _activePlayerID()
    _trace(string.format(
        "START pid=%s sponsor=%s planet=%s difficulty=%s",
        tostring(pid),
        tostring(_choices.sponsor),
        tostring(_choices.planet),
        tostring(_choices.difficulty)))

    -- ── Sponsor ─────────────────────────────────────────────────────────────
    -- ID_EXPLICITLY_RANDOM means "let the engine pick" — same convention used
    -- by SelectSponsor and PreGameScreen.
    if PreGame.SetCivilization then
        pcall(PreGame.SetCivilization, pid, _choices.sponsor or ID_RANDOM)
    end

    -- ── Loadout (Stage 1: random) ──────────────────────────────────────────
    if PreGame.SetLoadoutColonist  then pcall(PreGame.SetLoadoutColonist,  pid, ID_RANDOM) end
    if PreGame.SetLoadoutSpacecraft then pcall(PreGame.SetLoadoutSpacecraft, pid, ID_RANDOM) end
    if PreGame.SetLoadoutCargo     then pcall(PreGame.SetLoadoutCargo,     pid, ID_RANDOM) end

    -- ── Planet (map script) ────────────────────────────────────────────────
    if _choices.planet and _choices.planet ~= "" then
        if PreGame.SetMapScript        then pcall(PreGame.SetMapScript, _choices.planet) end
        if PreGame.SetRandomMapScript  then pcall(PreGame.SetRandomMapScript, false) end
    else
        if PreGame.SetRandomMapScript  then pcall(PreGame.SetRandomMapScript, true) end
    end

    -- ── Difficulty ─────────────────────────────────────────────────────────
    if _choices.difficulty ~= nil and PreGame.SetHandicap then
        pcall(PreGame.SetHandicap, pid, _choices.difficulty)
    end

    -- ── Persistence + start trigger (mirrors PreGameScreen.OnStart's tail) ──
    if PreGame.SetPersistSettings then pcall(PreGame.SetPersistSettings, true) end
    if PreGame.SetLoadWBScenario  then pcall(PreGame.SetLoadWBScenario, false) end

    -- ── Re-activate DLC so InterfaceModeTypes is fully populated ───────────
    -- Without this, InGame.lua / WorldView.lua (Expansion1) fail to load with
    -- "table index is nil" at the InterfaceModeTypes.INTERFACEMODE_* table
    -- constructor — the engine's enum tables aren't populated by the time
    -- those files are parsed if SerialEventStartGame fires straight from main
    -- menu. Modding.ActivateAllowedDLC() forces the engine to re-finalize the
    -- DLC content set (including registering Rising Tide's InterfaceModes) so
    -- the subsequent InGame Lua context loads cleanly. Vanilla's
    -- SinglePlayer/AdvancedSetup screens trigger equivalent activation as a
    -- side effect of opening; QuickStart skips those screens, so we do it
    -- explicitly here.
    if Modding and Modding.ActivateAllowedDLC then
        _trace("ACTIVATE_DLC pre-start")
        if UIManager and UIManager.SetUICursor then
            pcall(function() UIManager:SetUICursor(1) end)
        end
        pcall(function() Modding.ActivateAllowedDLC() end)
        if UIManager and UIManager.SetUICursor then
            pcall(function() UIManager:SetUICursor(0) end)
        end
    end

    Speech.announce("overlay_event", { overlayId = "quick_start", eventId = "loading_game" })
    _trace("FIRE SerialEventStartGame")
    pcall(function() Events.SerialEventStartGame() end)
    if UIManager and UIManager.SetUICursor then
        pcall(function() UIManager:SetUICursor(1) end)
    end
end

-- ── Wizard step screens ─────────────────────────────────────────────────────
-- One Screen per step. selectFocused stores the choice, closes this step,
-- opens the next. The base Screen's Escape calls engineClose; we use that to
-- cancel out of the wizard back to main menu.

local function _cancelWizard()
    _trace("CANCEL wizard")
    Speech.announce("overlay_event", { overlayId = "quick_start", eventId = "quick_start_canceled" })
end

local _showSponsorStep, _showPlanetStep, _showDifficultyStep

local function _stepScreen(opts)
    local items = opts.items
    local screen
    screen = Screen.new({
        name             = opts.name,
        titleText        = opts.title,
        capturesAllInput = true,
        engineClose      = opts.engineClose or _cancelWizard,
        buildItems       = function(_) return #items end,
        formatFocused    = function(self) return items[self:focus()].label end,
        selectFocused    = function(self)
            local pick = items[self:focus()]
            screen:close()
            opts.onSelect(pick)
        end,
    })
    screen:open()
    return screen
end

_showSponsorStep = function()
    local items = _buildSponsors()
    _stepScreen({
        name        = "QuickStartSponsor",
        title       = "Choose sponsor",
        items       = items,
        engineClose = _cancelWizard,
        onSelect    = function(pick)
            _choices.sponsor = pick.value
            _trace("PICK sponsor=" .. tostring(pick.value) .. " (" .. tostring(pick.label) .. ")")
            _showPlanetStep()
        end,
    })
end

_showPlanetStep = function()
    local items = _buildPlanets()
    _stepScreen({
        name        = "QuickStartPlanet",
        title       = "Choose planet",
        items       = items,
        engineClose = _cancelWizard,
        onSelect    = function(pick)
            _choices.planet = pick.value
            _trace("PICK planet=" .. tostring(pick.value) .. " (" .. tostring(pick.label) .. ")")
            _showDifficultyStep()
        end,
    })
end

_showDifficultyStep = function()
    local items = _buildDifficulty()
    _stepScreen({
        name        = "QuickStartDifficulty",
        title       = "Choose difficulty",
        items       = items,
        engineClose = _cancelWizard,
        onSelect    = function(pick)
            _choices.difficulty = pick.value
            _trace("PICK difficulty=" .. tostring(pick.value) .. " (" .. tostring(pick.label) .. ")")
            _startGame()
        end,
    })
end

-- ── Public entry point ──────────────────────────────────────────────────────

function CivBEAccess_QuickStart.begin()
    _choices = {
        sponsor    = ID_RANDOM,
        planet     = nil,
        difficulty = nil,
    }
    -- No standalone "Quick start. Three steps." intro here — the next step's
    -- own intro (ScreenBase _speakIntro) uses speakInterrupt and would cut this
    -- one off mid-sentence. The first step's intro already begins with "Choose
    -- sponsor. N options." which is enough context.
    _showSponsorStep()
end
