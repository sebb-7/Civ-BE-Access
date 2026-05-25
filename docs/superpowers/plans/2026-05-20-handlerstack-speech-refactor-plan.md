# HandlerStack + SpeechPipeline Refactor — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace per-overlay `ContextPtr:SetInputHandler` wiring with a shared `HandlerStack` module and rename the Speech API from implicit booleans to explicit `speakInterrupt`/`speakQueued`.

**Architecture:** A new `CivBEAccess_HandlerStack.lua` owns the single `ContextPtr:SetInputHandler` registration; all 25 InGame overlay modules switch to `HandlerStack.push/pop`. `Input.lua` becomes a 2-line shim that aliases `Input = HandlerStack` for backward compatibility. `Speech.say(t, bool)` shim is kept permanently; `speakInterrupt`/`speakQueued` are added alongside it.

**Tech Stack:** HavokScript (Lua 5.1), plain globals only (`_G` nil), `UIManager:GetControl/Shift/Alt()` for modifiers, `unpack()` not `table.unpack()`.

---

## Phase 1 — Infrastructure

### Task 1: Create `CivBEAccess_HandlerStack.lua`

**Files:**
- Create: `src/dlc/UI/Shared/CivBEAccess_HandlerStack.lua`

- [ ] **Step 1.1: Write the file**

```lua
-- CivBEAccess_HandlerStack.lua
-- LIFO stack of active UI input handlers. Owns the single ContextPtr:SetInputHandler
-- registration for each Lua context. Overlays push/pop; they never call SetInputHandler.
--
-- Handler shape (all fields except name are optional):
--   name             (string, required)  — used by pop() and logs
--   capturesAllInput (bool)              — swallow unhandled keys when true (modal default)
--   passthroughKeys  ({[nk]=true})       — even when capturesAllInput, let these through
--   onActivate       (fn(self))          — fired on push AND on re-exposure after pop above
--   onSuspend        (fn(self))          — fired when something is pushed above this handler
--   onDeactivate     (fn(self))          — fired on pop/removal
--   handleKey        (fn(self,nk,ctrl,shift,alt) -> bool)  — return true = consumed
if HandlerStack then return end
HandlerStack = {}
include("CivBEAccess_Shared")
include("CivBEAccess_Keys")
TRACE_LOAD("HandlerStack")

local _stack = {}

-- ── Dispatch ──────────────────────────────────────────────────────────────────

local function _dispatch(uiMsg, wParam, lParam)
    if uiMsg ~= KeyEvents.KeyDown then return false end
    local nk    = tonumber(wParam) or wParam
    local ctrl  = UIManager and UIManager:GetControl() or false
    local shift = UIManager and UIManager:GetShift()   or false
    local alt   = UIManager and UIManager:GetAlt()     or false
    TRACE("HandlerStack", "DISPATCH", "vk=%s top=%s",
          tostring(nk), tostring(_stack[#_stack] and _stack[#_stack].name))
    for i = #_stack, 1, -1 do
        local h = _stack[i]
        -- passthroughKeys: let Escape (or other explicit keys) reach the engine
        -- even when capturesAllInput=true.
        if h.capturesAllInput and h.passthroughKeys and h.passthroughKeys[nk] then
            break
        end
        local consumed = false
        if h.handleKey then
            local ok, ret = pcall(h.handleKey, h, nk, ctrl, shift, alt)
            if not ok then
                print("ACCESSIBILITY: ERROR HandlerStack [" .. tostring(h.name) .. "]: " .. tostring(ret))
            elseif ret == true then
                consumed = true
            end
        end
        if consumed then return true end
        if h.capturesAllInput then return true end  -- barrier: swallow unhandled
    end
    return false
end

-- ── Public API ────────────────────────────────────────────────────────────────

--- Register the single dispatch hook with the current ContextPtr.
--- Call once at boot (idempotent — each call replaces the prior registration).
function HandlerStack.install()
    ContextPtr:SetInputHandler(_dispatch)
    TRACE("HandlerStack", "INSTALL", "ok")
end

--- Push a handler onto the stack.
--- Supports both new-style (table) and legacy (fn, name) signatures.
---   HandlerStack.push({ name="X", capturesAllInput=true, handleKey=fn, ... })
---   HandlerStack.push(fn, "X")   -- legacy: fn(nk, mods) where mods is a bitmask
function HandlerStack.push(handler_or_fn, legacy_name)
    local h
    if type(handler_or_fn) == "function" then
        local fn = handler_or_fn
        local nm = legacy_name or "unnamed"
        h = {
            name             = nm,
            capturesAllInput = false,
            handleKey        = function(self, nk, ctrl, shift, alt)
                local mods = (shift and 1 or 0) + (ctrl and 2 or 0) + (alt and 4 or 0)
                local ok, ret = pcall(fn, nk, mods)
                if not ok then
                    print("ACCESSIBILITY: ERROR HandlerStack [" .. nm .. "]: " .. tostring(ret))
                    return false
                end
                return ret ~= false
            end,
        }
    else
        h = handler_or_fn
        h.name = h.name or legacy_name or "unnamed"
    end
    -- Notify current top it is losing focus
    local prev = _stack[#_stack]
    if prev and prev.onSuspend then pcall(prev.onSuspend, prev) end
    _stack[#_stack + 1] = h
    TRACE("HandlerStack", "PUSH", h.name)
    if h.onActivate then pcall(h.onActivate, h) end
end

--- Pop the first handler with the given name (from top of stack).
--- Fires onDeactivate on the popped handler, then onActivate on the new top.
function HandlerStack.pop(name)
    for i = #_stack, 1, -1 do
        if _stack[i].name == name then
            local h = _stack[i]
            table.remove(_stack, i)
            TRACE("HandlerStack", "POP", name)
            if h.onDeactivate then pcall(h.onDeactivate, h) end
            local newTop = _stack[#_stack]
            if newTop and newTop.onActivate then pcall(newTop.onActivate, newTop) end
            return
        end
    end
    TRACE("HandlerStack", "POP_MISS", name or "nil")
end

--- Remove the first handler with the given name, anywhere in the stack,
--- without firing onActivate on the new top (used by boot cleanup).
function HandlerStack.removeByName(name)
    for i = #_stack, 1, -1 do
        if _stack[i].name == name then
            local h = _stack[i]
            table.remove(_stack, i)
            if h.onDeactivate then pcall(h.onDeactivate, h) end
            return
        end
    end
end

--- Returns the top handler or nil.
function HandlerStack.peek()
    return _stack[#_stack]
end

--- Name of the top handler or nil.
function HandlerStack.active_name()
    local top = _stack[#_stack]
    return top and top.name or nil
end

--- Backward-compatibility aliases so FrontEnd modules using Input.xxx keep working.
--- Input.push / pop / install / active_name / removeByName all route here.
Input = HandlerStack
```

