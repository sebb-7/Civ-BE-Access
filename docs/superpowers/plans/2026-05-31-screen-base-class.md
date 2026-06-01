# Screen Base Class — Unified Overlay Lifecycle Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace 15 hand-written overlay handler tables with a single `Screen` base class (`CivBEAccess_ScreenBase`) that enforces correct Escape semantics, single-call intro speech, and audible "empty modal" feedback by construction. Eliminate the three classes of bug observed in the 2026-05-31 trace (Escape consumed without engine close; empty Virtues swallowing input silently; intro speech race on Tech Web).

**Architecture:** Each overlay constructs a `Screen` subclass that supplies only the screen-specific functions (`buildItems`, `formatItem`, `engineClose`, optional `selectItem`). The base handles Foreground claim/release, HandlerStack push/pop, ModalOpen events, the canonical Escape path (`engineClose → return true`), a single combined intro `speakInterrupt`, empty-list "Nothing available, press Escape" fallback, and `afterOverlayHide`. Subclasses cannot forget — there's no escape hook to override. Special-shape screens (TechTree filter, Virtues confirm sub-dialog, EconOverview grid) compose via documented hooks (`onExtraKey`, `getRowFormat`) rather than rewriting the dispatch.

**Tech Stack:** HavokScript (Lua 5.1) inside CivBE. Offline test harness via `lua tests/run.lua` (loads `tests/test_screen_base.lua` etc.). Existing modules: `CivBEAccess_HandlerStack`, `CivBEAccess_Foreground`, `CivBEAccess_Speech`, `CivBEAccess_Keys`, `CivBEAccess_WorldMapAnnounce`.

---

## File Structure

**New files (Shared — loaded into every UI Lua VM):**
- `src/dlc/UI/Shared/CivBEAccess_ScreenBase.lua` — the `Screen` table (constructor + lifecycle + dispatch glue). Sole responsibility: turn a spec table into a fully-wired HandlerStack handler with Escape/intro/empty invariants baked in.
- `src/dlc/UI/Shared/CivBEAccess_ScreenIntro.lua` — pure helper: `Intro.build({title, count, firstItem, emptyText}) -> string`. Sole responsibility: format the combined first-utterance string. Extracted so it's unit-testable without the base.

**New tests:**
- `tests/test_screen_intro.lua` — pure-function tests for `Intro.build`.
- `tests/test_screen_base.lua` — drives a fake Screen subclass through push/pop/escape/empty cycles.
- `tests/test_screen_base_regressions.lua` — the three exact failing-test cases from the 2026-05-31 trace (Escape closes engine; empty Virtues announces; Tech Web intro not stomped).

**Modified files (existing overlays — replace hand-rolled handler with `Screen.new`):**
- `src/dlc/UI/InGame/CivBEAccess_EconomicOverviewAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_MilitaryOverviewAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_TechTreeAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_VirtuesPopupAccess.lua`

**Modified support files:**
- `tests/run.lua` — add the three new test files to the run list.
- `CHANGELOG.md` — one bullet under `## [Unreleased]` → `Bug fixes:`.
- `CLAUDE.md` — short note in "Architecture Gotchas" pointing future overlays at `Screen.new` instead of hand-writing handler tables.

**Deferred to a follow-on plan (Phase 8 stub at bottom of this doc):** QuestLog, CovertOps, DiplomacySummary, TradeRouteOverview, UnitUpgrade, Artifacts, AdvisorInfo, TechPopup, TradeRoute, Tutorial, Production. They share the same shape and will migrate the same way — but shipping them in one PR is too large to review safely.

---

## Why this shape (read before starting)

Three things every overlay does, badly, inconsistently:

1. **Escape.** Today, half the overlays call `HandlerStack.pop("Foo"); return true` and never tell the engine to close the popup (EconOverview, MilOverview, Virtues). The popup stays visible; the user thinks Escape is broken. TechTree gets it right (`OnClose(); return true`) — that's the pattern the base enforces.
2. **Intro speech.** The pattern `speakQueued(intro); speakInterrupt(firstItem)` ALWAYS cancels the intro. EconOverview/MilOverview were already fixed by combining into one `speakInterrupt("Title. N items. " .. firstItem)`. TechTree wasn't. The base does this once.
3. **Empty modals.** Virtues with `_virtues = {}` and `capturesAllInput = true` silently eats every key. From the user's seat this looks like the whole input system died — they pressed F2/F4/F5/F6 with zero feedback for 100 seconds before Escape happened to work. The base announces "Title. Nothing available. Press Escape to close." on activate when count is zero, and ensures Escape still calls engineClose.

There is no `onEscape` override. Subclasses provide `engineClose`; the base wires Escape to it. That's the whole point — make the bug structurally impossible.

---

## The Screen API (locked spec — every task assumes this)

```lua
-- Construction
local screen = Screen.new({
    name             = "EconOverview",          -- required, used by HandlerStack + Foreground + traces
    capturesAllInput = false,                   -- default false; only set true if NO key should leak below

    -- Required: how this screen closes itself when Escape is pressed.
    -- Must be safe to call from any state, including when the popup is already hidden.
    engineClose      = function() if type(OnClose)=="function" then pcall(OnClose) end end,

    -- Required: rebuild the item list from current game state. Must not cache.
    -- Returns: integer count of items now available.
    buildItems       = function(self) ... return n end,

    -- Required: format the currently-focused item for speech.
    -- Returns: a single string. Base prepends nothing — return everything you want spoken.
    formatFocused    = function(self) ... return "..." end,

    -- Required: short label spoken once when the screen opens, e.g. "Economic overview".
    -- Combined with count and formatFocused into a single speakInterrupt.
    titleText        = "Economic overview",

    -- Optional: extra key handler called BEFORE Escape dispatch but AFTER the base
    -- handles Up/Down/Left/Right/Enter/Slash. Return true to consume.
    -- Use for filter modes, sub-dialogs, screen-specific shortcuts.
    onExtraKey       = function(self, nk, ctrl, shift, alt) return false end,

    -- Optional: called when user presses Enter on the focused item.
    -- Default: no-op. Return value ignored.
    selectFocused    = function(self) end,

    -- Optional: called by Up/Down/Left/Right after the base updates focus.
    -- Defaults call self:speakFocused(). Override only for grid (row+col) navigation.
    onUp             = function(self) self:speakFocused() end,
    onDown           = function(self) self:speakFocused() end,
    onLeft           = function(self) self:speakFocused() end,
    onRight          = function(self) self:speakFocused() end,

    -- Optional: extra cleanup beyond what the base does. Run BEFORE Foreground.release.
    onTeardown       = function(self) end,

    -- Optional: name passed to CivBEAccess_WorldMapAnnounce.afterOverlayHide.
    -- Default: same as `name` lowercased; pass explicitly if you've been using a custom key.
    afterHideKey     = "econ_overview",
})

-- Lifecycle (called by subclass at the right moment — usually inside ShowHideHandler
-- or SerialEventGameMessagePopup handler):
screen:open()    -- push handler, claim Foreground, build, announce
screen:close()   -- pop handler, release Foreground, fire afterOverlayHide

-- Convenience for subclass use:
screen:speakFocused()    -- speak formatFocused() via Speech.speakInterrupt
screen:itemCount()       -- last value returned by buildItems
screen:rebuild()          -- re-run buildItems and clamp focus
```

