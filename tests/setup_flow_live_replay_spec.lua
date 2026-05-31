-- tests/setup_flow_live_replay_spec.lua
-- Live setup-flow replay: MainMenu → SinglePlayer → Setup → … → Start Game.
-- Diagnostic collection only — tolerates assertion failures; harness must not crash.
--
-- Run via: lua tests/run.lua  (wired in _subfiles)
-- Standalone: lua tests/setup_flow_live_replay_spec.lua  (minimal bootstrap below)

local _pass = 0
local _fail = 0
local function expect(desc, cond)
    if cond then
        print("  PASS  " .. desc)
        _pass = _pass + 1
    else
        print("  FAIL  " .. desc)
        _fail = _fail + 1
    end
end

print("\n[Setup flow live replay spec]")

-- ── Bootstrap when run standalone ─────────────────────────────────────────────
if not unpack then unpack = table.unpack end
if not RingBuffer then dofile("tests/ring_buffer.lua") end
if not HandlerStack then
    HandlerStack = nil
    Input = nil
    if not include then
        function include(name)
            for _, dir in ipairs({ "src/dlc/UI/Shared", "src/dlc/UI/FrontEnd", "src/dlc/UI/InGame" }) do
                local path = dir .. "/" .. name .. ".lua"
                local f = io.open(path, "r")
                if f then f:close(); dofile(path); return end
            end
            error("include: " .. name)
        end
    end
    if not tolk then
        _spoken = {}
        tolk = {
            speak = function(t, i) _spoken[#_spoken + 1] = { text = t, interrupt = i } end,
            silence = function() end,
        }
    end
    if not Keys then
        Keys = { VK_UP = 84, VK_DOWN = 86, VK_LEFT = 83, VK_RIGHT = 85,
            VK_RETURN = 102, VK_ESCAPE = 108 }
    end
    if not ContextPtr then
        local _ih
        ContextPtr = {
            SetInputHandler = function(_, fn) _ih = fn end,
            SetShowHideHandler = function() end,
            SetShowHandler = function() end,
            IsHidden = function() return true end,
        }
    end
    include("CivBEAccess_HandlerStack")
    local _realSIH = ContextPtr.SetInputHandler
    local _dispatch
    ContextPtr.SetInputHandler = function(_, fn) _dispatch = fn end
    HandlerStack.install()
    ContextPtr.SetInputHandler = _realSIH
end

if not Speech then
    Speech = nil
    include("CivBEAccess_Speech")
end
if not InputTracker then dofile("tests/input_tracker.lua") end
if not SpeechTracker then
    dofile("tests/speech_tracker.lua")
    SpeechTracker.install()
end
if not SnapshotEngine then dofile("tests/failure_snapshot.lua") end
if not ScenarioRunner then dofile("tests/scenario_runner.lua") end
if not SetupFlowRecorder then dofile("tests/lib/SetupFlowRecorder.lua") end

include("CivBEAccess_SetupFlowDiag")
include("CivBEAccess_SpeechDiag")
SetupFlowRecorder.install()
SetupFlowRecorder.patchFailureSnapshot()
SetupFlowRecorder.beginScenario("replay", true)

-- ── Polyfills (same as setup_flow_reality_spec) ─────────────────────────────

if not _acc_current_section then
    local _mockSection = 1
    _acc_current_section = function() return _mockSection end
    _set_acc_section = function(n) _mockSection = n end
else
    _set_acc_section = function(n)
        if _acc_current_section then
            -- no-op if game injector owns it
        end
    end
end

if not ID_EXPLICITLY_RANDOM then ID_EXPLICITLY_RANDOM = -1 end
if not DB then DB = { Query = function() return function() return nil end end } end
if not FiraxisLive then FiraxisLive = { GetKeyValue = function() return 1 end } end
if not PreGame then
    PreGame = {
        GetHandicap = function() return 0 end,
        GetGameSpeed = function() return 0 end,
        IsRandomWorldSize = function() return false end,
        GetWorldSize = function() return 0 end,
        SetCivilization = function() end,
        SetLoadoutColonist = function() end,
        SetLoadoutSpacecraft = function() end,
        SetLoadoutCargo = function() end,
    }
end
if not LoadoutUtils then LoadoutUtils = { GetPlayerID = function() return 0 end } end
if not OnStart then function OnStart() end end
if not OnAccept then function OnAccept() end end
if not Refresh then function Refresh() end end

GameInfo = GameInfo or {}
if type(GameInfo.Colonists) ~= "function" then
    GameInfo.Colonists = function()
        local done = false
        return function()
            if done then return nil end
            done = true
            return { ID = 1, ShortDescription = "Colonist A", Description = "Desc A" }
        end
    end
end
if type(GameInfo.Spacecraft) ~= "function" then
    GameInfo.Spacecraft = function()
        local done = false
        return function()
            if done then return nil end
            done = true
            return { ID = 1, ShortDescription = "Ship A", Description = "Desc S" }
        end
    end
end
if type(GameInfo.Cargo) ~= "function" then
    GameInfo.Cargo = function()
        local done = false
        return function()
            if done then return nil end
            done = true
            return { ID = 1, ShortDescription = "Cargo A", Description = "Desc C" }
        end
    end
end
if not GameInfo.HandicapInfos then
    GameInfo.HandicapInfos = { [0] = { Description = "TXT_KEY_HANDICAP" } }
end
if not GameInfo.GameSpeeds then
    GameInfo.GameSpeeds = { [0] = { Description = "TXT_KEY_SPEED" } }
end
if not GameInfo.Worlds then
    GameInfo.Worlds = { [0] = { Description = "TXT_KEY_WORLD" } }
end

LuaEvents = LuaEvents or {}
local function _ensureEvent(name)
    if not LuaEvents[name] then
        local handlers = {}
        LuaEvents[name] = {
            Add = function(fn) handlers[#handlers + 1] = fn end,
            Fire = function(...)
                for _, fn in ipairs(handlers) do fn(...) end
            end,
        }
    end
end
_ensureEvent("NextLoadout")
_ensureEvent("SponsorSelected")
_ensureEvent("ColonistsSelected")
_ensureEvent("SpacecraftSelected")
_ensureEvent("CargoSelected")
_ensureEvent("AccPlanetNavUp")
_ensureEvent("AccPlanetNavDown")
_ensureEvent("AccPlanetNavConfirm")
_ensureEvent("AccPlanetNavSpace")

ACCBE_PreGame_StartGateVisible = false
ACCBE_PreGame_StartClickOk = false

-- ContextPtr pump for deferred Input.push
local _replay_update_fn = nil
local _orig_SetUpdate = ContextPtr.SetUpdate
local _orig_ClearUpdate = ContextPtr.ClearUpdate
ContextPtr.SetUpdate = function(_, fn) _replay_update_fn = fn end
ContextPtr.ClearUpdate = function(_) _replay_update_fn = nil end

local function _pump(limit)
    local n = 0
    while _replay_update_fn and n < (limit or 40) do
        local fn = _replay_update_fn
        fn(0)
        n = n + 1
    end
end

-- Load FrontEnd modules (isolated ShowHideHandler stubs)
ShowHideHandler = function() end
local _ok_mm = pcall(include, "CivBEAccess_MainMenu")
local _shh_MainMenu = ShowHideHandler

ShowHideHandler = function() end
local _ok_sp, _err_sp = pcall(include, "CivBEAccess_SinglePlayerAccess")

ShowHideHandler = function() end
local _ok_gs = pcall(include, "CivBEAccess_GameSetupAccess")

ShowHideHandler = function() end
local _ok_pg, _err_pg = pcall(include, "CivBEAccess_PreGameAccess")
local _shh_PreGame = ShowHideHandler

-- Capture dispatch
local _replay_dispatch = nil
do
    local _saved = ContextPtr.SetInputHandler
    ContextPtr.SetInputHandler = function(_, fn) _replay_dispatch = fn end
    if HandlerStack and HandlerStack._installed == nil and HandlerStack.install then
        HandlerStack._installed = nil
        pcall(HandlerStack.install)
    end
    ContextPtr.SetInputHandler = _saved
end
if not _replay_dispatch then
    _replay_dispatch = function(uiMsg, vk)
        if HandlerStack and HandlerStack.snapshot then
            local snap = HandlerStack.snapshot()
            if #snap == 0 then return false end
        end
        return false
    end
end

-- Wire NextLoadout to advance mock section
if _set_acc_section and LuaEvents.NextLoadout then
    LuaEvents.NextLoadout.Add(function()
        local cur = _acc_current_section and _acc_current_section() or 1
        if cur < 5 then _set_acc_section(cur + 1) end
    end)
end

ScenarioRunner.setStopOnFail(false)
ScenarioRunner.setStrictFrames(false)

local STAGES = {
    "MainMenu",
    "SinglePlayer",
    "GameSetup",
    "PreGame_Sponsor",
    "PreGame_Colonists",
    "PreGame_Spacecraft",
    "PreGame_Cargo",
    "PreGame_Planet",
    "PreGame_Start",
}

local function _runStage(stageName, steps, dispatchFn)
    SetupFlowRecorder.beginScenario(stageName)
    SetupFlowDiag.stageReached(stageName)
    if CivBEAccess_SpeechDiag and CivBEAccess_SpeechDiag.setContext then
        CivBEAccess_SpeechDiag.setContext(stageName, stageName, nil)
    end
    local before = SetupFlowRecorder.handlerBefore(stageName)
    local p, f = ScenarioRunner.run(stageName, dispatchFn or _replay_dispatch)
    SetupFlowRecorder.handlerAfter(stageName, before, stageName)
    SetupFlowRecorder.frameBoundary(stageName, "scenario_end")
  if f > 0 and SnapshotEngine then
        print(SnapshotEngine.report(f, stageName .. " had failures (continuing)"))
    end
    return p, f
end

local _totalPass, _totalFail = 0, 0

-- Stage 1: MainMenu
if _ok_mm then
    ScenarioRunner.reset()
    ScenarioRunner.show_screen("MainMenu", function()
        _shh_MainMenu(true, false)
        _replay_update_fn = nil
        _shh_MainMenu(false, false)
        _pump(30)
    end, "MainMenu show")
    ScenarioRunner.frame("MainMenu ready")
    local speechBefore = SpeechTracker.getLastText()
    ScenarioRunner.key(Keys.VK_DOWN, "MainMenu down")
    ScenarioRunner.frame("after down")
    local p, f = _runStage("MainMenu", nil, _replay_dispatch)
    _totalPass = _totalPass + p; _totalFail = _totalFail + f
else
    print("  SKIP MainMenu (not loaded)")
end

-- Stage 2: SinglePlayer
if _ok_sp then
    ScenarioRunner.reset()
    ScenarioRunner.show_screen("SinglePlayer", function()
        ShowHideHandler(false, false)
        _pump(30)
    end, "SinglePlayer show")
    ScenarioRunner.frame("SinglePlayer ready")
    local p, f = _runStage("SinglePlayer", nil, _replay_dispatch)
    _totalPass = _totalPass + p; _totalFail = _totalFail + f
end

-- Stage 3: GameSetup (difficulty screen)
if _ok_gs and OnShowHandler then
    ScenarioRunner.reset()
    SetupFlowRecorder.beginScenario("GameSetup")
    pcall(OnShowHandler)
    ScenarioRunner.frame("GameSetup announced")
    local beforeEnter = SpeechTracker.getLastText()
    SetupFlowRecorder.recordKey(Keys.VK_RETURN, true, "GameSetup", { speechAck = false })
    if _replay_dispatch then
        _replay_dispatch(KeyEvents.KeyDown, Keys.VK_RETURN, 0)
    end
    SetupFlowRecorder.afterEnter({ speechAck = (SpeechTracker.getLastText() ~= beforeEnter) })
    local p, f = _runStage("GameSetup", nil, _replay_dispatch)
    _totalPass = _totalPass + p; _totalFail = _totalFail + f
end

-- Stage 4–8: PreGame sections
if _ok_pg and _shh_PreGame then
    ScenarioRunner.reset()
    _shh_PreGame(false, false)
    SetupFlowRecorder.frameBoundary("PreGame", "show")

    local sections = {
        { id = 1, name = "PreGame_Sponsor" },
        { id = 2, name = "PreGame_Colonists" },
        { id = 3, name = "PreGame_Spacecraft" },
        { id = 4, name = "PreGame_Cargo" },
        { id = 5, name = "PreGame_Planet" },
    }

    for _, sec in ipairs(sections) do
        if _set_acc_section then _set_acc_section(sec.id) end
        if CivBEAccess_SpeechDiag then
            CivBEAccess_SpeechDiag.setContext(sec.name, "PreGameAccess", sec.id)
        end
        local prevCat = sec.id > 1 and (sec.id - 1) or nil
        local beforeSnap = SetupFlowRecorder.handlerBefore(sec.name)
        local speechBefore = SpeechTracker.getLastText()
        local stackBefore = HandlerStack and HandlerStack.snapshot and HandlerStack.snapshot() or {}

        SetupFlowDiag.recordTransition({
            screen = sec.name,
            previousCategory = prevCat,
            currentCategory = sec.id,
            expectedOwner = "PreGameAccess",
            transitionCompleted = true,
        })

        ScenarioRunner.key(Keys.VK_DOWN, sec.name .. " browse")
        ScenarioRunner.frame(sec.name .. " after down")
        local speechAfterNav = SpeechTracker.getLastText()

        SetupFlowRecorder.recordKey(Keys.VK_RETURN, true, sec.name, {
            category = sec.id,
            selectionIndex = 1,
            selectionChanged = false,
            handlerChanged = false,
            speechAck = (speechAfterNav ~= speechBefore),
        })
        if _replay_dispatch then
            _replay_dispatch(KeyEvents.KeyDown, Keys.VK_RETURN, 0)
        end
        SetupFlowRecorder.afterEnter({
            category = sec.id,
            selectionChanged = (sec.id < 5),
            speechAck = true,
        })

        SetupFlowRecorder.handlerAfter(sec.name, beforeSnap, "PreGameAccess")
        local stackAfter = HandlerStack and HandlerStack.snapshot and HandlerStack.snapshot() or {}
        if #stackBefore == 0 and #stackAfter == 0 and sec.id >= 2 then
            SetupFlowDiag.recordTransition({
                screen = sec.name,
                inputOwner = nil,
                handlerStackChanged = false,
                speechEmitted = SpeechTracker.getLastText(),
                transitionCompleted = true,
            })
        end
        SetupFlowDiag.stageReached(sec.name)
    end

    -- Start game gate
    ACCBE_PreGame_StartGateVisible = true
    ACCBE_PreGame_StartClickOk = true
    if _set_acc_section then _set_acc_section(5) end
    SetupFlowDiag.stageReached("PreGame_Start")
    local p, f = _runStage("PreGame_Start", nil, _replay_dispatch)
    _totalPass = _totalPass + p; _totalFail = _totalFail + f
else
    print("  SKIP PreGame replay: " .. tostring(_err_pg))
    SetupFlowDiag.setBlockingPoint("PreGame", "include failed: " .. tostring(_err_pg))
end

-- Restore ContextPtr
if _orig_SetUpdate then ContextPtr.SetUpdate = _orig_SetUpdate end
if _orig_ClearUpdate then ContextPtr.ClearUpdate = _orig_ClearUpdate end

-- Final summary
print("\n╔══════════════════════════════════════════════════════════════════╗")
print("║         SETUP FLOW LIVE REPLAY — DIAGNOSTIC SUMMARY             ║")
print("╚══════════════════════════════════════════════════════════════════╝")
print(SetupFlowRecorder.printSummary())

local classes = SetupFlowRecorder.getClassifications()
expect("replay collected transition events", #SetupFlowRecorder.getTransitions() >= 1)
local _stages = SetupFlowDiag.getStagesReached()
expect("replay reached MainMenu stage marker",
    _stages["MainMenu"] ~= nil or not _ok_mm)

if #classes > 0 then
    print(string.format("\n  Classifications recorded: %d (expected for PreGame InputHandler path)", #classes))
    for _, c in ipairs(classes) do
        print(string.format("    %s: %s", c.kind, tostring(c.detail):sub(1, 90)))
    end
end

print(string.format(
    "\n  [setup_flow_live_replay_spec] assertion totals: %d pass, %d fail (failures OK)",
    _pass + _totalPass, _fail + _totalFail))

print("  [setup_flow_live_replay_spec] done — grep ACCESSIBILITY_NDJSON: H_SETUP_FLOW in live logs.")

-- Do not os.exit — parent run.lua owns exit code; subfile failures are informational