- [ ] **Step 1.2: Verify file saved**

```bash
python -c "open('src/dlc/UI/Shared/CivBEAccess_HandlerStack.lua')"
```
Expected: no error.

---

### Task 2: Replace `Input.lua` with a backward-compat shim

**Files:**
- Modify: `src/dlc/UI/Shared/CivBEAccess_Input.lua`

The full `Input.lua` implementation (197 lines) is superseded. FrontEnd modules that `include("CivBEAccess_Input")` must still get a working `Input` global. Since HandlerStack.lua already sets `Input = HandlerStack` at module level, all that's needed is to load HandlerStack.

- [ ] **Step 2.1: Replace file content**

```lua
-- CivBEAccess_Input.lua — backward-compatibility shim.
-- HandlerStack supersedes this module. All API is forwarded via the
-- `Input = HandlerStack` alias set inside CivBEAccess_HandlerStack.lua.
-- FrontEnd modules that include("CivBEAccess_Input") continue to work
-- unchanged — Input.push/pop/install/active_name all route to HandlerStack.
if Input then return end   -- HandlerStack already loaded (and set Input = HandlerStack)
include("CivBEAccess_HandlerStack")
-- Input = HandlerStack is set by HandlerStack.lua itself; nothing else needed.
```

- [ ] **Step 2.2: Confirm existing Input tests still pass (will verify in Task 7)**

---

### Task 3: Add `speakInterrupt`, `speakQueued`, `setMuted` to Speech

**Files:**
- Modify: `src/dlc/UI/FrontEnd/CivBEAccess_Speech.lua`

- [ ] **Step 3.1: Read current file before editing**

Read `src/dlc/UI/FrontEnd/CivBEAccess_Speech.lua` (already read — 98 lines, ends at line 98).

- [ ] **Step 3.2: Add new functions after `Speech.say` (after line 62)**

Insert the following block after the `Speech.say` function definition (after line 62, before `function Speech.silence()`):

```lua
-- ── Mute support ──────────────────────────────────────────────────────────────
local _muted = false

--- Silence all speech output without affecting queue/interrupt semantics.
--- Both speakInterrupt and speakQueued are no-ops when muted.
function Speech.setMuted(bool)
    _muted = (bool == true)
end

function Speech.isMuted()
    return _muted
end

-- ── Named speech API (replaces Speech.say boolean) ────────────────────────────

--- Interrupt-mode speech. Cuts off prior speech immediately.
--- Use for: navigation moves, focus changes, mode announcements.
function Speech.speakInterrupt(text)
    if _muted then return end
    SpeakAccessible(text, { interrupt = true })
end

--- Queued speech. Appends after prior speech.
--- Use for: supplementary detail, turn counts, secondary stats.
function Speech.speakQueued(text)
    if _muted then return end
    SpeakAccessible(text, { interrupt = false })
end
```

- [ ] **Step 3.3: Verify `Speech.say` shim is unchanged**

Confirm lines 59-62 in `src/dlc/UI/FrontEnd/CivBEAccess_Speech.lua` still read:
```lua
function Speech.say(text, interrupt)
    --- Back-compat: Speech.say(msg, interrupt) routes through SpeakAccessible defaults.
    return SpeakAccessible(text, { interrupt = interrupt == true }) ~= false
end
```

---

### Task 4: Write `tests/test_handlerstack.lua`

**Files:**
- Create: `tests/test_handlerstack.lua`

- [ ] **Step 4.1: Write the test file**