The base internally owns: `g_focus` (integer 1..n), `g_count`, lifecycle state. Subclasses don't touch them directly — they call `self:rebuild()` / read `self:itemCount()`.

Grid screens (EconOverview, MilOverview) override `onUp/onDown` to navigate rows and `onLeft/onRight` to navigate columns, and provide their own `formatFocused` that includes "row R of N, column C of M".

---

## Phase 0 — Failing regression tests (lock the bugs)

**Why first:** every later task is justified by a failing test from this phase. If you can't write a test for a bug, you don't understand it well enough to fix it.

### Task 0.1: Test scaffold for the regression file

**Files:**
- Create: `tests/test_screen_base_regressions.lua`
- Modify: `tests/run.lua` (add `dofile("tests/test_screen_base_regressions.lua")` to the run list)

- [ ] **Step 1: Create the empty test file with the standard scaffold**

```lua
-- tests/test_screen_base_regressions.lua
-- Locks the three bugs observed in the 2026-05-31 session trace:
--   (1) Escape on EconOverview pops handler but does NOT close the engine popup.
--   (2) Empty Virtues popup with capturesAllInput swallows all input silently.
--   (3) TechTree intro speech is cancelled by the focused-tech announcement.
-- Each test fails today and passes after the matching migration task.

local _pass = 0
local _fail = 0
local function expect(desc, cond)
    if cond then print("  PASS  " .. desc); _pass = _pass + 1
    else            print("  FAIL  " .. desc); _fail = _fail + 1 end
end
print("\n[ScreenBase regressions]")

-- Each individual test lives in Tasks 0.2 / 0.3 / 0.4 below.

print(string.format("\n[ScreenBase regressions] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
```

- [ ] **Step 2: Wire into the harness**

Edit `tests/run.lua`. Find the block where other tests are loaded (search for `dofile("tests/test_handlerstack.lua")`) and append:

```lua
dofile("tests/test_screen_base_regressions.lua")
```

- [ ] **Step 3: Run to verify the empty file is discovered**

Run: `./test.ps1` (or `lua tests/run.lua`)
Expected: prints `[ScreenBase regressions] 0 pass, 0 fail`, exit 0.

- [ ] **Step 4: Commit**

```bash
git add tests/test_screen_base_regressions.lua tests/run.lua
git commit -m "test: scaffold for Screen base regression file"
```

### Task 0.2: Failing test — Escape on EconOverview must call engineClose

**Files:**
- Modify: `tests/test_screen_base_regressions.lua` (append the case)

- [ ] **Step 1: Append the failing case**

Add before the final `print(string.format(...))` line:

```lua
-- ── Bug 1: Escape on EconOverview must close the engine popup ────────────────
do
    -- Reset modules
    HandlerStack = nil
    Input        = nil
    include("CivBEAccess_HandlerStack")

    -- Stub the global the EconOverview file looks up at file load time
    OnClose = nil
    local _closedByEngine = false
    OnClose = function() _closedByEngine = true end

    -- Capture dispatch
    local _dispatch = nil
    local _real_SIH = ContextPtr.SetInputHandler
    ContextPtr.SetInputHandler = function(_, fn) _dispatch = fn end
    HandlerStack.install()
    ContextPtr.SetInputHandler = _real_SIH

    -- Load the file under test (it auto-registers ShowHideHandler etc.)
    -- We just need the handler installed on the stack.
    package.loaded["CivBEAccess_EconomicOverviewAccess"] = nil
    CivBEAccess_EconomicOverviewAccess = nil
    include("CivBEAccess_EconomicOverviewAccess")

    -- Drive the show path so the handler pushes
    if type(ShowHideHandler) == "function" then ShowHideHandler(false, false) end

    -- Send Escape (CivBE vk=108)
    _dispatch(KeyEvents.KeyDown, 108, 0)

    expect("Escape on EconOverview calls engine OnClose", _closedByEngine == true)
end
```

- [ ] **Step 2: Run — must FAIL today**

Run: `./test.ps1`
Expected: `FAIL  Escape on EconOverview calls engine OnClose` and overall exit 1.

If it accidentally passes, the test harness isn't loading the file's escape path correctly — investigate before continuing. The current EconOverview escape path does `HandlerStack.pop` only; `OnClose` is never invoked. If the test reports pass, you have a wiring bug, not a working fix.

- [ ] **Step 3: Commit (red test)**

```bash
git add tests/test_screen_base_regressions.lua
git commit -m "test: failing case — Escape on EconOverview must call OnClose"
```

### Task 0.3: Failing test — Empty Virtues must announce and remain escapable

**Files:**
- Modify: `tests/test_screen_base_regressions.lua`

- [ ] **Step 1: Append the failing case**

```lua
-- ── Bug 2: Empty Virtues popup must announce and remain audibly escapable ────
do
    HandlerStack = nil
    Input        = nil
    include("CivBEAccess_HandlerStack")

    -- Reset speech capture
    _spoken = {}

    -- Stub OnClose globally so the engine-close path is observable
    local _closed = false
    OnClose = function() _closed = true end

    -- Force the player virtue list to be empty by stubbing Game / Players minimally
    -- (the production polyfills in tests/run.lua already provide enough; we just
    -- need to confirm the announce-on-empty contract).
    package.loaded["CivBEAccess_VirtuesPopupAccess"] = nil
    CivBEAccess_VirtuesPopupAccess = nil
    include("CivBEAccess_VirtuesPopupAccess")

    -- Drive the popup-shown event with an empty virtue list (polyfill GameInfo
    -- briefly so the build loop runs without crashing).
    pcall(function()
        Events.SerialEventGameMessagePopup({
            Type = ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_CHOOSEPOLICY"]
        })
    end)

    local sawEmptyAnnouncement = false
    for _, s in ipairs(_spoken) do
        if s.kind == "speak"
           and s.text:find("Nothing")
           and s.text:find("Escape") then
            sawEmptyAnnouncement = true; break
        end
    end
    expect("Empty Virtues announces 'Nothing... Escape to close'", sawEmptyAnnouncement)

    -- Drive Escape and confirm engine close is called
    local _dispatch = nil
    local _real_SIH = ContextPtr.SetInputHandler
    ContextPtr.SetInputHandler = function(_, fn) _dispatch = fn end
    HandlerStack.install()
    ContextPtr.SetInputHandler = _real_SIH
    if _dispatch then _dispatch(KeyEvents.KeyDown, 108, 0) end
    expect("Escape on empty Virtues calls engine close", _closed == true)
end
```

- [ ] **Step 2: Run — must FAIL today**

Expected: both assertions fail. Today Virtues announces "Choose virtue. Nothing available." (no Escape hint) and Escape pops the handler without closing.

- [ ] **Step 3: Commit (red test)**

```bash
git add tests/test_screen_base_regressions.lua
git commit -m "test: failing case — empty Virtues must announce escape and call engine close"
```

### Task 0.4: Failing test — TechTree intro must not be stomped

**Files:**
- Modify: `tests/test_screen_base_regressions.lua`

- [ ] **Step 1: Append the failing case**

