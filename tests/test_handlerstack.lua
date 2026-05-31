-- tests/test_handlerstack.lua
-- Offline tests for CivBEAccess_HandlerStack.lua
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
print("\n[HandlerStack]")

-- Reset state for a fresh include
HandlerStack = nil
Input        = nil
include("CivBEAccess_HandlerStack")

-- ── Capture dispatch function ──────────────────────────────────────────────────
local _dispatch = nil
local _real_SIH = ContextPtr.SetInputHandler
ContextPtr.SetInputHandler = function(_, fn) _dispatch = fn end
HandlerStack.install()
ContextPtr.SetInputHandler = _real_SIH

-- ── Basic push/pop ─────────────────────────────────────────────────────────────
local _activated, _deactivated, _suspended, _resumed = {}, {}, {}, {}
local h1 = {
    name             = "H1",
    capturesAllInput = false,
    onActivate   = function(self) _activated[#_activated+1]   = self.name end,
    onResume     = function(self) _resumed[#_resumed+1]       = self.name end,
    onDeactivate = function(self) _deactivated[#_deactivated+1] = self.name end,
    onSuspend    = function(self) _suspended[#_suspended+1]   = self.name end,
    handleKey    = function(self, nk, ctrl, shift, alt)
        if nk == 65 then return true end
        return false
    end,
}
HandlerStack.push(h1)
expect("push fires onActivate",           #_activated == 1 and _activated[1] == "H1")
expect("peek returns top handler",        HandlerStack.peek() == h1)
expect("active_name = H1",               HandlerStack.active_name() == "H1")

local h2 = {
    name             = "H2",
    capturesAllInput = true,
    onActivate   = function(self) _activated[#_activated+1]   = self.name end,
    onDeactivate = function(self) _deactivated[#_deactivated+1] = self.name end,
    onSuspend    = function(self) _suspended[#_suspended+1]   = self.name end,
    handleKey    = function(self, nk, ctrl, shift, alt)
        if nk == 66 then return true end
        return false
    end,
}
HandlerStack.push(h2)
expect("push H2 suspends H1",             #_suspended == 1 and _suspended[1] == "H1")
expect("H2 onActivate fired",             #_activated == 2 and _activated[2] == "H2")
expect("active_name = H2",               HandlerStack.active_name() == "H2")

-- ── Dispatch ───────────────────────────────────────────────────────────────────
-- B consumed by H2
expect("B consumed by H2",               _dispatch(KeyEvents.KeyDown, 66, 0) == true)
-- A: H2.handleKey returns false but capturesAllInput=true → swallowed
expect("A swallowed by modal H2",        _dispatch(KeyEvents.KeyDown, 65, 0) == true)
-- Unhandled key swallowed by modal handler
expect("C swallowed by modal H2",        _dispatch(KeyEvents.KeyDown, 67, 0) == true)
-- Non-KeyDown passes through
expect("non-KeyDown returns false",      _dispatch(2, 66, 0) == false)

-- ── passthroughKeys ────────────────────────────────────────────────────────────
h2.passthroughKeys = { [27] = true }
expect("Escape passes through modal",    _dispatch(KeyEvents.KeyDown, 27, 0) == false)
h2.passthroughKeys = nil

-- ── Pop and re-exposure ─────────────────────────────────────────────────────────
_activated = {}
_deactivated = {}
_resumed = {}
HandlerStack.pop("H2")
expect("pop fires H2 onDeactivate",      #_deactivated == 1 and _deactivated[1] == "H2")
-- pop calls onResume on the re-exposed handler (NOT onActivate — no re-announcement)
expect("pop fires H1 onResume",          #_resumed == 1 and _resumed[1] == "H1")
expect("pop does not re-fire H1 onActivate", #_activated == 0)
expect("active_name = H1 after pop",     HandlerStack.active_name() == "H1")
-- H1 capturesAllInput=false: A consumed, C passes through
expect("A consumed by H1",               _dispatch(KeyEvents.KeyDown, 65, 0) == true)
expect("C not swallowed by non-modal",   _dispatch(KeyEvents.KeyDown, 67, 0) == false)

HandlerStack.pop("H1")
expect("active_name nil on empty stack", HandlerStack.active_name() == nil)
expect("empty stack returns false",      _dispatch(KeyEvents.KeyDown, 65, 0) == false)

-- ── pop miss ───────────────────────────────────────────────────────────────────
HandlerStack.push({ name = "X", handleKey = function() return false end })
HandlerStack.pop("WRONG")
expect("pop wrong name is no-op",        HandlerStack.active_name() == "X")
HandlerStack.pop("X")

-- ── removeByName ───────────────────────────────────────────────────────────────
local ha = { name="A", handleKey=function() return false end }
local hb = { name="B", handleKey=function() return false end }
local hc = { name="C", handleKey=function() return false end }
HandlerStack.push(ha)
HandlerStack.push(hb)
HandlerStack.push(hc)
HandlerStack.removeByName("B")
expect("removeByName removes mid-stack", HandlerStack.active_name() == "C")
HandlerStack.pop("C")
expect("A is next after removeByName",   HandlerStack.active_name() == "A")
HandlerStack.pop("A")

-- ── Legacy fn signature ────────────────────────────────────────────────────────
local _legacyKeys = {}
local _legacyMods = {}
Input.push(function(k, mods)
    _legacyKeys[#_legacyKeys + 1] = k
    _legacyMods[#_legacyMods + 1] = mods
    return true
end, "Legacy")
_dispatch(KeyEvents.KeyDown, 38, 0)  -- VK_UP
expect("legacy fn receives key",         #_legacyKeys == 1 and _legacyKeys[1] == 38)
expect("legacy fn receives mods=0",      _legacyMods[1] == 0)
Input.pop("Legacy")
expect("active_name nil after legacy pop", Input.active_name() == nil)

-- ── Input alias ────────────────────────────────────────────────────────────────
expect("Input == HandlerStack",          Input == HandlerStack)

-- ── Summary ────────────────────────────────────────────────────────────────────
print(string.format("  HandlerStack: %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
