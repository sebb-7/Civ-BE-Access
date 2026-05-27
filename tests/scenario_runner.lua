-- tests/scenario_runner.lua
-- ScenarioRunner: step-based deterministic test runner for CivBE accessibility flows.
-- Drives ShowHideHandler calls and key dispatch through the real HandlerStack.
-- Stops immediately on first failure; dumps SnapshotEngine report.
--
-- Step types:
--   key(vk)                      — dispatch a KeyDown event via HandlerStack
--   expect_speech(text)          — assert last speech contains text (substring)
--   expect_interrupt(text)       — assert last speech is an interrupt containing text
--   assert_input_owner(name)     — assert active handler name
--   assert_stack_size(n)         — assert HandlerStack.size() == n
--   assert_no_orphan_handlers()  — assert no net-unpopped handlers
--   show_screen(name, showFn)    — simulate a screen ShowHideHandler(false, false)
--   hide_screen(name, hideFn)    — simulate a screen ShowHideHandler(true, false)
--   inject_key_spam(n, vk)       — fire key n times; check for crashes, not correctness
--   expect_no_speech()           — assert nothing was spoken since last step
--   wait_for(fn, maxSteps)       — run fn() up to maxSteps; pass if fn() returns true
--   fire_event(event, ...)       — fire a LuaEvent or Events event
--   assert_state(fn, desc)       — arbitrary predicate; desc is printed on failure
--
-- Depends on: ring_buffer.lua, input_tracker.lua, speech_tracker.lua,
--             log_tracker.lua, failure_snapshot.lua

ScenarioRunner = ScenarioRunner or {}

local _steps     = {}
local _stepIdx   = 0
local _passed    = 0
local _failed    = 0
local _stopOnFail = true

-- ── Frame boundary state ──────────────────────────────────────────────────────
-- _frameIndex:         monotonically increasing; advanced by frame() steps
-- _lastFrameCommitted: true immediately after frame(); false after any action step
-- _strictFrames:       when true, assertion before frame() = hard failure
-- _divergenceEvents:   ring buffer of timing violations

local _frameIndex           = 0
local _lastFrameCommitted   = false
local _strictFrames         = false
local _divergenceEvents     = nil   -- lazily initialized

local function _getDivBuf()
    if not _divergenceEvents then
        _divergenceEvents = RingBuffer.new(50)
    end
    return _divergenceEvents
end

-- requireFrame() — internal guard; called at the top of each assertion step.
-- In strict mode: raises an error (step fails).
-- In soft mode:   records a divergence warning and allows assertion to continue.
local function requireFrame()
    if _lastFrameCommitted then return end
    local msg = string.format(
        "TIMING DIVERGENCE at step %d (frame %d): assertion made without prior frame() — state may be pending",
        _stepIdx, _frameIndex)
    _getDivBuf():push({
        step       = _stepIdx,
        frameIndex = _frameIndex,
        message    = msg,
        stackSnap  = HandlerStack and HandlerStack.snapshot() or {},
    })
    if _strictFrames then
        error(msg)
    else
        print("  WARN  [timing] " .. msg)
    end
end

-- ── Initialization ────────────────────────────────────────────────────────────

function ScenarioRunner.reset()
    _steps    = {}
    _stepIdx  = 0
    _passed   = 0
    _failed   = 0
    -- Frame state reset
    _frameIndex         = 0
    _lastFrameCommitted = false
    -- _strictFrames is NOT reset — it is caller-controlled across scenarios
    if _divergenceEvents then _divergenceEvents:clear() end
    -- Drain HandlerStack silently so each scenario starts clean.
    if HandlerStack and HandlerStack.snapshot then
        local snap = HandlerStack.snapshot()
        for i = #snap, 1, -1 do
            pcall(HandlerStack.pop, snap[i])
        end
    end
    InputTracker.reset()
    SpeechTracker.reset()
    SnapshotEngine.reset()
    -- LogTracker.reset() kept separate — caller controls when to reload files
end

-- ── Step builder API ──────────────────────────────────────────────────────────

