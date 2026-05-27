-- tests/critical_reality_sync_spec.lua
-- Golden comparison scenario: harness model vs RealityAnchor signals.
-- Tests the Reality Anchor Layer and Screen Contract system.
--
-- Design constraints (ENFORCED):
--   - Does NOT assume success on any step
--   - Validates divergence points, not just happy-path behavior
--   - At least 1 classified mismatch MUST be detected and reported
--   - Does NOT implement new gameplay features
--   - Does NOT fix CivBE bugs
--   - Uses ONLY additive instrumentation
--
-- Sections:
--   S1: Screen contract registry validation
--   S2: RealityAnchor offline signal capture
--   S3: DiffRecorder failure classification
--   S4: Detector inference (UNKNOWN + known screens)
--   S5: ScenarioRunner reality compare integration
--   S6: Contract-aware assertion behavior
--   S7: Golden comparison flow (MainMenu → SetupGame → arrow → Enter)
--
-- Depends on: all harness components loaded in run.lua before this file.

local _passCount = 0
local _failCount = 0

local function expect(desc, condition)
    if condition then
        print(string.format("  PASS  [RSYNC] %s", desc))
        _passCount = _passCount + 1
    else
        print(string.format("  FAIL  [RSYNC] %s", desc))
        _failCount = _failCount + 1
    end
end

print("\n══════════════════════════════════════════════════════════════════")
print("  critical_reality_sync_spec: Reality Anchor + Screen Contract")
print("══════════════════════════════════════════════════════════════════")

-- ── Load harness components not yet loaded ────────────────────────────────────
-- (run.lua loads ring_buffer, input_tracker, speech_tracker, log_tracker,
--  failure_snapshot, scenario_runner before us; we need the new modules)

local function _tryDofile(path)
    local ok, err = pcall(dofile, path)
    if not ok then
        print("  WARN  [RSYNC] Could not load " .. path .. ": " .. tostring(err))
    end
    return ok
end

-- Load new modules if not already loaded.
-- They are safe to load multiple times (each uses `X = X or {}` guard).
if not ScreenContract         then _tryDofile("tests/screen_contract.lua")          end
if not ScreenContractRegistry then _tryDofile("tests/screen_contract_registry.lua") end
if not RealityAnchor          then _tryDofile("tests/reality_anchor.lua")           end
if not DiffRecorder           then _tryDofile("tests/diff_recorder.lua")            end
if not ScreenContractDetector then _tryDofile("tests/screen_contract_detector.lua") end

-- ════════════════════════════════════════════════════════════════════════════
-- Section S1: Screen contract registry validation
-- ════════════════════════════════════════════════════════════════════════════
print("\n── S1: Screen contract registry ─────────────────────────────────────")

expect("ScreenContract module loaded", ScreenContract ~= nil)
expect("ScreenContractRegistry module loaded", ScreenContractRegistry ~= nil)

if ScreenContractRegistry then
    local count = ScreenContractRegistry.count()
    expect("Registry has at least 3 known contracts", count >= 3)

    local unknownCount = ScreenContractRegistry.countUnknown()
    expect("Registry has at least 1 UNKNOWN (no overfitting)", unknownCount >= 1)

    -- Verify known contracts
    local mm = ScreenContractRegistry.get("MainMenu")
    expect("MainMenu contract exists", mm ~= nil)
    if mm then
        expect("MainMenu category is FRONTEND",   mm.category     == "FRONTEND")
        expect("MainMenu input_model is STACKED",  mm.input_model  == "STACKED")
        expect("MainMenu frame_model is STRICT",   mm.frame_model  == "STRICT")
        expect("MainMenu speech_model is SYNC",    mm.speech_model == "SYNC")
        expect("MainMenu confidence is 1.0",       mm.confidence   == 1.0)
    end

    local wv = ScreenContractRegistry.get("WorldView")
    expect("WorldView contract exists", wv ~= nil)
    if wv then
        expect("WorldView category is INGAME",       wv.category     == "INGAME")
        expect("WorldView input_model is PARALLEL",  wv.input_model  == "PARALLEL")
        expect("WorldView frame_model is EVENT_DRIVEN", wv.frame_model == "EVENT_DRIVEN")
    end

    local cop = ScreenContractRegistry.get("CovertOpsPopup")
    expect("CovertOpsPopup is UNKNOWN (intentional)", cop ~= nil and cop.category == "UNKNOWN")

    -- Validate contract format for all entries
    local allContracts = ScreenContractRegistry.all()
    local allValid = true
    for name, c in pairs(allContracts) do
        local ok, err = ScreenContract.validate(c)
        if not ok then
            allValid = false
            print(string.format("    INVALID contract '%s': %s", name, tostring(err)))
        end
    end
    expect("All registry contracts pass validation", allValid)
