-- tests/test_screen_stack.lua
-- Offline tests for CivBEAccess_Screen.lua. Exercises the pure-Lua fallback
-- (no proxy) — same API surface as the proxy-backed runtime path.

local _pass = 0
local _fail = 0
local function expect(desc, cond)
    if cond then print("  PASS  " .. desc); _pass = _pass + 1
    else            print("  FAIL  " .. desc); _fail = _fail + 1 end
end
print("\n[Screen]")

-- Force the fallback path: ensure no Screen_* primitives exist on CivBEAccess.
local _C = CivBEAccess
local _saved = {}
for _, k in ipairs({"Screen_Push","Screen_Pop","Screen_Peek","Screen_PopAbove",
                    "Screen_Contains","Screen_TopSeq","Screen_Depth","Screen_NameAt",
                    "Screen_PurgeState"}) do
    _saved[k] = _C[k]; _C[k] = nil
end

CivBEAccess_Screen = nil
Screen             = nil
include("CivBEAccess_Screen")

local function _reset()
    -- Pop everything by re-including; cheaper than exposing a clear API.
    while CivBEAccess_Screen.depth() > 0 do
        local top = CivBEAccess_Screen.peek()
        CivBEAccess_Screen.pop(top.name)
    end
    CivBEAccess_Screen.set_on_mutated(nil)
end

_reset()
expect("empty depth = 0",                CivBEAccess_Screen.depth() == 0)
expect("empty peek = nil",               CivBEAccess_Screen.peek() == nil)
expect("empty is_top returns false",     CivBEAccess_Screen.is_top("Anything") == false)

-- ── push ─────────────────────────────────────────────────────────────────────
expect("push returns true",              CivBEAccess_Screen.push("A") == true)
expect("push records depth=1",           CivBEAccess_Screen.depth() == 1)
expect("peek after push gives A",        CivBEAccess_Screen.peek().name == "A")
expect("is_top(A) true",                 CivBEAccess_Screen.is_top("A") == true)
expect("contains(A) true",               CivBEAccess_Screen.contains("A") == true)
expect("contains(B) false",              CivBEAccess_Screen.contains("B") == false)

-- Duplicate name rejected
expect("push duplicate returns false",   CivBEAccess_Screen.push("A") == false)
expect("depth unchanged after dup",      CivBEAccess_Screen.depth() == 1)

-- ── push modal / transparent flags ───────────────────────────────────────────
CivBEAccess_Screen.push("Modal1", { modal = true })
local top = CivBEAccess_Screen.peek()
expect("modal flag round-trips",         top.modal == true)
expect("scanner_transparent defaults false", top.scanner_transparent == false)

CivBEAccess_Screen.push("Move", { scanner_transparent = true })
expect("scanner_transparent flag round-trips", CivBEAccess_Screen.peek().scanner_transparent == true)
expect("modal defaults false on Move",   CivBEAccess_Screen.peek().modal == false)

-- ── pop ─────────────────────────────────────────────────────────────────────
expect("pop returns true",               CivBEAccess_Screen.pop("Move") == true)
expect("peek now Modal1",                CivBEAccess_Screen.peek().name == "Modal1")
expect("pop non-existent returns false", CivBEAccess_Screen.pop("Nope") == false)

-- ── replace ─────────────────────────────────────────────────────────────────
CivBEAccess_Screen.replace("Modal2", { modal = true })
expect("replace swaps top",              CivBEAccess_Screen.peek().name == "Modal2")
expect("replace preserves depth",        CivBEAccess_Screen.depth() == 2) -- [A, Modal2]

-- ── pop_above ───────────────────────────────────────────────────────────────
CivBEAccess_Screen.push("Top1")
CivBEAccess_Screen.push("Top2")
-- Stack now: [A, Modal2, Top1, Top2]
local removed = CivBEAccess_Screen.pop_above("Modal2")
expect("pop_above removes 2",            removed == 2)
expect("pop_above leaves target on top", CivBEAccess_Screen.peek().name == "Modal2")
expect("pop_above keeps depth correct",  CivBEAccess_Screen.depth() == 2)

-- ── top_seq monotonic ───────────────────────────────────────────────────────
local seq_before = CivBEAccess_Screen.top_seq()
CivBEAccess_Screen.push("Seq1")
local seq_after_push = CivBEAccess_Screen.top_seq()
expect("top_seq bumps on push",          seq_after_push > seq_before)
CivBEAccess_Screen.pop("Seq1")
expect("top_seq bumps on pop",           CivBEAccess_Screen.top_seq() > seq_after_push)
CivBEAccess_Screen.push("Seq2")
local seq_a = CivBEAccess_Screen.top_seq()
expect("top_seq stable when no mutation", seq_a == CivBEAccess_Screen.top_seq())
CivBEAccess_Screen.pop("Seq2")