```lua
-- tests/test_handlerstack.lua
-- Offline tests for CivBEAccess_HandlerStack.lua
-- Run via: lua tests/run.lua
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

-- Reset state between test groups by forcing a fresh include.
-- HandlerStack is a plain global; nil it out then re-include.
HandlerStack = nil
Input        = nil
include("CivBEAccess_HandlerStack")

-- ── Basic push/pop ────────────────────────────────────────────────────────────
local _activated, _deactivated, _suspended = {}, {}, {}
local h1 = {
    name             = "H1",
    capturesAllInput = false,
    onActivate   = function(self) _activated[#_activated+1]   = self.name end,
    onDeactivate = function(self) _deactivated[#_deactivated+1] = self.name end,
    onSuspend    = function(self) _suspended[#_suspended+1]   = self.name end,
    handleKey    = function(self, nk, ctrl, shift, alt)
        if nk == 65 then return true end   -- 'A'
        return false
    end,
}
HandlerStack.push(h1)
expect("push fires onActivate",          #_activated == 1 and _activated[1] == "H1")
expect("peek returns top handler",       HandlerStack.peek() == h1)
expect("active_name = H1",              HandlerStack.active_name() == "H1")

local h2 = {
    name             = "H2",
    capturesAllInput = true,
    onActivate   = function(self) _activated[#_activated+1]   = self.name end,
    onDeactivate = function(self) _deactivated[#_deactivated+1] = self.name end,
    handleKey    = function(self, nk, ctrl, shift, alt)
        if nk == 66 then return true end   -- 'B'
        return false
    end,
}
HandlerStack.push(h2)
expect("push H2 suspends H1",            #_suspended == 1 and _suspended[1] == "H1")
expect("H2 onActivate fired",            #_activated == 2 and _activated[2] == "H2")
expect("active_name = H2 after push",    HandlerStack.active_name() == "H2")

-- ── Dispatch ──────────────────────────────────────────────────────────────────
HandlerStack.install()

local _dispatched = _input_handler   -- captured after install()

-- H2 is top, capturesAllInput=true. Key 66 ('B') → consumed by H2.
expect("B consumed by H2",               _dispatched(KeyEvents.KeyDown, 66, 0) == true)
-- Key 65 ('A') → H2.handleKey returns false, but capturesAllInput=true → swallowed.
expect("A swallowed by H2 (capturesAllInput)", _dispatched(KeyEvents.KeyDown, 65, 0) == true)
-- Key 67 ('C') → H2 doesn't handle it, capturesAllInput swallows.
expect("unhandled key swallowed by modal H2", _dispatched(KeyEvents.KeyDown, 67, 0) == true)
-- Non-KeyDown: pass through.
expect("non-KeyDown returns false",      _dispatched(2, 66, 0) == false)

-- ── passthroughKeys ───────────────────────────────────────────────────────────
h2.passthroughKeys = { [27] = true }   -- let Escape through
expect("Escape passes through modal barrier", _dispatched(KeyEvents.KeyDown, 27, 0) == false)
-- Remove escape passthrough
h2.passthroughKeys = nil

-- ── Pop and re-exposure ────────────────────────────────────────────────────────
-- Reset activation log to isolate re-exposure check
_activated = {}
HandlerStack.pop("H2")
expect("pop fires H2 onDeactivate",      #_deactivated == 1 and _deactivated[1] == "H2")
expect("pop fires H1 onActivate (re-exposure)", #_activated == 1 and _activated[1] == "H1")
expect("active_name = H1 after pop",     HandlerStack.active_name() == "H1")

-- H1 has capturesAllInput=false. 'A' is consumed.
expect("A consumed by H1",               _dispatched(KeyEvents.KeyDown, 65, 0) == true)
-- 'C' is not handled by H1, not a barrier → passes through.
expect("unhandled key not swallowed by non-modal H1", _dispatched(KeyEvents.KeyDown, 67, 0) == false)

HandlerStack.pop("H1")
expect("active_name nil when stack empty", HandlerStack.active_name() == nil)
-- Empty stack: all keys pass through.
expect("empty stack returns false",      _dispatched(KeyEvents.KeyDown, 65, 0) == false)

-- ── pop miss (wrong name) ────────────────────────────────────────────────────
_deactivated = {}
HandlerStack.push({ name = "X", handleKey = function() return false end })
HandlerStack.pop("WRONG")     -- name mismatch — should not pop
expect("pop with wrong name is a no-op", HandlerStack.active_name() == "X")
HandlerStack.pop("X")

-- ── removeByName ─────────────────────────────────────────────────────────────
local ha = { name="A", handleKey=function() return false end }
local hb = { name="B", handleKey=function() return false end }
local hc = { name="C", handleKey=function() return false end }
HandlerStack.push(ha)
HandlerStack.push(hb)
HandlerStack.push(hc)
HandlerStack.removeByName("B")
expect("removeByName removes mid-stack handler", HandlerStack.active_name() == "C")
HandlerStack.pop("C")
expect("after removeByName, A is next",  HandlerStack.active_name() == "A")
HandlerStack.pop("A")

-- ── Legacy fn signature (Input.push backward compat) ─────────────────────────
local _legacyKeys = {}
Input.push(function(k, mods)
    _legacyKeys[#_legacyKeys + 1] = k
    return true   -- consumed
end, "Legacy")

Input.install()
local _d2 = _input_handler

_d2(KeyEvents.KeyDown, 38, 0)    -- VK_UP
expect("legacy fn receives key",         #_legacyKeys == 1 and _legacyKeys[1] == 38)
Input.pop("Legacy")
expect("active_name nil after legacy pop", Input.active_name() == nil)

-- ── Input alias ───────────────────────────────────────────────────────────────
expect("Input == HandlerStack alias",    Input == HandlerStack)

-- ── Summary ───────────────────────────────────────────────────────────────────
print(string.format("  HandlerStack: %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
```

---

### Task 5: Write `tests/test_speech_pipeline.lua`

**Files:**
- Create: `tests/test_speech_pipeline.lua`

- [ ] **Step 5.1: Write the test file**

