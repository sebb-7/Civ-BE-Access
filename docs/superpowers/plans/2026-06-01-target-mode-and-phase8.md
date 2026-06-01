# Target Mode Movement + Phase 8 Screen Migrations Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Make unit action target mode (Move To, attack, etc.) navigable by arrow keys, fix the same dead-keymap bug in the WorldView baseline cursor, then migrate the eleven Phase 8 overlays from the previous plan to `Screen.new` so every overlay shares the centralized Escape / intro / empty contract.

**Architecture:** Two distinct subsystems are touched:

1. **Targeting + WorldView baseline cursor:** both hex-navigation handlers use `Keys.Q / Keys.E / Keys.A / Keys.D / Keys.Z / Keys.C` plus `Keys.VK_NUMPAD*`. Those are Windows VK constants (Q=81 etc.) that do not match CivBE's actual delivered codes on the player's keyboard (Q=17, A=1, …). Fix: add `KeyIs<HexDir>` predicates in `CivBEAccess_Keys.lua` that accept BOTH the CivBE letter codes AND the arrow keys, with Shift as the NW/SW disambiguator on Up/Down. Use the predicates everywhere hex movement is handled.

2. **Phase 8 migrations:** eleven existing overlay files mirror the shape of EconomicOverview / MilitaryOverview / Virtues / TechTree / CityView already migrated. Each gets the same treatment — replace its hand-rolled handler with `Screen.new(spec)` so the now-centralized `KeyIsEsc` (vk=103) lights it up automatically. Same pattern, eleven files, separate commits.

**Tech Stack:** HavokScript (Lua 5.1) inside CivBE. Offline test harness `./test.ps1`. Existing helpers used: `CivBEAccess_ScreenBase`, `CivBEAccess_ScreenIntro`, `CivBEAccess_Keys`, `CivBEAccess_HandlerStack`, `CivBEAccess_Foreground`, `CivBEAccess_Speech`.

---

## File Structure

**Modified files (target-mode subsystem):**
- `src/dlc/UI/Shared/CivBEAccess_Keys.lua` — add `VK_LETTER_*` re-exports under hex-direction aliases (`VK_HEX_NW=17`, etc.) + add `KeyIsHexNW/NE/W/E/SW/SE(nk, shift)` predicates that match BOTH letter codes AND arrow keys.
- `src/dlc/UI/InGame/CivBEAccess_Targeting.lua` — replace `wParam == Keys.Q …` chain with `KeyIsHex*` predicates. Add arrow-key fallback. Drop `Keys.VK_NUMPAD*` branches (user has no numpad and the codes collide with our Space/Tab/Enter/Escape).
- `src/dlc/UI/InGame/CivBEAccess_WorldViewAccess.lua` — same predicate substitution in the baseline cursor-movement branches.
- `tests/test_target_movement.lua` — new file: exercises Targeting.handleKey with arrow keys and confirms `MapCursor.setPlot` is called with the expected adjacent plot.

**Modified files (Phase 8 — eleven overlay migrations):**

Queued-popup family (ShowHideHandler-based, pattern matches Econ/Mil/Tech):
- `src/dlc/UI/InGame/CivBEAccess_DiplomacySummaryAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_QuestLogAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_CovertOpsAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_TradeRouteOverviewAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_ArtifactsAccess.lua`

Event-driven popup family (`Events.SerialEventGameMessagePopup`, pattern matches Virtues):
- `src/dlc/UI/InGame/CivBEAccess_UnitUpgradeAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_ProductionPopupAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_AdvisorInfoAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_TechPopupAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_TradeRouteAccess.lua`
- `src/dlc/UI/InGame/CivBEAccess_TutorialAccess.lua`

**Out of scope for THIS plan (special cases need their own plan):**
- `CivBEAccess_AdvisorsAccess.lua` — fires from `Events.AdvisorDisplayShow`, non-trivial lifecycle.
- `CivBEAccess_DiplomacyStateAccess.lua` — non-queued overlay driven by `LuaEvents.DiplomacyUI_StateChanged`.
- `CivBEAccess_LeaderHeadRootAccess.lua` — full-screen modal with no `OnClose`.

Document those at the end of this plan as a follow-on stub.

---

## Hex direction binding decision (locked — every task assumes this)

CivBE maps are hex-based. Six directions, four arrow keys. The mapping:

| Key | Direction |
|---|---|
| Arrow Up (alone) | DIRECTION_NORTHEAST |
| Arrow Up + Shift | DIRECTION_NORTHWEST |
| Arrow Down (alone) | DIRECTION_SOUTHEAST |
| Arrow Down + Shift | DIRECTION_SOUTHWEST |
| Arrow Left | DIRECTION_WEST |
| Arrow Right | DIRECTION_EAST |
| Letter Q | DIRECTION_NORTHWEST |
| Letter E | DIRECTION_NORTHEAST |
| Letter A | DIRECTION_WEST |
| Letter D | DIRECTION_EAST |
| Letter Z | DIRECTION_SOUTHWEST |
| Letter C | DIRECTION_SOUTHEAST |

Both schemes co-exist: arrows give blind users a familiar 4-key + Shift pattern, letters preserve the existing Civ V Access spatial QWE/ASD/ZXC mapping for users who prefer it.

---

## Phase A — Target mode + WorldView cursor

### Task A.1: Add hex-direction predicates to Keys.lua

**Files:**
- Modify: `src/dlc/UI/Shared/CivBEAccess_Keys.lua` (append at end)

- [ ] **Step 1: Append the predicates**

At the bottom of `CivBEAccess_Keys.lua`, AFTER the existing `KeyIsBack` function, add:

```lua
-- ── Hex direction predicates ─────────────────────────────────────────────────
-- CivBE maps are six-direction hex. The accessible inputs accepted are:
--   Up arrow                → NE (Shift+Up → NW)
--   Down arrow              → SE (Shift+Down → SW)
--   Left arrow              → W
--   Right arrow             → E
--   Letters Q/E/A/D/Z/C     → NW/NE/W/E/SW/SE  (Civ V Access spatial layout)
-- Each predicate takes nk plus the current shift state (default false) so
-- the up/down split between NE/NW and SE/SW is resolvable from one set of
-- callsites. Letter forms ignore shift.
function KeyIsHexNW(nk, shift) return nk == VK_LETTER_Q or (nk == VK_UP   and shift == true) end
function KeyIsHexNE(nk, shift) return nk == VK_LETTER_E or (nk == VK_UP   and not shift) end
function KeyIsHexW(nk)          return nk == VK_LETTER_A or nk == VK_LEFT end
function KeyIsHexE(nk)          return nk == VK_LETTER_D or nk == VK_RIGHT end
function KeyIsHexSW(nk, shift)  return nk == VK_LETTER_Z or (nk == VK_DOWN and shift == true) end
function KeyIsHexSE(nk, shift)  return nk == VK_LETTER_C or (nk == VK_DOWN and not shift) end
```

- [ ] **Step 2: Commit**

```bash
git add src/dlc/UI/Shared/CivBEAccess_Keys.lua
git commit -m "feat(keys): hex-direction predicates KeyIsHexNW/NE/W/E/SW/SE

Arrows + Shift for the 6 hex directions, plus the Civ V Access QEADZC
letter layout. Centralises the keymap decision so Targeting and
WorldView cursor stop drifting against each other."
```

### Task A.2: Test scaffold for target-mode arrow keys

**Files:**
- Create: `tests/test_target_movement.lua`
- Modify: `tests/run.lua` (add the new test file to the `_subfiles` list)

- [ ] **Step 1: Create the test file**