-- ── snapshot ────────────────────────────────────────────────────────────────
_reset()
CivBEAccess_Screen.push("S1")
CivBEAccess_Screen.push("S2")
CivBEAccess_Screen.push("S3")
local snap = CivBEAccess_Screen.snapshot()
expect("snapshot length matches depth",  #snap == 3)
expect("snapshot bottom→top order",      snap[1] == "S1" and snap[2] == "S2" and snap[3] == "S3")

-- ── set_on_mutated observer ─────────────────────────────────────────────────
_reset()
local _mutations = {}
CivBEAccess_Screen.set_on_mutated(function(verb, name)
    _mutations[#_mutations + 1] = verb .. ":" .. tostring(name)
end)
CivBEAccess_Screen.push("M1")
CivBEAccess_Screen.push("M2")
CivBEAccess_Screen.pop("M2")
expect("observer fires for push/pop in order",
    _mutations[1] == "push:M1" and _mutations[2] == "push:M2" and _mutations[3] == "pop:M2")
CivBEAccess_Screen.set_on_mutated(nil)
_mutations = {}
CivBEAccess_Screen.push("M3")
expect("observer detaches when set to nil", #_mutations == 0)

-- ── escape callback ─────────────────────────────────────────────────────────
_reset()
local _esc_fired = false
CivBEAccess_Screen.push("WithEsc", {
    on_escape = function() _esc_fired = true end,
})
expect("escape calls registered callback",
    CivBEAccess_Screen.escape() == true and _esc_fired == true)

-- escape default behavior = pop the top
_reset()
CivBEAccess_Screen.push("NoEsc")
expect("escape defaults to pop",         CivBEAccess_Screen.escape() == true)
expect("default escape actually popped", CivBEAccess_Screen.depth() == 0)

-- escape returns false for foreign-state top
_reset()
CivBEAccess_Screen.push("Foreign")
local _foreign_state = "another-state-id"
-- Manually flip ownership to simulate cross-state top by directly poking the
-- fallback: not possible from outside, so we test via the state_id mismatch
-- check on peek. We instead simulate by setting our own _state_id to differ.
local _orig_state = CivBEAccess_Screen._state_id
CivBEAccess_Screen._state_id = _foreign_state
expect("escape on foreign top returns false", CivBEAccess_Screen.escape() == false)
CivBEAccess_Screen._state_id = _orig_state

-- ── purge_state ─────────────────────────────────────────────────────────────
_reset()
CivBEAccess_Screen.push("P1")
CivBEAccess_Screen.push("P2")
local _other_state = "dead-state-xyz"
-- Need to push something attributed to the other state. The fallback path
-- attributes every push to our local _state_id, so to test purge we forge:
local prev_id = CivBEAccess_Screen._state_id
CivBEAccess_Screen._state_id = _other_state
CivBEAccess_Screen.push("DeadP")
CivBEAccess_Screen._state_id = prev_id
expect("purge other state removes 1",    CivBEAccess_Screen.purge_state(_other_state) == 1)
expect("purge keeps own entries",        CivBEAccess_Screen.depth() == 2)
expect("purge unknown state = 0",        CivBEAccess_Screen.purge_state("never-existed") == 0)

-- ── on_activate listener fires from Screen._tick ─────────────────────────────
_reset()
local _resumed = {}
CivBEAccess_Screen.push("R1", {
    on_activate = function(top) _resumed[#_resumed + 1] = top.name end,
})
-- Force the tick to observe the seq change
CivBEAccess_Screen._tick()
expect("tick triggers on_activate when top is local",
    #_resumed == 1 and _resumed[1] == "R1")
-- Second tick with no mutation should NOT re-fire
_resumed = {}
CivBEAccess_Screen._tick()
expect("tick without mutation does not re-fire on_activate", #_resumed == 0)

-- Push another, pop it, R1 becomes top again — tick should re-fire R1's listener
CivBEAccess_Screen.push("R2")
CivBEAccess_Screen.pop("R2")
_resumed = {}
CivBEAccess_Screen._tick()
expect("tick re-fires on_activate when re-exposed",
    #_resumed == 1 and _resumed[1] == "R1")

-- ── Cleanup: restore proxy primitives if any test runs after us ─────────────
for k, v in pairs(_saved) do _C[k] = v end

print(string.format("\n[Screen] %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
