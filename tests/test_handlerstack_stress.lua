-- tests/test_handlerstack_stress.lua
-- Stress tests for CivBEAccess_HandlerStack: observability API, lifecycle ordering,
-- capturesAllInput barriers, error recovery, and rapid push/pop stability.
-- Depends on: HandlerStack, ContextPtr (both provided by run.lua polyfills).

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
print("\n[HandlerStack stress]")

-- ── Reset module for a clean slate ────────────────────────────────────────────
HandlerStack = nil
Input        = nil
include("CivBEAccess_HandlerStack")

local _dispatch = nil
local _real_SIH = ContextPtr.SetInputHandler
ContextPtr.SetInputHandler = function(_, fn) _dispatch = fn end
HandlerStack.install()
ContextPtr.SetInputHandler = _real_SIH

-- ── Section 1: Observability — snapshot / size / assertIntegrity ─────────────

-- 1a: empty stack
expect("size() on empty stack = 0",             HandlerStack.size() == 0)
expect("snapshot() on empty stack returns {}",  #HandlerStack.snapshot() == 0)

local ok0, issues0 = HandlerStack.assertIntegrity()
expect("assertIntegrity() passes on empty stack", ok0 == true and #issues0 == 0)

-- 1b: push three handlers; snapshot mirrors push order
local ha = { name = "Alpha", handleKey = function() return false end }
local hb = { name = "Beta",  handleKey = function() return false end }
local hc = { name = "Gamma", handleKey = function() return false end }
HandlerStack.push(ha)
HandlerStack.push(hb)
HandlerStack.push(hc)

expect("size() = 3 after three pushes",         HandlerStack.size() == 3)
local snap = HandlerStack.snapshot()
expect("snapshot() bottom = Alpha",             snap[1] == "Alpha")
expect("snapshot() middle = Beta",              snap[2] == "Beta")
expect("snapshot() top = Gamma",                snap[3] == "Gamma")

local ok3, issues3 = HandlerStack.assertIntegrity()
expect("assertIntegrity() passes on valid stack", ok3 == true and #issues3 == 0)

-- pop all
HandlerStack.pop("Gamma"); HandlerStack.pop("Beta"); HandlerStack.pop("Alpha")
expect("size() = 0 after all pops",             HandlerStack.size() == 0)

-- 1c: assertIntegrity detects duplicate names
local hDupA = { name = "Dup", handleKey = function() return false end }
local hDupB = { name = "Dup", handleKey = function() return false end }
HandlerStack.push(hDupA)
HandlerStack.push(hDupB)
local okDup, issuesDup = HandlerStack.assertIntegrity()
expect("assertIntegrity() detects duplicate name",  okDup == false)
expect("assertIntegrity() reports one issue",       #issuesDup >= 1)
HandlerStack.pop("Dup"); HandlerStack.pop("Dup")

-- 1d: assertIntegrity detects nil name — we must bypass the auto-name logic
-- by directly injecting a raw table (internal white-box test)
-- We cannot easily inject a nameless entry via push() since push() fills it.
-- Instead test that a freshly-named handler passes integrity.
local hNamed = { name = "Named", handleKey = function() return false end }
HandlerStack.push(hNamed)
local okNamed, _ = HandlerStack.assertIntegrity()
expect("assertIntegrity() passes on named handler", okNamed == true)
HandlerStack.pop("Named")

-- ── Section 2: Lifecycle ordering ─────────────────────────────────────────────

local _log = {}
local function _mkH(name, modal)
    return {
        name             = name,
        capturesAllInput = modal or false,
        onActivate   = function(self) _log[#_log+1] = "ACT:"   .. self.name end,
        onDeactivate = function(self) _log[#_log+1] = "DEACT:" .. self.name end,
        onSuspend    = function(self) _log[#_log+1] = "SUS:"   .. self.name end,
        onResume     = function(self) _log[#_log+1] = "RES:"   .. self.name end,
        handleKey    = function() return false end,
    }
end

_log = {}
local l1 = _mkH("L1")
local l2 = _mkH("L2")
local l3 = _mkH("L3")

HandlerStack.push(l1)
expect("push L1: only ACT:L1 fires",
    #_log == 1 and _log[1] == "ACT:L1")

_log = {}
HandlerStack.push(l2)
expect("push L2: SUS:L1 fires before ACT:L2",
    _log[1] == "SUS:L1" and _log[2] == "ACT:L2")
expect("push L2: exactly two events",  #_log == 2)

_log = {}
HandlerStack.push(l3)
expect("push L3: SUS:L2 fires before ACT:L3",
    _log[1] == "SUS:L2" and _log[2] == "ACT:L3")

_log = {}
HandlerStack.pop("L3")
expect("pop L3: DEACT:L3 fires before RES:L2",
    _log[1] == "DEACT:L3" and _log[2] == "RES:L2")
expect("pop L3: ACT:L2 NOT fired (onResume, not onActivate)",
    (function()
        for _, v in ipairs(_log) do
            if v == "ACT:L2" then return false end
        end
        return true
    end)())

_log = {}
HandlerStack.pop("L2")
expect("pop L2: DEACT:L2 fires before RES:L1",
    _log[1] == "DEACT:L2" and _log[2] == "RES:L1")

_log = {}
HandlerStack.pop("L1")
expect("pop L1: DEACT:L1 fires",           _log[1] == "DEACT:L1")
expect("pop L1: no onResume for empty stack", #_log == 1)
expect("stack empty after three pops",      HandlerStack.size() == 0)

-- ── Section 3: capturesAllInput barrier ───────────────────────────────────────

local _reached = {}
local hBottom = {
    name             = "Bottom",
    capturesAllInput = false,
    handleKey        = function(self, nk) _reached[#_reached+1] = "Bottom"; return false end,
}
local hModal = {
    name             = "Modal",
    capturesAllInput = true,
    handleKey        = function(self, nk) _reached[#_reached+1] = "Modal"; return false end,
}
local hTop = {
    name             = "Top",
    capturesAllInput = false,
    handleKey        = function(self, nk) _reached[#_reached+1] = "Top"; return false end,
}

HandlerStack.push(hBottom)
HandlerStack.push(hModal)
HandlerStack.push(hTop)

-- Key consumed by Top
_reached = {}
hTop.handleKey = function(self, nk) _reached[#_reached+1] = "Top"; return true end
expect("Top consumes key: dispatch=true",  _dispatch(KeyEvents.KeyDown, 99, 0) == true)
expect("Top consumes key: only Top reached", #_reached == 1 and _reached[1] == "Top")

-- Key not consumed by Top, falls to Modal (capturesAllInput=true, not consumed → swallowed)
_reached = {}
hTop.handleKey = function(self, nk) _reached[#_reached+1] = "Top"; return false end
expect("Modal barrier: dispatch=true (swallowed)", _dispatch(KeyEvents.KeyDown, 99, 0) == true)
expect("Modal barrier: Top + Modal reached, Bottom not", #_reached == 2)
expect("Modal barrier: Bottom never reached",
    (function()
        for _, v in ipairs(_reached) do
            if v == "Bottom" then return false end
        end
        return true
    end)())

-- passthroughKeys: even a modal lets specific keys pass to engine
hModal.passthroughKeys = { [27] = true }   -- VK_ESCAPE passes through
_reached = {}
expect("passthrough key escapes modal barrier", _dispatch(KeyEvents.KeyDown, 27, 0) == false)
hModal.passthroughKeys = nil

HandlerStack.pop("Top"); HandlerStack.pop("Modal"); HandlerStack.pop("Bottom")
expect("stack empty after barrier test",    HandlerStack.size() == 0)

-- ── Section 4: nil handleKey — dispatch must not crash ────────────────────────

local hNoKey = { name = "NoKey" }   -- no handleKey field at all
HandlerStack.push(hNoKey)
expect("nil handleKey: dispatch returns false",  _dispatch(KeyEvents.KeyDown, 65, 0) == false)
HandlerStack.pop("NoKey")

-- With capturesAllInput=true and no handleKey: swallows but doesn't crash
local hNoKeyModal = { name = "NoKeyModal", capturesAllInput = true }
HandlerStack.push(hNoKeyModal)
expect("nil handleKey + modal: dispatch swallows (true)",
    _dispatch(KeyEvents.KeyDown, 65, 0) == true)
HandlerStack.pop("NoKeyModal")

-- ── Section 5: removeByName does not fire onResume on new top ─────────────────

_log = {}
local rA = _mkH("RA"); local rB = _mkH("RB"); local rC = _mkH("RC")
HandlerStack.push(rA); HandlerStack.push(rB); HandlerStack.push(rC)
_log = {}   -- clear activation noise

HandlerStack.removeByName("RB")
expect("removeByName: stack top is still RC",     HandlerStack.active_name() == "RC")
expect("removeByName: RB deactivated",
    (function()
        for _, v in ipairs(_log) do
            if v == "DEACT:RB" then return true end
        end
        return false
    end)())
expect("removeByName: RC onResume NOT called",
    (function()
        for _, v in ipairs(_log) do
            if v == "RES:RC" then return false end
        end
        return true
    end)())

HandlerStack.pop("RC"); HandlerStack.pop("RA")

-- ── Section 6: Rapid push/pop cycle ───────────────────────────────────────────

for i = 1, 20 do
    HandlerStack.push({ name = "Rapid_" .. i, handleKey = function() return false end })
end
expect("size() = 20 after rapid push",      HandlerStack.size() == 20)
for i = 20, 1, -1 do
    HandlerStack.pop("Rapid_" .. i)
end
expect("size() = 0 after rapid pop",        HandlerStack.size() == 0)
expect("active_name nil after rapid drain", HandlerStack.active_name() == nil)
expect("dispatch false on empty stack",     _dispatch(KeyEvents.KeyDown, 65, 0) == false)

-- ── Section 7: Input alias ────────────────────────────────────────────────────
expect("Input == HandlerStack",             Input == HandlerStack)

-- ── Summary ───────────────────────────────────────────────────────────────────
print(string.format("  HandlerStack stress: %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
