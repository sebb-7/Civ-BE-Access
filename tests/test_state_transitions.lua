-- tests/test_state_transitions.lua
-- Tests for HandlerStack state transitions: push/pop sequences, modal state
-- correctness, double-show guard patterns, and lifecycle integrity across
-- nested overlay transitions.
-- Depends on: HandlerStack, ContextPtr (from run.lua polyfills).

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
print("\n[State transitions]")

-- ── Reset HandlerStack for a clean slate ─────────────────────────────────────
HandlerStack = nil
Input        = nil
include("CivBEAccess_HandlerStack")

local _dispatch = nil
local _real_SIH = ContextPtr.SetInputHandler
ContextPtr.SetInputHandler = function(_, fn) _dispatch = fn end
HandlerStack.install()
ContextPtr.SetInputHandler = _real_SIH

-- ── Helper factories ─────────────────────────────────────────────────────────
local function _makeHandler(name, modal, onActivate, onDeactivate, onResume)
    return {
        name             = name,
        capturesAllInput = modal or false,
        onActivate       = onActivate,
        onDeactivate     = onDeactivate,
        onResume         = onResume,
        handleKey        = function() return false end,
    }
end

-- ── Section 1: Basic single handler lifecycle ─────────────────────────────────

local _events = {}
local function _track(label) return function() _events[#_events+1] = label end end

local h1 = _makeHandler("H1", false,
    _track("ACT:H1"), _track("DEACT:H1"), _track("RES:H1"))

_events = {}
HandlerStack.push(h1)
expect("single push: active_name = H1",     HandlerStack.active_name() == "H1")
expect("single push: ACT:H1 fired",         _events[1] == "ACT:H1")
expect("single push: size = 1",             HandlerStack.size() == 1)

_events = {}
HandlerStack.pop("H1")
expect("single pop: DEACT:H1 fired",        _events[1] == "DEACT:H1")
expect("single pop: active_name = nil",     HandlerStack.active_name() == nil)
expect("single pop: size = 0",              HandlerStack.size() == 0)

-- No onResume for empty stack
expect("single pop: no RES event (empty stack)",
    (function()
        for _, v in ipairs(_events) do
            if v == "RES:H1" then return false end
        end
        return true
    end)())

-- ── Section 2: Nested overlay push/pop sequence ───────────────────────────────

-- Simulates: WorldView (base) → Overlay A → Modal B → pop B → pop A → WorldView

local hBase = _makeHandler("WorldView", false,
    _track("ACT:WV"), _track("DEACT:WV"), _track("RES:WV"))
local hA    = _makeHandler("OverlayA", false,
    _track("ACT:A"), _track("DEACT:A"), _track("RES:A"))
local hB    = _makeHandler("ModalB", true,
    _track("ACT:B"), _track("DEACT:B"), _track("RES:B"))

_events = {}
HandlerStack.push(hBase)
HandlerStack.push(hA)
HandlerStack.push(hB)

expect("nested: size = 3",                  HandlerStack.size() == 3)
expect("nested: top = ModalB",              HandlerStack.active_name() == "ModalB")
-- No onSuspend provided, so ACTs fire consecutively at indices 1, 2, 3
expect("nested: push sequence fires ACTs in order",
    _events[1] == "ACT:WV" and _events[2] == "ACT:A" and _events[3] == "ACT:B")

-- Dispatch goes only to top (ModalB captures all)
local _reached = {}
hB.handleKey = function(self, nk) _reached[#_reached+1] = "B"; return false end
expect("modal top swallows unhandled keys", _dispatch(KeyEvents.KeyDown, 42, 0) == true)
expect("modal top reached",                 #_reached == 1)

-- Pop ModalB — OverlayA should get onResume (not onActivate)
_events = {}
HandlerStack.pop("ModalB")
expect("pop ModalB: DEACT:B fires",         _events[1] == "DEACT:B")
expect("pop ModalB: RES:A fires",           _events[2] == "RES:A")
expect("pop ModalB: ACT:A NOT re-fired",
    (function()
        for _, v in ipairs(_events) do
            if v == "ACT:A" then return false end
        end
        return true
    end)())
expect("pop ModalB: top = OverlayA",        HandlerStack.active_name() == "OverlayA")

-- Pop OverlayA — WorldView should get onResume
_events = {}
HandlerStack.pop("OverlayA")
expect("pop OverlayA: DEACT:A fires",       _events[1] == "DEACT:A")
expect("pop OverlayA: RES:WV fires",        _events[2] == "RES:WV")

-- Pop WorldView — stack empty
_events = {}
HandlerStack.pop("WorldView")
expect("pop WorldView: stack empty",        HandlerStack.size() == 0)
expect("pop WorldView: active_name nil",    HandlerStack.active_name() == nil)

-- ── Section 3: Double-show guard (pushed guard prevents double push) ──────────

-- Simulates the _pushed guard found in overlay ShowHideHandlers:
--   if not _pushed then HandlerStack.push(h); _pushed = true end

local _pushed_guard = false
local hGuarded = _makeHandler("Guarded", true,
    _track("ACT:G"), _track("DEACT:G"), _track("RES:G"))

local function showGuarded()
    if not _pushed_guard then
        HandlerStack.push(hGuarded)
        _pushed_guard = true
    end
end

local function hideGuarded()
    if _pushed_guard then
        HandlerStack.pop("Guarded")
        _pushed_guard = false
    end
end

_events = {}
showGuarded()
expect("first show: pushed (size=1)",       HandlerStack.size() == 1)

_events = {}
showGuarded()  -- second call should be no-op due to guard
expect("second show: guard prevents double push", HandlerStack.size() == 1)
expect("second show: ACT:G not fired twice",
    (function()
        local count = 0
        for _, v in ipairs(_events) do
            if v == "ACT:G" then count = count + 1 end
        end
        return count == 0  -- no second activation
    end)())

local okInt, _ = HandlerStack.assertIntegrity()
expect("guarded push: no duplicates (integrity ok)", okInt == true)

hideGuarded()
expect("hide: stack empty after guarded pop", HandlerStack.size() == 0)

-- Double-hide should be a no-op (guard prevents it)
hideGuarded()
expect("second hide: guard prevents double pop", HandlerStack.size() == 0)

-- ── Section 4: Pop miss is a no-op ───────────────────────────────────────────

HandlerStack.push({ name = "Sole", handleKey = function() return false end })
HandlerStack.pop("WrongName")
expect("pop wrong name: no-op, size still 1", HandlerStack.size() == 1)
expect("pop wrong name: top unchanged",       HandlerStack.active_name() == "Sole")
HandlerStack.pop("Sole")

-- ── Section 5: Stack fully drained, then reused ───────────────────────────────

HandlerStack.push({ name = "Temp1", handleKey = function() return false end })
HandlerStack.push({ name = "Temp2", handleKey = function() return false end })
HandlerStack.pop("Temp2")
HandlerStack.pop("Temp1")
expect("drained stack: size = 0",            HandlerStack.size() == 0)
expect("drained stack: dispatch false",      _dispatch(KeyEvents.KeyDown, 65, 0) == false)

-- Reuse after drain
HandlerStack.push({ name = "Reuse", handleKey = function(self, nk)
    return nk == 65
end })
expect("reuse after drain: size = 1",        HandlerStack.size() == 1)
expect("reuse after drain: dispatch consumed", _dispatch(KeyEvents.KeyDown, 65, 0) == true)
HandlerStack.pop("Reuse")
expect("reuse: stack clean after pop",       HandlerStack.size() == 0)

-- ── Section 6: Non-KeyDown events always pass through ────────────────────────

local hCatcher = {
    name             = "Catcher",
    capturesAllInput = true,
    handleKey        = function() return true end,
}
HandlerStack.push(hCatcher)
expect("non-KeyDown (type=2): always false",  _dispatch(2, 65, 0) == false)
expect("non-KeyDown (type=3): always false",  _dispatch(3, 65, 0) == false)
expect("KeyDown (type=1): captured by modal", _dispatch(KeyEvents.KeyDown, 65, 0) == true)
HandlerStack.pop("Catcher")

-- ── Summary ───────────────────────────────────────────────────────────────────
print(string.format("  State transitions: %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