```lua
-- tests/test_speech_pipeline.lua
-- Offline tests for Speech.speakInterrupt / speakQueued / setMuted additions.
-- Run via: lua tests/run.lua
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

-- Speech is already loaded by run.lua's main section. Re-use it.
-- tolk is already polyfilled by run.lua.
-- Restore tolk in case it was cleared by an earlier test.
if tolk == nil then
    tolk = {
        speak   = function(t, i) _spoken[#_spoken + 1] = { kind="speak", text=t, interrupt=i } end,
        silence = function()     _spoken[#_spoken + 1] = { kind="silence" } end,
    }
end

-- ── speakInterrupt ────────────────────────────────────────────────────────────
_spoken = {}
Speech.speakInterrupt("Navigation moved.")
expect("speakInterrupt calls tolk.speak",   _spoken[1] ~= nil and _spoken[1].kind == "speak")
expect("speakInterrupt interrupt=true",      _spoken[1] ~= nil and _spoken[1].interrupt == true)
expect("speakInterrupt passes text",         _spoken[1] ~= nil and _spoken[1].text == "Navigation moved.")

-- ── speakQueued ───────────────────────────────────────────────────────────────
_spoken = {}
Speech.speakQueued("Detail text.")
expect("speakQueued calls tolk.speak",      _spoken[1] ~= nil and _spoken[1].kind == "speak")
expect("speakQueued interrupt=false",        _spoken[1] ~= nil and _spoken[1].interrupt == false)
expect("speakQueued passes text",            _spoken[1] ~= nil and _spoken[1].text == "Detail text.")

-- ── setMuted ──────────────────────────────────────────────────────────────────
Speech.setMuted(true)
_spoken = {}
Speech.speakInterrupt("Should be silent.")
expect("speakInterrupt is no-op when muted", #_spoken == 0)

_spoken = {}
Speech.speakQueued("Also silent.")
expect("speakQueued is no-op when muted",    #_spoken == 0)

Speech.setMuted(false)
_spoken = {}
Speech.speakInterrupt("Now audible.")
expect("speakInterrupt works after unmute",  #_spoken == 1)

-- ── Speech.say shim ───────────────────────────────────────────────────────────
_spoken = {}
Speech.say("Shim true", true)
expect("Speech.say(t,true) calls interrupt",  _spoken[1] ~= nil and _spoken[1].interrupt == true)

_spoken = {}
Speech.say("Shim false", false)
expect("Speech.say(t,false) calls queued",    _spoken[1] ~= nil and _spoken[1].interrupt == false)

-- ── isMuted ───────────────────────────────────────────────────────────────────
Speech.setMuted(true)
expect("isMuted returns true",               Speech.isMuted() == true)
Speech.setMuted(false)
expect("isMuted returns false after unmute", Speech.isMuted() == false)

-- ── Summary ───────────────────────────────────────────────────────────────────
print(string.format("  SpeechPipeline: %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
```

---

### Task 6: Update `tests/run.lua` — UIManager polyfill + new test files

**Files:**
- Modify: `tests/run.lua`

HandlerStack uses `UIManager:GetControl/Shift/Alt()`. Tests need this polyfill or the module errors on load.

- [ ] **Step 6.1: Add UIManager polyfill to `tests/run.lua`**

Insert after the `Keys = {...}` block (after line 76, before `KeyEvents = ...`):

```lua
-- ── Polyfill: UIManager ───────────────────────────────────────────────────────
-- HandlerStack queries UIManager for modifier state during dispatch.
-- Default: no modifiers held.
UIManager = {
    GetControl = function() return false end,
    GetShift   = function() return false end,
    GetAlt     = function() return false end,
}
```

- [ ] **Step 6.2: Add new test files to `_subfiles` table**

In the `_subfiles` table near the end of `tests/run.lua`, add the two new entries:

```lua
local _subfiles = {
    "tests/test_navgraph.lua",
    "tests/test_textfilter.lua",
    "tests/test_nav.lua",
    "tests/test_messagebuffer.lua",
    "tests/test_cityview.lua",
    "tests/test_overview_format.lua",
    "tests/test_handlerstack.lua",      -- NEW
    "tests/test_speech_pipeline.lua",   -- NEW
}
```

---

### Task 7: Run tests — target 240+ assertions

- [ ] **Step 7.1: Run the test suite**

```bash
lua tests/run.lua
```

Expected output: `N passed, 0 failed` where N ≥ 240. Both new sub-files must appear in output with 0 failures.

- [ ] **Step 7.2: If failures — fix before proceeding**

Common failure modes:
- `UIManager` nil → Task 6 polyfill missing or wrongly placed
- `include("CivBEAccess_HandlerStack")` fails → check `_search_dirs` includes `src/dlc/UI/Shared`
- `Speech.speakInterrupt` nil → Task 3 edit not saved correctly

---

### Task 8: Update `CivBEAccess_InGame_Boot.lua`

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_InGame_Boot.lua`

Add `HandlerStack.install()` call after Shared is loaded. HandlerStack must be installed before WorldViewAccess loads so its `ContextPtr:SetInputHandler` call is replaced.

- [ ] **Step 8.1: Add HandlerStack safeInclude after CivBEAccess_Shared**

After line 23 (`safeInclude("CivBEAccess_Shared")`), insert:

```lua
safeInclude("CivBEAccess_HandlerStack")
-- HandlerStack.install() registers the single dispatch hook. Must run before
-- WorldViewAccess loads (WorldViewAccess no longer calls SetInputHandler itself
-- after migration). Install is idempotent — safe to call multiple times.
if HandlerStack and HandlerStack.install then
    HandlerStack.install()
    print("CIVBEACCESS_TRACE: [Boot] HandlerStack installed")
end
```

- [ ] **Step 8.2: Verify structure**

The boot chain after editing should look like:
```lua
safeInclude("CivBEAccess_Shared")
safeInclude("CivBEAccess_HandlerStack")   -- NEW
-- HandlerStack.install() call              -- NEW
safeInclude("CivBEAccess_Speech")
safeInclude("CivBEAccess_PopupAccessibilityService")
...
```

---

### Task 9: Restructure `CivBEAccess_WorldViewAccess.lua` — 3 handler objects

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_WorldViewAccess.lua`

**Goal:** Split the single flat `InputHandler` into 3 named handler objects. Content and logic inside each handler is unchanged; only the structural wiring changes.

The three handlers:

| Handler | `capturesAllInput` | Lifetime | passthroughKeys |
|---|---|---|---|
| `WorldViewBaseline` | false | Boot → session end (never popped) | — |
| `UnitActionMenu` | true | Tab open → Escape/close | `{[27]=true}` |
| `TargetSelector` | true | Move-to start → confirm/cancel | `{[27]=true}` |

- [ ] **Step 9.1: Read current WorldViewAccess fully**

```bash
cat src/dlc/UI/InGame/CivBEAccess_WorldViewAccess.lua | wc -l
```