```lua
-- tests/test_target_movement.lua
-- Locks: arrow keys move the target cursor in Targeting mode. Was broken
-- because Targeting.handleKey only checked Keys.Q/E/A/D/Z/C (Windows VK) +
-- Keys.VK_NUMPAD* — neither set matches a CivBE-remapped no-numpad keyboard.
local _pass, _fail = 0, 0
local function expect(desc, cond)
    if cond then print("  PASS  " .. desc); _pass = _pass + 1
    else            print("  FAIL  " .. desc); _fail = _fail + 1 end
end
print("\n[Target movement]")

-- Fresh modules
CivBEAccess_Targeting = nil
include("CivBEAccess_Keys")
include("CivBEAccess_Targeting")
local T = CivBEAccess_Targeting

-- Capture which direction was passed to Map.PlotDirection (the next-plot
-- lookup). The test harness's Map polyfill always returns a fixed sentinel
-- plot, so we are not asserting cursor position, only that the direction
-- predicate routed the keypress correctly.
local _lastDir = nil
local _origPlotDirection = Map.PlotDirection
Map.PlotDirection = function(x, y, dir)
    _lastDir = dir
    return _origPlotDirection(x, y, dir)
end

-- Synthesise a Targeting state (the test polyfill exposes _setStateForTests).
-- If the function does not exist yet, add it in Step 3 below.
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })

T.handleKey(84, {shift=false})  -- Up arrow alone → NE
expect("Up arrow → NORTHEAST", _lastDir == DirectionTypes.DIRECTION_NORTHEAST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(84, {shift=true})   -- Up arrow + shift → NW
expect("Shift+Up → NORTHWEST", _lastDir == DirectionTypes.DIRECTION_NORTHWEST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(86, {shift=false})  -- Down arrow alone → SE
expect("Down arrow → SOUTHEAST", _lastDir == DirectionTypes.DIRECTION_SOUTHEAST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(86, {shift=true})   -- Down + shift → SW
expect("Shift+Down → SOUTHWEST", _lastDir == DirectionTypes.DIRECTION_SOUTHWEST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(83, {})             -- Left arrow → W
expect("Left arrow → WEST", _lastDir == DirectionTypes.DIRECTION_WEST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(85, {})             -- Right arrow → E
expect("Right arrow → EAST", _lastDir == DirectionTypes.DIRECTION_EAST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(17, {})             -- Letter Q (vk=17 in CivBE) → NW
expect("Q letter → NORTHWEST", _lastDir == DirectionTypes.DIRECTION_NORTHWEST)

_lastDir = nil
T._setStateForTests({ kind = "move", x = 5, y = 5, unit = {owner=0,id=1} })
T.handleKey(3, {})              -- Letter C (vk=3 in CivBE) → SE
expect("C letter → SOUTHEAST", _lastDir == DirectionTypes.DIRECTION_SOUTHEAST)

Map.PlotDirection = _origPlotDirection
print(string.format("\n[Target movement] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
```

- [ ] **Step 2: Wire into the harness**

Open `tests/run.lua`. Find the `_subfiles` list (search for `test_handlerstack.lua`). Add `"tests/test_target_movement.lua"` next to the other test files.

- [ ] **Step 3: Run — confirm RED for the right reason**

Run `./test.ps1`. Expected: an error like `attempt to call a nil value (field '_setStateForTests')`. We will add that test seam in Task A.3.

- [ ] **Step 4: Commit (red scaffold)**

```bash
git add tests/test_target_movement.lua tests/run.lua
git commit -m "test: failing scaffold for Targeting arrow-key navigation"
```

### Task A.3: Implement arrow-key dispatch in Targeting

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_Targeting.lua`

- [ ] **Step 1: Add the test seam at the bottom of the file**

Find the existing `print("CivBEAccess dev: targeting framework loaded.")` line (last line). Insert this BEFORE it:

```lua
-- Test seam: only the offline harness should ever call this. Lets a test
-- bootstrap a targeting state without exercising the full Targeting.enter
-- path (which needs a real player / unit / plot graph that the polyfill
-- does not provide).
function Targeting._setStateForTests(s)
    _state = s
end
```

- [ ] **Step 2: Replace the direction-key block with hex predicates**

Find this block (around line 285–292):

```lua
    local dir = nil
    if     wParam == Keys.Q or wParam == Keys.VK_NUMPAD7 then dir = DirectionTypes.DIRECTION_NORTHWEST
    elseif wParam == Keys.E or wParam == Keys.VK_NUMPAD9 then dir = DirectionTypes.DIRECTION_NORTHEAST
    elseif wParam == Keys.A or wParam == Keys.VK_NUMPAD4 then dir = DirectionTypes.DIRECTION_WEST
    elseif wParam == Keys.D or wParam == Keys.VK_NUMPAD6 then dir = DirectionTypes.DIRECTION_EAST
    elseif wParam == Keys.Z or wParam == Keys.VK_NUMPAD1 then dir = DirectionTypes.DIRECTION_SOUTHWEST
    elseif wParam == Keys.C or wParam == Keys.VK_NUMPAD3 then dir = DirectionTypes.DIRECTION_SOUTHEAST
    end
    if dir then return _moveCursor(dir) end
    return false
end
```

Replace with:

```lua
    local shift = mods.shift == true
    local dir = nil
    if     KeyIsHexNW(nk, shift) then dir = DirectionTypes.DIRECTION_NORTHWEST
    elseif KeyIsHexNE(nk, shift) then dir = DirectionTypes.DIRECTION_NORTHEAST
    elseif KeyIsHexW(nk)         then dir = DirectionTypes.DIRECTION_WEST
    elseif KeyIsHexE(nk)         then dir = DirectionTypes.DIRECTION_EAST
    elseif KeyIsHexSW(nk, shift) then dir = DirectionTypes.DIRECTION_SOUTHWEST
    elseif KeyIsHexSE(nk, shift) then dir = DirectionTypes.DIRECTION_SOUTHEAST
    end
    if dir then return _moveCursor(dir) end
    return false
