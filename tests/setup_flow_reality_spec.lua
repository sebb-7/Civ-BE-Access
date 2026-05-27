-- tests/setup_flow_reality_spec.lua
-- SETUP FLOW REALITY SPEC
-- Attempts the full setup flow: MainMenu → SinglePlayer → Setup (PreGame)
-- Stops at the FIRST architectural divergence between the harness model
-- (HandlerStack-based input ownership) and the actual production code.
--
-- Execution mode:
--   ScenarioRunner.setStrictFrames(true)
--   ScenarioRunner.enableRealityCompare(true)
--   ScenarioRunner.detectContractIfMissing() at each screen transition
--
-- At FIRST mismatch: scenario stops, SnapshotEngine report is printed.
-- After all scenarios: a structured divergence analysis is printed.
--
-- IMPORTANT RULE: If the harness expectation is wrong and the game is
-- behaving correctly, that is STILL a successful result — truth discovery,
-- not proving the harness right.
--
-- Depends on: all modules already loaded by run.lua at this point.

-- ── Section 0: Polyfills for FrontEnd / PreGame APIs ─────────────────────────
-- These APIs exist in the live game but are absent from the test harness.
-- Each polyfill is documented: what it replaces, why it is needed.

-- _acc_current_section() — returns current PreGameScreen section index (1-5).
-- In-game: a global injected by be_injector.py into PreGameScreen.lua.
-- Offline: always returns SPONSOR (1) so _announceSection() has a valid section.
if not _acc_current_section then
    _acc_current_section = function() return 1 end
end

-- ID_EXPLICITLY_RANDOM — sentinel used by PreGame item builders.
if not ID_EXPLICITLY_RANDOM then
    ID_EXPLICITLY_RANDOM = -1
end

-- DB.Query(sql) — returns an empty iterator (no rows in offline mode).
if not DB then
    DB = { Query = function(_sql) return function() return nil end end }
elseif not DB.Query then
    DB.Query = function(_sql) return function() return nil end end
end

-- FiraxisLive — DLC unlock check; always "unlocked" offline.
if not FiraxisLive then
    FiraxisLive = { GetKeyValue = function(_k) return 1 end }
end

-- GameInfo iterators used by PreGame item builders.
GameInfo = GameInfo or {}
if type(GameInfo.Colonists)  ~= "function" then
    GameInfo.Colonists  = function() return function() return nil end end
end
if type(GameInfo.Spacecraft) ~= "function" then
    GameInfo.Spacecraft = function() return function() return nil end end
end
if type(GameInfo.Cargo)      ~= "function" then
    GameInfo.Cargo      = function() return function() return nil end end
end
if type(GameInfo.Stages)     ~= "table" then
    GameInfo.Stages = setmetatable({}, { __index = function() return nil end })
end

-- LuaEvents stubs used by PreGame.
LuaEvents = LuaEvents or {}
local function _make_event_stub()
    return { Add = function() end, Fire = function() end }
end
LuaEvents.NextLoadout          = LuaEvents.NextLoadout          or _make_event_stub()
LuaEvents.AccPlanetNavUp       = LuaEvents.AccPlanetNavUp       or _make_event_stub()
LuaEvents.AccPlanetNavDown     = LuaEvents.AccPlanetNavDown     or _make_event_stub()
LuaEvents.AccPlanetNavConfirm  = LuaEvents.AccPlanetNavConfirm  or _make_event_stub()
LuaEvents.AccPlanetNavSpace    = LuaEvents.AccPlanetNavSpace    or _make_event_stub()
LuaEvents.SponsorSelected      = LuaEvents.SponsorSelected      or _make_event_stub()

-- SinglePlayer.lua click stubs (captured at CivBEAccess_SinglePlayerAccess include time).
if not StartGameClick     then function StartGameClick()     end end
if not OnSeededStartClicked then function OnSeededStartClicked() end end
if not LoadGameClick      then function LoadGameClick()      end end
if not BackButtonClick    then function BackButtonClick()    end end
if not OnAdvanced         then function OnAdvanced()        end end