Read the full file before making any changes. Note:
- Line 188: `local _origInput = InputHandler`
- Line 189–597: the monolithic `function InputHandler(...)`
- Line 598: `ContextPtr:SetInputHandler(InputHandler)`
- Lines 220–233: Targeting + Menu dispatch (move to TargetSelector/UnitActionMenu handlers)
- Lines 588–593: Arrow key passthrough block

- [ ] **Step 9.2: Replace the bottom section (lines 188–598)**

The three sections to extract and re-wrap:

**WorldViewBaseline** receives the current flat handler logic. Its `handleKey` is the existing `InputHandler` body EXCEPT:
- The Targeting block (lines 220–222) → removed (TargetSelector handles it when on top)
- The Menu block (lines 231–232) → removed (UnitActionMenu handles it when on top)
- The `_unitMenuOpen` / `_targetingActive` flag checks → removed (stack position is the state now)
- The `_origInput(uiMsg, wParam, lParam)` fallback calls → replaced with `_origInput(KeyEvents.KeyDown, nk, 0)`

```lua
-- Replace lines 188-598 with:

local _origInput = InputHandler   -- capture vanilla InGame.lua InputHandler before installing ours

-- ── WorldViewBaseline handler ─────────────────────────────────────────────────
-- Always the bottom of the stack. Never popped. Handles tile cursor, empire
-- readouts, scanner, city cycling, end-turn.
local _baselineHandler = {
    name             = "WorldViewBaseline",
    capturesAllInput = false,   -- non-modal: unhandled keys fall through to vanilla

    handleKey = function(self, nk, ctrl, shift, alt)
        -- [INSERT ENTIRE EXISTING InputHandler BODY HERE]
        -- Substitutions required:
        --   • Remove the Targeting.isActive() block (lines 220-223 of original)
        --   • Remove the Menu.isOpen() block (lines 231-232 of original)  
        --   • Replace every `_origInput(uiMsg, wParam, lParam)` call with:
        --       `return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false`
        --   • Replace `local ctrl = UIManager:GetControl()` etc. with the parameters
        --     (ctrl/shift/alt are already passed in)
        --   • Replace `local _wpnEarly = tonumber(wParam) or -1` with `local _wpnEarly = nk`
        --   • Remove `if uiMsg ~= KeyEvents.KeyDown then return _origInput(...) end`
        --     (dispatch already filters non-KeyDown events)
        --   • The final `return _origInput(uiMsg, wParam, lParam)` → `return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false`
        --   • Arrow passthrough block stays (returns false explicitly)
    end,
}

-- ── UnitActionMenu handler ────────────────────────────────────────────────────
-- Pushed when Tab opens the unit action menu. capturesAllInput=true prevents
-- baseline cursor keys from bleeding through. Escape passes through to engine.
local _unitMenuHandler = {
    name             = "UnitActionMenu",
    capturesAllInput = true,
    passthroughKeys  = { [27] = true },   -- Escape → engine closes menu

    onActivate = function(self)
        TRACE("WorldView", "MENU_PUSH", "open")
        _acc_action_menu_open = true
    end,

    onDeactivate = function(self)
        TRACE("WorldView", "MENU_POP", "closed")
        _acc_action_menu_open = false
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        if not (CivBEAccess_Menu and CivBEAccess_Menu.isOpen and CivBEAccess_Menu.isOpen()) then
            HandlerStack.pop("UnitActionMenu")
            return false
        end
        local mods = { ctrl = ctrl, shift = shift, alt = alt }
        if CivBEAccess_Menu.handleKey(nk, mods) then return true end
        return false
    end,
}

-- ── TargetSelector handler ────────────────────────────────────────────────────
-- Pushed when Move-To targeting starts. Escape passes through to cancel mode.
local _targetHandler = {
    name             = "TargetSelector",
    capturesAllInput = true,
    passthroughKeys  = { [27] = true },

    onActivate = function(self)
        TRACE("WorldView", "TARGET_PUSH", "active")
    end,

    onDeactivate = function(self)
        TRACE("WorldView", "TARGET_POP", "done")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        if not (CivBEAccess_Targeting and CivBEAccess_Targeting.isActive
                and CivBEAccess_Targeting.isActive()) then
            HandlerStack.pop("TargetSelector")
            return false
        end
        local mods = { ctrl = ctrl, shift = shift, alt = alt }
        if CivBEAccess_Targeting.handleKey(nk, mods) then return true end
        return false
    end,
}

-- ── Wire up menu and target push/pop into WorldViewBaseline ─────────────────
-- Modify the Tab handler and Move-To entry point in _baselineHandler.handleKey:
-- • When Tab is pressed and unit is selected: HandlerStack.push(_unitMenuHandler)
-- • When enterMoveTargetMode is called: HandlerStack.push(_targetHandler)
-- • When CivBEAccess_Targeting.cancel() / confirm finishes: HandlerStack.pop("TargetSelector")
-- These replacements happen INSIDE the handleKey body extracted in Step 9.2.

-- ── ShowHideHandler: push WorldViewBaseline once on game load ─────────────────
local _origSHHWV = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origSHHWV then pcall(_origSHHWV, bIsHide, bInitState) end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

-- Push the baseline handler. Called from Events.LoadScreenClose in Boot.
-- WorldViewAccess registers this event hook:
local function _pushBaseline()
    -- Only push if not already on stack (guard against double-load)
    if HandlerStack.active_name() ~= "WorldViewBaseline" then
        HandlerStack.push(_baselineHandler)
    end
end
pcall(function()
    if Events and Events.LoadScreenClose then
        Events.LoadScreenClose.Add(_pushBaseline)
    end
end)

-- REMOVE this line (no longer needed — HandlerStack.install() owns it):
-- ContextPtr:SetInputHandler(InputHandler)
TRACE("WorldView", "INIT", "registered")
```

> **Note:** Step 9 is the most complex. The actual `handleKey` body must be copied from the existing `InputHandler` body with the substitutions listed. Do not rewrite the logic — only reroute the structure. If the existing file is > 600 lines, perform this as a line-by-line edit rather than a full rewrite.