end
```

(Note: `nk` is already computed earlier in the function via `KeyNorm(wParam)`. Use it, not `wParam`.)

- [ ] **Step 3: Run — confirm GREEN**

Run `./test.ps1`. Expected: `[Target movement] 8 pass, 0 fail`. All other suites unchanged.

- [ ] **Step 4: Commit**

```bash
git add src/dlc/UI/InGame/CivBEAccess_Targeting.lua
git commit -m "fix(targeting): arrow keys (+ Civ V Access QEADZC) move the cursor

The previous direction block keyed on Keys.Q (Windows VK 81), Keys.E (69)
etc. plus Keys.VK_NUMPAD*. On the user's keyboard Q=17, A=1, etc. via
CivBE's internal keymap, and they have no numpad — so target mode was
unmovable. Switching to KeyIsHex* predicates accepts both arrow keys
(with Shift as the NW/SW disambiguator) and the letter layout."
```

### Task A.4: Apply the same fix to WorldView baseline cursor

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_WorldViewAccess.lua`

- [ ] **Step 1: Locate the two cursor-movement branches**

Search for the block (around line 712 and again ~728):

```lua
            if     nk == Keys.Q or nk == Keys.VK_NUMPAD7 or _wpn == 81 or _wpn == 103 then dir = DirectionTypes.DIRECTION_NORTHWEST
            elseif nk == Keys.E or nk == Keys.VK_NUMPAD9 or _wpn == 69 or _wpn == 105 then dir = DirectionTypes.DIRECTION_NORTHEAST
```

There are two near-identical blocks (one inside the "modal active" forwarding path, one in the baseline cursor path). Both need the same treatment.

- [ ] **Step 2: Replace each block with hex predicates**

For each occurrence of the `nk == Keys.Q ... NORTHWEST` chain, replace the full six-direction block with:

```lua
            local _shift = shift == true
            if     KeyIsHexNW(nk, _shift) then dir = DirectionTypes.DIRECTION_NORTHWEST
            elseif KeyIsHexNE(nk, _shift) then dir = DirectionTypes.DIRECTION_NORTHEAST
            elseif KeyIsHexW(nk)          then dir = DirectionTypes.DIRECTION_WEST
            elseif KeyIsHexE(nk)          then dir = DirectionTypes.DIRECTION_EAST
            elseif KeyIsHexSW(nk, _shift) then dir = DirectionTypes.DIRECTION_SOUTHWEST
            elseif KeyIsHexSE(nk, _shift) then dir = DirectionTypes.DIRECTION_SOUTHEAST
            end
```

Preserve the surrounding code (the `local dir = nil` setup line and the `if dir then MapCursor.moveDirection(dir); return true end` consumer).

- [ ] **Step 3: Run all tests**

Run `./test.ps1`. Expected: `All tests passed.` No regressions in any suite.

- [ ] **Step 4: Deploy and in-game smoke test (manual)**

```powershell
python deploy_dlc.py
./play_game.ps1
```

In-game, after a save loads:
1. Select an Explorer or any unit.
2. Press Tab to open the action menu.
3. Up/Down to "Move To". Enter to enter target mode. You should hear "Move target." (or similar).
4. Press the arrow keys — each should announce a new terrain. Shift+Up / Shift+Down for the diagonal hex variants.
5. Press Enter on a destination tile → unit moves there. Press Escape → "Move cancelled."

If arrows still don't move the cursor, check the trace for `vk=84` / `vk=86` etc. reaching the dispatch, then re-verify that `KeyIsHexNE(84, false)` returns true in isolation.

- [ ] **Step 5: Commit**

```bash
git add src/dlc/UI/InGame/CivBEAccess_WorldViewAccess.lua
git commit -m "fix(world-view): arrow keys move the map cursor too

Same dead-keymap bug as Targeting — Keys.Q/E/A/D/Z/C + Keys.VK_NUMPAD*
never match CivBE's actual delivered codes on a no-numpad keyboard.
Switched both cursor-movement branches (modal-forwarding path AND
baseline path) to KeyIsHex* predicates."
```

### Task A.5: Changelog entries

**Files:**
- Modify: `CHANGELOG.md`