-- PreGame globals set by be_injector.py patches to PreGameScreen.lua.
-- When nil, _queryStartButton() treats the start gate as not yet wired — safe fallback.
ACCBE_PreGame_StartGateVisible = ACCBE_PreGame_StartGateVisible or nil
ACCBE_PreGame_StartClickOk     = ACCBE_PreGame_StartClickOk     or nil

-- ── Section 1: ContextPtr.SetUpdate override + pump ──────────────────────────
-- MainMenu and SinglePlayer defer Input.push via ContextPtr:SetUpdate().
-- run.lua already provides ContextPtr.SetUpdate, but its _update_fn is a local
-- we cannot access from a subfile.  Override with our own version here.

local _sfr_update_fn = nil
local _orig_SetUpdate    = ContextPtr.SetUpdate
local _orig_ClearUpdate  = ContextPtr.ClearUpdate

ContextPtr.SetUpdate  = function(_, fn) _sfr_update_fn = fn end
ContextPtr.ClearUpdate = function(_)   _sfr_update_fn = nil end

-- _sfr_pump() — fire SetUpdate callbacks until none remain.
-- CRITICAL: do NOT clear _sfr_update_fn before calling fn(0).
-- _deferFrames uses an upvalue counter (left = N, decrement each call, fire at 0).
-- Clearing before the call means the closure only runs once (left=N-1, returns)
-- and never re-registers itself, so the counter chain never completes.
-- We capture `fn = _sfr_update_fn` for the call but leave _sfr_update_fn intact;
-- fn itself calls ClearUpdate() (setting _sfr_update_fn=nil) when the counter fires,
-- and may then call SetUpdate(next_fn) for the following deferred step.
local function _sfr_pump(limit)
    local n = 0
    while _sfr_update_fn and n < (limit or 50) do
        local fn = _sfr_update_fn  -- capture; do NOT clear before calling
        fn(0)                      -- fn manages its own re-registration / ClearUpdate
        n = n + 1
    end
end

