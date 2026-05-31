# CivBE-Access Definitive Single-Pass Bug Fix — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Fix all known accessibility regressions in a single definitive pass, enabling a blind player to complete a full turn end-to-end (landing site → city founding → production → research → end turn) with correct speech and keyboard navigation in every screen.

**Architecture:** CivBE runs each popup/panel in its own isolated Lua state. Key events are routed by the C++ engine to whichever context is "active" (UIManager queued popup). Overlays that ARE queued popups (EconOverview, MilOverview, TechTree, TradeRoute, QuestLog) receive key events in their own context and HandlerStack works there. Overlays that are NOT queued popups (DiplomacyState_Actions) do NOT receive key events — they need a LuaEvent bridge from WorldView. Speech must distinguish user-triggered navigation (speakInterrupt) from passive state-change events (speakQueued) to prevent the screen reader from skipping announcements.

**Tech Stack:** HavokScript Lua 5.1. HandlerStack (per-context LIFO input stack). CivBEAccess_Speech (Speech.speakInterrupt / Speech.speakQueued). LuaEvents (cross-context C++ bus). UIManager:GetShift/Control/Alt for modifiers. VK_UP=84, VK_DOWN=86, VK_RETURN=102, VK_ESCAPE=108.

---

## Root Causes Identified (Do Not Skip This Section)

Before implementing any fix, understand what is broken and why:

| Bug | Root Cause | File(s) |
|-----|-----------|---------|
| Diplomatic arrows broken | `DiplomacyState_Actions.lua` has no `InputHandler` and is never queued via `UIManager:QueuePopup`. Key events never reach its Lua context. Our `HandlerStack.install()` there is dead code. | `CivBEAccess_DiplomacyStateAccess.lua` |
| TechTree/TradeRoute arrows uncertain | Both ARE queued popups with InputHandler. Should work. Diagnostics needed to pinpoint actual failure point. | `CivBEAccess_TechTreeAccess.lua`, `CivBEAccess_TradeRouteOverviewAccess.lua` |
| Overlays announce during game load | `ShowHideHandler` fires with `bIsInit=false` during initialization phases for ALL overlay contexts (not just when the user opens them). The `if bIsInit then return end` guard misses some init-time fires. | All `*Access.lua` ShowHideHandler wrappers |
| WorldView scanner/cursor keys broken | `_modalCount > 0` gate in `WorldViewBaseline.handleKey` suppresses ALL WorldView key handling when any overlay is open. If `_modalCount` gets stuck > 0 (LuaEvents not crossing contexts, or modal closed without firing onDeactivate), keys are permanently swallowed. | `CivBEAccess_WorldViewAccess.lua` |
| Speech "skipping" | `Speech.speakInterrupt` used everywhere — screen reader interrupts each announcement with the next one immediately. State-change events should use `speakQueued`; only direct user navigation responses should use `speakInterrupt`. | All `*Access.lua` speech calls |
| Double diplomatic announcement | `_onStateChanged` (LuaEvent subscriber) fires when popup opens AND `_announceCurrentState()` fires via SetUpdate in `onActivate`. Two announcements for one open. | `CivBEAccess_DiplomacyStateAccess.lua` |
| Tab/unit action menu broken | Tab key handling in WorldView may not be triggering action menu correctly, or unit must be selected first. | `CivBEAccess_WorldViewAccess.lua`, `CivBEAccess_UnitActions.lua` |

---

## Task 1: Add Diagnostic Trace to Pinpoint TechTree and TradeRoute Failures

**Why first:** Before we can fix TechTree and TradeRoute, we need to know WHERE the breakdown is: (a) does ShowHideHandler fire? (b) does it push the handler? (c) does _dispatch fire when keys are pressed? (d) does handleKey fire?

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_TechTreeAccess.lua`
- Modify: `src/dlc/UI/InGame/CivBEAccess_TradeRouteOverviewAccess.lua`

- [ ] **Step 1: Add diagnostic prints to TechTreeAccess ShowHideHandler and handleKey**

In `CivBEAccess_TechTreeAccess.lua`, find the `ShowHideHandler` function (near the bottom) and add diagnostic prints:

```lua
local _pushed           = false
local _origTechShowHide = ShowHideHandler
function ShowHideHandler(bIsHide, bIsInit)
    print("ACCESSIBILITY: DIAG TechTree SHH bIsHide=" .. tostring(bIsHide) .. " bIsInit=" .. tostring(bIsInit) .. " _pushed=" .. tostring(_pushed))
    if _origTechShowHide then
        local ok, err = pcall(_origTechShowHide, bIsHide, bIsInit)
        if not ok then
            print("ACCESSIBILITY: ERROR TechTree ShowHideHandler: " .. tostring(err))
        end
    end
    if bIsInit then return end
    if not bIsHide then
        if not _pushed then HandlerStack.push(_handler); _pushed = true end
        print("ACCESSIBILITY: DIAG TechTree pushed=" .. tostring(_pushed))
    else
        if _pushed then HandlerStack.pop("TechTree"); _pushed = false end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
```

Also add at the top of `_handler.handleKey`:
```lua
handleKey = function(self, nk, ctrl, shift, alt)
    print("ACCESSIBILITY: DIAG TechTree handleKey nk=" .. tostring(nk))
    TRACE_KEY("TechTree", nk)
    -- ... existing code ...