- [ ] **Step 1: Add entries under `## [Unreleased]` → `Bug fixes:`**

```
- Move-to and other unit-target modes now respond to arrow keys (with Shift for the diagonal hex directions). They were dead — the old keymap only accepted Windows VK codes for Q/E/A/D/Z/C plus numpad keys, neither of which match the actual CivBE-internal codes for this keymap.
- The map cursor now moves by arrow keys on the bare world map as well, for the same reason.
```

- [ ] **Step 2: Commit**

```bash
git add CHANGELOG.md
git commit -m "docs(changelog): arrow-key cursor + target mode fixes"
```

---

## Phase B — Queued-popup Phase 8 migrations

Each task below follows the SAME shape as the EconomicOverview / MilitaryOverview migrations in commits `1522a7a` / `0d390a8`. Read those files before starting each migration so the pattern is fresh.

The pattern is:

1. Replace the existing `local _handler = { name = "...", ... handleKey = ... }` table and the surrounding push/pop plumbing inside `ShowHideHandler` with a `Screen.new({ … })` instance.
2. Add `include("CivBEAccess_ScreenBase")` to the include block at the top of the file.
3. Provide `name`, `titleText`, `afterHideKey`, `engineClose = function() if type(OnClose)=="function" then pcall(OnClose) end end`, `buildItems`, `formatFocused`, plus `selectFocused`/`onLeft`/`onRight`/`onTeardown` as the screen needs.
4. The base owns Escape — DELETE the explicit `if KeyIsEsc(nk) then HandlerStack.pop(name); return true end` line in the old handleKey. That is the bug being fixed.
5. Delete now-dead helpers (`_pushed` flag, `_speak`, `_cell`, any inline `LuaEvents.CivBEAccess_ModalOpen` fires, any old Foreground.claim/release).
6. The new ShowHideHandler shell:

```lua
local _gameReady = false
pcall(function() LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end) end)

local _origShow = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origShow then
        local ok, err = pcall(_origShow, bIsHide, bInitState)
        if not ok then print("ACCESSIBILITY: ERROR <Name> ShowHideHandler: " .. tostring(err)) end
    end
    if not bInitState then HandlerStack.install() end
    if bInitState or not _gameReady then return end
    if not bIsHide then _screen:open() else _screen:close() end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
```

The remaining task descriptions list per-screen specifics only.

### Task B.1: DiplomacySummary

**Files:** `src/dlc/UI/InGame/CivBEAccess_DiplomacySummaryAccess.lua`

- [ ] **Step 1: Read the existing file in full** to identify per-screen helpers (`_buildSummary`, `_speakRelations`, etc.) that must be kept.

- [ ] **Step 2: Identify the Screen spec values:**
  - `name = "DiplomacySummary"`, `titleText = "Diplomacy summary"`, `afterHideKey = "diplomacy_summary"`
  - `buildItems(self)` calls the existing build function and returns the count of leaders.
  - `formatFocused(self)` returns the current leader's name + relationship + fear/respect/stage line.
  - `selectFocused(self)` is optional — leave nil unless the screen has an Enter action.

- [ ] **Step 3: Apply the migration** as described in the Phase B header. Delete the old handler block and the inline LuaEvents fires.

- [ ] **Step 4: Run tests**

```bash
./test.ps1
```