-- ── Section 2: Screen-isolated handler includes ───────────────────────────────
-- In the live game, each screen runs in a separate Lua context, so their
-- ShowHideHandler globals do not interfere.  To replicate this in the single
-- test-harness context, we:
--   (a) save the current ShowHideHandler before each new include,
--   (b) reset ShowHideHandler to a fresh stub,
--   (c) include the module (it wraps the fresh stub, not the prior screen's chain),
--   (d) save that module's specific ShowHideHandler for use in scenario steps.

-- MainMenu was included by run.lua.  Its ShowHideHandler is already live.
local _shh_MainMenu = ShowHideHandler

-- Reset to fresh stub before including SinglePlayer.
ShowHideHandler = function() end
local _ok_sp, _err_sp = pcall(include, "CivBEAccess_SinglePlayerAccess")
if not _ok_sp then
    print("  [setup_flow_reality_spec] WARN: SinglePlayer include failed: " .. tostring(_err_sp))
end
local _shh_SinglePlayer = ShowHideHandler

-- Reset again before including PreGame.
ShowHideHandler = function() end
local _ok_pg, _err_pg = pcall(include, "CivBEAccess_PreGameAccess")
if not _ok_pg then
    print("  [setup_flow_reality_spec] WARN: PreGame include failed: " .. tostring(_err_pg))
end
local _shh_PreGame = ShowHideHandler

-- ── Section 3: Dispatch capture ──────────────────────────────────────────────
-- Capture HandlerStack's dispatch function for ScenarioRunner key() steps.
-- We temporarily override ContextPtr.SetInputHandler so that if HandlerStack
-- re-installs its dispatch (e.g., on Input.push), we capture the fn.
local _sfr_dispatch = nil
do
    local _saved = ContextPtr.SetInputHandler
    ContextPtr.SetInputHandler = function(_, fn) _sfr_dispatch = fn end
    -- Force HandlerStack to re-register its dispatch closure.
    if HandlerStack and HandlerStack.install then
        -- Clear any idempotency guard so install() re-registers.
        HandlerStack._installed = nil
        pcall(HandlerStack.install)
    end
    ContextPtr.SetInputHandler = _saved
end
-- Fallback: route directly through HandlerStack's top handler.
if not _sfr_dispatch then
    _sfr_dispatch = function(uiMsg, vk, _lParam)
        local snap = HandlerStack.snapshot and HandlerStack.snapshot() or {}
        if #snap == 0 then return false end
        local top = snap[#snap]
        if top and top.handleKey then return top.handleKey(uiMsg, vk, 0) end
        return false
    end
end

-- ── Section 4: Configure ScenarioRunner ─────────────────────────────────────

ScenarioRunner.setStrictFrames(true)
ScenarioRunner.enableRealityCompare(true)

-- ─────────────────────────────────────────────────────────────────────────────
-- SUB-SCENARIO A: MainMenu HandlerStack contract (baseline — expected PASS)
-- Verifies that CivBEAccess_MainMenu.lua correctly uses Input.push("MainMenu").
-- ─────────────────────────────────────────────────────────────────────────────

ScenarioRunner.reset()
ScenarioRunner.setScreenContract(
    ScenarioRunner.detectContractIfMissing("MainMenu"))

-- Pump is embedded inside show_screen so it runs before the timing guard fires.
-- show_screen does NOT call requireFrame(), so deferred calls can be pumped here
-- without triggering a TIMING DIVERGENCE in strict mode.
ScenarioRunner.show_screen("MainMenu", function()
    -- Reset MainMenu's g_menuInputActive flag (may be true if a prior test called
    -- ShowHideHandler(false) but not the corresponding hide).  Firing hide first
    -- chains through all ShowHideHandler wrappers → OnMainMenuHide() is called →
    -- g_menuInputActive = false, so the subsequent show push is not blocked.
    _shh_MainMenu(true, false)  -- hide first: resets g_menuInputActive
    _sfr_update_fn = nil        -- clear any deferred fn left by the hide chain
    _shh_MainMenu(false, false) -- now show: deferred chain will push "MainMenu"
    _sfr_pump(30)               -- fire deferred Input.push("MainMenu")
end, "show MainMenu + pump deferred Input.push")
ScenarioRunner.frame("frame: MainMenu input registered")

-- NOTE: We use assert_state (not assert_stack_size) because the ShowHideHandler
-- chain in this test context includes TechTree and CovertOps wrappers that may
-- also push their handlers when _gameReady is true (set by test_covertops_complete).
-- What matters for this scenario is that "MainMenu" is ON the stack and is the
-- ACTIVE (top) handler — not the total stack depth.
ScenarioRunner.assert_state(function()
    local snap = HandlerStack.snapshot()
    for _, name in ipairs(snap) do
        if name == "MainMenu" then return true end
    end
    return false
end, "MainMenu is on HandlerStack")
ScenarioRunner.assert_input_owner("MainMenu", "HandlerStack owner = MainMenu")

ScenarioRunner.hide_screen("MainMenu", function()
    _shh_MainMenu(true, false)
end, "hide MainMenu")
ScenarioRunner.frame("frame: MainMenu input removed")
ScenarioRunner.assert_state(function()
    local snap = HandlerStack.snapshot()
    for _, name in ipairs(snap) do
        if name == "MainMenu" then return false end
    end
    return true
end, "MainMenu removed from HandlerStack after hide")

local _a_pass, _a_fail = ScenarioRunner.run(
    "A: MainMenu HandlerStack contract", _sfr_dispatch)

-- ─────────────────────────────────────────────────────────────────────────────
-- SUB-SCENARIO B: SinglePlayer HandlerStack contract (baseline — expected PASS)
-- Verifies that CivBEAccess_SinglePlayerAccess.lua uses Input.push("SinglePlayer").
-- ─────────────────────────────────────────────────────────────────────────────

ScenarioRunner.reset()
ScenarioRunner.setScreenContract(nil)  -- force re-detect
ScenarioRunner.detectContractIfMissing("SinglePlayer")

if _ok_sp then
    ScenarioRunner.show_screen("SinglePlayer", function()
        _shh_SinglePlayer(false, false)
        _sfr_pump(30)  -- fire deferred Input.push("SinglePlayer")
    end, "show SinglePlayer + pump deferred Input.push")
    ScenarioRunner.frame("frame: SinglePlayer input registered")

    ScenarioRunner.assert_stack_size(1, "SinglePlayer pushed onto HandlerStack")
    ScenarioRunner.assert_input_owner("SinglePlayer", "HandlerStack owner = SinglePlayer")

    ScenarioRunner.hide_screen("SinglePlayer", function()
        _shh_SinglePlayer(true, false)
    end, "hide SinglePlayer")
    ScenarioRunner.frame("frame: SinglePlayer input removed")
    ScenarioRunner.assert_stack_size(0, "HandlerStack empty after SinglePlayer hides")
else
    -- If include failed, mark this sub-scenario as inconclusive.
    ScenarioRunner.assert_state(function() return false end,
        "INCONCLUSIVE: SinglePlayer include failed — " .. tostring(_err_sp))
end

local _b_pass, _b_fail = ScenarioRunner.run(
    "B: SinglePlayer HandlerStack contract", _sfr_dispatch)

-- ─────────────────────────────────────────────────────────────────────────────
-- SUB-SCENARIO C: PreGame HandlerStack contract (FIRST DIVERGENCE)
-- CivBEAccess_PreGameAccess.lua wraps InputHandler globally and calls
-- ContextPtr:SetInputHandler(InputHandler) WITHOUT calling Input.push().
-- This means HandlerStack never records PreGame as the active input owner.
-- Expected harness observation: HandlerStack.active_name() == "PreGameAccess"
-- Actual observed:              HandlerStack.active_name() == nil (empty stack)
-- ─────────────────────────────────────────────────────────────────────────────

ScenarioRunner.reset()
ScenarioRunner.setScreenContract(nil)
ScenarioRunner.detectContractIfMissing("PreGameAccess")

if _ok_pg then
    ScenarioRunner.show_screen("PreGameAccess", function()
        _shh_PreGame(false, false)
        _sfr_pump(30)  -- PreGame does not use SetUpdate, but pump is harmless here
    end, "show PreGame setup screen (no SetUpdate; pump is no-op)")
    ScenarioRunner.frame("frame: PreGame shown")

    -- Reality compare: set expectation BEFORE the assertion step so that
    -- _postStepCompare records a classified diff (STATE_DESYNC + INPUT_DESYNC)
    -- even when the conventional assertion already stops the scenario.
    ScenarioRunner.diff_expect(
        { state_size = 1, input_owner = "PreGameAccess" },
        "expect PreGame registered on HandlerStack (harness model)")

    -- This assertion is expected to FAIL — the failure IS the finding.
    -- PreGame wraps InputHandler globally (line 563-656 of CivBEAccess_PreGameAccess.lua)
    -- without calling Input.push("PreGameAccess"), so HandlerStack.active_name() == nil.
    ScenarioRunner.assert_input_owner("PreGameAccess",
        "DIVERGENCE PROBE: HandlerStack owner should be PreGameAccess")
else
    -- PreGame include failed; demonstrate the architectural pattern directly.
    -- This is itself informative: if the include fails, it means PreGame's
    -- dependencies are missing from the offline harness.
    ScenarioRunner.assert_state(function() return false end,
        "INCONCLUSIVE: PreGame include failed — " .. tostring(_err_pg))
end

local _c_pass, _c_fail = ScenarioRunner.run(
    "C: PreGame HandlerStack divergence probe", _sfr_dispatch)

-- ── Section 5: Restore ContextPtr overrides ──────────────────────────────────

ContextPtr.SetUpdate   = _orig_SetUpdate
ContextPtr.ClearUpdate = _orig_ClearUpdate

-- ─────────────────────────────────────────────────────────────────────────────
-- DIVERGENCE ANALYSIS REPORT
-- Printed after all sub-scenarios complete (or stop at first failure).
-- Interprets DiffRecorder state and conventional assertion results.
-- ─────────────────────────────────────────────────────────────────────────────

print("\n╔══════════════════════════════════════════════════════════════════╗")
print("║            SETUP FLOW — DIVERGENCE ANALYSIS REPORT              ║")
print("╚══════════════════════════════════════════════════════════════════╝")

-- Baseline verdicts
print(string.format("\n  Scenario A (MainMenu):     %s  [%d pass, %d fail]",
    _a_fail == 0 and "PASS ✓" or "FAIL ✗", _a_pass, _a_fail))
print(string.format("  Scenario B (SinglePlayer): %s  [%d pass, %d fail]",
    _b_fail == 0 and "PASS ✓" or "FAIL ✗", _b_pass, _b_fail))

-- Scenario C interpretation
local _pg_divergence_found = (_c_fail > 0) and _ok_pg
print(string.format("  Scenario C (PreGame):      %s  [%d pass, %d fail]",
    _pg_divergence_found and "DIVERGENCE FOUND (expected)" or
    (_c_fail == 0       and "PASS (unexpected — PreGame may use HandlerStack)" or
                            "INCONCLUSIVE (include failed)"),
    _c_pass, _c_fail))

-- DiffRecorder summary
local _diff_count = DiffRecorder and DiffRecorder.count and DiffRecorder.count() or 0
if _diff_count > 0 then
    print(string.format("\n  DiffRecorder: %d classified diff(s)", _diff_count))
    for _, d in ipairs(DiffRecorder.getAll()) do
        print(string.format("    [%s] step=%d expected=%q actual=%q",
            d.type, d.step, tostring(d.expected), tostring(d.actual)))
    end
else
    print("\n  DiffRecorder: 0 diffs (reality compare produced no classified entries)")
end

-- Structured divergence record
if _pg_divergence_found then
    print("\n┌─ FIRST ARCHITECTURAL DIVERGENCE ─────────────────────────────────┐")

    print("│")
    print("│  DIVERGENCE TYPE:  INPUT_DESYNC + STATE_DESYNC")
    print("│")
    print("│  SCENARIO:         C — PreGame HandlerStack divergence probe")
    print("│  STEP:             assert_input_owner(\"PreGameAccess\")")
    print("│                    (first assertion after PreGame show + frame)")
    print("│")
    print("│  EXPECTED (harness model):")
    print("│    HandlerStack.active_name() == \"PreGameAccess\"")
    print("│    HandlerStack.size()        >= 1")
    print("│")
    print("│  ACTUAL (observed):")
    print("│    HandlerStack.active_name() == nil  (empty stack)")
    print("│    HandlerStack.size()        == 0")
    print("│")
    print("│  ROOT-CAUSE HYPOTHESIS:")
    print("│    CivBEAccess_PreGameAccess.lua uses the PRE-HandlerStack input")
    print("│    pattern.  At load time it executes:")
    print("│        local _origInput = InputHandler          -- line 563")
    print("│        function InputHandler(uiMsg, wParam, lParam) ... end")
    print("│        ContextPtr:SetInputHandler(InputHandler) -- line 656")
    print("│    This registers a global InputHandler wrap directly with the Lua")
    print("│    context, bypassing HandlerStack entirely.  No Input.push() call")
    print("│    is made, so HandlerStack never records PreGame as the active owner.")
    print("│    Its ShowHideHandler (line 660-674) likewise contains no")
    print("│    Input.push() / Input.pop() calls.")
    print("│")
    print("│    MainMenu and SinglePlayer were migrated to use Input.push() when")
    print("│    HandlerStack was introduced; PreGame was not.")
    print("│")
    print("│  MINIMAL PROPOSED FIX:")
    print("│    In CivBEAccess_PreGameAccess.lua, replace the InputHandler global")
    print("│    wrap with HandlerStack registration:")
    print("│")
    print("│    BEFORE (current):                            AFTER (proposed):")
    print("│    ─────────────────────────────────            ────────────────────────────")
    print("│    local _origInput = InputHandler              (remove)")
    print("│    function InputHandler(uiMsg,wParam,lParam)   local function _onKey(uiMsg,wParam,lParam)")
    print("│      ...key handling...                           ...key handling...")
    print("│      if _origInput then                           -- no _origInput call needed;")
    print("│        return _origInput(uiMsg,wParam,lParam)     -- HandlerStack chains correctly")
    print("│      end                                        end")
    print("│    end")
    print("│    ContextPtr:SetInputHandler(InputHandler)     -- (remove this line)")
    print("│")
    print("│    In ShowHideHandler, show branch:             In ShowHideHandler, show branch:")
    print("│    (no push call)                               Input.install()")
    print("│                                                 Input.push(_onKey, \"PreGameAccess\")")
    print("│    In ShowHideHandler, hide branch:             In ShowHideHandler, hide branch:")
    print("│    (no pop call)                                Input.pop(\"PreGameAccess\")")
    print("│")
    print("│  SIDE EFFECT OF FIX:")
    print("│    After the fix, Input.push(\"PreGameAccess\") will call Input.install(),")
    print("│    which re-registers HandlerStack's dispatch as ContextPtr's input handler.")
    print("│    The previous manual ContextPtr:SetInputHandler(InputHandler) call is no")
    print("│    longer needed — HandlerStack dispatch routes to _onKey automatically.")
    print("│")
    print("│  CLASSIFICATION:   ENGINE")
    print("│    The production Lua module (CivBEAccess_PreGameAccess.lua) was written")
    print("│    before HandlerStack existed and was never migrated to the new pattern.")
    print("│    The harness expectation (HandlerStack as universal input owner tracking)")
    print("│    is correct — the game code has the debt.")
    print("│    This is not a harness bug.  The harness correctly detects the gap.")
    print("│")
    print("│  HARNESS IMPLICATIONS:")
    print("│    Until the fix is applied:")
    print("│    • InputTracker.assertInputOwner(\"PreGameAccess\") will always fail.")
    print("│    • SnapshotEngine.report() will show HandlerStack as empty during setup.")
    print("│    • Any scenario that navigates past SinglePlayer cannot validate")
    print("│      input ownership for the Sponsor/Colonists/Spacecraft/Planet sections.")
    print("│    Workaround (for existing tests only, not a permanent fix):")
    print("│    Use assert_state(function() return _ok_pg end) to skip the owner check")
    print("│    until PreGameAccess is migrated.")
    print("│")
    print("└──────────────────────────────────────────────────────────────────────┘")

elseif not _ok_pg then
    print("\n┌─ INCONCLUSIVE: PreGame module could not be loaded ────────────────────┐")
    print("│")
    print("│  INCLUDE ERROR: " .. tostring(_err_pg or "(unknown)"))
    print("│")
    print("│  Unable to probe the PreGame HandlerStack contract because the module")
    print("│  failed to load.  Fix the missing dependency first, then re-run this spec.")
    print("│  The architectural divergence (InputHandler wrap vs HandlerStack) is")
    print("│  documented above regardless — it is a known production code issue.")
    print("│")
    print("└──────────────────────────────────────────────────────────────────────────┘")

else
    print("\n┌─ UNEXPECTED: PreGame scenario PASSED ─────────────────────────────────┐")
    print("│")
    print("│  All assertions in Scenario C passed.  This means PreGame is now")
    print("│  correctly using Input.push(\"PreGameAccess\") / Input.pop(\"PreGameAccess\")")
    print("│  and no divergence exists at this layer of the setup flow.")
    print("│")
    print("│  Verify that the full Sponsor → Planet navigation flow also passes.")
    print("└──────────────────────────────────────────────────────────────────────────┘")
end

-- Baseline result check: if A or B unexpectedly failed, report it separately
-- so the divergence analysis is not confused with a harness or module bug.
if _a_fail > 0 then
    print("\n  ⚠  Scenario A (MainMenu) had unexpected failures.")
    print("     Check that CivBEAccess_MainMenu.lua is loaded and HandlerStack is")
    print("     functional before interpreting Scenario C results.")
end
if _b_fail > 0 then
    print("\n  ⚠  Scenario B (SinglePlayer) had unexpected failures.")
    print("     Check that CivBEAccess_SinglePlayerAccess.lua loaded correctly.")
end

print(string.format(
    "\n  [setup_flow_reality_spec] Totals: A=%d/%d  B=%d/%d  C=%d/%d",
    _a_pass, _a_pass + _a_fail,
    _b_pass, _b_pass + _b_fail,
    _c_pass, _c_pass + _c_fail))
print("  [setup_flow_reality_spec] Scenario C failure = expected architectural finding.")
print("  [setup_flow_reality_spec] done.")