```

Also modify `HandlerStack._dispatch` to add tracing for TechTree context. Actually, instead add this to `HandlerStack.install()` call site — add a diagnostic print right before it:

In TechTreeAccess.lua, line 30 (where HandlerStack.install() is called):
```lua
HandlerStack.install()
print("ACCESSIBILITY: DIAG TechTree HandlerStack.install() done, InputHandler set to _dispatch")
```

- [ ] **Step 2: Add same diagnostics to TradeRouteOverviewAccess ShowHideHandler**

In `CivBEAccess_TradeRouteOverviewAccess.lua`, add diagnostic prints to ShowHideHandler:
```lua
function ShowHideHandler(bIsHide, bInitState)
    print("ACCESSIBILITY: DIAG TradeRoute SHH bIsHide=" .. tostring(bIsHide) .. " bIsInit=" .. tostring(bInitState))
    if _origSHH then pcall(_origSHH, bIsHide, bInitState) end
    if bInitState then return end
    if not bIsHide then
        if not _pushed then HandlerStack.push(_handler); _pushed = true end
        print("ACCESSIBILITY: DIAG TradeRoute handler pushed=" .. tostring(_pushed))
    else
        if _pushed then HandlerStack.pop("TradeRouteOverview"); _pushed = false end
    end
end
```

And at top of `_handler.handleKey`:
```lua
handleKey = function(self, nk, ctrl, shift, alt)
    print("ACCESSIBILITY: DIAG TradeRoute handleKey nk=" .. tostring(nk))
    -- ... existing code ...
```

- [ ] **Step 3: Deploy and run one game session**

```
python deploy_dlc.py
.\play_game.ps1
```

Open TechTree (F6) and press Up arrow. Open Trade Route Overview (F10) and press Up arrow. Check `CivBEAccess_debug\proxy_console.log` for the DIAG lines.

**Expected outcomes and what they mean:**

- **"DIAG TechTree SHH bIsHide=false bIsInit=false" NOT seen when F6 pressed** → ShowHideHandler not firing → our SHH registration failed → bug in `ContextPtr:SetShowHideHandler` call
- **"DIAG TechTree SHH" seen but "pushed=false"** → `_pushed` guard bug, or handler was already pushed and deactivated
- **"DIAG TechTree HandlerStack.install() done"** seen but **"DIAG TechTree handleKey"** NOT seen when arrow pressed → `_dispatch` is not receiving key events → input routing issue (popup not queued, or `_dispatch` overwritten after our install)
- **"DIAG TechTree handleKey nk=84"** (VK_UP) seen but tech still not announced → bug inside `handleKey` logic

Record the diagnostic output. It tells us exactly where to fix. Proceed to Task 2 based on findings.

- [ ] **Step 4: Remove diagnostic prints**

After identifying the issue, remove all `print("ACCESSIBILITY: DIAG ...")` lines before continuing. Diagnostics must not ship.

---

## Task 2: Fix Diplomatic Key Routing (LuaEvent Bridge)

**Why:** `DiplomacyState_Actions.lua` has no `InputHandler` and is never queued as a UIManager popup. Key events never reach its Lua context. We must implement a LuaEvent bridge: WorldView forwards navigation keys to diplomatic overlays via `LuaEvents.CivBEAccess_NavKey`.

**Architecture of the fix:**
1. WorldView's `_baselineHandler` monitors `_activeModal` (string name of current modal, or nil)
2. When `_activeModal` is set and a navigation key arrives, WorldView fires `LuaEvents.CivBEAccess_NavKey("up")` / `("down")` / `("enter")` / `("escape")` / `("slash")`
3. `DiplomacyState_Actions.lua`'s accessibility layer subscribes to `CivBEAccess_NavKey` and handles navigation when visible
4. Each overlay with its own working HandlerStack (EconOverview, MilOverview, TechTree, TradeRoute, QuestLog) does NOT subscribe to `CivBEAccess_NavKey` — they continue using HandlerStack directly
5. Overlays that need the LuaEvent bridge signal WorldView via `LuaEvents.CivBEAccess_ModalActive(name_or_nil)` instead of the old `CivBEAccess_ModalOpen(bool)`

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_WorldViewAccess.lua`
- Modify: `src/dlc/UI/InGame/CivBEAccess_DiplomacyStateAccess.lua`
- (For future non-queued overlays, the same pattern applies)

- [ ] **Step 1: Replace `_modalCount` with `_activeModal` in WorldViewAccess**

In `CivBEAccess_WorldViewAccess.lua`, find the `_modalCount` block (around line 187-203):

```lua
-- REMOVE THIS ENTIRE BLOCK:
local _modalCount = 0
pcall(function()
    LuaEvents.CivBEAccess_ModalOpen.Add(function(isOpen)
        if isOpen then
            _modalCount = _modalCount + 1
        else
            _modalCount = math.max(0, _modalCount - 1)
        end
        TRACE("WorldView", "MODAL", "count=%d open=%s", _modalCount, tostring(isOpen))
    end)
end)
```

Replace with:

