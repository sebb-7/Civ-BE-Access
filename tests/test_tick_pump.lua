-- tests/test_tick_pump.lua
-- Offline tests for CivBEAccess_TickPump.lua.

local _pass = 0
local _fail = 0
local function expect(desc, cond)
    if cond then print("  PASS  " .. desc); _pass = _pass + 1
    else            print("  FAIL  " .. desc); _fail = _fail + 1 end
end
print("\n[TickPump]")

CivBEAccess_TickPump = nil
include("CivBEAccess_TickPump")
CivBEAccess_TickPump._reset()

-- ── run_once fires on next tick ──────────────────────────────────────────────
local _fired_a = false
CivBEAccess_TickPump.run_once(function() _fired_a = true end)
expect("queue depth=1 after run_once",   CivBEAccess_TickPump.queue_depth() == 1)
CivBEAccess_TickPump.tick(0)
expect("run_once fires on tick",         _fired_a == true)
expect("queue drained",                  CivBEAccess_TickPump.queue_depth() == 0)

-- ── run_once with delay does NOT fire immediately ────────────────────────────
-- Install a deterministic clock for this section. The ambient harness
-- GetTickCount granularity is not fixed (run.lua mutates it to +800 ms/call for
-- the GameEvents debounce tests), so the delay deadline must be driven by a
-- clock this test fully controls — otherwise a single tick can leap past the
-- 10 ms threshold and fire prematurely.
CivBEAccess_TickPump._reset()
local _saved_gtc = CivBEAccess.GetTickCount
local _fake_ms   = 1000
CivBEAccess.GetTickCount = function() return _fake_ms end

local _fired_b = false
CivBEAccess_TickPump.run_once(function() _fired_b = true end, 10)  -- deadline = 1010
CivBEAccess_TickPump.tick(0)                                       -- now = 1000 < 1010
expect("delayed run_once not fired before deadline",
    _fired_b == false and CivBEAccess_TickPump.queue_depth() == 1)
_fake_ms = 1010                                                    -- reach the deadline
CivBEAccess_TickPump.tick(0)
expect("delayed run_once fires after deadline",
    _fired_b == true and CivBEAccess_TickPump.queue_depth() == 0)
CivBEAccess.GetTickCount = _saved_gtc

-- ── Failure in one one-shot doesn't break others ─────────────────────────────
CivBEAccess_TickPump._reset()
local _fired_after_error = false
CivBEAccess_TickPump.run_once(function() error("intentional") end)
CivBEAccess_TickPump.run_once(function() _fired_after_error = true end)
CivBEAccess_TickPump.tick(0)
expect("erroring one-shot does not block siblings", _fired_after_error == true)

-- ── tick drives Screen._tick (cross-state resume polling) ────────────────────
CivBEAccess_Screen = nil
Screen             = nil
include("CivBEAccess_Screen")
local _resumed = {}
CivBEAccess_Screen.push("TickPumpResume", {
    on_activate = function(top) _resumed[#_resumed + 1] = top.name end,
})
CivBEAccess_TickPump._reset()
CivBEAccess_TickPump.tick(0)
expect("TickPump drives Screen._tick",   #_resumed == 1 and _resumed[1] == "TickPumpResume")
CivBEAccess_Screen.pop("TickPumpResume")

-- ── tick drives HandlerStack active.tick when present ────────────────────────
local _stack_top_ticked = false
HandlerStack = {
    peek = function() return {
        name = "Stub",
        tick = function(self) _stack_top_ticked = true end,
    } end,
}
CivBEAccess_TickPump.tick(0)
expect("TickPump invokes active HandlerStack top.tick", _stack_top_ticked == true)

-- ── install is idempotent ────────────────────────────────────────────────────
local _set_update_called = 0
local _stub_ctx = {
    SetUpdate = function(_, fn) _set_update_called = _set_update_called + 1 end,
}
CivBEAccess_TickPump._reset()
CivBEAccess_TickPump.install(_stub_ctx)
CivBEAccess_TickPump.install(_stub_ctx)
CivBEAccess_TickPump.install(_stub_ctx)
expect("install only calls SetUpdate once",  _set_update_called == 1)

-- ── frame counter monotonic ──────────────────────────────────────────────────
CivBEAccess_TickPump._reset()
expect("frame_count starts at 0",        CivBEAccess_TickPump.frame_count() == 0)
CivBEAccess_TickPump.tick(0)
CivBEAccess_TickPump.tick(0)
CivBEAccess_TickPump.tick(0)
expect("frame_count tracks ticks",       CivBEAccess_TickPump.frame_count() == 3)

print(string.format("\n[TickPump] %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
