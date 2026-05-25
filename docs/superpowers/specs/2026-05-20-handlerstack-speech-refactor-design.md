# CivBE-Access — HandlerStack + SpeechPipeline Refactor
**Date:** 2026-05-20  
**Status:** Approved  
**Scope:** Approach A — clean rewrite of input dispatch and speech API, parallel migration of all 25 InGame overlays.

---

## Problem Statement

The current architecture has three compounding issues that cause real bugs:

1. **Each overlay independently wraps `InputHandler` and `ShowHideHandler`.** This means 25 modules each manage their own visibility state, their own fallthrough logic, and their own `ContextPtr:SetInputHandler` call. Inconsistencies between them cause arrow-key bleed, handler conflicts, and keys firing when the overlay is hidden.

2. **`Speech.say(text, interrupt)` boolean is implicit.** Call sites don't communicate intent. `true` and `false` are meaningless without reading the docs. This makes it hard to audit whether a given speech call should interrupt or queue.

3. **WorldView has no handler layering.** Unit action menu, targeting mode, and baseline map cursor share a flat input handler gated by visibility flags. Adding new layers requires touching a 1000-line file and understanding the existing flag interactions.

---

## Architecture

### HandlerStack (new module)

**File:** `src/dlc/UI/Shared/CivBEAccess_HandlerStack.lua`

Each Lua context includes this module and owns its own stack. There is no cross-context stack — CivBE's engine already isolates popup contexts. The stack is per-context and per-session.

**Handler shape** (a plain Lua table):
```lua
{
    name             = "EconOverview",  -- required; used by pop() and logs
    capturesAllInput = true,            -- swallow unbound keys when true (modal default for overlays)
    onActivate       = function(self) … end,  -- fired on push and on re-exposure after a pop above
    onDeactivate     = function(self) … end,  -- fired on pop
    onSuspend        = function(self) … end,  -- fired when something pushes above this handler
    handleKey        = function(self, nk, ctrl, shift, alt) … end,  -- return true = consumed
}
```

All fields except `name` are optional.

**API:**
```lua
HandlerStack.push(handler)              -- push; fire onActivate on handler
HandlerStack.pop(name)                  -- pop by name; fire onDeactivate; fire onActivate on new top
HandlerStack.dispatch(uiMsg, wParam, lParam)  -- called by the single ContextPtr:SetInputHandler
HandlerStack.peek()                     -- returns top handler or nil
HandlerStack.install()                  -- registers dispatch with ContextPtr (idempotent; call at boot)
```

**Dispatch algorithm:**
1. If `uiMsg ~= KeyEvents.KeyDown`, return `false` (non-key events pass through).
2. Normalize: `nk = KeyNorm(wParam)`, read `ctrl/shift/alt` from UIManager.
3. Walk stack top-to-bottom. Call `handler.handleKey(handler, nk, ctrl, shift, alt)`.
4. If `handleKey` returns `true` — consumed, stop walking.
5. If `handler.capturesAllInput == true` — stop walking regardless of return value.
6. If no handler consumed the key, return `false`.

**Single ContextPtr registration:** `HandlerStack.install()` is called once at boot. No overlay module ever calls `ContextPtr:SetInputHandler` again. Overlays push/pop handlers; they don't touch ContextPtr.

---

### Speech API changes

**File:** `src/dlc/UI/Shared/CivBEAccess_Speech.lua` (modified)

Replace the implicit boolean with named functions:

```lua
Speech.speakInterrupt(text)   -- interrupt=true; cuts off prior speech
                              -- use for: navigation moves, focus changes, mode announcements
Speech.speakQueued(text)      -- interrupt=false; appends after prior speech
                              -- use for: supplementary detail, turn counts, secondary stats
Speech.silence()              -- unchanged
```

**Backward-compat shim** (permanent — FrontEnd modules keep working):
```lua
function Speech.say(text, interrupt)
    if interrupt then Speech.speakInterrupt(text)
    else              Speech.speakQueued(text) end
end
```

**Additions:**
- **Dedupe window (50ms):** If `speakInterrupt` is called twice with identical text within 50ms, the second call is dropped. Prevents double-announcement from rapid key events.
- **TextFilter integration:** All speech passes through `TextFilter.filter(text)` before reaching tolk. Strips `[COLOR_*]`, `[ICON_*]`, `[NEWLINE]` markup that currently leaks into speech in some screens.
- **Mute support:** `Speech.setMuted(bool)` — both `speakInterrupt` and `speakQueued` are no-ops when muted.

---

### WorldView restructuring

**File:** `src/dlc/UI/InGame/CivBEAccess_WorldViewAccess.lua` (modified)

The existing flat input handler splits into three named handler objects:

| Handler | `capturesAllInput` | Lifetime | Owns |
|---|---|---|---|
| `WorldViewBaseline` | `false` | Boot → session end (never popped) | Tile cursor, empire readouts, scanner, city cycling, end-turn |
| `UnitActionMenu` | `true` | Tab open → close/Esc | Unit action list navigation, Enter to activate |
| `TargetSelector` | `true` | Move-to start → confirm/cancel | Target cursor navigation, Enter to confirm, Esc to cancel |

`WorldViewBaseline` is pushed once in `onLoadScreenClose`. All content and logic inside each handler is unchanged — only the structure changes from flat flags to stack position.

**What this fixes:** The `_unitMenuOpen` / `_targetingActive` visibility flag checks disappear. Stack position is the state. While `UnitActionMenu` or `TargetSelector` is on top, `capturesAllInput=true` prevents baseline cursor keys from bleeding through.

---

### Overlay migration pattern

All 25 InGame overlay modules follow this skeleton:

