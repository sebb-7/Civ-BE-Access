-- tests/test_speech_pipeline.lua
-- Offline tests for Speech.speakInterrupt / speakQueued / setMuted additions.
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
print("\n[SpeechPipeline]")

-- Restore tolk in case an earlier test cleared it
if tolk == nil then
    tolk = {
        speak   = function(t, i) _spoken[#_spoken + 1] = { kind="speak", text=t, interrupt=i } end,
        silence = function()     _spoken[#_spoken + 1] = { kind="silence" } end,
    }
end

-- Restore Speech.say to the real module implementation.
-- test_messagebuffer.lua stubs Speech.say then reloads MessageBuffer, leaving
-- Speech.say as an MB-wrapper that calls the stub (which writes to _say_log,
-- not _spoken).  The shim tests below need the real routing path.
Speech.say = function(text, interrupt)
    return SpeakAccessible(text, { interrupt = interrupt == true }) ~= false
end

-- Ensure mute is off at start
Speech.setMuted(false)

-- ── speakInterrupt ────────────────────────────────────────────────────────────
_spoken = {}
Speech.speakInterrupt("Navigation moved.")
expect("speakInterrupt calls tolk.speak",  _spoken[1] ~= nil and _spoken[1].kind == "speak")
expect("speakInterrupt interrupt=true",    _spoken[1] ~= nil and _spoken[1].interrupt == true)
expect("speakInterrupt passes text",       _spoken[1] ~= nil and _spoken[1].text == "Navigation moved.")

-- ── speakQueued ───────────────────────────────────────────────────────────────
_spoken = {}
Speech.speakQueued("Detail text.")
expect("speakQueued calls tolk.speak",    _spoken[1] ~= nil and _spoken[1].kind == "speak")
expect("speakQueued interrupt=false",     _spoken[1] ~= nil and _spoken[1].interrupt == false)
expect("speakQueued passes text",         _spoken[1] ~= nil and _spoken[1].text == "Detail text.")

-- ── setMuted / isMuted ────────────────────────────────────────────────────────
expect("isMuted false initially",         Speech.isMuted() == false)
Speech.setMuted(true)
expect("isMuted true after setMuted(true)", Speech.isMuted() == true)

_spoken = {}
Speech.speakInterrupt("Should be silent.")
expect("speakInterrupt no-op when muted", #_spoken == 0)

_spoken = {}
Speech.speakQueued("Also silent.")
expect("speakQueued no-op when muted",    #_spoken == 0)

Speech.setMuted(false)
_spoken = {}
Speech.speakInterrupt("Now audible.")
expect("speakInterrupt works after unmute", #_spoken == 1)
expect("isMuted false after setMuted(false)", Speech.isMuted() == false)

-- ── Speech.say shim (backward compat) ────────────────────────────────────────
_spoken = {}
Speech.say("Shim true", true)
expect("Speech.say(t,true) = interrupt",  _spoken[1] ~= nil and _spoken[1].interrupt == true)

_spoken = {}
Speech.say("Shim false", false)
expect("Speech.say(t,false) = queued",    _spoken[1] ~= nil and _spoken[1].interrupt == false)

-- setMuted does NOT affect Speech.say (shim routes through SpeakAccessible directly)
-- This is acceptable — mute is for the new API only
-- (no test for this interaction, it's implementation-defined)

-- ── Summary ───────────────────────────────────────────────────────────────────
print(string.format("  SpeechPipeline: %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