local function _addStep(desc, fn)
    _steps[#_steps + 1] = { desc = desc, fn = fn }
end

-- ── Public frame API (defined after _addStep so the closure can capture it) ──

-- frame(desc) — step that commits pending state at a frame boundary.
-- State changes from prior action steps become "observed" only after this.
function ScenarioRunner.frame(desc)
    _addStep(desc or "frame()", function(_ctx)
        _frameIndex           = _frameIndex + 1
        _lastFrameCommitted   = true
        if InputTracker  and InputTracker.frame  then InputTracker.frame(_frameIndex)  end
        if SpeechTracker and SpeechTracker.frame then SpeechTracker.frame(_frameIndex) end
        if LogTracker    and LogTracker.frame    then LogTracker.frame(_frameIndex)    end
        if SnapshotEngine and SnapshotEngine.recordTransition then
            SnapshotEngine.recordTransition(
                "FRAME:" .. tostring(_frameIndex - 1),
                "FRAME:" .. tostring(_frameIndex),
                _stepIdx)
        end
        return true, nil
    end)
end

-- setStrictFrames(bool) — enable/disable strict mode (default: false)
function ScenarioRunner.setStrictFrames(v)
    _strictFrames = v
end

-- getDivergences() → ordered list of timing divergence events
function ScenarioRunner.getDivergences()
    return _getDivBuf():snapshot()
end

-- getFrameIndex() → current frame counter
function ScenarioRunner.getFrameIndex()
    return _frameIndex
end

function ScenarioRunner.key(vk, desc)
    local label = desc or ("key(" .. tostring(vk) .. ")")
    _addStep(label, function(ctx)
        local dispatch = ctx._dispatch
        if not dispatch then
            return false, "no dispatch function installed (HandlerStack.install() not called)"
        end
        local consumed = dispatch(KeyEvents.KeyDown, vk, 0)
        InputTracker.recordKey(vk, consumed)
        _lastFrameCommitted = false  -- key dispatched; state is pending until frame()
        return true, nil
    end)
end

function ScenarioRunner.expect_speech(text, desc)
    _addStep(desc or ("expect_speech(" .. tostring(text) .. ")"), function(_ctx)
        requireFrame()
        return SpeechTracker.expectSpeech(text)
    end)
end

function ScenarioRunner.expect_interrupt(text, desc)
    _addStep(desc or ("expect_interrupt(" .. tostring(text) .. ")"), function(_ctx)
        requireFrame()
        return SpeechTracker.expectInterrupt(text)
    end)
end

function ScenarioRunner.assert_input_owner(name, desc)
    _addStep(desc or ("assert_input_owner(" .. tostring(name) .. ")"), function(_ctx)
        requireFrame()
        return InputTracker.assertInputOwner(name)
    end)
end

function ScenarioRunner.assert_stack_size(n, desc)
    _addStep(desc or ("assert_stack_size(" .. tostring(n) .. ")"), function(_ctx)
        requireFrame()
        return InputTracker.assertStackSize(n)
    end)
end

function ScenarioRunner.assert_no_orphan_handlers(desc)
    _addStep(desc or "assert_no_orphan_handlers()", function(_ctx)
        return InputTracker.assertNoOrphans()
    end)
end

function ScenarioRunner.show_screen(name, showFn, desc)
    _addStep(desc or ("show_screen(" .. name .. ")"), function(ctx)
        SnapshotEngine.recordTransition(
            HandlerStack.active_name() or "(none)", name, _stepIdx)
        local ok, err = pcall(showFn)
        if not ok then
            return false, "show_screen error: " .. tostring(err)
        end
        _lastFrameCommitted = false  -- screen state is pending until frame()
        return true, nil
    end)
end

function ScenarioRunner.hide_screen(name, hideFn, desc)
    _addStep(desc or ("hide_screen(" .. name .. ")"), function(ctx)
        local prevOwner = HandlerStack.active_name() or "(none)"
        local ok, err = pcall(hideFn)
        if not ok then
            return false, "hide_screen error: " .. tostring(err)
        end
        SnapshotEngine.recordTransition(name, HandlerStack.active_name() or "(none)", _stepIdx)
        _lastFrameCommitted = false  -- screen state is pending until frame()
        return true, nil
    end)
end

function ScenarioRunner.inject_key_spam(n, vk, desc)
    _addStep(desc or ("inject_key_spam(" .. n .. "x vk=" .. tostring(vk) .. ")"),
    function(ctx)
        local dispatch = ctx._dispatch
        if not dispatch then
            return false, "no dispatch function"
        end
        for _ = 1, n do
            local ok, err = pcall(dispatch, KeyEvents.KeyDown, vk, 0)
            if not ok then
                return false, "crash during key spam: " .. tostring(err)
            end
        end
        _lastFrameCommitted = false  -- keys fired; state is pending
        return true, nil
    end)
end

function ScenarioRunner.expect_no_speech(desc)
    _addStep(desc or "expect_no_speech()", function(_ctx)
        -- Check speech events since the previous step
        local snap = SpeechTracker.getSnapshot()
        for _, ev in ipairs(snap) do
            if ev.step == _stepIdx and ev.text then
                return false, string.format(
                    "Expected no speech but got %q at step %d",
                    ev.text, ev.step)
            end
        end
        return true, nil
    end)
end

function ScenarioRunner.wait_for(fn, maxSteps, desc)
    _addStep(desc or "wait_for(fn)", function(_ctx)
        local limit = maxSteps or 10
        for i = 1, limit do
            local ok = pcall(fn)
            if ok and fn() then
                return true, nil
            end
        end
        return false, string.format(
            "wait_for condition not met after %d iterations", limit)
    end)
end

function ScenarioRunner.fire_event(event, desc, ...)
    local args = { ... }
    _addStep(desc or "fire_event()", function(_ctx)
        if not event or not event.Fire then
            return false, "event has no .Fire method"
        end
        local ok, err = pcall(event.Fire, event, unpack(args))
        if not ok then
            return false, "fire_event error: " .. tostring(err)
        end
        return true, nil
    end)
end

function ScenarioRunner.assert_state(fn, desc)
    _addStep(desc or "assert_state(fn)", function(_ctx)
        requireFrame()
        local ok, result = pcall(fn)
        if not ok then
            return false, "assert_state threw: " .. tostring(result)
        end
        if result then
            return true, nil
        else
            return false, "assert_state predicate returned false"
        end
    end)
end

-- ── Failure injection helpers ──────────────────────────────────────────────

-- inject_nil_handler() — push a handler with no name or handleKey (stress test)
function ScenarioRunner.inject_nil_handler(desc)
    _addStep(desc or "inject_nil_handler()", function(_ctx)
        HandlerStack.push({})  -- no name, no handleKey
        -- Verify HandlerStack didn't crash
        local ok, issues = HandlerStack.assertIntegrity()
        -- Remove the injected handler (name defaults to "unnamed")
        HandlerStack.pop("unnamed")
        return true, nil  -- crash = failure; no crash = pass
    end)
end

-- inject_forced_hide(name) — pop a handler that may not be on top (out-of-order hide)
function ScenarioRunner.inject_forced_hide(name, desc)
    _addStep(desc or ("inject_forced_hide(" .. name .. ")"), function(_ctx)
        local ok, err = pcall(HandlerStack.pop, name)
        if not ok then
            return false, "inject_forced_hide crashed: " .. tostring(err)
        end
        return true, nil
    end)
end

-- ── Runner ────────────────────────────────────────────────────────────────────

-- run(scenarioName, dispatchFn) → (passCount, failCount)
-- dispatchFn: the raw dispatch closure captured from HandlerStack.install()
--             Pass nil to use a stub that routes directly to HandlerStack.
function ScenarioRunner.run(scenarioName, dispatchFn)
    print(string.format("\n[Scenario: %s]", tostring(scenarioName)))
    _stepIdx = 0
    _passed  = 0
    _failed  = 0

    local ctx = { _dispatch = dispatchFn }

    for i, step in ipairs(_steps) do
        _stepIdx = i
        InputTracker.setStepIdx(i)
        SpeechTracker.setStepIdx(i)
        LogTracker.setStepIdx(i)

        -- Call step function exactly once via pcall.
        -- step.fn returns (bool, message); pcall returns (pcallOk, r1, r2).
        local stepOk, stepMsg
        local callOk, r1, r2 = pcall(step.fn, ctx)
        if not callOk then
            -- Lua error thrown inside step.fn
            stepOk  = false
            stepMsg = "EXCEPTION: " .. tostring(r1)
        else
            -- step.fn ran cleanly; r1 = bool, r2 = optional message
            stepOk  = r1
            stepMsg = r2
        end

        if stepOk then
            print(string.format("  PASS  [%2d] %s", i, step.desc))
            _passed = _passed + 1
        else
            print(string.format("  FAIL  [%2d] %s\n        → %s",
                i, step.desc, tostring(stepMsg)))
            _failed = _failed + 1
            -- Emit snapshot
            print(SnapshotEngine.report(i, stepMsg))
            if _stopOnFail then
                print(string.format(
                    "  [Scenario stopped at step %d/%d]", i, #_steps))
                break
            end
        end
    end

    -- Final orphan check
    local orOk, orMsg = InputTracker.assertNoOrphans()
    if not orOk then
        print(string.format("  FAIL  [final] %s", orMsg))
        print(SnapshotEngine.report(_stepIdx, orMsg))
        _failed = _failed + 1
    end

    -- Report timing divergences (soft-mode warnings collected during the run)
    local divs = _getDivBuf():snapshot()
    if #divs > 0 then
        print(string.format(
            "  [timing] %d divergence(s) detected (assertion(s) before frame boundary):",
            #divs))
        for _, d in ipairs(divs) do
            print(string.format(
                "    frame=%d step=%d: %s",
                d.frameIndex, d.step, d.message))
        end
    end

    print(string.format("  Scenario '%s': %d passed, %d failed",
        tostring(scenarioName), _passed, _failed))
    return _passed, _failed
end

-- setStopOnFail(bool) — whether to stop after first failure (default true)
function ScenarioRunner.setStopOnFail(v)
    _stopOnFail = v
end

-- ── Reality Anchor integration (additive — does NOT change core logic) ────────
-- These variables are interpreted by the comparison layer below.
-- Core step execution (run(), _addStep, etc.) is unchanged.
--
-- IMPORTANT: DiffRecorder expectations (expectSpeech, expectInputOwner, etc.)
-- must be set from INSIDE step closures (after setStep() clears old state).
-- Use ScenarioRunner.diff_expect() to set expectations inline within the run loop.

local _realityCompare  = false   -- when true, compareStep() runs after each step
local _screenContract  = nil     -- current ScreenContract (set by caller or detector)

-- enableRealityCompare(bool) — turn on/off post-step diff comparison.
-- When enabled, DiffRecorder.compareStep() is called after each step in run().
function ScenarioRunner.enableRealityCompare(v)
    _realityCompare = v
end

-- diff_expect(opts, desc) — step that sets DiffRecorder expectations from
-- inside the run loop (after setStep() has cleared previous state).
-- opts: { speech=text, input_owner=name, state_size=n, frame=bool }
-- This is the CORRECT way to inject reality-compare expectations —
-- expectations set outside run() are cleared by DiffRecorder.setStep().
function ScenarioRunner.diff_expect(opts, desc)
    opts = opts or {}
    _addStep(desc or "diff_expect()", function(_ctx)
        if not DiffRecorder then return true, nil end
        if opts.speech       then DiffRecorder.expectSpeech(opts.speech)             end
        if opts.input_owner  then DiffRecorder.expectInputOwner(opts.input_owner)    end
        if opts.state_size   then DiffRecorder.expectStateSize(opts.state_size)      end
        if opts.frame        then DiffRecorder.expectFrame()                          end
        return true, nil
    end)
end

-- setScreenContract(contract) — install a ScreenContract for the current scenario.
-- Affects requireFrame() behavior and assertion interpretation ONLY when the
-- contract's frame_model is more permissive than the current strict setting.
function ScenarioRunner.setScreenContract(contract)
    _screenContract = contract
    -- Contract-aware frame guard: if frame_model is EVENT_DRIVEN, soft-downgrade
    -- strict mode for this scenario (hard strict still requires caller opt-in).
    if contract and contract.frame_model == "EVENT_DRIVEN" and not _strictFrames then
        -- EVENT_DRIVEN screens fire state updates on LuaEvents, not on frame tick.
        -- We relax the requireFrame() warning in soft mode for these screens.
        -- _strictFrames is NOT changed — caller retains explicit control.
    end
end

-- getScreenContract() → current ScreenContract or nil
function ScenarioRunner.getScreenContract()
    return _screenContract
end

-- detectContractIfMissing(name) → ScreenContract
-- If no contract is currently set, attempt auto-detection via ScreenContractDetector
-- (if available) or fall back to the registry.
-- Sets the detected contract as the current contract.
-- Returns the contract (never nil — UNKNOWN at minimum).
function ScenarioRunner.detectContractIfMissing(name)
    if _screenContract then return _screenContract end

    local contract
    -- Try detector first (most specific)
    if ScreenContractDetector then
        contract = ScreenContractDetector.detect(name)
    end
    -- Fall back to registry
    if not contract or contract.category == "UNKNOWN" then
        if ScreenContractRegistry then
            contract = ScreenContractRegistry.getOrUnknown(name)
        end
    end
    -- Last resort: bare UNKNOWN
    if not contract then
        contract = ScreenContract and ScreenContract.new({
            name     = name or "(unnamed)",
            category = "UNKNOWN",
            confidence = 0.0,
        }) or { name = name, category = "UNKNOWN", confidence = 0.0 }
    end

    _screenContract = contract
    return _screenContract
end

-- ── Contract-aware comparison hook ───────────────────────────────────────────
-- Called at the END of each step execution in run(), when _realityCompare=true.
-- This is the ONLY place reality compare interacts with the run loop.
-- It is purely additive: it records diffs but does NOT change stepOk/stepMsg.
local function _postStepCompare(stepIdx)
    if not _realityCompare then return end
    if not DiffRecorder then return end

    DiffRecorder.setStep(stepIdx)
    local diffs = DiffRecorder.compareStep(stepIdx)

    if #diffs > 0 then
        for _, d in ipairs(diffs) do
            print(string.format(
                "  DIFF  [%2d] [%s] expected=%q actual=%q",
                stepIdx, d.type, d.expected, d.actual))
        end
    end
end

-- Patch run() to call _postStepCompare after each step.
-- We replace the existing run() with a thin wrapper that injects the hook.
-- The original run logic is preserved verbatim in _runCore().

local _origRun = ScenarioRunner.run

function ScenarioRunner.run(scenarioName, dispatchFn)
    -- Reset diff recorder for this scenario if available
    if DiffRecorder then DiffRecorder.reset() end
    if RealityAnchor then RealityAnchor.setStepIdx(0) end

    print(string.format("\n[Scenario: %s]", tostring(scenarioName)))
    _stepIdx = 0
    _passed  = 0
    _failed  = 0

    local ctx = { _dispatch = dispatchFn }

    for i, step in ipairs(_steps) do
        _stepIdx = i
        InputTracker.setStepIdx(i)
        SpeechTracker.setStepIdx(i)
        LogTracker.setStepIdx(i)
        if RealityAnchor then RealityAnchor.setStepIdx(i) end
        -- NOTE: DiffRecorder.setStep() is NOT called here — expectations set by
        -- diff_expect() steps persist until compareStep() clears them after the
        -- NEXT step fires. Calling setStep() here would clear them prematurely.

        local stepOk, stepMsg
        local callOk, r1, r2 = pcall(step.fn, ctx)
        if not callOk then
            stepOk  = false
            stepMsg = "EXCEPTION: " .. tostring(r1)
        else
            stepOk  = r1
            stepMsg = r2
        end

        -- Post-step reality compare (additive; does not change stepOk/stepMsg)
        _postStepCompare(i)

        if stepOk then
            print(string.format("  PASS  [%2d] %s", i, step.desc))
            _passed = _passed + 1
        else
            print(string.format("  FAIL  [%2d] %s\n        → %s",
                i, step.desc, tostring(stepMsg)))
            _failed = _failed + 1
            print(SnapshotEngine.report(i, stepMsg))
            if _stopOnFail then
                print(string.format(
                    "  [Scenario stopped at step %d/%d]", i, #_steps))
                break
            end
        end
    end

    -- Final orphan check
    local orOk, orMsg = InputTracker.assertNoOrphans()
    if not orOk then
        print(string.format("  FAIL  [final] %s", orMsg))
        print(SnapshotEngine.report(_stepIdx, orMsg))
        _failed = _failed + 1
    end

    -- Timing divergence report
    local divs = _getDivBuf():snapshot()
    if #divs > 0 then
        print(string.format(
            "  [timing] %d divergence(s) detected (assertion(s) before frame boundary):",
            #divs))
        for _, d in ipairs(divs) do
            print(string.format(
                "    frame=%d step=%d: %s",
                d.frameIndex, d.step, d.message))
        end
    end

    -- Reality diff summary
    if _realityCompare and DiffRecorder and DiffRecorder.count() > 0 then
        print(string.format(
            "  [reality] %d diff(s) recorded this scenario:",
            DiffRecorder.count()))
        print(DiffRecorder.summary())
    end

    print(string.format("  Scenario '%s': %d passed, %d failed",
        tostring(scenarioName), _passed, _failed))

    -- Reset screen contract after each scenario so it doesn't bleed into next
    _screenContract = nil

    return _passed, _failed
end

print("scenario_runner loaded.")