```lua
-- Track which (non-queued) modal overlay is currently active and needs key bridging.
-- Only overlays that cannot receive key events in their own context should signal here.
-- Queued popups (EconOverview, MilOverview, TechTree, TradeRoute, QuestLog) do NOT signal.
local _activeModal = nil   -- string name when a non-queued modal is open, nil otherwise
pcall(function()
    LuaEvents.CivBEAccess_ModalActive.Add(function(name)
        _activeModal = (name ~= "" and name ~= nil) and name or nil
        TRACE("WorldView", "MODAL_ACTIVE", "name=%s", tostring(_activeModal))
    end)
end)
```

- [ ] **Step 2: Replace `_modalCount` gate in `_baselineHandler.handleKey` with LuaEvent forwarding**

In `_baselineHandler.handleKey`, find and REMOVE the old gate block (lines ~283-297):
```lua
-- REMOVE THIS ENTIRE BLOCK:
if _modalCount > 0 then
    local _wpArrow2 = tonumber(nk) or -1
    if _wpArrow2 == 37 or _wpArrow2 == 38 or ...
        return false
    end
    return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
end
```

Replace with:

```lua
-- LuaEvent bridge: forward navigation keys to non-queued modal overlays.
-- Non-queued overlays (like DiplomacyState_Actions) never receive key events in
-- their own Lua context, so WorldView receives them and forwards via LuaEvents.
if _activeModal then
    local forwarded = false
    local function _fire(keyName)
        forwarded = true
        pcall(function() LuaEvents.CivBEAccess_NavKey(keyName) end)
    end

    if KeyIsUp(nk)    then _fire("up")
    elseif KeyIsDown(nk)  then _fire("down")
    elseif KeyIsLeft(nk)  then _fire("left")
    elseif KeyIsRight(nk) then _fire("right")
    elseif KeyIsEnter(nk) then _fire("enter")
    elseif KeyIsSlash(nk) then _fire("slash")
    elseif nk == VK_TAB   then _fire("tab")
    elseif KeyIsEsc(nk)   then
        -- Escape: pass through to engine so C++ can close the panel
        return false
    end

    if forwarded then
        TRACE("WorldView", "NAV_FORWARD", "key=%s modal=%s", tostring(nk), tostring(_activeModal))
        return true  -- consumed; modal overlay handles it
    end
    -- Unrecognized key: pass through to vanilla InGame handler
    if _origInput then return _origInput(KeyEvents.KeyDown, nk, 0) end
    return true  -- swallow so it doesn't reach WorldView worldmap controls
end
```

- [ ] **Step 3: Update DiplomacyStateAccess to signal WorldView and subscribe to NavKey**

In `CivBEAccess_DiplomacyStateAccess.lua`, update `onActivate` and `onDeactivate`:

```lua
onActivate = function(self)
    pcall(function() LuaEvents.CivBEAccess_ModalOpen(true) end)
    -- Signal WorldView to forward nav keys to us
    pcall(function() LuaEvents.CivBEAccess_ModalActive("DiplomacyState") end)
    _visible = true
    -- ... rest of existing onActivate code ...
end,

onDeactivate = function(self)
    pcall(function() LuaEvents.CivBEAccess_ModalOpen(false) end)
    -- Tell WorldView we're done; stop key forwarding
    pcall(function() LuaEvents.CivBEAccess_ModalActive("") end)
    _visible = false
    -- ... rest of existing onDeactivate code ...
end,
```

Then ADD a `LuaEvents.CivBEAccess_NavKey` subscriber (after the existing `LuaEvents.DiplomacyUI_StateChanged.Add(...)` block):

```lua
-- Subscribe to nav keys forwarded from WorldView (because DiplomacyState_Actions
-- has no InputHandler and is not queued as a UIManager popup — key events go to
-- WorldView's InGame context instead).
pcall(function()
    LuaEvents.CivBEAccess_NavKey.Add(function(keyName)
        if not _visible then return end  -- guard: only handle when our panel is active

        if keyName == "up" then
            if #_actions > 0 then
                _focus = _focus > 1 and (_focus - 1) or #_actions
                _speakFocused()
            end
        elseif keyName == "down" then
            if #_actions > 0 then
                _focus = _focus < #_actions and (_focus + 1) or 1
                _speakFocused()
            end
        elseif keyName == "enter" then
            _activateFocused()
        elseif keyName == "slash" then
            _announceCurrentState()
        end
        -- "escape" is NOT handled here: we return false in WorldView so C++ handles it
    end)
end)
```

Also REMOVE the `capturesAllInput = false` `handleKey` handler's arrow/enter/slash logic (since it's now handled via LuaEvent). The HandlerStack handler in DiplomacyStateAccess can now be simplified — it only needs Slash and the LuaEvent handles the rest. Or remove `handleKey` entirely since LuaEvents now cover all navigation.

Actually, keep `handleKey` empty but present (returning false) so the HandlerStack works for onActivate/onDeactivate lifecycle. Just remove the key navigation logic from it.

- [ ] **Step 4: Update remaining overlays to use the correct modal signal**

For overlays that ARE queued popups (QuestLog, TechTree, TradeRoute, EconOverview, MilOverview), keep their existing `LuaEvents.CivBEAccess_ModalOpen(true/false)` calls. They should NOT call `LuaEvents.CivBEAccess_ModalActive` because they handle their own keys.

