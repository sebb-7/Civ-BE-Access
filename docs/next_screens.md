# CivBE-Access — Next Screens Plan
*Last updated: 2026-06-03. Ranked by gameplay value / effort ratio.*

---

## How to read this document

Each section is a self-contained delegation unit:
- **What exists** — game file path (verified against install), current access module if any
- **What's missing** — the specific gap that blocks use
- **Data APIs** — confirmed Lua calls the implementor needs
- **Implementation sketch** — module name, pattern to follow, injector entry, test file
- **Estimate** — new-LOC ballpark (not counting tests)

**Patterns in use:** see `docs/PATTERNS.md` and the "New overlay screens MUST use `Screen.new`" rule in `CLAUDE.md`. Every new InGame popup follows `CivBEAccess_EconomicOverviewAccess.lua` as the template.

**Prerequisite to all diplomacy sub-screen work:** `DiplomacyStateAccess` arrows now work (fixed 2026-06-03). The diplomatic screen is reachable and navigable. Tab-cycling between states is not yet implemented — each state access module will work standalone first, then a Tab-shell can be layered on top.

---

## Priority 1 — Diplomacy states 2–9 (one module per state)

The engine opens `BUTTONPOPUP_DIPLOMACY_OVERVIEW` → `DiplomacyOverview.lua` routes each type to a state sub-context under `Expansion1/UI/InGame/Diplomacy/States/`. Each sub-context has `ContextPtr:SetInitHandler` + `SetShowHandler` + `SetInputHandler`. The access pattern for all of them is:
1. Inject `include("CivBEAccess_DiplomacyXxxAccess")` at the end of the base state file (after `ContextPtr:SetInputHandler`).
2. Wrap `OnShowWindow` (the registered show handler) as the open trigger.
3. `HandlerStack.install()` deferred to first `OnShowWindow` fire (same guard as DiplomacyStateAccess).
4. Use `Screen.new` with `capturesAllInput = false` (keys still reach the engine's Esc handler).
5. For states with an action list (Confrontation, War): mirror the current Actions pattern using `LuaEvents.CivBEAccess_NavKey` + direct `handleKey`.

### 1a. Traits (state 2)

| Item | Value |
|------|-------|
| Game file | `assets/DLC/Expansion1/UI/InGame/Diplomacy/States/DiplomacyState_Traits.lua` |
| Current access | None |
| Gap | Traits list unnavigable; Diplomatic Capital cost and swap button completely silent |

**Data APIs (confirmed from game file):**
```lua
-- self = viewing player; target = selected player in diplo
local traits = targetPlayer:GetPersonalityTraits()
-- Each trait entry has: .Name (TXT_KEY), .Category, .Description, .Level, .IsActive
local cost  = selfPlayer:GetTraitModificationCost()
local dc    = selfPlayer:GetDiplomaticCapital()
-- Locale.Lookup(TXT_KEY) for human-readable name
```

**Speech format per row:** `"<TraitName>. <Category>. Level <N>. <Active/Inactive>."` + on viewing own traits: `"Cost to swap: <N> Diplomatic Capital. You have: <M>."`

**Module:** `CivBEAccess_DiplomacyTraitsAccess.lua` (~100 lines)
**Injector:** `assets\DLC\Expansion1\UI\InGame\Diplomacy\States\DiplomacyState_Traits.lua`, pattern `ContextPtr:SetInputHandler`, marker `pcall(include, "CivBEAccess_DiplomacyTraitsAccess")`
**Test:** `tests/test_diplo_traits.lua` — mock traits table, assert row format, cost line

---

### 1b. Affinity (state 8)

| Item | Value |
|------|-------|
| Game file | `assets/DLC/Expansion1/UI/InGame/Diplomacy/States/DiplomacyState_Affinity.lua` |
| Current access | None |
| Gap | 6-row wheel (3 pure + 3 hybrid) completely silent |

**Data APIs (confirmed from game file):**
```lua
local pid = Players[Game.GetActivePlayer()]:GetID()   -- or selected player
local purity    = Players[pid]:GetAffinityLevel(GameInfo.Affinity_Types["AFFINITY_TYPE_PURITY"].ID)
local supremacy = Players[pid]:GetAffinityLevel(GameInfo.Affinity_Types["AFFINITY_TYPE_SUPREMACY"].ID)
local harmony   = Players[pid]:GetAffinityLevel(GameInfo.Affinity_Types["AFFINITY_TYPE_HARMONY"].ID)
-- Hybrid level = math.min(a, b). Max is 20.
```

**6 rows (fixed order):**
1. `"Harmony, level N of 20."` — mark `Primary.` if highest pure
2. `"Purity, level N of 20."`
3. `"Supremacy, level N of 20."`
4. `"Harmony Supremacy hybrid, level N."` (min of H,S)
5. `"Harmony Purity hybrid, level N."` (min of H,P)
6. `"Purity Supremacy hybrid, level N."` (min of P,S)

**Enter → perk submenu** (v1 scope): push a BaseMenu listing earned perk names for the focused affinity. Perk data is in `m_affinityInfo[affinityEnum]` table the base populates — not directly accessible from outside; must read it from the same Lua state via the `AddUnlock` / perk-instance loop the base file runs. Simpler v1: just say `"Affinity details not yet supported. Press Escape to return."` and expand later.

**Module:** `CivBEAccess_DiplomacyAffinityAccess.lua` (~150 lines)
**Injector:** `assets\DLC\Expansion1\UI\InGame\Diplomacy\States\DiplomacyState_Affinity.lua`, pattern `ContextPtr:SetShutdown\(\s*OnShutdown\s*\)`, marker `pcall(include, "CivBEAccess_DiplomacyAffinityAccess")`
**Test:** `tests/test_diplo_affinity.lua` — 6-row assert, primary marker, hybrid math

---

### 1c. Relationship (state 6)

| Item | Value |
|------|-------|
| Game file | `assets/DLC/Expansion1/UI/InGame/Diplomacy/States/DiplomacyState_Relationship.lua` |
| Current access | None |
| Gap | Relationship level, fear/respect, known civs silent |

**Data APIs (from CLAUDE.md — confirmed):**
```lua
local relInfo     = GameInfo.RelationshipLevels[Game.GetRelationship(targetID, myID)]
local fearStage   = Players[targetID]:GetFearStage(myID)
local respectStage= Players[targetID]:GetRespectStage(myID)
local stage = GameInfo.Stages[stageID]  -- .UIOrder, .Type
```

**Speech format:** `"<Leader>. Relationship: <Level>. Fear: <Stage>. Respect: <Stage>."` — one-shot on show.

**Module:** `CivBEAccess_DiplomacyRelationshipAccess.lua` (~80 lines)
**Test:** `tests/test_diplo_relationship.lua`

---

### 1d. Confrontation (state 7)

| Item | Value |
|------|-------|
| Game file | `assets/DLC/Expansion1/UI/InGame/Diplomacy/States/DiplomacyState_Confrontation.lua` |
| Current access | None |
| Gap | Denounce / Demand / Declare War actions unnavigable |

Same pattern as DiplomacyStateAccess Actions (state 1): wrap `AddAction`, navigate with handleKey. The base file also calls `AddAction` during `Initialize`.

**Module:** `CivBEAccess_DiplomacyConfrontationAccess.lua` (~80 lines, copy of DiplomacyStateAccess pattern)

---

### 1e. Agreements (state 3) + All Services (states 4/5)

| Item | Value |
|------|-------|
| Game files | `DiplomacyState_Agreements.lua`, no War state equivalent |
| Current access | None |
| Gap | Agreement list (active + available) silent |

**Data APIs (from TradeRouteOverview pattern in CLAUDE.md):**
```lua
-- Active agreements: iterate Players[pid]:GetDealList()
-- Each deal has .m_pFromPlayer, .m_pToPlayer, entries array
```

One-shot summary on show (no navigation for v1): `"Agreements. N active. Open Borders with X, Research Agreement with Y."` — list the top few by name.

**Module:** `CivBEAccess_DiplomacyAgreementsAccess.lua` (~100 lines)

---

### 1f. War (state 9)

| Item | Value |
|------|-------|
| Game file | `assets/DLC/Expansion1/UI/InGame/Diplomacy/States/DiplomacyState_War.lua` |
| Current access | None |

One-shot summary: `"War with <Leader>. War score: N. Turns at war: N."` + peace/demand action list navigation same as Confrontation.

**Module:** `CivBEAccess_DiplomacyWarAccess.lua` (~80 lines)

---

## Priority 2 — Personality Traits (Diplomatic Capital spender)

| Item | Value |
|------|-------|
| Game file | Lives inside `DiplomacyState_Traits.lua` (state 2) — Traits IS the personality picker in Rising Tide |
| Current access | None (blocked by 1a above) |
| Gap | After 1a is done, the Enter key on a trait row needs to fire the swap |

**Data APIs:**
```lua
player:SpendDiplomaticCapitalForTrait(traitID)   -- action button in base UI
player:GetDiplomaticCapital()
player:GetTraitModificationCost()
```

**This is delivered as Enter on a focused row in Traits (1a)**, not a separate screen. Not a new module; an enhancement to `CivBEAccess_DiplomacyTraitsAccess.lua`. Add `selectFocused` to the Screen.new subclass that:
1. Checks if trait is own and swappable
2. Speaks `"Spend N Diplomatic Capital to swap to <TraitName>? Press Enter to confirm, Escape to cancel."`
3. Pushes a yes/no confirmation submenu via BaseMenu

**Estimate:** +40 lines to the Traits module

---

## Priority 3 — Virtues browse mode fix

| Item | Value |
|------|-------|
| Game file | `assets/DLC/Expansion1/UI/InGame/Popups/VirtuesPopup.lua` |
| Current access | `CivBEAccess_VirtuesPopupAccess.lua` — picker mode works |
| Gap | When **nothing is adoptable** (no virtue branch unlocked yet or all branches full), the popup opens with an empty list and the screen just says nothing. `EventPoliciesDirty` doesn't rebuild. |

**Fix (not a new module):** In `CivBEAccess_VirtuesPopupAccess.lua`, the `buildItems` callback already calls `_buildVirtues()`. The issue is:
1. `emptyText` is not set on the Screen.new — add `emptyText = "No virtues available. Earn more Culture to unlock branches."`.
2. `Events.EventPoliciesDirty` fires when the player earns enough culture to unlock a branch mid-popup. Add a listener that calls `screen:rebuild()` if the screen is open.

**Estimate:** ~15 lines in existing file.

---

## Priority 4 — Affinity Overview (standalone from TopPanel)

Separate from the Diplomacy-path Affinity above. When you click your own affinity icons in the top panel, `BUTTONPOPUP_AFFINITY_OVERVIEW` fires → `DiplomacyOverview.lua` routes to the Affinity wheel state for the active player. **This is already covered by 1b** — the same `CivBEAccess_DiplomacyAffinityAccess.lua` module handles it. No separate module needed.

Update `screen_inventory.md` row to reflect this once 1b is done.

---

## Priority 5 — Notification Log (F7)

| Item | Value |
|------|-------|
| Game file | `assets/UI/InGame/Popups/NotificationLogPopup.lua` (base only — no Expansion1 override) |
| Current access | `PopupAccessibilityService` announces the popup label ("Notification log.") but no row navigation |
| Gap | No `Screen.new` wrapping; player cannot browse logged notifications |

**Architecture:** `BUTTONPOPUP_NOTIFICATION_LOG` — queued popup. Unlike diplomacy states, this has its own Lua context that receives key events directly. Follow the EconomicOverview pattern exactly.

**Data source:** The base file populates a `NotificationInstanceManager` with rows. Each row has a label string set to the notification text. Access via: wrap `AddNotificationToTable(notificationID, ...)` to capture items as they are added, or iterate `g_Notifications` (the table the base uses internally).

**Module:** `CivBEAccess_NotificationLogAccess.lua` (~120 lines)
**Injector:** `assets\UI\InGame\Popups\NotificationLogPopup.lua`, pattern `ContextPtr:SetShowHideHandler`, marker `pcall(include, "CivBEAccess_NotificationLogAccess")`
**Note:** No Expansion1 override exists for this file — base only.

---

## Priority 6 — Victory Progress (F8)

| Item | Value |
|------|-------|
| Game file | `assets/UI/InGame/Popups/VictoryProgress.lua` (base only) |
| Current access | None |
| Gap | All three victory tracks (Contact, Harmony, Supremacy/Purity) silent |

**Data APIs:**
```lua
-- Victory progress is tracked via quests. Each victory quest has objectives.
-- Use GameInfo.Quests to find the three victory quests:
--   QUEST_VICTORY_CONTACT, QUEST_VICTORY_TRANSCENDENCE (Harmony),
--   QUEST_VICTORY_EMANCIPATION (Supremacy), QUEST_VICTORY_PROMISED_LAND (Purity)
local q = Players[Game.GetActivePlayer()]:GetQuestByType("QUEST_VICTORY_CONTACT")
-- q:GetObjectives() → list with .Progress, .Required
```

**Speech format (3 rows):** `"Contact: <N> of <M> objectives complete."`, `"Harmony: <N>% progress."`, etc.

**Module:** `CivBEAccess_VictoryProgressAccess.lua` (~100 lines)
**Injector:** `assets\UI\InGame\Popups\VictoryProgress.lua`

---

## Priority 7 — DiploTrade (offer/demand screen)

| Item | Value |
|------|-------|
| Game file | `assets/DLC/Expansion1/UI/InGame/LeaderHead/DiploTrade.lua` + `assets/UI/InGame/LeaderHead/DiploTrade.lua` |
| Current access | None — DiploTrade screen completely inaccessible |
| Gap | Offer panel and demand panel both unnavigable; no way to add/remove items |

**Architecture note:** DiploTrade is a child context inside the LeaderHead. It runs in its own Lua VM, has `ContextPtr:SetInputHandler` registered. Follow EconomicOverview pattern with Left/Right to switch panels (Offer ↔ Demand) and Up/Down to browse items within a panel.

**Data APIs (to probe — not yet confirmed):**
```lua
-- Panel items are in Controls.OfferTable and Controls.DemandTable
-- Each item row has a label and a +/- button
-- Use wrap of the base `AddDealItem(panel, item)` function to capture items
```

**Module:** `CivBEAccess_DiploTradeAccess.lua` (~180 lines)
**Injector:** BOTH `assets\DLC\Expansion1\UI\InGame\LeaderHead\DiploTrade.lua` AND `assets\UI\InGame\LeaderHead\DiploTrade.lua`
**Estimated effort:** Medium-high — dual-panel navigation, need to probe item-list API before implementing

---

## Priority 8 — LeaderHead Root (conversation wrapper)

| Item | Value |
|------|-------|
| Game file | `assets/DLC/Expansion1/UI/InGame/LeaderHead/LeaderHeadRoot.lua` |
| Current access | `CivBEAccess_LeaderHeadRootAccess.lua` exists (523 lines) — data collectors written, ShowHideHandler skeleton present |
| Gap | **Not injected** — no injector entry exists. Module is dead code. |

**Fix:** Add injector entry:
```python
{
    "path": "assets\\DLC\\Expansion1\\UI\\InGame\\LeaderHead\\LeaderHeadRoot.lua",
    "pattern": r"ContextPtr:SetInitHandler\(Initialize\)",
    "marker": "pcall(include, \"CivBEAccess_LeaderHeadRootAccess\")",
    "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_LeaderHeadRootAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR LeaderHeadRoot include: \" .. tostring(_acc_err)) end"
}
```
Then verify and fix the module itself — it currently calls `HandlerStack.install()` at load time (violation of CLAUDE.md §2026-05-28 rule). The full module needs a show-trigger guard and MODAL_ACTIVE fire.

**Estimated effort:** Low for the injector wire-up; Medium to fix the module's install timing and test all 9 collected data paths.

---

## Priority 9 — Orbital View (Shift+O)

| Item | Value |
|------|-------|
| Game file | No separate screen — toggled by `Events.SerialEventSetOrbitalView(bActive)` in WorldView |
| Current access | Mode-enter speech done (`INTERFACEMODE_LAUNCH_ORBITAL_UNIT` etc. via Speech.lua) |
| Gap | (a) Shift+O toggle itself never announces; (b) No orbital-layer scanner: which tiles have orbital units, coverage zones, threat |

**Part A — toggle speech:**
In `CivBEAccess_WorldViewAccess.lua` or `CivBEAccess_InGame_Boot.lua`:
```lua
pcall(function()
    Events.SerialEventSetOrbitalView.Add(function(bActive)
        if bActive then
            Speech.announce("overlay_event", { overlayId = "orbital_view", eventId = "orbital_view_active" }, { queued = true })
        else
            Speech.announce("overlay_event", { overlayId = "orbital_view", eventId = "orbital_view_inactive" }, { queued = true })
        end
    end)
end)
```
Add render entries for those eventIds in Speech.lua. **~20 lines.**

**Part B — orbital scanner bucket:** Already scaffolded in `CivBEMap_Scanner.lua` (`orbital_coverage`, `orbital_influence` categories). What's needed: fill the bucket with actual plots that have orbital units/coverage using `Map.GetAllPlots()` → `plot:GetNumOrbitalUnitSlots()` / `plot:GetOrbitalUnitCount()` — probing required. Add to existing scanner category builders.

---

## Priority 10 — Diplomatic Capital readout

| Item | Value |
|------|-------|
| Where | `DiplomacyState_Traits.lua` (state 2) top-panel button and within the Traits state |
| Current access | TopPanel announces the DC value via the existing `player_diplomatic_capital` announce kind in `CivBEAccess_WorldViewAccess.lua` (if it exists) |
| Gap | Unclear — verify whether `Ctrl+D` or equivalent chord already announces DC, or whether it needs to be added |

**Check first:** Grep `GetDiplomaticCapital` in `CivBEAccess_WorldViewAccess.lua` and `CivBEAccess_MapCursor.lua`. If the F-key shortcut `BUTTONPOPUP_DIPLOMACY_OVERVIEW` + Data2=active player already routes through the now-working Traits state, DC is announced there. If a standalone quick-read is needed:

Add to the existing `Ctrl+[key]` chord block in WorldViewAccess:
```lua
-- Ctrl+D → read Diplomatic Capital
local dc  = Players[Game.GetActivePlayer()]:GetDiplomaticCapital()
local net = Players[Game.GetActivePlayer()]:GetNetDiplomaticCapitalPerTurn()
Speech.announce("player_diplomatic_capital", { dc = dc, net = net })
```
Add render entry. **~15 lines total.**

---

## Priority 11 — Space / Production popup doesn't capture Space (known bug)

User-reported: pressing Space inside the Production popup ends the turn (falls through to vanilla end-turn handler) instead of being consumed.

**File:** `CivBEAccess_ProductionPopupAccess.lua`

**Fix:** Find the `selectFocused` / `onExtraKey` key map and add `VK_SPACE` + `KeyIsSpace`-equivalent (empirical code 100) to queue the focused item. Check whether the base `ProductionPopup.lua` expects a button click or a direct `CityQueueProduction()` call.

---

## Not-a-screen items (done when the nearest screen is done)

| Item | Where to add | Notes |
|------|-------------|-------|
| Stack index on unit cycle | `CivBEAccess_UnitActions.lua` | Says "3 of 5 owned" when cycling a multi-unit tile |
| Enemy unit inspect (Shift+/) | `CivBEAccess_WorldViewAccess.lua` | Reads enemy unit snapshot for plot under cursor |
| Promotion event speech | `CivBEAccess_EventSpeech.lua` | Hook `GameEvents.UnitPromoted`; speak name + promotion |
| Save menu keyboard | Locate `SaveMenu.lua` or equivalent; likely `Menus/` subfolder | Low priority |

---

## Verified non-existent (do not implement)

| Item | Status |
|------|--------|
| Expedition / Dig Site popup | No UI file exists in install — confirmed 2026-05-28 |
| Spoils of War / Reparations popup | No UI file exists |
| Diplomatic League / World Congress | Does not exist in CivBE/RT |
| `DiploCapitalMenu.lua` | Does not exist — DC is accessed through DiplomacyOverview (Traits state) |
| Floating City keyboard | Niche; MOVE_CITY interface mode spoken; no separate screen |

---

## Implementation order recommendation

```
1a Traits   →  1b Affinity  →  3 Virtues-empty  →  8 LeaderHead wire-up
     ↓               ↓
1c Relation  1d Confront    →  5 Notif Log  →  6 Victory
     ↓
1e Agreements  1f War       →  7 DiploTrade (hardest; probe first)
                             →  9a Orbital toggle (easy)
                             →  10 DC read (verify first, may already work)
                             →  11 Space in Production (small fix)
```

Traits (1a) is the prerequisite for Diplomatic Capital spend (2) and Confrontation action pattern (1d). Affinity (1b) unblocks the TopPanel affinity icon flow. LeaderHead wire-up (8) is the quickest win — the module is already written, just needs the injector entry and a timing fix.
