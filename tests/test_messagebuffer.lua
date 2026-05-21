-- test_messagebuffer.lua
-- Offline tests for CivBEAccess_MessageBuffer: push/prev/next/oldest/newest/current contract.
--
-- Design note (why capture_nav is gone):
--   _speakAt now calls _origSay (captured before the hook) instead of Speech.say.
--   This breaks the push-on-speak loop at the source — navigation labels never
--   reach MessageBuffer.push.  Tests can therefore use direct nav calls and
--   observe _say_log without needing to swap Speech.say in/out.

-- Install a lightweight stub as the base Speech.say.
-- MessageBuffer captures it as _origSay; _speakAt calls it directly.
local _say_log = {}
local function _stubSay(t, i)
    _say_log[#_say_log + 1] = { text = t, interrupt = i }
end
Speech.say = _stubSay

-- Load MessageBuffer fresh.
CivBEAccess_MessageBuffer = nil
dofile("src/dlc/UI/InGame/CivBEAccess_MessageBuffer.lua")
-- After load:
--   _origSay      = _stubSay           (captured before hook)
--   Speech.say    = MB-wrapper         (push + _stubSay)
--   _speakAt      calls _origSay       (no push-on-speak loop)

local _pass, _fail = 0, 0
local function check(desc, cond)
    if cond then
        _pass = _pass + 1
    else
        _fail = _fail + 1
        print("  FAIL  " .. desc)
    end
end

print("[MessageBuffer]")

-- ── A: Empty buffer ───────────────────────────────────────────────────────────
check("A1: empty buffer: current() is nil",
    MessageBuffer.current() == nil)

_say_log = {}
MessageBuffer.prev()
check("A2: empty: prev() speaks 'empty'",
    _say_log[1] ~= nil and _say_log[1].text:find("empty") ~= nil)

_say_log = {}
MessageBuffer.next()
check("A3: empty: next() speaks 'empty'",
    _say_log[1] ~= nil and _say_log[1].text:find("empty") ~= nil)

_say_log = {}
MessageBuffer.oldest()
check("A4: empty: oldest() speaks 'empty'",
    _say_log[1] ~= nil and _say_log[1].text:find("empty") ~= nil)

_say_log = {}
MessageBuffer.newest()
check("A5: empty: newest() speaks 'empty'",
    _say_log[1] ~= nil and _say_log[1].text:find("empty") ~= nil)

-- ── B: push and current ───────────────────────────────────────────────────────
-- buf = [], pos = 0  →  push "first"  →  buf = ["first"], pos = 1
MessageBuffer.push("first")
check("B1: push 1: current() == 'first'",
    MessageBuffer.current() == "first")

-- push "second"  →  buf = ["first","second"], pos = 2
MessageBuffer.push("second")
check("B2: push 2: current() == 'second' (newest)",
    MessageBuffer.current() == "second")

-- push "" is a no-op (guard: text ~= "")
MessageBuffer.push("")
check("B3: push empty string: current() unchanged",
    MessageBuffer.current() == "second")

-- ── C: prev / next navigation ─────────────────────────────────────────────────
-- State: buf = ["first","second"], pos = 2
-- _speakAt calls _origSay → _say_log.  Navigation does NOT push labels to buffer.

MessageBuffer.prev()   -- _speakAt(1) → _origSay("1 of 2: first")
check("C1: prev() from 2: current() == 'first'",
    MessageBuffer.current() == "first")
-- buffer unchanged: buf = ["first","second"], pos = 1

MessageBuffer.prev()   -- clamped at 1 → _speakAt(1) again
check("C2: prev() at start: current() still 'first'",
    MessageBuffer.current() == "first")

MessageBuffer.next()   -- _speakAt(2) → _origSay("2 of 2: second")
check("C3: next() from 1: current() == 'second'",
    MessageBuffer.current() == "second")

MessageBuffer.next()   -- clamped at 2 → _speakAt(2) again
check("C4: next() at end: current() still 'second'",
    MessageBuffer.current() == "second")

-- Spoken label format: "N of M: text"
MessageBuffer.oldest()  -- sets pos = 1
_say_log = {}
MessageBuffer.prev()    -- clamped at 1; _origSay("1 of 2: first")
check("C5: prev() at start label: contains '1 of'",
    _say_log[1] ~= nil and _say_log[1].text:find("1 of") ~= nil)
check("C6: prev() at start label: contains 'first'",
    _say_log[1] ~= nil and _say_log[1].text:find("first") ~= nil)

MessageBuffer.newest()  -- sets pos = 2
_say_log = {}
MessageBuffer.next()    -- clamped at 2; _origSay("2 of 2: second")
check("C7: next() at end label: contains '2 of 2'",
    _say_log[1] ~= nil and _say_log[1].text:find("2 of 2") ~= nil)
check("C8: next() at end label: contains 'second'",
    _say_log[1] ~= nil and _say_log[1].text:find("second") ~= nil)

-- ── D: oldest() / newest() shortcuts ─────────────────────────────────────────
-- push "third"  →  buf = ["first","second","third"], pos = 3
MessageBuffer.push("third")

_say_log = {}
MessageBuffer.oldest()
check("D1: oldest(): current() == 'first'",
    MessageBuffer.current() == "first")
check("D2: oldest(): label contains '1 of 3'",
    _say_log[1] ~= nil and _say_log[1].text:find("1 of 3") ~= nil)

_say_log = {}
MessageBuffer.newest()
check("D3: newest(): current() == 'third'",
    MessageBuffer.current() == "third")
check("D4: newest(): label contains '3 of 3'",
    _say_log[1] ~= nil and _say_log[1].text:find("3 of 3") ~= nil)

-- ── E: Speech.say integration ─────────────────────────────────────────────────
-- Speech.say is the MB wrapper: it pushes text then calls _origSay (_stubSay).
-- _speakAt is completely separate and does not go through Speech.say.

-- buf before: ["first","second","third"], pos = 3
Speech.say("via-say", false)
check("E1: Speech.say() triggers push (current == spoken text)",
    MessageBuffer.current() == "via-say")
-- buf = ["first","second","third","via-say"], pos = 4

-- Speech.say("") does NOT push (guard: text ~= "")
local _cur_before = MessageBuffer.current()
Speech.say("", false)
check("E2: Speech.say('') does not push (current unchanged)",
    MessageBuffer.current() == _cur_before)

-- Multiple Speech.say calls accumulate; pos tracks newest after each push
Speech.say("alpha", false)
Speech.say("beta", false)
check("E3: multiple Speech.say calls accumulate (newest is 'beta')",
    MessageBuffer.current() == "beta")

-- Navigation after Speech.say pushes: pos still correct after nav
MessageBuffer.oldest()
check("E4: oldest() works after Speech.say pushes; current is 'first'",
    MessageBuffer.current() == "first")
MessageBuffer.newest()
check("E5: newest() returns to 'beta' (last pushed via Speech.say)",
    MessageBuffer.current() == "beta")

-- ── F: Overflow — 201 items trims to 200 ─────────────────────────────────────
-- Reload for a clean buffer; reinstall stub so fresh wrapper captures it.
CivBEAccess_MessageBuffer = nil
Speech.say = _stubSay
dofile("src/dlc/UI/InGame/CivBEAccess_MessageBuffer.lua")

for i = 1, 201 do
    MessageBuffer.push(string.format("msg%d", i))
end
-- Expected: buf = ["msg2".."msg201"] (200 items), pos = 200

check("F1: after 201 pushes current() is newest ('msg201')",
    MessageBuffer.current() == "msg201")

_say_log = {}
MessageBuffer.oldest()
-- oldest is "msg2" (msg1 was trimmed at push 201)
check("F2: overflow: oldest label contains 'msg2'",
    _say_log[1] ~= nil and _say_log[1].text:find("msg2") ~= nil)
check("F3: overflow: oldest label shows '1 of 200'",
    _say_log[1] ~= nil and _say_log[1].text:find("1 of 200") ~= nil)

_say_log = {}
MessageBuffer.newest()
check("F4: overflow: newest label contains 'msg201'",
    _say_log[1] ~= nil and _say_log[1].text:find("msg201") ~= nil)
check("F5: overflow: newest label shows '200 of 200'",
    _say_log[1] ~= nil and _say_log[1].text:find("200 of 200") ~= nil)

-- ── Summary ───────────────────────────────────────────────────────────────────
print(string.format("  %d passed, %d failed", _pass, _fail))
if _fail > 0 then
    os.exit(1)
end