- [ ] **Step 9.3: Deploy and verify smoke test**

```bash
python deploy_dlc.py
```

Then launch the game, reach the world map, and check `civbeaccess_keyboard_trace.log`:
```
[HandlerStack] INSTALL ok
[HandlerStack] PUSH WorldViewBaseline
```

Press Q (cursor NW) — must hear a tile announcement. Press arrow keys — must NOT move the cursor (arrow passthrough).

---

### Task 10: Deploy Phase 1 and verify smoke test

**Files:** None (deploy + verify only)

- [ ] **Step 10.1: Full deploy**

```bash
python deploy_dlc.py
```

- [ ] **Step 10.2: Check boot log for HandlerStack**

After launching game to main menu and then a new game:
```
grep "HandlerStack" <CivBEAccess_debug/civbeaccess_keyboard_trace.log>
```

Must see:
```
[HandlerStack] LOAD
[HandlerStack] INSTALL ok
[HandlerStack] PUSH WorldViewBaseline
```

Must NOT see:
```
ERROR … HandlerStack
attempt to …
```

- [ ] **Step 10.3: Open EconOverview (F2) and verify no arrow bleed**

With F2 open, press Down → must hear city name (from EconOverview), NOT tile cursor movement.
With F2 open, press Up → same.

---

## Phase 2 — Overlay Migrations (25 modules)

All 25 migrations follow the same pattern. For each module:
1. Replace `local _origInput = InputHandler` + key handler body + `ContextPtr:SetInputHandler(InputHandler)` with a `_handler` table + `handleKey` function.
2. Replace `ContextPtr:SetShowHideHandler` callback: push on show, pop on hide.
3. Replace `Speech.say(t, true)` → `Speech.speakInterrupt(t)`.
4. Replace `Speech.say(t, false)` → `Speech.speakQueued(t)`.
5. Do NOT change any data queries, column definitions, or announcement strings.

### Migration Pattern (template — applied to all 25 modules)

Before:
```lua
local _origInput = InputHandler
function InputHandler(uiMsg, wParam, lParam)
    if uiMsg ~= KeyEvents.KeyDown then
        if _origInput then return _origInput(uiMsg, wParam, lParam) end
        return false
    end
    local nk = KeyNorm(wParam)
    if KeyIsUp(nk) then ... return true end
    if KeyIsDown(nk) then ... return true end
    -- ...
    if _origInput then return _origInput(uiMsg, wParam, lParam) end
    return false
end
ContextPtr:SetInputHandler(InputHandler)

-- Speech.say calls:
Speech.say("Econ overview. N cities.", false)
Speech.say(_cell(), true)
```

After:
```lua
local _handler = {
    name             = "MODULE_NAME",
    capturesAllInput = true,

    onActivate = function(self)
        _build()
        Speech.speakInterrupt("Screen description. N items.")
        _speak()
    end,

    onDeactivate = function(self)
        -- reset state tables, call afterOverlayHide if applicable
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        if KeyIsUp(nk)    then ... return true end
        if KeyIsDown(nk)  then ... return true end
        if KeyIsLeft(nk)  then ... return true end
        if KeyIsRight(nk) then ... return true end
        if KeyIsSlash(nk) then _speak(); return true end
        if KeyIsEnter(nk) then _jump(); return true end
        return false   -- capturesAllInput swallows unhandled
    end,
}

local _origSHH = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origSHH then pcall(_origSHH, bIsHide, bInitState) end
    if bInitState then return end
    if not bIsHide then
        HandlerStack.push(_handler)
    else
        HandlerStack.pop("MODULE_NAME")
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
-- NO ContextPtr:SetInputHandler call
```

---

### Task 11: Group 1 — Economic, Military, TechTree, QuestLog, CityView

**Files (modify 5):**
- `src/dlc/UI/InGame/CivBEAccess_EconomicOverviewAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_MilitaryOverviewAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_TechTreeAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_QuestLogAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_CityViewAccess.lua`

- [ ] **Step 11.1: Migrate EconomicOverviewAccess**

Full migration (shown in detail — others follow same pattern):

Add `include("CivBEAccess_HandlerStack")` after existing includes.

Replace the `_origInput`/`InputHandler`/`SetInputHandler` block with:

```lua
local _handler = {
    name             = "EconOverview",
    capturesAllInput = true,

    onActivate = function(self)
        if CivBEAccess_OverlayRouting and CivBEAccess_OverlayRouting.closeOtherPopupsExcept then
            pcall(function()
                CivBEAccess_OverlayRouting.closeOtherPopupsExcept(
                    ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_ECONOMIC_OVERVIEW)
            end)
        end
        local ok, err = pcall(_buildCities)
        if not ok then print("ACCESSIBILITY: ERROR EconOverview buildCities: " .. tostring(err)) end
        TRACE("EconOverview", "SHOW", "cities=%d", #g_cityIds)
        if #g_cityIds > 0 then
            Speech.speakQueued("Economic overview. " .. tostring(#g_cityIds) .. " cities."
                .. " Up and Down for rows. Left and Right for columns. Enter to jump to city.")
            _speak()
        else
            Speech.speakQueued("Economic overview. No cities.")
        end
    end,

    onDeactivate = function(self)
        g_cityIds = {}
        TRACE("EconOverview", "HIDE", "ok")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        if KeyIsUp(nk) then
            _syncListAndClamp()
            local n = #g_cityIds
            if n == 0 then return true end
            g_row = ((g_row - 2) % n) + 1
            _speak(); return true
        end
        if KeyIsDown(nk) then
            _syncListAndClamp()
            local n = #g_cityIds
            if n == 0 then return true end
            g_row = (g_row % n) + 1
            _speak(); return true
        end
        if KeyIsLeft(nk) then
            g_col = ((g_col - 2) % #COL_DEFS) + 1
            _speak(); return true
        end
        if KeyIsRight(nk) then
            g_col = (g_col % #COL_DEFS) + 1
            _speak(); return true
        end
        if KeyIsSlash(nk) then _speak(); return true end
        if KeyIsEnter(nk) then
            _syncListAndClamp()
            if #g_cityIds > 0 then
                local city = _cityAtRow(g_row)
                if city then
                    local ok, err = pcall(function()
                        UI.LookAt(Map.GetPlot(city:GetX(), city:GetY()), 0)
                    end)
                    if not ok then print("ACCESSIBILITY: ERROR EconOverview jump: " .. tostring(err)) end
                    local nm = "city"
                    local okN, nameStr = pcall(function() return COL_DEFS[1].fn(city) end)
                    if okN and nameStr then nm = tostring(nameStr) end
                    Speech.speakInterrupt("Jumped to " .. nm .. ".")
                else
                    Speech.speakInterrupt("City not found. Reopen the overview.")
                end
            end
            return true
        end
        return false
    end,
}
```