In WorldViewAccess, keep `LuaEvents.CivBEAccess_ModalOpen` subscriber for general modal awareness (for future use), but the `_activeModal` bridge is only used for DiplomacyState (and any other non-queued overlays identified in Task 1 diagnostics).

- [ ] **Step 5: Deploy and verify diagnostic**

```
python deploy_dlc.py
.\play_game.ps1
```

Open the diplomatic screen and press Up/Down. Listen for action navigation speech. Check proxy log for `MODAL_ACTIVE` and `NAV_FORWARD` trace lines. Verify no "Élodie. Actions." double announcement.

- [ ] **Step 6: Run tests**

```
lua tests/run.lua
```

Expected: 61 passed (same as baseline). 0 regressions.

---

## Task 3: Fix Overlay Auto-Announce During Game Load

**Why:** ShowHideHandler fires during game initialization with `bIsInit=false`, causing all overlay contexts to push their handlers and announce ("Military overview. No units." etc.) before the user has opened anything.

**Root cause:** CivBE fires `ShowHideHandler(false, false)` on some overlay contexts during initialization (not just `ShowHideHandler(true, true)` for init). The pattern: context is shown briefly during load, so `bIsHide=false, bIsInit=false` fires and our handler pushes and announces.

**Fix:** Gate handler pushes behind a game-ready flag. Use `CivBEAccess_Shared.get("acc_game_ready")` — which is set by `CivBEAccess_InGame_Boot.lua` when `Events.LoadScreenClose` fires. Before that, ShowHideHandler may fire but we ignore the push.

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_InGame_Boot.lua` (set game-ready flag)
- Modify: All `*Access.lua` ShowHideHandler wrappers (add game-ready guard)

- [ ] **Step 1: Set game-ready flag in InGame Boot**

In `CivBEAccess_InGame_Boot.lua`, find the `Events.LoadScreenClose.Add(...)` handler and add the flag:

```lua
Events.LoadScreenClose.Add(function()
    CivBEAccess_Shared.set("acc_game_ready", true)
    TRACE("InGameBoot", "GAME_READY", "LoadScreenClose fired")
    -- ... existing announcement code ...
end)
```

- [ ] **Step 2: Add game-ready guard to ALL overlay ShowHideHandler wrappers**

For every `*Access.lua` file that wraps ShowHideHandler, add the guard BEFORE the push:

Pattern to add in each file's ShowHideHandler wrapper — add after `if bIsInit then return end`:

```lua
-- Game-ready guard: reject fires during initialization (before LoadScreenClose).
-- CivBE sometimes fires ShowHideHandler(false, false) during asset loading.
if not CivBEAccess_Shared.get("acc_game_ready") then return end
```

Files to update:
- `CivBEAccess_MilitaryOverviewAccess.lua`
- `CivBEAccess_EconomicOverviewAccess.lua`
- `CivBEAccess_TechTreeAccess.lua`
- `CivBEAccess_QuestLogAccess.lua`
- `CivBEAccess_TradeRouteOverviewAccess.lua`
- `CivBEAccess_DiplomacyStateAccess.lua`
- `CivBEAccess_DiplomacySummaryAccess.lua`
- `CivBEAccess_CovertOpsAccess.lua`
- `CivBEAccess_VirtuesPopupAccess.lua` (if exists)
- `CivBEAccess_ProductionPopupAccess.lua` (if exists)
- Any other `*Access.lua` with a ShowHideHandler wrapper

The pattern for each file:
```lua
function ShowHideHandler(bIsHide, bIsInit)
    if _origSHH then pcall(_origSHH, bIsHide, bIsInit) end
    if bIsInit then return end
    -- NEW: Ignore ShowHideHandler fires before game is ready (init-time noise).
    if not CivBEAccess_Shared.get("acc_game_ready") then return end
    -- ... existing push/pop logic ...