```lua
-- All data/helper functions unchanged (g_cities, _buildCities, _cell, _speak, etc.)

local _handler = {
    name             = "EconOverview",
    capturesAllInput = true,

    onActivate = function(self)
        _buildCities()
        Speech.speakInterrupt("Economic overview. " .. #g_cities .. " cities.")
        _speak()
    end,

    onDeactivate = function(self)
        g_cities = {}
        CivBEAccess_WorldMapAnnounce.afterOverlayHide("economic_overview")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        if KeyIsUp(nk)    then … return true end
        if KeyIsDown(nk)  then … return true end
        if KeyIsLeft(nk)  then … return true end
        if KeyIsRight(nk) then … return true end
        if KeyIsSlash(nk) then _speak(); return true end
        if KeyIsEnter(nk) then _jump(); return true end
        return false  -- capturesAllInput swallows unhandled keys
    end,
}

local _origSHH = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origSHH then pcall(_origSHH, bIsHide, bInitState) end
    if bInitState then return end
    if not bIsHide then HandlerStack.push(_handler)
    else                HandlerStack.pop("EconOverview") end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
-- NO ContextPtr:SetInputHandler call — HandlerStack.install() owns that
```

The data queries, cell formats, and announcement strings inside the handlers are untouched. Only wiring changes.

---

## File Plan

### New (1 file)
| File | Purpose |
|---|---|
| `src/dlc/UI/Shared/CivBEAccess_HandlerStack.lua` | Core dispatcher; single ContextPtr owner |

### Modified (3 files)
| File | Change |
|---|---|
| `src/dlc/UI/Shared/CivBEAccess_Speech.lua` | Add `speakInterrupt`/`speakQueued`, TextFilter, dedupe, mute; keep `Speech.say` shim |
| `src/dlc/UI/InGame/CivBEAccess_WorldViewAccess.lua` | Split into 3 handler objects; push Baseline at LoadScreenClose |
| `src/dlc/UI/InGame/CivBEAccess_InGame_Boot.lua` | Call `HandlerStack.install()` at boot instead of `Input.install()` |

### Migrated — wiring only, no logic changes (25 files)
`CivBEAccess_EconomicOverviewAccess`, `CivBEAccess_MilitaryOverviewAccess`, `CivBEAccess_TechTreeAccess`, `CivBEAccess_QuestLogAccess`, `CivBEAccess_CityViewAccess`, `CivBEAccess_CovertOpsAccess`, `CivBEAccess_DiplomacyStateAccess`, `CivBEAccess_DiplomacySummaryAccess`, `CivBEAccess_ArtifactsAccess`, `CivBEAccess_TradeRouteOverviewAccess`, `CivBEAccess_TradeRouteAccess`, `CivBEAccess_ProductionPopupAccess`, `CivBEAccess_VirtuesPopupAccess`, `CivBEAccess_UnitUpgradeAccess`, `CivBEAccess_TechPopupAccess`, `CivBEAccess_GameMenuAccess`, `CivBEAccess_AdvisorsAccess`, `CivBEAccess_AdvisorInfoAccess`, `CivBEAccess_Targeting`, `CivBEAccess_PlanetfallNav`, `CivBEAccess_InterfaceModeSpeech`, `CivBEAccess_GameEvents`, `CivBEAccess_EventPopupService`, `CivBEAccess_TutorialAccess`, `CivBEAccess_TutorialWrap`

### Retired (1 file)
| File | Reason |
|---|---|
| `src/dlc/UI/Shared/CivBEAccess_Input.lua` | Fully superseded by HandlerStack |

### Untouched (FrontEnd modules)
MainMenu, PreGameAccess, SelectPlanet, SelectSponsor, AdvancedSetup, LoadMenu, DLCAccess, ExitConfirm, Options — continue using `Speech.say` shim. FrontEnd migration is a separate future pass.

---

## Testing

### Phase 1 — New infrastructure tests (offline)

New test files added to `tests/`:
- `test_handlerstack.lua` — push/pop lifecycle, dispatch routing, `capturesAllInput` barrier, re-activation after pop above, empty stack behaviour
- `test_speech_pipeline.lua` — `speakInterrupt`/`speakQueued` routing, dedupe window, TextFilter integration, mute flag, `Speech.say` shim backward-compat

Target: 240+ total assertions before Phase 2 begins.

### Phase 1 — Live smoke test

After deploying Phase 1 changes, verify in `civbeaccess_keyboard_trace.log`:
```
[HandlerStack] LOAD
[HandlerStack] PUSH WorldViewBaseline
[HandlerStack] DISPATCH vk=…
```
And verify **absent**:
```
ERROR … HandlerStack
attempt to …
```

### Phase 2 — Live smoke test (post-migration)

For each overlay: open screen → confirm `PUSH <name>` in log → navigate with arrow keys → confirm speech → close → confirm `POP <name>` → confirm return to map.

**Arrow-key bleed regression test:** With TechTree (F6) open, press Up/Down → must hear tech names, not tile cursor movement.

---

## CivBE Constraints Carried Forward

- `_G` is nil — plain globals only. HandlerStack uses plain globals, not `_G` lookups.
- HavokScript Lua 5.1 — `unpack()` not `table.unpack()`. No `goto`. No bitwise ops.
- `ContextPtr:ClearUpdate()` not `ContextPtr:SetUpdate(nil)`.
- `UIManager:GetControl/Shift/Alt()` for modifier state — never `UI:CtrlKeyDown()`.
- `pcall` around every game-object API call.
- Handler `name` field must be unique within the context stack.

---

## What This Does Not Cover

- FrontEnd module migration (MainMenu, PreGameAccess, etc.) — separate future pass
- `BaseMenu` OOP enhancement (nested levels, type-ahead in menus) — separate future pass  
- New accessibility features — no new screens or bindings in this refactor
- Proxy DLL changes — none required
