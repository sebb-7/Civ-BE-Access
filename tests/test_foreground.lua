-- tests/test_foreground.lua
-- Offline tests for CivBEAccess_Foreground.lua — cross-state single-foreground
-- exclusion protocol. The live bus is LuaEvents; offline we drive incoming
-- claims from "another state" via the _inject seam (broadcast is a guarded
-- no-op because the harness LuaEvents has no CivBEAccess_ScreenForeground key).

local _pass = 0
local _fail = 0
local function expect(desc, cond)
    if cond then print("  PASS  " .. desc); _pass = _pass + 1
    else            print("  FAIL  " .. desc); _fail = _fail + 1 end
end
print("\n[Foreground]")

CivBEAccess_Foreground = nil
include("CivBEAccess_Foreground")
local FG = CivBEAccess_Foreground

-- ── claim records the local owner ─────────────────────────────────────────────
FG._reset()
FG.claim("EconOverview", function() end)
expect("claim sets current owner", FG.current() == "EconOverview")

-- ── release clears the local owner ────────────────────────────────────────────
FG.release("EconOverview")
expect("release clears current owner", FG.current() == nil)

-- ── release of a non-owned name is a no-op ────────────────────────────────────
FG._reset()
FG.claim("EconOverview", function() end)
FG.release("SomethingElse")
expect("release of wrong name leaves owner intact", FG.current() == "EconOverview")

-- ── incoming claim for a DIFFERENT screen closes us ───────────────────────────
FG._reset()
local _closed = false
FG.claim("EconOverview", function() _closed = true end)
FG._inject("DiplomacySummary", 1)   -- another state took the foreground
expect("different-name claim fires our closeFn", _closed == true)
expect("different-name claim clears local owner", FG.current() == nil)

-- ── incoming claim for the SAME screen is a no-op (no self-close) ─────────────
FG._reset()
local _self_closed = false
FG.claim("EconOverview", function() _self_closed = true end)
FG._inject("EconOverview", 2)       -- echo of our own broadcast
expect("same-name claim does not close us",  _self_closed == false)
expect("same-name claim keeps local owner",  FG.current() == "EconOverview")

-- ── incoming claim when we hold nothing is a no-op ────────────────────────────
FG._reset()
FG._inject("MilitaryOverview", 3)
expect("incoming claim with no local owner is harmless", FG.current() == nil)

-- ── claim with no closeFn: incoming claim still clears, just nothing to close ─
FG._reset()
FG.claim("QuestLog")                 -- no closeFn supplied
FG._inject("TechTree", 4)
expect("claim without closeFn still yields foreground", FG.current() == nil)

-- ── reentrancy: closeFn that re-enters via _inject must not recurse ───────────
-- A real closeFn triggers the engine close, whose onDeactivate may fire more
-- foreground traffic. The _suppress guard must stop that re-entering close.
FG._reset()
local _close_calls = 0
FG.claim("EconOverview", function()
    _close_calls = _close_calls + 1
    FG._inject("Reentrant", 99)      -- simulate close-side foreground traffic
end)
FG._inject("DiplomacySummary", 5)
expect("reentrant close fires exactly once", _close_calls == 1)

-- ── error in closeFn is caught, owner still cleared ───────────────────────────
FG._reset()
FG.claim("EconOverview", function() error("intentional close failure") end)
local ok = pcall(function() FG._inject("DiplomacySummary", 6) end)
expect("error in closeFn does not propagate", ok == true)
expect("error in closeFn still clears owner",  FG.current() == nil)

-- ── re-claim after auto-close works (new screen owns foreground) ──────────────
FG._reset()
FG.claim("EconOverview", function() end)
FG._inject("DiplomacySummary", 7)   -- closes Econ
FG.claim("DiplomacySummary", function() end)
expect("can claim again after being auto-closed", FG.current() == "DiplomacySummary")

print(string.format("\n[Foreground] %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