end
```

- [ ] **Step 3: Deploy and verify no auto-announce during load**

```
python deploy_dlc.py
.\play_game.ps1
```

Watch proxy log during game load. You should NOT see "Military overview. No units." or "Economic overview. No cities." during load. You SHOULD still see these when you manually press F3 and F2 respectively.

- [ ] **Step 4: Run tests**

```
lua tests/run.lua
```

Expected: 61 passed, 0 regressions.

---

## Task 4: Fix Speech Discipline (Queue vs. Interrupt)

**Why:** Multiple `Speech.speakInterrupt` calls fired in rapid succession cause the screen reader to interrupt each announcement with the next one, creating the "skipping" experience the user describes. The fix is to use `Speech.speakQueued` for event-driven/state-change announcements and `Speech.speakInterrupt` ONLY for direct user navigation responses.

**Rule (must be applied consistently):**
- `Speech.speakInterrupt(text)` → **Only** when the user explicitly pressed a key to navigate. The user expects this announcement immediately, interrupting any prior speech.
- `Speech.speakQueued(text)` → When the game generates an event (overlay opens, state changes, game event fires). The user may be listening to something else; don't interrupt.

**Files to audit and fix:**
- `CivBEAccess_DiplomacyStateAccess.lua`
- `CivBEAccess_TechTreeAccess.lua`
- `CivBEAccess_TradeRouteOverviewAccess.lua`
- `CivBEAccess_QuestLogAccess.lua`
- `CivBEAccess_EconomicOverviewAccess.lua`
- `CivBEAccess_MilitaryOverviewAccess.lua`
- `CivBEAccess_WorldViewAccess.lua`
- `CivBEAccess_GameEvents.lua`
- Any other file using Speech

- [ ] **Step 1: Audit DiplomacyStateAccess speech calls**

Read `CivBEAccess_DiplomacyStateAccess.lua` and apply:
- `_announceCurrentState()` → called from `onActivate` (SetUpdate timer) → STATE CHANGE → change to `Speech.speakQueued`
- `_onStateChanged()` → LuaEvent subscriber, state change → `Speech.speakQueued`
- `_speakFocused()` → called from Up/Down key handlers (user-triggered) → `Speech.speakInterrupt` ✓ keep
- `_activateFocused()` failure message → user-triggered → `Speech.speakInterrupt` ✓ keep
- "No actions available." → called from Up/Down → user-triggered → `Speech.speakInterrupt` ✓ keep

In `_announceCurrentState()`:
```lua
-- Change: speakInterrupt → speakQueued (this is a state-change announcement, not user-nav)
Speech.speakQueued(msg)
```

In `_onStateChanged()`:
```lua
-- Change: speakInterrupt → speakQueued (this is a LuaEvent state-change announcement)
Speech.speakQueued(msg)
```

- [ ] **Step 2: Audit TechTreeAccess speech calls**

In `CivBEAccess_TechTreeAccess.lua`:
- `_announceFocusedTech()` → called from Up/Down/Enter handlers (user-triggered) → `Speech.speakInterrupt` ✓ keep
- Intro announcement in `onActivate` → overlay open event → change to `Speech.speakQueued`
- "No research options." / "Ring unavailable." / "Empty ring." → from user nav → `Speech.speakInterrupt` ✓ keep
- "Filter mode on/off" → user-triggered (F key) → `Speech.speakInterrupt` ✓ keep

In `onActivate`:
```lua
-- Change from speakQueued (already correct for intro) to speakQueued for consistency
-- The intro is: Speech.speakQueued(_TECH_INTRO_UNAVAILABLE) or Speech.speakQueued(...)
-- This is already correct if using speakQueued. Verify it's not speakInterrupt.
```

After the intro, `_announceFocusedTech()` is called → this is `Speech.speakInterrupt` (triggered by onActivate, but it's the initial focus announcement = first user-facing item). This is acceptable as speakInterrupt after the speakQueued intro.

Actually: the intro should be `speakQueued`, and the first focused tech should also be `speakQueued` so they don't compete. Change `_announceFocusedTech()` calls inside `onActivate` to use a local version that calls `speakQueued` instead.

```lua
-- In onActivate, announce intro and first focused tech as queued:
Speech.speakQueued(string.format(_TECH_INTRO_FMT, totalTechs))
-- Then announce focused tech as also queued (will play after intro):
local item = _getCurrentTech()
if item then
    Speech.speakQueued(item.name)
end
```

- [ ] **Step 3: Audit QuestLogAccess speech calls**

In `CivBEAccess_QuestLogAccess.lua`:
- `_speakFocus()` → called from Up/Down → user-triggered → `speakInterrupt` ✓
- `_speakTab()` → called from Tab key AND from `onActivate` → split behavior:
  - From Tab key (user-triggered): `speakInterrupt` ✓
  - From `onActivate`: change to `speakQueued`
  
In `onActivate`:
```lua
onActivate = function(self)
    -- ... existing code ...
    _focus     = 1
    _filterIdx = 1
    -- Change: _speakTab() calls speakInterrupt internally; refactor to use queued here
    local tab = _currentTab()
    local quests = _getVisibleQuests()
    local n = #quests
    local suffix = n == 1 and " quest." or " quests."
    Speech.speakQueued(tab.label .. ". " .. tostring(n) .. suffix)
    if #quests > 0 then
        Speech.speakQueued(_questLabel(quests[1]))
    end