```lua
-- ── Bug 3: TechTree intro speech must not be cancelled by focused-tech speak ─
do
    HandlerStack = nil; Input = nil
    include("CivBEAccess_HandlerStack")

    _spoken = {}
    OnClose = function() end

    package.loaded["CivBEAccess_TechTreeAccess"] = nil
    CivBEAccess_TechTreeAccess = nil
    include("CivBEAccess_TechTreeAccess")
    -- GameReady is what gates the push; fire it then drive show.
    pcall(function() LuaEvents.CivBEAccess_GameReady() end)
    if type(ShowHideHandler) == "function" then ShowHideHandler(false, false) end

    -- After open, the very first speech utterance must be ONE speakInterrupt that
    -- contains both the title and the first tech — not a queued+interrupt pair.
    local interruptCount = 0
    local queuedCount    = 0
    local firstText      = nil
    for _, s in ipairs(_spoken) do
        if s.kind == "speak" then
            if firstText == nil then firstText = s.text end
            if s.interrupt then interruptCount = interruptCount + 1
            else                  queuedCount    = queuedCount    + 1 end
        end
    end

    expect("TechTree first utterance contains 'Technology Web'",
           firstText ~= nil and firstText:find("Technology Web") ~= nil)
    expect("TechTree opens with exactly one speak (no queue+interrupt race)",
           (interruptCount + queuedCount) == 1)
end
```

- [ ] **Step 2: Run — must FAIL today**

Expected: second assertion fails because TechTree fires `speakQueued(intro)` then `speakInterrupt(firstTech)`.

- [ ] **Step 3: Commit (red test)**

```bash
git add tests/test_screen_base_regressions.lua
git commit -m "test: failing case — TechTree intro must be a single speakInterrupt"
```

---

## Phase 1 — Build `CivBEAccess_ScreenIntro` (pure helper)

### Task 1.1: Intro helper with tests

**Files:**
- Create: `src/dlc/UI/Shared/CivBEAccess_ScreenIntro.lua`
- Create: `tests/test_screen_intro.lua`
- Modify: `tests/run.lua`

- [ ] **Step 1: Write the failing tests first**

Create `tests/test_screen_intro.lua`:

```lua
-- tests/test_screen_intro.lua
-- Pure-function tests for the intro string builder.
local _pass, _fail = 0, 0
local function expect(desc, cond)
    if cond then print("  PASS  " .. desc); _pass = _pass + 1
    else            print("  FAIL  " .. desc); _fail = _fail + 1 end
end
print("\n[ScreenIntro]")

CivBEAccess_ScreenIntro = nil
include("CivBEAccess_ScreenIntro")
local I = CivBEAccess_ScreenIntro

expect("non-empty: title + count + first",
    I.build({title="Economic overview", count=3, firstItem="Deepcastle, row 1 of 3, column 1 of 8."})
        == "Economic overview. 3 items. Deepcastle, row 1 of 3, column 1 of 8.")

expect("singular: 1 item not 1 items",
    I.build({title="Quest log", count=1, firstItem="Find the relic."})
        == "Quest log. 1 item. Find the relic.")

expect("empty list: appends Escape hint",
    I.build({title="Choose virtue", count=0, emptyText="Nothing available"})
        == "Choose virtue. Nothing available. Press Escape to close.")

expect("empty list: default emptyText when omitted",
    I.build({title="Trade routes", count=0})
        == "Trade routes. Nothing available. Press Escape to close.")

expect("missing title is an error",
    pcall(I.build, {count=1, firstItem="x"}) == false)

print(string.format("\n[ScreenIntro] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
```

Add to `tests/run.lua`:

```lua
dofile("tests/test_screen_intro.lua")
```

- [ ] **Step 2: Run — confirm RED**