Expected: `All tests passed.` (No DiplomacySummary-specific regression test exists; the test pass means baseline didn't break.)

- [ ] **Step 5: Deploy + in-game test**

Open the diplomacy overview via F4. Up/Down moves between leaders. Escape closes the panel. This is the specific screen that crashed on Escape earlier — confirm it now closes cleanly with "Main map."

- [ ] **Step 6: Commit + changelog**

```bash
git add src/dlc/UI/InGame/CivBEAccess_DiplomacySummaryAccess.lua
git commit -m "fix(diplomacy-summary): migrate to Screen.new; Escape closes panel"
```

Add to CHANGELOG `Bug fixes:`:
```
- Diplomacy summary panel (F4) now closes on Escape; previously the handler popped but the engine popup stayed up (and on this user's keyboard Alt was being mis-routed as Escape, crashing the DequeuePopup path).
```

```bash
git add CHANGELOG.md
git commit -m "docs(changelog): DiplomacySummary escape fix"
```

### Task B.2: QuestLog

**Files:** `src/dlc/UI/InGame/CivBEAccess_QuestLogAccess.lua`

- [ ] **Step 1: Read the file.** Identify the quest-list builder and current `_handler` table.

- [ ] **Step 2: Screen spec:**
  - `name = "QuestLog"`, `titleText = "Quest log"`, `afterHideKey = "quest_log"`
  - `buildItems` calls the quest enumerator and returns count.
  - `formatFocused` returns the current quest title + status.
  - `selectFocused` (if existing code activates a quest on Enter, preserve it).

- [ ] **Step 3: Apply migration + drop the existing `Escape via Keys.VK_ESCAPE` hand-roll** (the base owns Escape now).

- [ ] **Step 4-6: Test / deploy / commit + changelog** as Task B.1.

Commit message: `"fix(quest-log): migrate to Screen.new; Escape closes panel"`
Changelog entry: `- Quest log now reliably closes on Escape.`

### Task B.3: CovertOps

**Files:** `src/dlc/UI/InGame/CivBEAccess_CovertOpsAccess.lua`

- [ ] **Step 1: Read file.** This one uses `GetCovertAgents()` per CLAUDE.md API reference. Keep the agent-iteration helpers intact.

- [ ] **Step 2: Screen spec:**
  - `name = "CovertOps"`, `titleText = "Covert operations"`, `afterHideKey = "covert_ops"`
  - `buildItems` calls the agent collector; returns agent count.
  - `formatFocused` returns the focused agent's name + rank + assignment.

- [ ] **Step 3-6: Migrate / test / deploy / commit + changelog.**

Commit message: `"fix(covert-ops): migrate to Screen.new"`
Changelog: `- Covert operations panel now closes on Escape.`

### Task B.4: TradeRouteOverview

**Files:** `src/dlc/UI/InGame/CivBEAccess_TradeRouteOverviewAccess.lua`

- [ ] **Step 1: Read.** This file has three tabs (active / available / incoming). Each tab is a separate list. Decide which becomes the "items" the base navigates — pick "active routes" as the default, expose the others via `onExtraKey` for Tab cycling.

- [ ] **Step 2: Screen spec:**
  - `name = "TradeRouteOverview"`, `titleText = "Trade routes"`, `afterHideKey = "trade_route_overview"`
  - `buildItems` reads `g_Data` (per CLAUDE.md) and returns active-route count.
  - `formatFocused` returns the focused route summary.
  - `onExtraKey` handles Tab (cycles between active/available/incoming) and re-runs `buildItems`.

- [ ] **Step 3-6: Migrate / test / deploy / commit + changelog.**

Commit: `"fix(trade-route-overview): migrate to Screen.new"`
Changelog: `- Trade route overview now closes on Escape; Tab cycles between active, available, and incoming routes.`

### Task B.5: Artifacts

**Files:** `src/dlc/UI/InGame/CivBEAccess_ArtifactsAccess.lua`

- [ ] **Step 1: Read.** Keep the artifact-collection helpers (`_getArtifactSlot`, etc.).

- [ ] **Step 2: Screen spec:**
  - `name = "Artifacts"`, `titleText = "Artifacts"`, `afterHideKey = "artifacts"`
  - `buildItems` returns the number of artifacts collected.
  - `formatFocused` returns the focused artifact's name + condition.
  - `selectFocused` calls the engine's `OnClickDropArea(slotNum)` for the focused slot.

- [ ] **Step 3-6: Migrate / test / deploy / commit + changelog.**

Commit: `"fix(artifacts): migrate to Screen.new"`
Changelog: `- Artifacts panel closes on Escape; Enter selects the focused artifact.`

---

## Phase C — Event-driven Phase 8 migrations

These use `Events.SerialEventGameMessagePopup.Add(...)` like VirtuesPopup. Reference: commit `a748c10`.

### Task C.1: UnitUpgrade

**Files:** `src/dlc/UI/InGame/CivBEAccess_UnitUpgradeAccess.lua`

- [ ] **Step 1: Read** the file. Note the `BUTTONPOPUP_UNIT_UPGRADE` popup type.

- [ ] **Step 2: Screen spec:**
  - `name = "UnitUpgrade"`, `titleText = "Unit upgrade"`, `capturesAllInput = true`.
  - `engineClose = function() pcall(function() UIManager:DequeuePopup(ContextPtr) end) end` (no global OnClose for queued popups in this family).
  - `buildItems` enumerates upgrade options, returns count.
  - `formatFocused` returns the focused upgrade name + cost.
  - `selectFocused` calls the engine's confirmation handler.

- [ ] **Step 3:** Migrate the `Events.SerialEventGameMessagePopup.Add(_onPopup)` wiring per the Virtues pattern.

- [ ] **Step 4-6: Test / deploy / commit + changelog.**

Commit: `"fix(unit-upgrade): migrate to Screen.new"`
Changelog: `- Unit upgrade popup closes on Escape; Up/Down navigates options.`

### Task C.2: ProductionPopup

**Files:** `src/dlc/UI/InGame/CivBEAccess_ProductionPopupAccess.lua`

- [ ] **Step 1: Read.** This has a long-existing handler with several special states.

- [ ] **Step 2: Screen spec:**
  - `name = "ProductionPopup"`, `titleText = "Choose production"`, `capturesAllInput = true`.
  - `engineClose` → DequeuePopup OR `OnClose` if present (check the file).
  - `buildItems` enumerates buildable items + units + wonders; returns count.
  - `formatFocused` returns item name + turns + disabled-reason if any.

- [ ] **Step 3-6: Migrate / test / deploy / commit + changelog.**

Commit: `"fix(production-popup): migrate to Screen.new"`
Changelog: `- Production popup closes on Escape; navigation contract matches the other overview screens.`

### Task C.3: AdvisorInfo

**Files:** `src/dlc/UI/InGame/CivBEAccess_AdvisorInfoAccess.lua`

- [ ] **Step 1: Read.** Note that this has slot-based navigation (article slots) — keep those helpers.

- [ ] **Step 2: Screen spec:**
  - `name = "AdvisorInfo"`, `titleText = "Advisor article"`, `capturesAllInput = true`.
  - `buildItems` returns the number of article slots.
  - `formatFocused` returns the focused slot's content.
  - `selectFocused` activates the focused related concept (existing `ConceptSelected(idx-2)` call).

- [ ] **Step 3-6: Migrate / test / deploy / commit + changelog.**

Commit: `"fix(advisor-info): migrate to Screen.new"`
Changelog: `- Advisor info article closes on Escape; Up/Down cycles slots.`

### Task C.4: TechPopup

**Files:** `src/dlc/UI/InGame/CivBEAccess_TechPopupAccess.lua`

- [ ] **Step 1: Read.** This is the "research complete, pick free tech" popup, NOT the Tech Web.

- [ ] **Step 2: Screen spec:**
  - `name = "TechPopup"`, `titleText = "Choose technology"`, `capturesAllInput = true`.
  - `buildItems` returns available techs.
  - `formatFocused` returns tech name + leaf affinity gain.
  - `selectFocused` calls the engine's tech-selection handler.

- [ ] **Step 3-6: Migrate / test / deploy / commit + changelog.**

Commit: `"fix(tech-popup): migrate to Screen.new"`
Changelog: `- Free-tech selection popup closes on Escape; Up/Down navigates options.`

### Task C.5: TradeRoute (the selection popup, not overview)

**Files:** `src/dlc/UI/InGame/CivBEAccess_TradeRouteAccess.lua`

- [ ] **Step 1: Read.** This is the per-unit "choose trade route destination" popup.

- [ ] **Step 2: Screen spec:**
  - `name = "TradeRoutePopup"`, `titleText = "Choose trade route"`, `capturesAllInput = true`.
  - `buildItems` returns the number of potential destinations.
  - `formatFocused` returns destination + yield summary + turns.
  - `selectFocused` calls the engine's trade-route-creation handler.

- [ ] **Step 3-6: Migrate / test / deploy / commit + changelog.**

Commit: `"fix(trade-route-popup): migrate to Screen.new"`
Changelog: `- Choose-trade-route popup closes on Escape; Up/Down navigates destinations; Enter selects.`

### Task C.6: Tutorial

**Files:** `src/dlc/UI/InGame/CivBEAccess_TutorialAccess.lua`

- [ ] **Step 1: Read.** Tutorial popups are simpler — usually just a single readable body.

- [ ] **Step 2: Screen spec:**
  - `name = "Tutorial"`, `titleText = "Tutorial"`, `capturesAllInput = true`.
  - `buildItems` returns 1 (single tutorial body).
  - `formatFocused` returns the tutorial body text.
  - `selectFocused` dismisses the popup (Enter = "got it").

- [ ] **Step 3-6: Migrate / test / deploy / commit + changelog.**

Commit: `"fix(tutorial): migrate to Screen.new"`
Changelog: `- Tutorial popups close on Escape OR Enter.`

---

## Phase D — Validation pass

### Task D.1: Restart and confirm every migrated screen closes on Escape

This is a manual in-game test — no code changes. Use the trace if anything misbehaves.

- [ ] **Step 1: Restart the game and load a save (or new game).**

- [ ] **Step 2: For each screen, verify:**
  - F2 Economic Overview → open + close
  - F3 Military Overview → open + close
  - F4 Diplomacy Summary → open + close (the previously-crashing one)
  - F5 Quests log → open + close
  - F6 Tech Web → open + close
  - Virtues popup (triggered when culture is available) → open + Escape closes
  - City view (Enter on capital) → open + Escape closes
  - Diplomacy corner → Covert Ops, Artifacts, Trade Route overview → each closes on Escape
  - Production popup (when a city completes a build) → close on Escape
  - Unit Action menu (Tab on a unit) → open, Up/Down navigates, Enter activates, Escape closes
  - Target mode (Move To, Attack) → arrow keys move the cursor, Enter selects, Escape cancels

- [ ] **Step 3: If anything misbehaves, paste the relevant trace lines into a follow-on bug report. Do not fix in this branch unless it is a regression caused by this plan's changes.**

### Task D.2: Update CLAUDE.md gotchas list

**Files:** `CLAUDE.md`

- [ ] **Step 1: Add a new bullet under "Architecture Gotchas"**:

```
- **Hex direction movement must use KeyIsHex* predicates.** The cursor moves on a 6-direction hex; both `Targeting.handleKey` and `WorldViewAccess` use `KeyIsHexNW/NE/W/E/SW/SE(nk, shift)` from `CivBEAccess_Keys.lua`. Do NOT hard-code `Keys.Q`/`Keys.E`/`Keys.VK_NUMPAD*` — those are Windows VK constants that do not match CivBE's actual delivered codes on a no-numpad keyboard. The predicates accept the Civ V Access QEADZC layout AND arrow keys (with Shift on Up/Down for the NW/SW diagonals).
```

- [ ] **Step 2: Commit**

```bash
git add CLAUDE.md
git commit -m "docs: hex-direction predicates are mandatory for cursor / target nav"
```

---

## Phase E — Follow-on stub for special-case screens

These are NOT migrated by this plan and remain on the old hand-written handler pattern. They keep the Escape-consumed bug for their specific flows until a follow-on plan addresses them:

- `CivBEAccess_AdvisorsAccess.lua` — fires from `Events.AdvisorDisplayShow`, not a popup. Needs a non-Screen lifecycle.
- `CivBEAccess_DiplomacyStateAccess.lua` — driven by `LuaEvents.DiplomacyUI_StateChanged`. Needs the same.
- `CivBEAccess_LeaderHeadRootAccess.lua` — full-screen modal, no `OnClose`. Needs a custom engineClose path (probably `Network.SendEndDiplomacy`).

Document these in the next plan's intro as the remaining scope.

---

## Self-Review

**Spec coverage:**
- Target mode arrow keys → Phase A (Tasks A.1–A.5), locked by Task A.2's failing test.
- WorldView baseline cursor arrows → Task A.4 (paired with A.3 because the same predicate fix applies).
- Phase 8 queued popups → Phase B (Tasks B.1–B.5), one per file.
- Phase 8 event-driven popups → Phase C (Tasks C.1–C.6), one per file.
- Validation → Phase D.
- Special-case screens documented as out of scope → Phase E.

**Placeholder scan:** Per-screen build/format functions in Phase B and C reference symbols that already exist in each target file (`_buildSummary`, `_buildVirtues`, `g_Data`, etc.). Each migration task instructs the implementer to READ the file first and identify those helpers. If during execution any helper does not exist as named, the implementer should STOP and report — not invent.

**Type consistency:**
- All Screen specs use the same field names (`name`, `titleText`, `engineClose`, `buildItems`, `formatFocused`, …) per the spec locked in the prior plan.
- All `KeyIsHex*` predicates accept `(nk, shift)` consistently; W/E ignore shift.
- All Phase B tasks use the same ShowHideHandler shell snippet; all Phase C tasks use the same SerialEventGameMessagePopup pattern.

**Known limitation:** Targeting on hex maps inherently has a directional ambiguity for arrows (Up could mean NE or NW). The Shift modifier resolves it, but blind users have to learn that mapping. The intro speech for target mode SHOULD remind the user of the diagonal mapping — this is a small UX add not currently in the plan; could be added by extending Task A.3 to update the `Speech.speakInterrupt((_state.label or "Targeting") .. ".")` line to include a one-time hint. Optional; not blocking.