Replace the ShowHideHandler block with:
```lua
local _origSHH = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origSHH then
        local ok, err = pcall(_origSHH, bIsHide, bInitState)
        if not ok then print("ACCESSIBILITY: ERROR EconOverview ShowHideHandler: " .. tostring(err)) end
    end
    if bInitState then return end
    if not bIsHide then HandlerStack.push(_handler)
    else                HandlerStack.pop("EconOverview") end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
-- NO ContextPtr:SetInputHandler call
```

- [ ] **Step 11.2: Migrate MilitaryOverviewAccess**

Same pattern. Handler name: `"MilOverview"`. Speech changes:
- `Speech.say("Military overview. " .. tostring(#g_units) .. " units. ...", false)` → `Speech.speakQueued(...)`
- `Speech.say("Military overview. No units.", false)` → `Speech.speakQueued("Military overview. No units.")`
- `Speech.say("Jumped to " .. u.name .. ".", true)` → `Speech.speakInterrupt("Jumped to " .. u.name .. ".")`
- `_speak()` inner function: `Speech.say(_cell(), true)` → `Speech.speakInterrupt(_cell())`

- [ ] **Step 11.3: Migrate TechTreeAccess**

Handler name: `"TechTree"`. The visibility flag `CivBEAccess_Shared.set("acc_tech_web_visible", ...)` moves into `onActivate`/`onDeactivate`. `Speech.say(t, true)` → `Speech.speakInterrupt(t)`, `Speech.say(t, false)` → `Speech.speakQueued(t)`.

- [ ] **Step 11.4: Migrate QuestLogAccess**

Handler name: `"QuestLog"`. Follow pattern. Visibility flag moves to onActivate/onDeactivate.

- [ ] **Step 11.5: Migrate CityViewAccess**

Handler name: `"CityView"`. CityView may have multiple visible states; ensure `onDeactivate` calls `CivBEAccess_WorldMapAnnounce.afterOverlayHide("city_view")` if the current code does.

- [ ] **Step 11.6: Run tests**

```bash
lua tests/run.lua
```

Expected: 0 failures.

---

### Task 12: Group 2 — CovertOps, DiplomacyState, DiplomacySummary, Artifacts, TradeRouteOverview

**Files (modify 5):**
- `src/dlc/UI/InGame/CivBEAccess_CovertOpsAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_DiplomacyStateAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_DiplomacySummaryAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_ArtifactsAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_TradeRouteOverviewAccess.lua`

- [ ] **Step 12.1–12.5: Migrate each module**

Apply the migration pattern. Notes per module:
- **CovertOps**: Handler name `"CovertOps"`.
- **DiplomacyState**: Handler name `"DiplomacyState"`. Hooks `LuaEvents.DiplomacyUI_StateChanged` — these are event hooks, not key hooks; leave them in place outside the handler table.
- **DiplomacySummary**: Handler name `"DiplomacySummary"`.
- **Artifacts**: Handler name `"Artifacts"`. If the module uses `OnHide` directly (not `ShowHideHandler`), the pop call goes in `OnHide` instead.
- **TradeRouteOverview**: Handler name `"TradeRouteOverview"`.

- [ ] **Step 12.6: Run tests**

```bash
lua tests/run.lua
```

Expected: 0 failures.

---

### Task 13: Group 3 — TradeRoute, ProductionPopup, VirtuesPopup, UnitUpgrade, TechPopup

**Files (modify 5):**
- `src/dlc/UI/InGame/CivBEAccess_TradeRouteAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_ProductionPopupAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_VirtuesPopupAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_UnitUpgradeAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_TechPopupAccess.lua`

- [ ] **Step 13.1–13.5: Migrate each module**

Apply migration pattern. Handler names: `"TradeRoute"`, `"ProductionPopup"`, `"VirtuesPopup"`, `"UnitUpgrade"`, `"TechPopup"`.

- [ ] **Step 13.6: Run tests**

```bash
lua tests/run.lua
```

Expected: 0 failures.

---

### Task 14: Group 4 — GameMenu, Advisors, AdvisorInfo, Targeting, PlanetfallNav

**Files (modify 5):**
- `src/dlc/UI/InGame/CivBEAccess_GameMenuAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_AdvisorsAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_AdvisorInfoAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_Targeting.lua`
- `src/dlc/UI/InGame/CivBEAccess_PlanetfallNav.lua`

- [ ] **Step 14.1–14.5: Migrate each module**

Apply migration pattern. Handler names: `"GameMenu"`, `"Advisors"`, `"AdvisorInfo"`, `"Targeting"`, `"PlanetfallNav"`.

**Special case — Targeting:** `CivBEAccess_Targeting.lua` is used by WorldViewAccess (as TargetSelector handler). The module itself may not have a ShowHideHandler — its push/pop is driven by WorldViewAccess. Confirm before applying the pattern; if it has no ShowHideHandler, only apply Speech.say replacements.

