-- tests/test_speech_sequencing.lua
-- Tests for Speech module sequencing: interrupt vs queue, mute, ATS dedup,
-- nil/empty safety, and the tolk→SpeakDirect fallback path.
-- Depends on: Speech, AccessibilityTextService (loaded by run.lua before this file).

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
print("\n[Speech sequencing]")

-- test_covertops_complete.lua replaces Speech.speakInterrupt / speakQueued / silence
-- with stubs writing to a local _spoken.  Reload the module to restore real impls.
-- The ATS guard prevents double-loading; only Speech functions are reset.
Speech = nil
SpeakAccessible = nil
include("CivBEAccess_Speech")
local ATS = AccessibilityTextService

-- Helper: reset dedup window so consecutive identical texts are not suppressed
local function _resetDedup()
    if ATS and ATS.resetDedupeHistory then ATS.resetDedupeHistory() end
end

-- Helper: advance tick enough to clear the 720 ms ATS dedup window
local function _advancePastDedup()
    local saved = CivBEAccess.GetTickCount
    CivBEAccess._tick = (CivBEAccess._tick or 0) + 1000
    -- resetDedupeHistory is the reliable route; tick advance is belt-and-suspenders
    _resetDedup()
    CivBEAccess.GetTickCount = saved
end

-- ── Section 1: speakInterrupt and speakQueued interrupt flag ──────────────────

Speech.setMuted(false)
_resetDedup()

_spoken = {}
Speech.speakInterrupt("Hello")
expect("speakInterrupt: one tolk call",        #_spoken == 1)
expect("speakInterrupt: kind = speak",         _spoken[1] and _spoken[1].kind == "speak")
expect("speakInterrupt: interrupt = true",     _spoken[1] and _spoken[1].interrupt == true)
expect("speakInterrupt: text matches",         _spoken[1] and _spoken[1].text == "Hello")

_advancePastDedup()
_spoken = {}
Speech.speakQueued("World")
expect("speakQueued: one tolk call",           #_spoken == 1)
expect("speakQueued: interrupt = false",       _spoken[1] and _spoken[1].interrupt == false)
expect("speakQueued: text matches",            _spoken[1] and _spoken[1].text == "World")

-- ── Section 2: Multiple interrupts — only most recent should reach tolk ───────

_advancePastDedup()
_spoken = {}
Speech.speakInterrupt("First")
_advancePastDedup()
Speech.speakInterrupt("Second")
_advancePastDedup()
Speech.speakInterrupt("Third")
-- All three reach tolk (TTS engine decides cut-off). We only verify ordering.
expect("three interrupts produce three tolk calls", #_spoken == 3)
expect("last interrupt text = Third",          _spoken[3] and _spoken[3].text == "Third")
expect("last interrupt flag = true",           _spoken[3] and _spoken[3].interrupt == true)

-- ── Section 3: Mute suppresses speech ────────────────────────────────────────

Speech.setMuted(true)
expect("isMuted() = true after setMuted(true)", Speech.isMuted() == true)

_spoken = {}
Speech.speakInterrupt("Suppressed")
expect("speakInterrupt suppressed when muted", #_spoken == 0)

_spoken = {}
Speech.speakQueued("Suppressed too")
expect("speakQueued suppressed when muted",    #_spoken == 0)

-- silence() is NOT gated by mute (it stops TTS; always allowed)
_spoken = {}
Speech.silence()
expect("silence() fires even when muted",      #_spoken >= 1 and _spoken[1].kind == "silence")

Speech.setMuted(false)
expect("isMuted() = false after setMuted(false)", Speech.isMuted() == false)

_advancePastDedup()
_spoken = {}
Speech.speakInterrupt("Restored")
expect("speakInterrupt works after unmute",    #_spoken == 1 and _spoken[1].text == "Restored")

-- ── Section 4: ATS dedup — same text within window is suppressed ──────────────

_resetDedup()
-- Freeze tick so second call is within the 720ms window
local _frozenTick = (CivBEAccess._tick or 0) + 5000
CivBEAccess.GetTickCount = function() return _frozenTick end

_spoken = {}
Speech.speakInterrupt("DedupeMe")
expect("first dedup call speaks",             #_spoken == 1)

_spoken = {}
Speech.speakInterrupt("DedupeMe")
expect("second dedup call suppressed",        #_spoken == 0)

-- Different text within window is NOT suppressed
_spoken = {}
Speech.speakInterrupt("Different")
expect("different text not deduplicated",     #_spoken == 1)

-- After tick advances past window, same text speaks again
CivBEAccess.GetTickCount = function()
    CivBEAccess._tick = (CivBEAccess._tick or 0) + 800
    return CivBEAccess._tick
end
_resetDedup()

_spoken = {}
Speech.speakInterrupt("DedupeMe")
expect("same text speaks after dedup window clears", #_spoken == 1)

-- Restore normal tick behaviour
CivBEAccess.GetTickCount = function()
    CivBEAccess._tick = (CivBEAccess._tick or 0) + 1
    return CivBEAccess._tick
end

-- ── Section 5: nil / empty string safety ─────────────────────────────────────

_resetDedup()
_spoken = {}
local ok1 = pcall(function() Speech.speakInterrupt(nil) end)
expect("speakInterrupt(nil): no crash",       ok1 == true)
expect("speakInterrupt(nil): nothing spoken", #_spoken == 0)

_spoken = {}
local ok2 = pcall(function() Speech.speakInterrupt("") end)
expect("speakInterrupt(''): no crash",        ok2 == true)
expect("speakInterrupt(''): nothing spoken",  #_spoken == 0)

_spoken = {}
local ok3 = pcall(function() Speech.speakQueued(nil) end)
expect("speakQueued(nil): no crash",          ok3 == true)

_spoken = {}
local ok4 = pcall(function() SpeakAccessible(nil, {}) end)
expect("SpeakAccessible(nil,{}): no crash",   ok4 == true)

_spoken = {}
local ok5 = pcall(function() SpeakAccessible("", {}) end)
expect("SpeakAccessible('',{}): no crash",    ok5 == true)
expect("SpeakAccessible('',{}): no speech",   #_spoken == 0)

-- ── Section 6: SpeakDirect fallback when tolk is nil ─────────────────────────

_resetDedup()
local _savedTolk = tolk
tolk = nil  -- simulate proxy absent at tolk level

_civbeaccess_speak = {}
Speech.speakInterrupt("Fallback test")
expect("SpeakDirect called when tolk nil",   #_civbeaccess_speak >= 1)
expect("SpeakDirect text matches",           _civbeaccess_speak[1] and
                                              _civbeaccess_speak[1].text == "Fallback test")

tolk = _savedTolk  -- restore

-- ── Section 7: is_proxy_loaded states ────────────────────────────────────────

local _savedTolk2 = tolk
local _savedCA    = CivBEAccess

tolk = { speak = function() end, silence = function() end }
expect("is_proxy_loaded: true when tolk set",  Speech.is_proxy_loaded() == true)

tolk = nil
CivBEAccess = { IsProxyLoaded = function() return true end,
                GetTickCount  = function() return 1 end,
                SpeakDirect   = function() end }
expect("is_proxy_loaded: true via CivBEAccess", Speech.is_proxy_loaded() == true)

CivBEAccess = nil
expect("is_proxy_loaded: false when both nil", Speech.is_proxy_loaded() == false)

tolk       = _savedTolk2
CivBEAccess = _savedCA

-- ── Summary ───────────────────────────────────────────────────────────────────
print(string.format("  Speech sequencing: %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