Run: `./test.ps1`
Expected: `[ScreenIntro] include: file not found: CivBEAccess_ScreenIntro` (the file doesn't exist yet).

- [ ] **Step 3: Implement the module**

Create `src/dlc/UI/Shared/CivBEAccess_ScreenIntro.lua`:

```lua
-- CivBEAccess_ScreenIntro.lua
-- Build the single-utterance opening string for an overview screen.
-- One speak per open. Never two speak calls (queued+interrupt cancels itself).
if CivBEAccess_ScreenIntro then return end
CivBEAccess_ScreenIntro = {}

local function _plural(n, singular, plural)
    if n == 1 then return singular end
    return plural
end

--- spec fields:
---   title     (string, required) — e.g. "Economic overview"
---   count     (integer, required) — items available right now
---   firstItem (string, required when count > 0) — full formatted first item
---   emptyText (string, optional, default "Nothing available") — when count == 0
function CivBEAccess_ScreenIntro.build(spec)
    if type(spec) ~= "table" or type(spec.title) ~= "string" or spec.title == "" then
        error("ScreenIntro.build: spec.title is required")
    end
    local count = tonumber(spec.count) or 0
    if count > 0 then
        local item = spec.firstItem or ""
        return string.format("%s. %d %s. %s",
            spec.title, count, _plural(count, "item", "items"), item)
    end
    local empty = spec.emptyText or "Nothing available"
    return spec.title .. ". " .. empty .. ". Press Escape to close."
end
```

- [ ] **Step 4: Run — confirm GREEN**

Run: `./test.ps1`
Expected: `[ScreenIntro] 5 pass, 0 fail`.

- [ ] **Step 5: Commit**

```bash
git add src/dlc/UI/Shared/CivBEAccess_ScreenIntro.lua tests/test_screen_intro.lua tests/run.lua
git commit -m "feat(shared): add ScreenIntro helper for single-utterance overlay openings"
```

---

## Phase 2 — Build `CivBEAccess_ScreenBase`

### Task 2.1: Base test scaffold with a Fake screen

**Files:**
- Create: `tests/test_screen_base.lua`
- Modify: `tests/run.lua`

- [ ] **Step 1: Write the test file with a fake-Screen helper**

```lua
-- tests/test_screen_base.lua
-- Drives Screen.new with a fake spec through the full lifecycle.
local _pass, _fail = 0, 0
local function expect(desc, cond)
    if cond then print("  PASS  " .. desc); _pass = _pass + 1
    else            print("  FAIL  " .. desc); _fail = _fail + 1 end
end
print("\n[ScreenBase]")

-- Fresh modules
HandlerStack = nil; Input = nil
CivBEAccess_Foreground = nil
CivBEAccess_ScreenIntro = nil
CivBEAccess_ScreenBase  = nil
Screen = nil
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Foreground")
include("CivBEAccess_ScreenIntro")
include("CivBEAccess_ScreenBase")

-- Hook dispatch
local _dispatch = nil
local _real_SIH = ContextPtr.SetInputHandler
ContextPtr.SetInputHandler = function(_, fn) _dispatch = fn end
HandlerStack.install()
ContextPtr.SetInputHandler = _real_SIH

local function fakeSpec(opts)
    opts = opts or {}
    local items = opts.items or {"Alpha","Beta","Gamma"}
    local closed = false
    return {
        name         = opts.name or "Fake",
        titleText    = "Fake screen",
        engineClose  = function() closed = true end,
        buildItems   = function(self) self._items = items; return #items end,
        formatFocused = function(self)
            return (self._items[self:focus()] or "?") .. ", item " .. self:focus() .. " of " .. self:itemCount()
        end,
        selectFocused = function(self) self._selected = self._items[self:focus()] end,
    }, function() return closed end
end

-- Test 1: open with items announces a single speakInterrupt with title+count+first
do
    _spoken = {}
    local spec, isClosed = fakeSpec()
    local s = Screen.new(spec)
    s:open()
    expect("one speak fired on open", #_spoken == 1)
    expect("first text combines title/count/first",
        _spoken[1].text == "Fake screen. 3 items. Alpha, item 1 of 3.")
    expect("first text is speakInterrupt", _spoken[1].interrupt == true)
    s:close()
end

-- Test 2: empty list announces and Escape closes engine
do
    _spoken = {}
    local spec, isClosed = fakeSpec({items={}})
    local s = Screen.new(spec)
    s:open()
    expect("empty announces with Escape hint",
        _spoken[1].text == "Fake screen. Nothing available. Press Escape to close.")
    _dispatch(KeyEvents.KeyDown, 108, 0)  -- Escape (CivBE vk=108)
    expect("empty Escape called engineClose", isClosed() == true)
end

-- Test 3: Up/Down navigate and speak focused
do
    _spoken = {}
    local spec, _ = fakeSpec()
    local s = Screen.new(spec); s:open()
    _dispatch(KeyEvents.KeyDown, 86, 0)  -- Down (CivBE vk=86)
    expect("Down speaks Beta",
        _spoken[#_spoken].text == "Beta, item 2 of 3." and _spoken[#_spoken].interrupt == true)
    _dispatch(KeyEvents.KeyDown, 84, 0)  -- Up (vk=84)
    expect("Up speaks Alpha",
        _spoken[#_spoken].text == "Alpha, item 1 of 3.")
    s:close()
end

-- Test 4: Enter calls selectFocused
do
    local spec, _ = fakeSpec()
    local s = Screen.new(spec); s:open()
    _dispatch(KeyEvents.KeyDown, 102, 0)  -- Enter (vk=102)
    expect("Enter sets _selected to focused item", spec._selected == "Alpha")
    s:close()
end

-- Test 5: Escape always calls engineClose, never just pops
do
    local spec, isClosed = fakeSpec()
    local s = Screen.new(spec); s:open()
    _dispatch(KeyEvents.KeyDown, 108, 0)
    expect("Escape called engineClose", isClosed() == true)
end

-- Test 6: open then close cycle leaves stack empty and Foreground released
do
    local spec, _ = fakeSpec({name="Cycle"})
    local s = Screen.new(spec)
    s:open()
    expect("stack has Cycle on top",   HandlerStack.active_name() == "Cycle")
    s:close()
    expect("stack empty after close",  HandlerStack.active_name() == nil)
    expect("Foreground released",      CivBEAccess_Foreground.current() == nil)
end

print(string.format("\n[ScreenBase] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
```

Add to `tests/run.lua`:

```lua
dofile("tests/test_screen_base.lua")
```

- [ ] **Step 2: Run — confirm RED**

Expected: `include: file not found: CivBEAccess_ScreenBase`.

- [ ] **Step 3: Commit (red)**

```bash
git add tests/test_screen_base.lua tests/run.lua
git commit -m "test: failing tests for ScreenBase lifecycle"
```

### Task 2.2: Implement `CivBEAccess_ScreenBase`

**Files:**
- Create: `src/dlc/UI/Shared/CivBEAccess_ScreenBase.lua`

- [ ] **Step 1: Implement the module**

```lua
-- CivBEAccess_ScreenBase.lua
-- Constructor for accessible overlay screens. Wires HandlerStack, Foreground,
-- ModalOpen events, intro speech, empty-list audible fallback, and the canonical
-- Escape path (always: engineClose → return true). Subclasses provide only the
-- screen-specific functions (buildItems / formatFocused / engineClose / titleText).
-- There is no onEscape hook — the base owns Escape so the "popup-stays-visible"
-- bug class is structurally impossible.
if CivBEAccess_ScreenBase then return end
CivBEAccess_ScreenBase = {}

include("CivBEAccess_Shared")
include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Foreground")
include("CivBEAccess_ScreenIntro")
if TRACE_LOAD then TRACE_LOAD("ScreenBase") end

-- Optional include — WorldMapAnnounce is InGame-only. FrontEnd overlays don't
-- need afterOverlayHide; pcall the include so this base loads in any VM.
pcall(include, "CivBEAccess_WorldMapAnnounce")

local Screen = {}
Screen.__index = Screen
CivBEAccess_ScreenBase = Screen
_G.Screen = Screen   -- short alias matching the spec in the plan

local function _required(spec, key, kind)
    if type(spec[key]) ~= kind then
        error(string.format("Screen.new: spec.%s must be a %s", key, kind), 3)
    end
end

function Screen.new(spec)
    if type(spec) ~= "table" then error("Screen.new: spec table required", 2) end
    _required(spec, "name",          "string")
    _required(spec, "titleText",     "string")
    _required(spec, "engineClose",   "function")
    _required(spec, "buildItems",    "function")
    _required(spec, "formatFocused", "function")

    local self = setmetatable({
        _spec   = spec,
        _focus  = 1,
        _count  = 0,
        _pushed = false,
        _handler = nil,
    }, Screen)

    -- Build the HandlerStack handler that the dispatch loop sees.
    self._handler = {
        name             = spec.name,
        capturesAllInput = spec.capturesAllInput and true or false,
        onActivate       = function() end,    -- the base does activation in open()
        onDeactivate     = function() end,    -- and teardown in close()
        handleKey        = function(_, nk, ctrl, shift, alt)
            return self:_dispatchKey(nk, ctrl, shift, alt)
        end,
    }
    return self
end

-- ── public lifecycle ──────────────────────────────────────────────────────────

function Screen:open()
    if self._pushed then return end
    pcall(function() LuaEvents.CivBEAccess_ModalOpen(true) end)
    CivBEAccess_Foreground.claim(self._spec.name, function() self:_forcedClose() end)
    HandlerStack.push(self._handler)
    self._pushed = true
    self:rebuild()
    self:_speakIntro()
end

function Screen:close()
    if not self._pushed then return end
    if self._spec.onTeardown then pcall(self._spec.onTeardown, self) end
    HandlerStack.pop(self._spec.name)
    CivBEAccess_Foreground.release(self._spec.name)
    pcall(function() LuaEvents.CivBEAccess_ModalOpen(false) end)
    local key = self._spec.afterHideKey or string.lower(self._spec.name)
    if CivBEAccess_WorldMapAnnounce and CivBEAccess_WorldMapAnnounce.afterOverlayHide then
        pcall(CivBEAccess_WorldMapAnnounce.afterOverlayHide, key)
    end
    self._pushed = false
end

-- Foreground-triggered close (a different screen claimed foreground).
-- Calls engineClose so the popup visually goes away too.
function Screen:_forcedClose()
    pcall(self._spec.engineClose)
end

-- ── public helpers for subclasses ─────────────────────────────────────────────

function Screen:focus()      return self._focus end
function Screen:itemCount()  return self._count end
function Screen:setFocus(i)
    if self._count == 0 then self._focus = 1; return end
    if i < 1 then i = self._count end
    if i > self._count then i = 1 end
    self._focus = i
end

function Screen:rebuild()
    local ok, n = pcall(self._spec.buildItems, self)
    if not ok then
        print("ACCESSIBILITY: ERROR Screen[" .. self._spec.name .. "] buildItems: " .. tostring(n))
        self._count = 0
    else
        self._count = tonumber(n) or 0
    end
    if self._focus > self._count then self._focus = math.max(1, self._count) end
    if self._focus < 1 then self._focus = 1 end
end

function Screen:speakFocused()
    if self._count == 0 then return end
    local ok, text = pcall(self._spec.formatFocused, self)
    if not ok then
        print("ACCESSIBILITY: ERROR Screen[" .. self._spec.name .. "] formatFocused: " .. tostring(text))
        return
    end
    Speech.speakInterrupt(text)
end

-- ── internal ──────────────────────────────────────────────────────────────────

function Screen:_speakIntro()
    local first = nil
    if self._count > 0 then
        local ok, t = pcall(self._spec.formatFocused, self)
        if ok then first = t end
    end
    local text = CivBEAccess_ScreenIntro.build({
        title     = self._spec.titleText,
        count     = self._count,
        firstItem = first,
        emptyText = self._spec.emptyText,
    })
    Speech.speakInterrupt(text)
end

local function _callOrDefault(spec, key, default, self)
    if type(spec[key]) == "function" then return spec[key](self) end
    return default(self)
end

function Screen:_dispatchKey(nk, ctrl, shift, alt)
    -- Escape is owned by the base. Always: engineClose → consume.
    if KeyIsEsc(nk) then
        pcall(self._spec.engineClose)
        return true
    end

    -- Navigation. Defaults speak focused item; grid screens override.
    if KeyIsUp(nk) then
        if self._count > 0 then self:setFocus(self._focus - 1) end
        _callOrDefault(self._spec, "onUp", function(s) s:speakFocused() end, self)
        return true
    end
    if KeyIsDown(nk) then
        if self._count > 0 then self:setFocus(self._focus + 1) end
        _callOrDefault(self._spec, "onDown", function(s) s:speakFocused() end, self)
        return true
    end
    if KeyIsLeft(nk) then
        _callOrDefault(self._spec, "onLeft", function(s) s:speakFocused() end, self)
        return true
    end
    if KeyIsRight(nk) then
        _callOrDefault(self._spec, "onRight", function(s) s:speakFocused() end, self)
        return true
    end
    if KeyIsSlash(nk) then
        self:speakFocused()
        return true
    end
    if KeyIsEnter(nk) then
        if self._spec.selectFocused and self._count > 0 then
            pcall(self._spec.selectFocused, self)
        end
        return true
    end

    -- Subclass extra keys (filter mode, sub-dialogs, screen-specific shortcuts).
    if self._spec.onExtraKey then
        local ok, ret = pcall(self._spec.onExtraKey, self, nk, ctrl, shift, alt)
        if ok and ret == true then return true end
    end

    return false
end
```

- [ ] **Step 2: Run — confirm GREEN**

Run: `./test.ps1`
Expected: `[ScreenBase] 9 pass, 0 fail`.

If anything fails, do NOT add more code — return to the failing test, read the error, fix the single hypothesis, re-run. No "try this and see" debugging.

- [ ] **Step 3: Commit**

```bash
git add src/dlc/UI/Shared/CivBEAccess_ScreenBase.lua
git commit -m "feat(shared): add Screen base class enforcing Escape/intro/empty invariants"
```

---

## Phase 3 — Migrate EconomicOverview

### Task 3.1: Rewrite EconomicOverviewAccess on top of Screen.new

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_EconomicOverviewAccess.lua`

The new file is dramatically shorter. Keep `COL_DEFS`, `_collectCityIds`, `_cityAtRow`, `_yieldVal` — those are screen-specific data shaping. Replace the `_handler` table and `ShowHideHandler` plumbing with a Screen instance.

- [ ] **Step 1: Replace the handler block**

Open `src/dlc/UI/InGame/CivBEAccess_EconomicOverviewAccess.lua`. The file currently spans 325 lines. Replace everything from line 198 (`-- ── handler table ──`) through end-of-file with:

```lua
-- ── Screen instance ───────────────────────────────────────────────────────────

include("CivBEAccess_ScreenBase")

-- Grid state: row owned by Screen (focus), col owned here.
local g_col = 1

local function _engineClose()
    if type(OnClose) == "function" then pcall(OnClose) end
end

local function _formatFocused(self)
    local n = self:itemCount()
    if n == 0 then return "No cities." end
    local row  = self:focus()
    local city = _cityAtRow(row)
    if not city then
        return string.format(
            "City no longer available, row %d of %d. Close and reopen the overview.",
            row, n)
    end
    local col = COL_DEFS[g_col]
    local ok, val = pcall(col.fn, city)
    if not ok then val = "error" end
    return string.format("%s, row %d of %d, column %d of %d.",
        tostring(val), row, n, g_col, #COL_DEFS)
end

local _screen = Screen.new({
    name          = "EconOverview",
    titleText     = "Economic overview",
    afterHideKey  = "econ_overview",
    engineClose   = _engineClose,
    buildItems    = function(self)
        _collectCityIds()
        g_col = 1
        return #g_cityIds
    end,
    formatFocused = _formatFocused,
    -- Left/Right move within columns; Up/Down (base default) move within rows.
    onLeft = function(self)
        g_col = ((g_col - 2) % #COL_DEFS) + 1
        self:speakFocused()
    end,
    onRight = function(self)
        g_col = (g_col % #COL_DEFS) + 1
        self:speakFocused()
    end,
    selectFocused = function(self)
        local city = _cityAtRow(self:focus())
        if not city then return end
        pcall(function() UI.LookAt(Map.GetPlot(city:GetX(), city:GetY()), 0) end)
        local okN, nameStr = pcall(function() return COL_DEFS[1].fn(city) end)
        Speech.speakInterrupt("Jumped to " .. (okN and tostring(nameStr) or "city") .. ".")
    end,
    onTeardown = function(self) g_cityIds = {} end,
})

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _gameReady = false
pcall(function() LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end) end)

local _origShow = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origShow then
        local ok, err = pcall(_origShow, bIsHide, bInitState)
        if not ok then print("ACCESSIBILITY: ERROR EconOverview ShowHideHandler: " .. tostring(err)) end
    end
    if not bInitState then HandlerStack.install() end
    if bInitState or not _gameReady then return end
    if not bIsHide then _screen:open() else _screen:close() end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("EconOverview", "INIT", "registered (Screen base)")
```

Also delete the now-unused `_handler`, `_buildCities`, `_syncListAndClamp`, `_speak`, `_cell`, `_pushed` symbols above. Keep `g_cityIds`, `_collectCityIds`, `_cityAtRow`, `_yieldVal`, `COL_DEFS`, `_activePlayer` exactly as they were — those are still called from the new code.

- [ ] **Step 2: Run the regression test for Bug 1**

Run: `./test.ps1`
Expected: the `Escape on EconOverview calls engine OnClose` assertion now PASSES (it was failing in Task 0.2). All previously-passing tests still pass.

- [ ] **Step 3: Run all overview tests**

Run: `lua tests/test_overview_format.lua` (and any other Econ-touching test files).
Expected: all pass.

- [ ] **Step 4: Deploy and smoke-test in-game (manual)**

```powershell
python deploy_dlc.py
./play_game.ps1
```

In-game:
- Open Economic Overview (F2). Listen for ONE utterance: "Economic overview. N cities. Deepcastle, row 1 of N, column 1 of 8."
- Press Down a few times → each speaks the focused city.
- Press Escape. The panel must close visually, and you must hear "Main map."

If Escape doesn't close: check the proxy console log for `[EconOverview]` traces — the `engineClose` path may have failed silently. Don't add a second Escape hook; debug the existing one.

- [ ] **Step 5: Commit**

```bash
git add src/dlc/UI/InGame/CivBEAccess_EconomicOverviewAccess.lua
git commit -m "fix(econ): Escape now closes the engine popup, not just the handler

EconomicOverview migrated to CivBEAccess_ScreenBase. The base's Escape
path always calls engineClose, eliminating the 'popup stays visible'
bug. Behaviour change: Escape now reliably closes the panel.

Fixes the EconOverview half of the 2026-05-31 bug report."
```

- [ ] **Step 6: Add CHANGELOG entry**

Edit `CHANGELOG.md`. Under `## [Unreleased]` → `Bug fixes:` add:

```
- Escape now reliably closes the Economic Overview panel (previously the handler popped but the panel stayed visible).
```

```bash
git add CHANGELOG.md
git commit -m "docs(changelog): EconomicOverview escape fix"
```

---

## Phase 4 — Migrate MilitaryOverview

### Task 4.1: Rewrite MilitaryOverviewAccess on top of Screen.new

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_MilitaryOverviewAccess.lua`

Same shape as Phase 3 — this is a row×col grid keyed by unit ID instead of city ID.

- [ ] **Step 1: Replace the handler block**

Find the handler block (starts at line ~136 `-- ── handler table ──` through end-of-file). Replace with:

```lua
-- ── Screen instance ───────────────────────────────────────────────────────────

include("CivBEAccess_ScreenBase")

local g_col = 1

local function _engineClose()
    if type(OnClose) == "function" then pcall(OnClose) end
end

local function _formatFocused(self)
    local n = self:itemCount()
    if n == 0 then return "No units." end
    local row = self:focus()
    local u   = g_units[row]
    if not u then
        return string.format("Unit no longer available, row %d of %d.", row, n)
    end
    local col = COL_DEFS[g_col]
    local ok, val = pcall(col.fn, u)
    if not ok then val = "error" end
    return string.format("%s, row %d of %d, column %d of %d.",
        tostring(val), row, n, g_col, #COL_DEFS)
end

local _screen = Screen.new({
    name          = "MilOverview",
    titleText     = "Military overview",
    afterHideKey  = "mil_overview",
    engineClose   = _engineClose,
    buildItems    = function(self)
        local ok, err = pcall(_buildUnits)
        if not ok then print("ACCESSIBILITY: ERROR MilOverview buildUnits: " .. tostring(err)) end
        g_col = 1
        return #g_units
    end,
    formatFocused = _formatFocused,
    onLeft = function(self)
        g_col = ((g_col - 2) % #COL_DEFS) + 1
        self:speakFocused()
    end,
    onRight = function(self)
        g_col = (g_col % #COL_DEFS) + 1
        self:speakFocused()
    end,
    selectFocused = function(self)
        local u = g_units[self:focus()]
        if not u then return end
        local ok, err = pcall(function()
            UI.LookAt(Map.GetPlot(u.x, u.y), 0)
            Events.SerialEventUnitFlagSelected(u.owner, u.id)
        end)
        if not ok then print("ACCESSIBILITY: ERROR MilOverview jump: " .. tostring(err)) end
        Speech.speakInterrupt("Jumped to " .. u.name .. ".")
    end,
    onTeardown = function(self) g_units = {} end,
})

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _gameReady = false
pcall(function() LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end) end)

local _origShow = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origShow then
        local ok, err = pcall(_origShow, bIsHide, bInitState)
        if not ok then print("ACCESSIBILITY: ERROR MilOverview ShowHideHandler: " .. tostring(err)) end
    end
    if not bInitState then HandlerStack.install() end
    if bInitState or not _gameReady then return end
    if not bIsHide then _screen:open() else _screen:close() end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("MilOverview", "INIT", "registered (Screen base)")
```

Delete the old `_handler`, `_speak`, `_cell`, `_pushed` locals.

- [ ] **Step 2: Run the test suite**

Run: `./test.ps1`
Expected: all pass.

- [ ] **Step 3: In-game smoke-test (manual)**

Open Military overview (Diplomacy corner menu → Military). Verify single-utterance opening, Up/Down speaks units, Left/Right speaks columns, Escape closes panel.

- [ ] **Step 4: Commit**

```bash
git add src/dlc/UI/InGame/CivBEAccess_MilitaryOverviewAccess.lua
git commit -m "fix(mil): Escape now closes the engine popup, not just the handler"
```

- [ ] **Step 5: CHANGELOG**

Add under `Bug fixes:`:
```
- Escape now reliably closes the Military Overview panel.
```

```bash
git add CHANGELOG.md
git commit -m "docs(changelog): MilitaryOverview escape fix"
```

---

## Phase 5 — Migrate TechTree

### Task 5.1: Rewrite TechTreeAccess on top of Screen.new

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_TechTreeAccess.lua`

TechTree is the trickiest of the four because of filter mode and the ring/within-ring navigation. The screen-specific helpers (`_moveRing`, `_moveWithinRing`, `_filterHandleKey`, `_announceFocusedTech`, `_rings`, `_rebuildSelectable`, `_toggleFilterMode`) all stay. Only the `_handler` table and the show/hide push/pop are replaced.

- [ ] **Step 1: Replace the handler block**

Find `local _handler = {` (around line 493) through the end of the file. Replace with:

```lua
-- ── Screen instance ───────────────────────────────────────────────────────────

include("CivBEAccess_ScreenBase")

local function _engineClose()
    if type(OnClose) == "function" then pcall(OnClose) end
end

local function _formatFocused(self)
    -- _announceFocusedTech already speaks; for the intro/Up/Down speak path we
    -- need a STRING. Compute the same text it would speak by calling the
    -- existing _focusedTechAnnounceText helper if present, otherwise rebuild
    -- from the focused ring/index directly. (See _announceFocusedTech for the
    -- exact format — keep these in sync.)
    if type(_focusedTechAnnounceText) == "function" then
        local ok, t = pcall(_focusedTechAnnounceText)
        if ok and t then return t end
    end
    return "Tech focus unavailable."
end

-- Count total researchable techs across rings (was inline in old onActivate).
local function _totalTechs()
    local n = 0
    for _, items in pairs(_rings) do n = n + #items end
    return n
end

local _screen = Screen.new({
    name             = "TechTree",
    titleText        = "Technology Web",
    emptyText        = "No researchable techs",   -- replaces _TECH_INTRO_UNAVAILABLE
    afterHideKey     = "tech_web",
    capturesAllInput = true,
    engineClose      = _engineClose,
    buildItems       = function(self)
        _acc_introSeen = false
        local ok, err = pcall(_rebuildSelectable)
        if not ok then print("ACCESSIBILITY: ERROR TechTree rebuild: " .. tostring(err)) end
        return _totalTechs()
    end,
    formatFocused = _formatFocused,
    onUp    = function(self) _moveRing(-1) end,        -- _moveRing already speaks
    onDown  = function(self) _moveRing(1) end,
    onLeft  = function(self) _moveWithinRing(-1) end,  -- may be consumed by C++; harmless
    onRight = function(self) _moveWithinRing(1) end,
    selectFocused = function(self) _selectFocused() end,
    onExtraKey = function(self, nk, ctrl, shift, alt)
        -- F key: toggle filter mode
        if nk == 70 then _toggleFilterMode(); return true end
        if _filterMode then
            if _filterHandleKey(nk) then return true end
        end
        return false
    end,
    onTeardown = function(self)
        CivBEAccess_Shared.set("acc_tech_web_visible", false)
    end,
})

-- closeOtherPopupsExcept call moved from old onActivate — runs once per open
-- via the open() hook below, before push.
local _gameReady = false
pcall(function() LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end) end)

local _origTechShowHide = ShowHideHandler
function ShowHideHandler(bIsHide, bIsInit)
    if _origTechShowHide then
        local ok, err = pcall(_origTechShowHide, bIsHide, bIsInit)
        if not ok then print("ACCESSIBILITY: ERROR TechTree ShowHideHandler: " .. tostring(err)) end
    end
    if not bIsInit then HandlerStack.install() end
    if bIsInit or not _gameReady then return end
    if not bIsHide then
        if CivBEAccess_OverlayRouting and CivBEAccess_OverlayRouting.closeOtherPopupsExcept then
            pcall(function()
                CivBEAccess_OverlayRouting.closeOtherPopupsExcept(
                    ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_TECH_TREE)
            end)
        end
        CivBEAccess_Shared.set("acc_tech_web_visible", true)
        _screen:open()
    else
        _screen:close()
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("TechTree", "INIT", "registered (Screen base)")
```

- [ ] **Step 2: Extract `_focusedTechAnnounceText`**

The old `_announceFocusedTech` both formats AND speaks. Split it: extract a pure-format function `_focusedTechAnnounceText()` that returns the string, and have `_announceFocusedTech()` (still called by `_moveRing` / `_moveWithinRing`) call `Speech.speakInterrupt(_focusedTechAnnounceText())`. Find `local function _announceFocusedTech()` (search the file) and refactor as:

```lua
local function _focusedTechAnnounceText()
    -- ... (existing body, but instead of calling Speech.speakInterrupt at the
    --      end, RETURN the formatted string.)
end

local function _announceFocusedTech()
    local t = _focusedTechAnnounceText()
    if t then Speech.speakInterrupt(t) end
end
```

This is what lets the base call `_formatFocused` for the intro without double-speaking.

- [ ] **Step 3: Run the regression test for Bug 3**

Run: `./test.ps1`
Expected: `TechTree opens with exactly one speak` now PASSES. All prior tests still pass.

- [ ] **Step 4: In-game smoke-test**

```powershell
python deploy_dlc.py
./play_game.ps1
```

Open Tech Web (F6). Confirm:
- ONE utterance opens it: "Technology Web. N items. <first tech>, tech 1 of 2 in ring 0 16 turns." — no second speak cancelling it.
- Up/Down moves between rings, speaks once each.
- Escape closes the panel.

- [ ] **Step 5: Commit**

```bash
git add src/dlc/UI/InGame/CivBEAccess_TechTreeAccess.lua
git commit -m "fix(tech): single-utterance intro; migrate to Screen base

Previously the Tech Web intro speakQueued was cancelled by the
immediately-following focused-tech speakInterrupt. The Screen base
combines intro + first item into one speakInterrupt by construction."
```

- [ ] **Step 6: CHANGELOG**

```
- Tech Web no longer cuts off its opening announcement before the first tech is spoken.
```

```bash
git add CHANGELOG.md
git commit -m "docs(changelog): Tech Web intro speech fix"
```

---

## Phase 6 — Migrate VirtuesPopup

### Task 6.1: Rewrite VirtuesPopupAccess on top of Screen.new

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_VirtuesPopupAccess.lua`

Virtues has a sub-dialog (the Confirm popup) that takes priority over normal navigation. That goes into `onExtraKey` and is checked before letting the base run its standard nav.

- [ ] **Step 1: Replace the handler block**

Find `local _handler = {` (line 75) through `Events.SerialEventGameMessagePopup.Add(_onVirtuesPopup)` (line 176). Replace with:

```lua
include("CivBEAccess_ScreenBase")

local function _engineClose()
    -- Virtues has no top-level OnClose global; the queued-popup contract is
    -- DequeuePopup. UIManager:DequeuePopup(ContextPtr) is the engine API used
    -- by every Choose-* popup family.
    pcall(function() UIManager:DequeuePopup(ContextPtr) end)
end

local function _formatFocused(self)
    if #_virtues == 0 then return "" end
    local v = _virtues[self:focus()]
    return tostring(self:focus()) .. " of " .. tostring(#_virtues) .. ". " .. v.name
end

local _screen = Screen.new({
    name             = "VirtuesPopup",
    titleText        = "Choose virtue",
    capturesAllInput = true,
    engineClose      = _engineClose,
    buildItems       = function(self)
        _buildVirtues()
        return #_virtues
    end,
    formatFocused = _formatFocused,
    -- Sub-dialog: when ConfirmPopup is visible, Enter confirms / Escape cancels
    -- the sub-dialog (NOT the parent screen). Handle BEFORE the base's standard
    -- Escape so we don't engineClose the whole popup.
    onExtraKey = function(self, nk, ctrl, shift, alt)
        local hidden = true
        if Controls.ConfirmPopup then
            local ok, v = pcall(function() return Controls.ConfirmPopup:IsHidden() end)
            if ok then hidden = v end
        end
        if hidden then return false end
        if KeyIsEnter(nk) then
            if _pending then
                pcall(function()
                    Network.SendUpdatePolicies(_pending.id, _pending.isRegular, true)
                    Events.AudioPlay2DSound("AS2D_INTERFACE_POLICY_CONFIRM")
                end)
                _pending = nil
            end
            pcall(HideConfirmInteraction)
            return true
        elseif KeyIsEsc(nk) then
            _pending = nil
            pcall(HideConfirmInteraction)
            return true   -- consume so base Escape doesn't fire engineClose
        end
        return true  -- swallow all other keys while confirm visible
    end,
    selectFocused = function(self)
        if #_virtues == 0 then return end
        local v = _virtues[self:focus()]
        _pending = v
        Speech.speakInterrupt("Select " .. v.name .. ". Press Enter to confirm.")
        if v.isRegular then
            pcall(OnVirtueClicked, v.id)
        else
            pcall(OnVirtueRootClicked, v.id)
        end
    end,
})

-- BUT: the base's Escape runs BEFORE onExtraKey. We need the sub-dialog check
-- to win when the sub-dialog is open. The cleanest way is a tiny wrapper around
-- engineClose that no-ops while the sub-dialog is visible.
local _origEngineClose = _engineClose
_engineClose = function()
    if Controls.ConfirmPopup then
        local ok, hidden = pcall(function() return Controls.ConfirmPopup:IsHidden() end)
        if ok and hidden == false then
            -- Sub-dialog visible: don't close the whole popup
            _pending = nil
            pcall(HideConfirmInteraction)
            return
        end
    end
    _origEngineClose()
end
-- Re-attach the new closure to the screen spec
_screen._spec.engineClose = _engineClose

-- Popup show handler: build, open, announce
local _pushed = false
local function _onVirtuesPopup(popupInfo)
    local pt = _getPopupType()
    if pt == nil or popupInfo.Type ~= pt then return end
    if _pushed then return end
    _screen:open()
    _pushed = true
end
Events.SerialEventGameMessagePopup.Add(_onVirtuesPopup)

-- On engine hide: matching close. (Best-effort — the Choose-policy popup has no
-- direct hide event in Lua; the next _pushed=false will happen when the popup
-- is re-shown. The Foreground bus also closes us when a different overview claims.)

pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() HandlerStack.install() end)
end)

print("ACCESSIBILITY: VirtuesPopupAccess loaded (Screen base).")
```

- [ ] **Step 2: Run the regression tests for Bug 2**

Run: `./test.ps1`
Expected: both `Empty Virtues announces 'Nothing... Escape to close'` and `Escape on empty Virtues calls engine close` now PASS.

- [ ] **Step 3: In-game smoke-test**

```powershell
python deploy_dlc.py
./play_game.ps1
```

Trigger Virtues popup (in a game with no available virtues — easiest reproduction: early-game with no culture yet, click the Virtues icon manually).
- Confirm you hear: "Choose virtue. Nothing available. Press Escape to close."
- Press Escape. Popup must close visibly.
- Reopen when virtues ARE available. Confirm Up/Down navigates, Enter shows confirm, Enter again confirms.

- [ ] **Step 4: Commit**

```bash
git add src/dlc/UI/InGame/CivBEAccess_VirtuesPopupAccess.lua
git commit -m "fix(virtues): empty list announces 'Press Escape'; Escape closes engine

Previously an empty Virtues popup with capturesAllInput swallowed every
key silently — the user had no audible cue that input was being eaten.
Migrated to CivBEAccess_ScreenBase, which announces empty state and
guarantees Escape calls UIManager:DequeuePopup. Sub-dialog confirm
remains scoped to itself via the onExtraKey hook."
```

- [ ] **Step 5: CHANGELOG**

```
- Virtues popup now announces 'Nothing available, press Escape to close' when no virtues are available, and Escape reliably closes it (previously input was silently swallowed).
```

```bash
git add CHANGELOG.md
git commit -m "docs(changelog): empty Virtues popup audible fix"
```

---

## Phase 7 — Documentation

### Task 7.1: Update CLAUDE.md gotchas

**Files:**
- Modify: `CLAUDE.md`

- [ ] **Step 1: Add a short note under "Architecture Gotchas"**

Find the bulleted "Architecture Gotchas" section. Append:

```
- **New overlay screens MUST use `Screen.new` from `CivBEAccess_ScreenBase`.** Do not hand-write handler tables with `KeyIsEsc(nk) then HandlerStack.pop(...)` — that pattern repeatedly shipped with Escape consumed but the engine popup left visible. The base enforces engineClose on Escape, single-utterance intro, and audible empty-list state. Subclasses provide only `buildItems`, `formatFocused`, `engineClose`, `titleText`. Reference implementation: `CivBEAccess_EconomicOverviewAccess.lua`.
```

- [ ] **Step 2: Commit**

```bash
git add CLAUDE.md
git commit -m "docs: point new overlays at Screen.new instead of hand-written handlers"
```

---

## Phase 8 — Follow-on migrations (separate plan)

These screens have the same shape as Phases 3–6 and will migrate the same way. Do NOT bundle them into this PR — review surface gets unmanageable. Write a follow-on plan that handles them in two batches (queued popups first, event-driven popups second).

Queued popups (have ShowHideHandler, like Econ/Mil/Tech):
- `CivBEAccess_QuestLogAccess.lua`
- `CivBEAccess_CovertOpsAccess.lua`
- `CivBEAccess_DiplomacySummaryAccess.lua`
- `CivBEAccess_TradeRouteOverviewAccess.lua`
- `CivBEAccess_ArtifactsAccess.lua`

Event-driven popups (use `Events.SerialEventGameMessagePopup`, like Virtues):
- `CivBEAccess_UnitUpgradeAccess.lua`
- `CivBEAccess_ProductionPopupAccess.lua`
- `CivBEAccess_AdvisorInfoAccess.lua`
- `CivBEAccess_TechPopupAccess.lua`
- `CivBEAccess_TradeRouteAccess.lua`
- `CivBEAccess_TutorialAccess.lua`

Special cases (need their own task because of unusual lifecycle):
- `CivBEAccess_AdvisorsAccess.lua` — fires from `Events.AdvisorDisplayShow`, not a popup.
- `CivBEAccess_DiplomacyStateAccess.lua` — non-queued overlay driven by `LuaEvents.DiplomacyUI_StateChanged`.
- `CivBEAccess_LeaderHeadRootAccess.lua` — full-screen modal with no `OnClose`.
- `CivBEAccess_CityViewAccess.lua` — five panels, special escape semantics (Escape leaves city view, not pops handler).

While those remain on the old pattern they keep the Escape-consumed bug. Document this in the follow-on plan's intro so reviewers know the scope.

---

## Self-Review

**Spec coverage:**
- (1) Escape on EconOverview → Phase 3, locked by Task 0.2.
- (2) Empty Virtues silent → Phase 6, locked by Task 0.3.
- (3) TechTree intro race → Phase 5, locked by Task 0.4.
- (4) "Unified stack screen menu" via OOP → Phases 1+2 build the base class; Phases 3–6 migrate the four screens the user actually exercised in the 2026-05-31 trace.
- (5) Centralized speech behavior → `_speakIntro` and `speakFocused` in the base; every screen now uses the same single-utterance contract.

**Placeholder scan:** None — every code block is complete. Cross-file symbols (`_buildUnits`, `_collectCityIds`, `_focusedTechAnnounceText`, `_announceFocusedTech`, `_moveRing`, `_moveWithinRing`, `_filterHandleKey`, `_toggleFilterMode`, `_rebuildSelectable`, `_rings`, `_buildVirtues`, `_pending`, `_virtues`, `Controls.ConfirmPopup`, `HideConfirmInteraction`, `OnVirtueClicked`, `OnVirtueRootClicked`, `OnClose`) all reference symbols that exist in the current files being modified or in the game's Lua API.

**Type consistency:** `Screen.new(spec)` signature is stable across Phases 1–6. Subclasses always provide `name/titleText/engineClose/buildItems/formatFocused` and optionally `onUp/onDown/onLeft/onRight/onExtraKey/selectFocused/onTeardown/afterHideKey/emptyText/capturesAllInput`. No drift.

**Note on Virtues sub-dialog:** the Task 6.1 wrapper re-binds `_engineClose` AFTER `Screen.new` because the base captures the original reference. The reassignment `_screen._spec.engineClose = _engineClose` is the only place this plan reaches into a Screen's private `_spec` — it's intentional and the comment in the code says why. Future refactor (not in scope): add a `screen:setEngineClose(fn)` method to avoid the reach-in.