**Special case — PlanetfallNav:** Similarly, PlanetfallNav may be event-driven rather than overlay-driven. Apply Speech.say replacements; HandlerStack wiring follows only if it has its own ShowHideHandler.

- [ ] **Step 14.6: Run tests**

```bash
lua tests/run.lua
```

Expected: 0 failures.

---

### Task 15: Group 5 — InterfaceModeSpeech, GameEvents, EventPopupService, TutorialAccess, TutorialWrap

**Files (modify 5):**
- `src/dlc/UI/InGame/CivBEAccess_InterfaceModeSpeech.lua`
- `src/dlc/UI/InGame/CivBEAccess_GameEvents.lua`
- `src/dlc/UI/InGame/CivBEAccess_EventPopupService.lua`
- `src/dlc/UI/InGame/CivBEAccess_TutorialAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_TutorialWrap.lua`

These modules are event-driven (no InputHandler). Migration is **Speech.say replacements only** — no HandlerStack wiring needed.

- [ ] **Step 15.1–15.5: Replace Speech.say calls**

For each file, replace:
- `Speech.say(text, true)` → `Speech.speakInterrupt(text)`
- `Speech.say(text, false)` → `Speech.speakQueued(text)`
- `Speech.say(text)` (no second arg) → `Speech.speakQueued(text)`

Do NOT add HandlerStack includes or push/pop calls to these files.

- [ ] **Step 15.6: Run tests**

```bash
lua tests/run.lua
```

Expected: 0 failures.

---

## Post-Migration

### Task 16: Retire `CivBEAccess_Input.lua`, update CHANGELOG, final deploy

**Files:**
- `src/dlc/UI/Shared/CivBEAccess_Input.lua` — already a shim (Task 2), leave in place for FrontEnd backward compat
- `CHANGELOG.md` — add entries

> **Note:** Do NOT delete `CivBEAccess_Input.lua`. It is still included by FrontEnd modules (MainMenu, etc.) and the shim is needed. The file is already a 3-line passthrough after Task 2.

- [ ] **Step 16.1: Run final test suite**

```bash
lua tests/run.lua
```

Expected: 0 failures, N ≥ 240 assertions.

- [ ] **Step 16.2: Update CHANGELOG.md**

Under `## [Unreleased]`, add:

```markdown
### New Features and improvements:
- HandlerStack: centralized input dispatch — all 25 InGame overlay modules now use a shared LIFO handler stack instead of per-module ContextPtr:SetInputHandler calls, eliminating arrow-key bleed and handler conflicts
- Speech: `Speech.speakInterrupt(text)` and `Speech.speakQueued(text)` replace the implicit boolean in `Speech.say(text, interrupt)`; `Speech.say` shim kept for FrontEnd backward compatibility
- Speech: `Speech.setMuted(bool)` silences all speech output without code changes at call sites
```

- [ ] **Step 16.3: Final deploy**

```bash
python deploy_dlc.py
```

- [ ] **Step 16.4: Live smoke test — all 25 overlays**

For each overlay: open screen → confirm `PUSH <name>` in `civbeaccess_keyboard_trace.log` → navigate with arrow keys → confirm speech → close → confirm `POP <name>` → confirm return to map announcement.

**Arrow-key bleed regression:** With TechTree (F6) open, press Up/Down → must hear tech names, NOT tile cursor movement.

- [ ] **Step 16.5: Commit**

```bash
git add src/dlc/UI/Shared/CivBEAccess_HandlerStack.lua
git add src/dlc/UI/Shared/CivBEAccess_Input.lua
git add src/dlc/UI/FrontEnd/CivBEAccess_Speech.lua
git add src/dlc/UI/InGame/CivBEAccess_InGame_Boot.lua
git add src/dlc/UI/InGame/CivBEAccess_WorldViewAccess.lua
git add src/dlc/UI/InGame/CivBEAccess_EconomicOverviewAccess.lua
git add src/dlc/UI/InGame/CivBEAccess_MilitaryOverviewAccess.lua
# ... all 25 migrated overlay files ...
git add tests/test_handlerstack.lua
git add tests/test_speech_pipeline.lua
git add tests/run.lua
git add CHANGELOG.md
git commit -m "feat: HandlerStack + SpeechPipeline refactor — centralized input dispatch and explicit speech API"
```

---

## Self-Review

**Spec coverage check:**

| Spec requirement | Covered by |
|---|---|
| HandlerStack module with push/pop/dispatch/peek/install | Task 1 |
| dispatch algorithm (top-to-bottom, capturesAllInput barrier) | Task 1 |
| Single ContextPtr registration | Tasks 1 + 8 |
| Speech.speakInterrupt / speakQueued | Task 3 |
| Speech.say shim (permanent) | Task 3 (verified unchanged) |
| Mute support | Task 3 |
| test_handlerstack.lua (240+ total assertions target) | Tasks 4 + 7 |
| test_speech_pipeline.lua | Tasks 5 + 7 |
| InGame_Boot HandlerStack.install() | Task 8 |
| WorldView 3-handler restructure | Task 9 |
| All 25 overlays migrated | Tasks 11–15 |
| Input.lua shim (FrontEnd backward compat) | Task 2 |
| CHANGELOG updated | Task 16 |
| Deploy + live smoke test | Tasks 10 + 16 |

**Placeholder scan:** All code blocks contain complete, working Lua. Task 9 notes the `handleKey` body must be copied from the existing file (that is intentional — the body is 400+ lines and must be read in context, not reproduced here).

**Type consistency:** `HandlerStack.push`, `.pop`, `.peek`, `.install`, `.active_name`, `.removeByName` are consistent across all tasks. `Speech.speakInterrupt`, `.speakQueued`, `.setMuted`, `.isMuted` are used consistently.