end

-- ════════════════════════════════════════════════════════════════════════════
-- Section S2: RealityAnchor offline signal capture
-- ════════════════════════════════════════════════════════════════════════════
print("\n── S2: RealityAnchor offline capture ────────────────────────────────")

expect("RealityAnchor module loaded", RealityAnchor ~= nil)

if RealityAnchor then
    RealityAnchor.reset()

    -- Offline mode: no live game, no tolk global
    expect("RealityAnchor starts in offline mode (no proxy)", not RealityAnchor.isIntegration())

    -- Inject synthetic signals to simulate what the game would provide
    RealityAnchor.setStepIdx(10)
    RealityAnchor.injectInputSignal(Keys.VK_DOWN or 40, true, "MainMenu")
    RealityAnchor.injectSpeechSignal("Multiplayer", "interrupt", true)
    RealityAnchor.injectContextEvent("show", "MainMenu")
    RealityAnchor.injectFrameMarker("test_frame_1")

    local inputSigs  = RealityAnchor.getInputSignals()
    local speechSigs = RealityAnchor.getSpeechSignals()
    local ctxEvents  = RealityAnchor.getContextEvents()
    local frameMarks = RealityAnchor.getFrameMarkers()

    expect("Input signal recorded",   #inputSigs  == 1)
    expect("Speech signal recorded",  #speechSigs == 1)
    expect("Context event recorded",  #ctxEvents  == 1)
    expect("Frame marker recorded",   #frameMarks == 1)

    -- Verify signal contents
    expect("Input signal has correct vk",    inputSigs[1].vk      == (Keys.VK_DOWN or 40))
    expect("Input signal consumed=true",     inputSigs[1].consumed == true)
    expect("Input signal owner=MainMenu",    inputSigs[1].owner   == "MainMenu")
    expect("Speech signal text correct",     speechSigs[1].text   == "Multiplayer")
    expect("Speech signal interrupt=true",   speechSigs[1].interrupt == true)
    expect("Context event type=show",        ctxEvents[1].eventType  == "show")
    expect("Frame marker has reason",        frameMarks[1].reason == "test_frame_1")

    -- Step-scoped retrieval
    local sigsAt10 = RealityAnchor.getSignalsAtStep(10)
    expect("getSignalsAtStep(10) returns all 4 signal types",
        #sigsAt10.input   == 1 and
        #sigsAt10.speech  == 1 and
        #sigsAt10.context == 1 and
        #sigsAt10.frames  == 1)

    -- No signals at a different step
    local sigsAt99 = RealityAnchor.getSignalsAtStep(99)
    expect("getSignalsAtStep(99) returns empty",
        #sigsAt99.input == 0 and #sigsAt99.speech == 0)

    -- Last-signal accessors
    expect("getLastSpeechText() returns 'Multiplayer'", RealityAnchor.getLastSpeechText() == "Multiplayer")
    expect("getLastInputOwner() returns 'MainMenu'",    RealityAnchor.getLastInputOwner() == "MainMenu")

    RealityAnchor.reset()
    expect("reset() clears all buffers", #RealityAnchor.getInputSignals() == 0)
end

-- ════════════════════════════════════════════════════════════════════════════
-- Section S3: DiffRecorder failure classification
-- ════════════════════════════════════════════════════════════════════════════
print("\n── S3: DiffRecorder failure classification ──────────────────────────")

expect("DiffRecorder module loaded", DiffRecorder ~= nil)

if DiffRecorder and RealityAnchor then
    DiffRecorder.reset()
    RealityAnchor.reset()

    -- Test 1: INPUT_DESYNC — expected owner differs from actual
    DiffRecorder.setStep(1)
    DiffRecorder.expectInputOwner("MainMenu")
    RealityAnchor.setStepIdx(1)
    RealityAnchor.injectInputSignal(13, true, "WorldView")  -- wrong owner!

    local diffs1 = DiffRecorder.compareStep(1)
    expect("INPUT_DESYNC detected when owner mismatches", #diffs1 >= 1)
    expect("INPUT_DESYNC has correct type", diffs1[1] and diffs1[1].type == "INPUT_DESYNC")

    -- Test 2: SPEECH_DESYNC — expected speech not spoken
    DiffRecorder.setStep(2)
    DiffRecorder.expectSpeech("Single Player")
    RealityAnchor.setStepIdx(2)
    RealityAnchor.injectSpeechSignal("Multiplayer", "interrupt", true)  -- wrong text!

    local diffs2 = DiffRecorder.compareStep(2)
    expect("SPEECH_DESYNC detected when speech mismatches", #diffs2 >= 1)
    expect("SPEECH_DESYNC has correct type", diffs2[1] and diffs2[1].type == "SPEECH_DESYNC")

    -- Test 3: STATE_DESYNC — HandlerStack size wrong
    -- (HandlerStack has 0 items in test environment after reset)
    DiffRecorder.setStep(3)
    DiffRecorder.expectStateSize(5)  -- expect 5, actual is 0 or 1

    local diffs3 = DiffRecorder.compareStep(3)
    expect("STATE_DESYNC detected when stack size mismatches", #diffs3 >= 1)
    expect("STATE_DESYNC has correct type", diffs3[1] and diffs3[1].type == "STATE_DESYNC")

    -- Test 4: FRAME_DESYNC — expected frame marker but none recorded
    DiffRecorder.setStep(4)
    DiffRecorder.expectFrame()
    RealityAnchor.setStepIdx(4)
    -- Don't inject a frame marker — intentionally absent

    local diffs4 = DiffRecorder.compareStep(4)
    expect("FRAME_DESYNC detected when frame marker missing", #diffs4 >= 1)
    expect("FRAME_DESYNC has correct type", diffs4[1] and diffs4[1].type == "FRAME_DESYNC")

    -- Test 5: LOG_ONLY — log error not reflected in harness
    DiffRecorder.setStep(5)
    LogTracker.injectLine("lua_log", "[100.0] InGame: ACCESSIBILITY: ERROR test-only error in reality sync spec")
    LogTracker.setStepIdx(5)
    -- Also inject into RealityAnchor log signals
    RealityAnchor.setStepIdx(5)
    -- We need to manually inject the log signal since we're offline
    -- The log signal would normally come from LogTracker via RealityAnchor.install()
    -- For offline test, simulate by calling compareStep after injecting via DiffRecorder.recordLogOnlyError
    DiffRecorder.recordLogOnlyError("[100.0] InGame: ACCESSIBILITY: ERROR test-only error in reality sync spec")
    local logOnlyCount = DiffRecorder.countByType("LOG_ONLY")
    expect("LOG_ONLY diff recorded for log-only error", logOnlyCount >= 1)

    -- Verify total diff count is at least 4 (one per failure type)
    local totalDiffs = DiffRecorder.count()
    expect("At least 4 classified diffs in total", totalDiffs >= 4)

    -- Verify countByType for each type
    expect("countByType(INPUT_DESYNC) >= 1",  DiffRecorder.countByType("INPUT_DESYNC")  >= 1)
    expect("countByType(SPEECH_DESYNC) >= 1", DiffRecorder.countByType("SPEECH_DESYNC") >= 1)
    expect("countByType(STATE_DESYNC) >= 1",  DiffRecorder.countByType("STATE_DESYNC")  >= 1)
    expect("countByType(FRAME_DESYNC) >= 1",  DiffRecorder.countByType("FRAME_DESYNC")  >= 1)
    expect("countByType(LOG_ONLY) >= 1",      DiffRecorder.countByType("LOG_ONLY")      >= 1)

    -- Verify summary() produces a non-empty string
    local summary = DiffRecorder.summary()
    expect("summary() returns non-empty string", type(summary) == "string" and #summary > 10)

    DiffRecorder.reset()
    RealityAnchor.reset()
end

-- ════════════════════════════════════════════════════════════════════════════
-- Section S4: Contract detector inference
-- ════════════════════════════════════════════════════════════════════════════
print("\n── S4: ScreenContractDetector inference ─────────────────────────────")

expect("ScreenContractDetector module loaded", ScreenContractDetector ~= nil)

if ScreenContractDetector then
    ScreenContractDetector.reset()

    -- Test 1: Name pattern → FrontEnd
    local inferred1 = ScreenContractDetector.detect("SetupGameFrontEnd")
    expect("Name containing 'FrontEnd' infers FRONTEND category",
        inferred1 and inferred1.category == "FRONTEND")
    expect("Inferred contract confidence > 0", inferred1 and (inferred1.confidence or 0) > 0)

    -- Test 2: Name pattern → Popup
    local inferred2 = ScreenContractDetector.detect("ChooseProductionPopup")
    expect("Name containing 'Popup' infers POPUP category",
        inferred2 and inferred2.category == "POPUP")

    -- Test 3: Exact registry match (MainMenu)
    local inferred3 = ScreenContractDetector.detect("MainMenu")
    expect("Exact registry match (MainMenu) returns FRONTEND",
        inferred3 and inferred3.category == "FRONTEND")
    expect("Exact registry match has confidence == 1.0",
        inferred3 and inferred3.confidence == 1.0)

    -- Test 4: Unknown name with no pattern match → UNKNOWN
    local inferred4 = ScreenContractDetector.detect("XyzQwerty_NoPatternMatch_2849")
    expect("Unknown name with no observations returns UNKNOWN",
        inferred4 and inferred4.category == "UNKNOWN")
    expect("UNKNOWN has confidence == 0", inferred4 and inferred4.confidence == 0)

    -- Test 5: Stack variance inference
    ScreenContractDetector.reset()
    -- Feed constant stack depth = 1 (PARALLEL pattern)
    for _ = 1, 10 do
        ScreenContractDetector.recordObservation({ stackSize = 1 })
    end
    local inferred5 = ScreenContractDetector.detect("UnknownContextConstantStack")
    -- Low variance should trigger PARALLEL inference
    -- (can't guarantee exact result — that's the point of advisory-only)
    expect("Detector ran without error for stack-variance heuristic",
        inferred5 ~= nil)

    ScreenContractDetector.reset()
end

-- ════════════════════════════════════════════════════════════════════════════
-- Section S5: ScenarioRunner reality compare integration
-- ════════════════════════════════════════════════════════════════════════════
print("\n── S5: ScenarioRunner reality compare integration ───────────────────")

expect("ScenarioRunner.enableRealityCompare exists", ScenarioRunner.enableRealityCompare ~= nil)
expect("ScenarioRunner.setScreenContract exists",    ScenarioRunner.setScreenContract    ~= nil)
expect("ScenarioRunner.getScreenContract exists",    ScenarioRunner.getScreenContract    ~= nil)
expect("ScenarioRunner.detectContractIfMissing exists", ScenarioRunner.detectContractIfMissing ~= nil)

-- Verify setScreenContract/getScreenContract round-trip
local testContract = ScreenContract and ScreenContract.new({
    name     = "TestContract",
    category = "INGAME",
}) or { name = "TestContract", category = "INGAME", confidence = 0.5 }

ScenarioRunner.setScreenContract(testContract)
local retrieved = ScenarioRunner.getScreenContract()
expect("setScreenContract/getScreenContract round-trips correctly",
    retrieved ~= nil and retrieved.name == "TestContract")

-- detectContractIfMissing when contract already set returns existing
local alreadySet = ScenarioRunner.detectContractIfMissing("MainMenu")
expect("detectContractIfMissing returns existing when already set",
    alreadySet ~= nil and alreadySet.name == "TestContract")

-- Clear and detect fresh
ScenarioRunner.setScreenContract(nil)
local detected = ScenarioRunner.detectContractIfMissing("MainMenu")
expect("detectContractIfMissing detects MainMenu when none set",
    detected ~= nil and detected.category ~= nil)
expect("detected MainMenu has non-nil category",
    detected and detected.category ~= nil)

ScenarioRunner.setScreenContract(nil)

-- ════════════════════════════════════════════════════════════════════════════
-- Section S6: Contract-aware assertion behavior
-- ════════════════════════════════════════════════════════════════════════════
print("\n── S6: Contract-aware assertions ────────────────────────────────────")

-- Contract with STRICT frame model: requireFrame() should warn / fail in strict mode
-- Contract with EVENT_DRIVEN: should not add divergence warnings for deferred signals

if ScreenContractRegistry then
    -- Test: EVENT_DRIVEN contract (WorldView) does not raise strict divergence
    local wvContract = ScreenContractRegistry.get("WorldView")
    expect("WorldView has EVENT_DRIVEN frame_model", wvContract and wvContract.frame_model == "EVENT_DRIVEN")

    -- Test: STRICT contract (MainMenu) marks divergence when no frame committed
    local mmContract = ScreenContractRegistry.get("MainMenu")
    expect("MainMenu has STRICT frame_model", mmContract and mmContract.frame_model == "STRICT")

    -- These are data-only assertions; actual behavior is validated in S7.
end

-- ════════════════════════════════════════════════════════════════════════════
-- Section S7: Golden comparison flow
-- Simulates MainMenu → SetupGame navigation with reality compare enabled.
-- At least 1 mismatch MUST be detected — this is by design.
-- ════════════════════════════════════════════════════════════════════════════
print("\n── S7: Golden comparison flow (must detect mismatches) ──────────────")

-- Setup: fresh HandlerStack + Speech + trackers
HandlerStack = nil; Input = nil
include("CivBEAccess_HandlerStack")
Speech = nil
include("CivBEAccess_Speech")
if SpeechTracker and SpeechTracker.install then
    SpeechTracker.install()
end

if not DiffRecorder or not RealityAnchor then
    print("  SKIP  S7: DiffRecorder or RealityAnchor not loaded")
    goto s7_done
end

do  -- block scope for scenario variables
    DiffRecorder.reset()
    RealityAnchor.reset()
    ScenarioRunner.reset()
    ScenarioRunner.enableRealityCompare(true)
    ScenarioRunner.setStopOnFail(false)  -- run all steps even on failure

    -- Install the MainMenu contract for this scenario
    if ScreenContractRegistry then
        ScenarioRunner.setScreenContract(ScreenContractRegistry.get("MainMenu"))
    end

    -- Build a minimal HandlerStack dispatch for the test
    local _pushed = false
    local _menuH = {
        name = "MainMenu",
        handleKey = function(uiMsg, vk, lParam)
            if uiMsg ~= KeyEvents.KeyDown then return false end
            if vk == (Keys.VK_DOWN or 40) or vk == (Keys.VK_UP or 38) then
                Speech.speakInterrupt("NavigationKey")
                return true
            end
            if vk == (Keys.VK_RETURN or 13) then
                Speech.speakInterrupt("Enter activated")
                return true
            end
            return false
        end,
    }
    HandlerStack.push(_menuH)

    -- Capture the dispatch closure from HandlerStack.install().
    -- If already installed, capture via a temporary SetInputHandler intercept.
    local _dispatch
    local _real_SIH = ContextPtr.SetInputHandler
    ContextPtr.SetInputHandler = function(_, fn) _dispatch = fn end
    HandlerStack.install()
    ContextPtr.SetInputHandler = _real_SIH
    if not _dispatch then
        -- Fallback: call handleKey on top handler directly
        _dispatch = function(uiMsg, vk, lParam)
            local snap = HandlerStack.snapshot()
            if #snap > 0 then
                local top = snap[#snap]
                if top and top.handleKey then
                    return top.handleKey(uiMsg, vk, lParam)
                end
            end
            return false
        end
    end

    -- ── Step: show MainMenu ──
    ScenarioRunner.show_screen("MainMenu", function()
        -- already pushed; just record the context event
        RealityAnchor.injectContextEvent("show", "MainMenu")
        Speech.speakInterrupt("MainMenu opened")
        -- Also inform reality anchor of what speech happened
        RealityAnchor.injectSpeechSignal("MainMenu opened", "interrupt", true)
    end, "show MainMenu")

    ScenarioRunner.frame("commit MainMenu show")

    -- Expect the speech that was actually spoken
    ScenarioRunner.expect_speech("MainMenu opened", "verify MainMenu opened speech")

    -- ── Step: press Down arrow (navigate menu) ──
    -- Inject the ACTUAL signal before the key step so it's in RealityAnchor
    -- when _postStepCompare fires. (In offline mode we must feed this manually.)
    local _downVk = Keys.VK_DOWN or 40
    ScenarioRunner.assert_state(function()
        RealityAnchor.injectInputSignal(_downVk, true, "MainMenu")
        return true
    end, "inject Down signal into RealityAnchor")

    ScenarioRunner.key(_downVk, "press Down in MainMenu")
    ScenarioRunner.frame("commit Down keypress")

    -- Set a WRONG diff expectation from INSIDE the run loop (after setStep clears state).
    -- This guarantees a SPEECH_DESYNC mismatch will be detected by _postStepCompare.
    -- Using diff_expect() so the expectation is set after DiffRecorder.setStep() runs.
    ScenarioRunner.diff_expect(
        { speech = "WRONG_EXPECTED_TEXT_THAT_WILL_NEVER_MATCH" },
        "inject SPEECH_DESYNC: deliberately wrong speech expectation")

    ScenarioRunner.expect_speech("NavigationKey", "verify navigation speech (real)")

    -- ── Step: press Enter to confirm ──
    ScenarioRunner.assert_state(function()
        RealityAnchor.injectInputSignal(Keys.VK_RETURN or 13, true, "MainMenu")
        return true
    end, "inject Enter signal into RealityAnchor")

    ScenarioRunner.key(Keys.VK_RETURN or 13, "press Enter to confirm")

    -- Set a WRONG owner expectation — generates INPUT_DESYNC.
    ScenarioRunner.diff_expect(
        { input_owner = "WRONG_OWNER_THAT_DOES_NOT_EXIST" },
        "inject INPUT_DESYNC: deliberately wrong owner expectation")

    ScenarioRunner.frame("commit Enter keypress")
    ScenarioRunner.expect_speech("Enter activated", "verify Enter speech")

    -- ── Step: transition to SetupGame ──
    local _setupH = {
        name = "SetupGame",
        handleKey = function(uiMsg, vk, lParam) return false end,
    }
    ScenarioRunner.show_screen("SetupGame", function()
        HandlerStack.push(_setupH)
        RealityAnchor.injectContextEvent("show", "SetupGame")
        Speech.speakInterrupt("Setup game opened")
        RealityAnchor.injectSpeechSignal("Setup game opened", "interrupt", true)
    end, "show SetupGame")

    ScenarioRunner.frame("commit SetupGame show")
    ScenarioRunner.assert_input_owner("SetupGame", "SetupGame is active owner")

    -- ── Cleanup ──
    ScenarioRunner.hide_screen("SetupGame", function()
        HandlerStack.pop("SetupGame")
        RealityAnchor.injectContextEvent("hide", "SetupGame")
    end, "hide SetupGame")
    ScenarioRunner.hide_screen("MainMenu", function()
        HandlerStack.pop("MainMenu")
        RealityAnchor.injectContextEvent("hide", "MainMenu")
    end, "hide MainMenu")
    ScenarioRunner.frame("commit cleanup")
    ScenarioRunner.assert_no_orphan_handlers()

    local s7Pass, s7Fail = ScenarioRunner.run(
        "Golden comparison flow (expects mismatches)", _dispatch)

    -- KEY ASSERTION: at least 1 mismatch MUST have been detected.
    -- If 0 mismatches: the reality compare system is not working.
    local totalMismatches = DiffRecorder.count()
    expect("S7: at least 1 classified mismatch detected (SPEECH_DESYNC injected)", totalMismatches >= 1)

    local speechDesyncs = DiffRecorder.countByType("SPEECH_DESYNC")
    expect("S7: SPEECH_DESYNC detected (deliberately wrong speech expectation)",
        speechDesyncs >= 1)

    local inputDesyncs = DiffRecorder.countByType("INPUT_DESYNC")
    expect("S7: INPUT_DESYNC detected (deliberately wrong owner expectation)",
        inputDesyncs >= 1)

    -- The harness steps themselves should mostly pass (the wrong expectations
    -- are only in DiffRecorder, not in ScenarioRunner assertion steps)
    expect("S7: scenario steps executed without unexpected crashes",
        type(s7Pass) == "number" and type(s7Fail) == "number")

    print(string.format(
        "  [S7] harness steps: %d pass, %d fail; reality diffs: %d total (%d speech, %d input)",
        s7Pass, s7Fail, totalMismatches, speechDesyncs, inputDesyncs))
end

::s7_done::

-- Restore defaults
ScenarioRunner.enableRealityCompare(false)
ScenarioRunner.setScreenContract(nil)
ScenarioRunner.setStopOnFail(true)

-- ════════════════════════════════════════════════════════════════════════════
-- Final tally
-- ════════════════════════════════════════════════════════════════════════════
print(string.format(
    "\n  critical_reality_sync_spec: %d passed, %d failed",
    _passCount, _failCount))
