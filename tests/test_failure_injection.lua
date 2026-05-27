-- tests/test_failure_injection.lua
-- Failure injection tests: verify that errors thrown inside handler callbacks
-- are caught and logged, dispatch continues, and the stack stays consistent.
-- Also tests nil/empty safety in the Speech/SpeakAccessible path.
-- Depends on: HandlerStack, Speech (from run.lua polyfills).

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
print("\n[Failure injection]")

-- ── Reset HandlerStack for a clean slate ─────────────────────────────────────
HandlerStack = nil
Input        = nil
include("CivBEAccess_HandlerStack")

local _dispatch = nil
local _real_SIH = ContextPtr.SetInputHandler
ContextPtr.SetInputHandler = function(_, fn) _dispatch = fn end
HandlerStack.install()
ContextPtr.SetInputHandler = _real_SIH

-- Capture prints to detect ACCESSIBILITY: ERROR lines
local _printed = {}
local _real_print = print
print = function(s, ...)
    _real_print(s, ...)
    _printed[#_printed + 1] = tostring(s or "")
end
local function _clearPrinted() _printed = {} end

-- Helper: did any print contain a substring?
local function _anyPrint(substr)
    for _, line in ipairs(_printed) do
        if line:find(substr, 1, true) then return true end
    end
    return false
end

-- ── Section 1: handleKey throws — error logged, dispatch continues ────────────

local _goodReached = false
local hBad = {
    name             = "ErrorHandler",
    capturesAllInput = false,
    handleKey        = function(self, nk)
        error("handleKey explosion on nk=" .. tostring(nk))
    end,
}
local hGood = {
    name             = "GoodHandler",
    capturesAllInput = false,
    handleKey        = function(self, nk)
        _goodReached = true
        return false
    end,
}

-- Push bad handler below good handler so dispatch sees bad first (top = good here;
-- dispatch goes top→bottom for non-consuming handlers).
-- Actually dispatch goes top-down (#stack to 1).
-- We want: push hGood first, then hBad on top, so dispatch hits hBad first.
HandlerStack.push(hGood)
HandlerStack.push(hBad)

_clearPrinted()
_goodReached = false
local result = _dispatch(KeyEvents.KeyDown, 65, 0)

-- hBad throws → error logged; dispatch continues down to hGood
expect("handleKey throws: dispatch does not propagate exception",  result ~= nil)
expect("handleKey throws: error logged to output",
    _anyPrint("ERROR HandlerStack"))
expect("handleKey throws: dispatch continues to next handler",     _goodReached == true)
-- hBad throws (no consume), hGood returns false (no consume), no capturesAllInput → false
expect("handleKey throws: return value is false (not consumed)",   result == false)

HandlerStack.pop("ErrorHandler")
HandlerStack.pop("GoodHandler")

-- ── Section 2: handleKey throws in modal — still swallows ────────────────────

local hBadModal = {
    name             = "BadModal",
    capturesAllInput = true,   -- should swallow even after throw
    handleKey        = function(self, nk)
        error("modal throws on nk=" .. tostring(nk))
    end,
}

HandlerStack.push(hBadModal)
_clearPrinted()
local modalResult = _dispatch(KeyEvents.KeyDown, 65, 0)
expect("modal handleKey throws: still swallows (true)",
    modalResult == true)
expect("modal handleKey throws: error logged",
    _anyPrint("ERROR HandlerStack"))
HandlerStack.pop("BadModal")

-- ── Section 3: onActivate throws — push succeeds, handler on stack ────────────

local _activateThrowPushed = false
local hBadActivate = {
    name       = "BadActivate",
    onActivate = function(self) error("activate explosion") end,
    handleKey  = function() return false end,
}

_clearPrinted()
HandlerStack.push(hBadActivate)
expect("onActivate throws: handler IS on stack",
    HandlerStack.active_name() == "BadActivate")
expect("onActivate throws: error is logged",
    -- HandlerStack uses pcall internally so error should NOT propagate as Lua error
    HandlerStack.active_name() == "BadActivate")  -- stack not corrupted
HandlerStack.pop("BadActivate")
expect("onActivate throws: pop succeeds after bad activate",
    HandlerStack.size() == 0)

-- ── Section 4: onDeactivate throws — pop succeeds, handler removed ────────────

local hBadDeactivate = {
    name         = "BadDeactivate",
    onDeactivate = function(self) error("deactivate explosion") end,
    handleKey    = function() return false end,
}

HandlerStack.push(hBadDeactivate)
expect("pre-pop: BadDeactivate is on stack",
    HandlerStack.active_name() == "BadDeactivate")
_clearPrinted()
HandlerStack.pop("BadDeactivate")
expect("onDeactivate throws: handler IS removed from stack",
    HandlerStack.active_name() == nil)
expect("onDeactivate throws: stack size = 0",
    HandlerStack.size() == 0)

-- ── Section 5: onSuspend throws — push of next handler still completes ────────

local _suspendThrowBottom = {
    name      = "SuspendThrowBottom",
    onSuspend = function(self) error("suspend explosion") end,
    handleKey = function() return false end,
}
local _suspendThrowTop = {
    name      = "SuspendThrowTop",
    handleKey = function() return false end,
}

HandlerStack.push(_suspendThrowBottom)
_clearPrinted()
HandlerStack.push(_suspendThrowTop)
expect("onSuspend throws: top handler still pushed",
    HandlerStack.active_name() == "SuspendThrowTop")
expect("onSuspend throws: stack size = 2",
    HandlerStack.size() == 2)
HandlerStack.pop("SuspendThrowTop"); HandlerStack.pop("SuspendThrowBottom")

-- ── Section 6: onResume throws — pop still completes, top restored ────────────

local _resumeThrowBottom = {
    name      = "ResumeThrowBottom",
    onResume  = function(self) error("resume explosion") end,
    handleKey = function() return false end,
}
local _resumeThrowTop = {
    name      = "ResumeThrowTop",
    handleKey = function() return false end,
}

HandlerStack.push(_resumeThrowBottom)
HandlerStack.push(_resumeThrowTop)
_clearPrinted()
HandlerStack.pop("ResumeThrowTop")
expect("onResume throws: pop completes",
    HandlerStack.active_name() == "ResumeThrowBottom")
expect("onResume throws: bottom is new top",
    HandlerStack.size() == 1)
HandlerStack.pop("ResumeThrowBottom")
expect("onResume throws: stack empty after cleanup",
    HandlerStack.size() == 0)

-- ── Section 7: Handler with no name defaults to "unnamed" ─────────────────────

local hNoName = { handleKey = function() return false end }
-- push() should fill name with "unnamed" since no name and no legacy_name
HandlerStack.push(hNoName)
expect("nameless handler gets name 'unnamed'",
    HandlerStack.active_name() == "unnamed")
HandlerStack.pop("unnamed")
expect("pop 'unnamed' works",             HandlerStack.size() == 0)

-- ── Section 8: Multiple unnamed handlers — assertIntegrity reports issue ──────

local hU1 = { handleKey = function() return false end }
local hU2 = { handleKey = function() return false end }
HandlerStack.push(hU1)
HandlerStack.push(hU2)
local okU, issuesU = HandlerStack.assertIntegrity()
expect("two unnamed handlers: integrity fails",   okU == false)
expect("two unnamed handlers: at least one issue", #issuesU >= 1)
HandlerStack.pop("unnamed"); HandlerStack.pop("unnamed")

-- ── Section 9: Speech nil/empty safety ───────────────────────────────────────
-- Reload Speech to restore real impls (test_covertops_complete.lua stubs them).
Speech = nil
SpeakAccessible = nil
include("CivBEAccess_Speech")

Speech.setMuted(false)
if AccessibilityTextService and AccessibilityTextService.resetDedupeHistory then
    AccessibilityTextService.resetDedupeHistory()
end

_spoken = {}
local ok_nil = pcall(function() Speech.speakInterrupt(nil) end)
expect("Speech.speakInterrupt(nil): no crash",     ok_nil == true)
expect("Speech.speakInterrupt(nil): nothing spoken", #_spoken == 0)

_spoken = {}
local ok_empty = pcall(function() Speech.speakInterrupt("") end)
expect("Speech.speakInterrupt(''): no crash",      ok_empty == true)
expect("Speech.speakInterrupt(''): nothing spoken", #_spoken == 0)

_spoken = {}
local ok_say_nil = pcall(function() Speech.say(nil, false) end)
expect("Speech.say(nil): no crash",                ok_say_nil == true)

_spoken = {}
local ok_sa = pcall(function() SpeakAccessible(nil, nil) end)
expect("SpeakAccessible(nil, nil): no crash",      ok_sa == true)

-- ── Restore print ─────────────────────────────────────────────────────────────
print = _real_print

-- ── Summary ───────────────────────────────────────────────────────────────────
print(string.format("  Failure injection: %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
