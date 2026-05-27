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

-- ── Initialization ────────────────────────────────────────────────────────────

function ScenarioRunner.reset()
    _steps    = {}
    _stepIdx  = 0
    _passed   = 0
    _failed   = 0
    -- Drain HandlerStack silently so each scenario starts clean.
    -- Pops from top to bottom using the current snapshot.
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

function ScenarioRunner.key(vk, desc)
    local label = desc or ("key(" .. tostring(vk) .. ")")
    _addStep(label, function(ctx)
        local dispatch = ctx._dispatch
        if not dispatch then
            return false, "no dispatch function installed (HandlerStack.install() not called)"
        end
        local consumed = dispatch(KeyEvents.KeyDown, vk, 0)
        InputTracker.recordKey(vk, consumed)
        return true, nil
    end)
end

function ScenarioRunner.expect_speech(text, desc)
    _addStep(desc or ("expect_speech(" .. tostring(text) .. ")"), function(_ctx)
        return SpeechTracker.expectSpeech(text)
    end)
end

function ScenarioRunner.expect_interrupt(text, desc)
    _addStep(desc or ("expect_interrupt(" .. tostring(text) .. ")"), function(_ctx)
        return SpeechTracker.expectInterrupt(text)
    end)
end

function ScenarioRunner.assert_input_owner(name, desc)
    _addStep(desc or ("assert_input_owner(" .. tostring(name) .. ")"), function(_ctx)
        return InputTracker.assertInputOwner(name)
    end)
end

function ScenarioRunner.assert_stack_size(n, desc)
    _addStep(desc or ("assert_stack_size(" .. tostring(n) .. ")"), function(_ctx)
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

    print(string.format("  Scenario '%s': %d passed, %d failed",
        tostring(scenarioName), _passed, _failed))
    return _passed, _failed
end

-- setStopOnFail(bool) — whether to stop after first failure (default true)
function ScenarioRunner.setStopOnFail(v)
    _stopOnFail = v
end

print("scenario_runner loaded.")