end,
```

- [ ] **Step 4: Audit EconOverview and MilOverview speech calls**

In `CivBEAccess_EconomicOverviewAccess.lua`:
- `_speak()` → called from Up/Down/Left/Right/Enter → user-triggered → `speakInterrupt` ✓
- `onActivate` intro → overlay open → change to `speakQueued`

In `onActivate`:
```lua
-- Change both speakQueued calls (already correct if they're speakQueued):
-- "Economic overview. N cities." → speakQueued ✓ (verify)
-- _speak() call → this is the first cell; change from speakInterrupt to speakQueued
```

Check EconOverview's `_speak()` function: it calls `Speech.speakInterrupt(_cell())`. This is correct for user-triggered navigation. But in `onActivate`, the initial `_speak()` call should be `Speech.speakQueued(_cell())`.

Fix: In `onActivate`, change the initial `_speak()` call to:
```lua
Speech.speakQueued(_cell())
```

Same for MilOverview.

- [ ] **Step 5: Audit WorldViewAccess speech calls**

In `CivBEAccess_WorldViewAccess.lua`:
- Unit/plot announcements triggered by user key press → `speakInterrupt` ✓
- Game event announcements (city founded, turn ended) → check if these are `speakQueued`
- Any announcement in `onActivate` or event handlers → change to `speakQueued`

Find all `Speech.speak*` calls and verify they use the right variant.

- [ ] **Step 6: Audit CivBEAccess_GameEvents.lua**

In `CivBEAccess_GameEvents.lua`:
- All event-driven announcements (unit moves, combat, diplomacy messages) → `speakQueued`
- None of these are user-triggered, so none should be `speakInterrupt`

Scan for any `speakInterrupt` calls and change to `speakQueued` unless there's a specific reason they must interrupt.

- [ ] **Step 7: Deploy and verify no speech skipping**

```
python deploy_dlc.py
.\play_game.ps1
```

Navigate EconOverview with Up/Down and Left/Right. Speech should announce each cell without skipping. Open TechTree, navigate with Up/Down. Each announcement should be complete before the next.

---

## Task 5: Fix Double Announcement in DiplomacyState

**Why:** When the diplomatic screen opens, two announcements fire: (1) `_onStateChanged` via `LuaEvents.DiplomacyUI_StateChanged` fires immediately, and (2) `_announceCurrentState()` fires via the `SetUpdate` timer in `onActivate` after 80ms. The user hears "Élodie. Actions." twice.

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_DiplomacyStateAccess.lua`

- [ ] **Step 1: Gate `_onStateChanged` to skip announcement when we're in the onActivate window**

Add a flag `_suppressStateChange` that is true during the onActivate period:

```lua
local _suppressStateChange = false  -- set true during onActivate to prevent double announce
```

In `onActivate`:
```lua
onActivate = function(self)
    -- ... existing code ...
    _suppressStateChange = true  -- suppress _onStateChanged during our announce window
    local _waited = 0
    ContextPtr:SetUpdate(function(dt)
        _waited = _waited + dt
        if _waited >= 0.08 then
            ContextPtr:ClearUpdate()
            _suppressStateChange = false  -- re-enable state change announcements
            _announceCurrentState()
        end
    end)
end,
```

In `_onStateChanged`:
```lua
local function _onStateChanged(state, selectedPlayer)
    if _suppressStateChange then
        TRACE("DiplomacyState", "STATE_SUPPRESSED", "suppress=true")
        return  -- skip: onActivate will announce after settle time
    end
    -- ... existing announcement code ...
end
```

- [ ] **Step 2: Also check DiplomacySummaryAccess for double announcement**

Check `CivBEAccess_DiplomacySummaryAccess.lua` for similar double-fire patterns. If present, apply the same suppression flag pattern.

- [ ] **Step 3: Deploy and verify single announcement**

```
python deploy_dlc.py
.\play_game.ps1
```

Open the diplomatic screen. "Élodie. Actions." (or similar) should play exactly once, not twice.

---

## Task 6: Fix and Verify TechTree and TradeRoute Keyboard Navigation

**Context:** Based on diagnostic output from Task 1, implement the specific fix. This task covers the most likely scenarios.

**Most likely fix (if diagnostics show `_dispatch` is not receiving key events):**

This would confirm that even though TechTree/TradeRoute are queued popups, some other mechanism is resetting the InputHandler after our `HandlerStack.install()`. The fix: re-call `HandlerStack.install()` in ShowHideHandler AFTER calling `_origSHH()`.

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_TechTreeAccess.lua`
- Modify: `src/dlc/UI/InGame/CivBEAccess_TradeRouteOverviewAccess.lua`

- [ ] **Step 1: Re-install HandlerStack after calling original ShowHideHandler**

In `CivBEAccess_TechTreeAccess.lua` ShowHideHandler wrapper, add HandlerStack.install() after calling original:

```lua
function ShowHideHandler(bIsHide, bIsInit)
    if _origTechShowHide then
        local ok, err = pcall(_origTechShowHide, bIsHide, bIsInit)
        if not ok then
            print("ACCESSIBILITY: ERROR TechTree ShowHideHandler: " .. tostring(err))
        end
    end
    -- Re-install _dispatch as InputHandler after calling original SHH,
    -- in case the original SHH (or Firaxis code it calls) re-registered InputHandler.
    -- This is idempotent; safe to call every time.
    if not bIsInit then
        HandlerStack.install()
    end
    if bIsInit then return end
    if not CivBEAccess_Shared.get("acc_game_ready") then return end
    if not bIsHide then
        if not _pushed then HandlerStack.push(_handler); _pushed = true end
    else
        if _pushed then HandlerStack.pop("TechTree"); _pushed = false end
    end
end
```

Apply the same pattern to `CivBEAccess_TradeRouteOverviewAccess.lua`.

- [ ] **Step 2: Fix `_arrowLeftLike` and `_arrowRightLike` in TechTreeAccess**

Currently these always return `false`. If Left/Right arrow navigation within a ring is desired, implement it. If Left/Right is intentionally disabled (C++ consumes them), add a comment confirming this. The current code:

```lua
local function _arrowLeftLike(wp)
    -- Left arrow is C++ consumed in tech web.
    return false
end

local function _arrowRightLike(wp)
    -- Right arrow is C++ consumed in tech web.
    return false
end
```

This is intentional (C++ engine steals Left/Right in TechTree). Leave as-is but verify the comment is accurate by checking proxy log when user presses Left in TechTree. If C++ handles it without accessibility speech, this is expected behavior.

- [ ] **Step 3: Add `passthroughKeys` for VK_RETURN=102 in TechTree**

TechTree.lua's own InputHandler closes the popup when Enter (VK 102) is pressed. Our handler has:
```lua
passthroughKeys = { [27] = true, [108] = true },
```

This passes through Escape (108) and legacy Escape (27). BUT it does NOT pass through Enter (102). Our `handleKey` intercepts Enter and calls `_selectFocused()` which is correct — we WANT to intercept Enter to research the tech. TechTree's own handler closes the popup on Enter, but we call `OnClickTech` which handles research AND may close the popup. Verify this works end-to-end: pressing Enter should research the focused tech.

If Enter is consumed by our handler but the tech is NOT researched (because TechTree's Enter handler isn't called), add Enter (102) to passthrough after verifying the correct behavior.

- [ ] **Step 4: Deploy and test TechTree navigation**

```
python deploy_dlc.py
.\play_game.ps1
```

Open TechTree (F6). Press Up/Down. Expected: tech name + ring position announced. Press Enter on a researchable tech. Expected: tech researched, popup closes. Press Escape. Expected: popup closes.

---

## Task 7: Fix Tab Key / Unit Action Menu

**Why:** The user cannot open the unit action menu via Tab when a unit (e.g., Explorer) is focused. This is required for giving commands to units.

**Files:**
- Read: `src/dlc/UI/InGame/CivBEAccess_WorldViewAccess.lua` (Tab handling)
- Read: `src/dlc/UI/InGame/CivBEAccess_UnitActions.lua` (action menu open function)

- [ ] **Step 1: Verify the Tab key handling code in WorldViewAccess**

Search for Tab key handling in `CivBEAccess_WorldViewAccess.lua`:

```bash
grep -n "VK_TAB\|TAB\|Tab\|9\b" src/dlc/UI/InGame/CivBEAccess_WorldViewAccess.lua | head -20
```

Find where Tab is handled in `_baselineHandler.handleKey`. Verify it:
1. Checks if a unit is selected (`UI.GetHeadSelectedUnit()`)
2. If so, opens the action menu

If Tab is not handled, ADD it:
```lua
-- Tab: open action menu for selected unit
if nk == VK_TAB then
    local ok, unit = pcall(function() return UI.GetHeadSelectedUnit() end)
    if ok and unit then
        if HandlerStack.active_name() ~= "UnitActionMenu" then
            local ok2, err2 = pcall(function()
                if CivBEAccess_UnitActions and CivBEAccess_UnitActions.openActionMenu then
                    CivBEAccess_UnitActions.openActionMenu()
                end
            end)
            if not ok2 then
                print("ACCESSIBILITY: ERROR WorldView Tab openActionMenu: " .. tostring(err2))
            end
            HandlerStack.push(_unitMenuHandler)
        end
        return true
    else
        Speech.speakInterrupt("No unit selected.")
        return true
    end
end
```

- [ ] **Step 2: Verify CivBEAccess_UnitActions.openActionMenu()**

Read `src/dlc/UI/InGame/CivBEAccess_UnitActions.lua`. Find the `openActionMenu` function (or equivalent). Verify it:
1. Gets the selected unit
2. Builds a list of available actions
3. Uses the BaseMenu (or equivalent) to present them
4. Speaks the first action name

If the function exists but the menu is not opening, add diagnostic print:
```lua
print("ACCESSIBILITY: DIAG UnitActions.openActionMenu called, unit=" .. tostring(unit ~= nil))
```

- [ ] **Step 3: Ensure unit can be focused on the map**

For the user to Tab into the action menu, a unit must be selected. The user must first navigate to the unit on the map and press Enter (or another selection key) to select it.

Verify the map cursor flow:
- Arrow keys (Q/E/A/D/Z/C or numpad) should move the map cursor
- The focused plot should be announced (unit name + type if present)
- Enter/numpad5 should select the focused unit

Trace through `CivBEAccess_WorldViewAccess.lua`'s baseline handler to verify cursor movement keys work correctly.

- [ ] **Step 4: Test full unit action flow**

```
python deploy_dlc.py
.\play_game.ps1
```

1. Start a new game. Confirm "Game loaded. World view active." is announced.
2. The Explorer should be auto-selected. Hear its name announced.
3. Press Tab. Expected: action menu opens with first action announced.
4. Press Up/Down to browse actions. Expected: each action name announced.
5. Press Enter to activate an action. Expected: action fires, menu closes.
6. Press Escape. Expected: menu closes, WorldView is active again.

---

## Task 8: End-to-End Turn Completion Test

**Why:** The goal is for the user to complete a full turn. This task verifies the entire flow works.

**Acceptance criteria:** All of the following work with correct speech announcements and no errors in proxy_console.log:

1. **Game start** → "Game loaded. World view active." announced once (not during load)
2. **Landing site** → "Select landing site. N valid locations." → arrow keys browse locations → "X of N. Terrain, Resource." → Enter confirms
3. **City founding** → "Le Coeur has been founded." (or equivalent city name)
4. **Production popup** → opens automatically → announce popup name → browse options → select one
5. **Research popup** → opens automatically → announce popup name → browse options → select one
6. **Explore** → Tab opens Explorer action menu → actions announced → select "Move" or similar
7. **End turn** → Enter key (or dedicated key) ends the turn → "Turn N" announced

- [ ] **Step 1: Run the game and test each step**

```
.\play_game.ps1
```

Go through steps 1-7. Note any failures.

- [ ] **Step 2: Check proxy_console.log for errors**

```
Get-Content "C:\Users\sebastian\Documents\My Games\Sid Meier's Civilization Beyond Earth\CivBEAccess_debug\proxy_console.log" | Select-String "ERROR|FAIL|attempt to"
```

Fix any errors found.

- [ ] **Step 3: Fix any remaining issues found in steps 1-2**

For each failure, trace through the relevant `*Access.lua` file to find the specific bug. Apply surgical fixes. Do NOT refactor working code — fix only the specific failure.

---

## Task 9: Final Cleanup and CHANGELOG

**Files:**
- Modify: `CHANGELOG.md`
- Modify: Any test files in `tests/` if new assertions are needed

- [ ] **Step 1: Remove all diagnostic print statements**

Search for any `print("ACCESSIBILITY: DIAG ...")` lines added in Task 1 and remove them:

```bash
grep -rn "ACCESSIBILITY: DIAG" src/dlc/
```

- [ ] **Step 2: Run full test suite**

```
lua tests/run.lua
```

Expected: 61+ passed, 0 regressions from the pre-existing baseline. New tests added where logic changed.

- [ ] **Step 3: Update CHANGELOG.md**

Add under `## [Unreleased]`:

```markdown
### Bug fixes:
- Arrow keys now work in Diplomatic screen via LuaEvent bridge from WorldView (DiplomacyState_Actions has no popup InputHandler)
- Overlays no longer auto-announce during game load (game-ready guard added to all ShowHideHandler wrappers)
- Speech no longer skips: event-driven announcements changed from speakInterrupt to speakQueued
- Double diplomatic announcement fixed (suppress flag prevents _onStateChanged during onActivate window)
- WorldView scanner/cursor keys restored (removed _modalCount regression gate)
- Tab key opens unit action menu for selected unit
- TechTree and TradeRoute arrow navigation verified and fixed
```

- [ ] **Step 4: Commit**

```bash
git add -A
git commit -m "fix: definitive single-pass accessibility fix — arrows, speech, diplomatic bridge, load guard"
```

---

## Verification Checklist (Do After All Tasks)

Run through this checklist in the live game before declaring done:

| Screen | Test | Expected |
|--------|------|----------|
| Main Map | Arrow keys (Q/E/A/D) move cursor | Terrain announced, no echo during modal |
| Main Map | Tab with Explorer selected | Action menu opens, first action announced |
| Main Map | Scanner (period/comma) | Units announced, no echo during modal |
| EconOverview (F2) | Up/Down/Left/Right | Row/column navigation, no auto-open on load |
| MilOverview (F3) | Up/Down | Row navigation, no auto-open on load |
| TechTree (F6) | Up/Down | Ring navigation, single announcement |
| TechTree (F6) | Enter on tech | Tech researched or correct message |
| TechTree (F6) | Escape | Popup closes |
| Quest Log | Tab cycling | Tab label + count announced once |
| Quest Log | Up/Down | Quest name announced |
| Quest Log | Enter | Full quest detail (prologue + objectives) |
| Diplomatic screen | Up/Down | Action name + count announced |
| Diplomatic screen | Enter | Action fires |
| Diplomatic screen | Escape | Diplomatic screen closes |
| TradeRoute (F10) | Up/Down | Route announced |
| Landing site | Arrow keys | "N of N. Terrain, Resource." announced |
| Landing site | Enter | "Landing site confirmed." announced |
| Production popup | Up/Down | Production item announced |
| Research popup | Up/Down | Tech announced |
| End turn | E key or End Turn button | Turn number announced |

---

## Non-Negotiable Constraints (from CLAUDE.md)

These must be respected in every change:

- `_G` is nil. Plain globals only. No `_G.foo`.
- `UIManager:GetControl/Shift/Alt` for modifiers. Never `UI:CtrlKeyDown`.
- Arrow keys (VK 84/86/83/85) must NEVER be consumed by WorldViewAccess baseline. Cursor = Q/E/A/D/Z/C + numpad only.
- Consumed key → `return true`. Pass-through → `return false`. Never `nil`.
- `pcall` around every game-object API call.
- Speech: through `Speech.speakInterrupt` or `Speech.speakQueued` only. No direct `tolk` calls.
- `ContextPtr:ClearUpdate()` not `ContextPtr:SetUpdate(nil)`.
- Patch both base AND Expansion1 counterparts via `be_injector.py`.
- Don't check git history. Fix and implement clean code.
- All speech announcements through the Speech module only.

---

## Estimated Effort

| Task | Est. Time |
|------|-----------|
| Task 1: Diagnostics | 30 min |
| Task 2: Diplomatic LuaEvent bridge | 45 min |
| Task 3: Game-load guard | 30 min |
| Task 4: Speech discipline | 45 min |
| Task 5: Double announcement fix | 20 min |
| Task 6: TechTree/TradeRoute fix | 30 min |
| Task 7: Tab/unit action menu | 30 min |
| Task 8: End-to-end test | 60 min |
| Task 9: Cleanup + CHANGELOG | 15 min |
| **Total** | **~5 hours** |
