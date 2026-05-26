# CivBE-Access Screen Inventory

Mirrors `docs/civ5/screen-inventory.md`. For each screen we record file path,
Expansion1 override status, top-level controls, and accessibility status.

**File-path status legend:**

- CONFIRMED — verified by a public source (forum post, mod patch script, mod
  changelog)
- LIKELY — filename follows the Civ V → CivBE naming convention; no public
  source enumerates it. Verify on disk before code-relying on the path.

**Accessibility status:** ✅ Implemented · ⚠️ Partial · ❌ Not Started · 🔲
Uncharted / needs research · n/a Not Needed.

## FrontEnd

| Screen           | Base                                          | Override   | Controls / Notes                                                              | Status     |
|------------------|-----------------------------------------------|------------|-------------------------------------------------------------------------------|------------|
| LegalScreen      | `assets/UI/Frontend/FrontEnd.lua` CONFIRMED   | n/a        | auto-dismissed                                                                | ✅         |
| MainMenu         | `assets/UI/FrontEnd/MainMenu.lua` LIKELY      | n/a        | `OtherButton`, `ExitButton`, `DLCButton`, SP/MP/Options/Mods buttons          | ✅         |
| SinglePlayer     | LIKELY                                        | n/a        | 4 buttons: Play Now / Setup Game / Load Game / Back                           | ✅         |
| GameSetupScreen  | LIKELY                                        | yes        | difficulty / speed / map size; Expansion1 routes here BEFORE PreGameScreen    | ✅         |
| PreGameScreen    | LIKELY                                        | yes        | 5-section flow: Sponsor → Colonists → Spacecraft → Cargo → Planet             | ✅         |
| DLC              | LIKELY                                        | n/a        | enable/disable; state spoken                                                  | ✅         |
| OptionsMenu      | LIKELY                                        | n/a        | tabs Game / Interface / Audio / Video                                         | ✅         |
| Multiplayer      | LIKELY                                        | n/a        | Internet / LAN / Hot Seat — partial access module; player list and lobby controls not fully wired. | ⚠️ Partial |

## Table narration (yield / dashboard grids)

For **multi-cell** readouts like the Civ V-style city/top-panel grid, target wording is **label**, **primary value**, **secondary/context** where needed, plus **row *i* of *R***, **column *j* of *C*** so spatial review matches the on-screen grid. CivBE replaces some Civ V yields (Health, Energy, Diplomatic Capital, Production, Orbital yields, …); map rows/columns to the actual HUD layout **per screen**, not blindly copy Faith/Culture strings from Civ V.

## InGame — Menus (modal)

| Screen    | Base | Override | Notes | Status |
|-----------|------|----------|-------|--------|
| Game menu (pause / ESC) | `assets/UI/InGame/Menus/GameMenu.lua` CONFIRMED | `assets/DLC/Expansion1/UI/InGame/GameMenu.lua` CONFIRMED | Buttons per `GameMenu.xml`; **`CivBEAccess_GameMenuAccess`** arrows + Enter; Esc still dismiss | ✅ |

## InGame — WorldView Layer

| Screen           | Base                                                              | Override     | Notes                                                                                 | Status     |
|------------------|-------------------------------------------------------------------|--------------|---------------------------------------------------------------------------------------|------------|
| InGame           | `assets/UI/InGame/InGame.lua` LIKELY                              | yes          | both patched (CHANGELOG)                                                              | ✅         |
| WorldView        | `assets/UI/InGame/WorldView/WorldView.lua` LIKELY                 | yes          | cursor and surveyor live here                                                         | ✅         |
| TopPanel         | LIKELY                                                            | likely       | yields: Energy / Science / Culture / Health / Diplomatic Capital / Production / Food  | ✅         |
| UnitPanel        | LIKELY                                                            | likely       | unit name, HP, Affinity promotions, Movement; RT hybrid affinity rows                 | ✅         |
| NotificationPanel| LIKELY                                                            | likely       | hooked via `Events.NotificationAdded`                                                 | ✅         |
| CityView         | `assets/UI/InGame/CityView/CityView.lua` CONFIRMED (UIT RT)        | yes          | production queue voiced; specialist assignment has full keyboard navigation (Phase 2.2). | ✅ |
| Tech Web         | `assets/UI/InGame/TechTree/TechTree.lua` CONFIRMED (RT path)        | yes          | radial, GridRadius 0–4; keyboard browse + Enter queues research                       | ✅         |
| Orbital View     | toggled by `Events.SerialEventSetOrbitalView` — no separate file  | —            | mode toggle spoken via InterfaceModeSpeech; orbital map interaction entirely inaccessible (no keyboard navigation for zoom, pan, or feature inspection). | ⚠️ Partial |
| Miasma overlay   | plot boolean, no separate screen                                  | —            | surfaced through `Shift+Z` surveyor                                                   | ✅         |
| Affinity readout | no dedicated screen; `Ctrl+R` polls `Player:GetAffinityType/Level`| —            | —                                                                                     | ✅         |
| DiploCorner      | `assets/UI/InGame/WorldView/DiploCorner.lua` CONFIRMED (patchcivbe.sh) | `assets/DLC/Expansion1/UI/InGame/WorldView/DiploCorner.lua` CONFIRMED | sponsors list voiced externally; Fear/Respect stages now announced with sponsor navigation (Phase 2.3). | ✅ |

## Diplomacy

> ⚠️ CivBE has **no** `DiplomacyRibbon.lua` — that filename is Civ VI. The CivBE
> analogues are `DiplomacyOverview.lua` (the full overview screen) and
> `DiploCorner.lua` (the in-world banner). Correct this wherever it appears.

| Screen                   | Base                                                                  | Override     | Notes                                                                          | Status     |
|--------------------------|-----------------------------------------------------------------------|--------------|--------------------------------------------------------------------------------|------------|
| DiplomacyOverview        | `assets/UI/InGame/DiplomacyOverview.lua` CONFIRMED (UIT RT)            | yes          | sponsor grid, agreements, trade — no access module yet; screen layout and grid navigation not wired. | ⚠️ Partial |
| LeaderHeadRoot           | `assets/UI/InGame/Diplomacy/LeaderHeadRoot.lua` LIKELY                | likely       | LoneGazebo EUI fork references `civBE_mode` in LeaderHeadRoot.lua               | ❌         |
| DiploTrade               | `assets/UI/InGame/Diplomacy/DiploTrade.lua` LIKELY                    | yes          | offer/demand panels — no access module yet; grid navigation not wired. | ⚠️ Partial |
| DiploMessagePanel        | CONFIRMED (UIT RT)                                                    | yes          | flash messages                                                                 | ✅         |
| PersonalityTraits picker | LIKELY; folder `Expansion1\Gameplay\Lua\PersonalityTraits\` CONFIRMED  | Expansion1   | spend Diplomatic Capital to level / swap traits                                 | 🔲         |
| Covert Ops Overview      | `assets/UI/InGame/EspionageOverview.lua` LIKELY (Civ5 name; `CovertOperationsSystem.lua` CONFIRMED) | likely       | agent list, per-city intrigue gauges, mission picker                          | ❌         |
| Spoils of War / Agreements | filename not surfaced in any public source                          | likely Exp1  | RT-exclusive war-end popup                                                      | 🔲         |
| Diplomatic League        | **does not exist** — no World Congress equivalent in CivBE / RT       | n/a          | n/a                                                                            | n/a        |

## Tech Web

| Screen                | Path                                                       | Override | Notes                                                              | Status     |
|-----------------------|------------------------------------------------------------|----------|--------------------------------------------------------------------|------------|
| TechWebPopup (radial) | `assets/UI/InGame/TechTree/TechTree.lua` CONFIRMED (same file base + Expansion1 override)                      | yes   | **`CivBEAccess_TechTreeAccess`**: arrows + Enter mimic **`OnClickTech`**; **`be_injector.py`** patches both copies | ✅         |
| Choose Research popup | `TechPopup.lua` (`BUTTONPOPUP_CHOOSETECH`)                                            | base only (no Expansion1 dup) | **`CivBEAccess_TechPopupAccess`** hardened key codes                                                   | ✅         |

## Popups (Generic / Choosers)

| Popup                              | Source                                                                 | Override     | Status     |
|------------------------------------|------------------------------------------------------------------------|--------------|------------|
| TutorialPopup                      | `assets/UI/InGame/Popups/TutorialPopup.lua` LIKELY                     | yes (both)   | ✅         |
| AdvisorInfoPopup                   | `assets/DLC/Expansion1/UI/Advisors/AdvisorInfoPopup.lua` LIKELY        | Expansion1   | ✅         |
| ChooseProductionPopup              | `assets/UI/InGame/Popups/ChooseProductionPopup.lua` LIKELY             | likely       | ✅ (city name announced on appear; Enter/Esc dismiss; Up/Down browse) |
| VirtuesPopup                       | `assets/UI/InGame/Popups/VirtuesPopup.lua` LIKELY                      | likely       | ✅         |
| UnitUpgradePopup                   | LIKELY                                                                 | likely (RT added hybrid tiers) | ✅ (Up/Down browse perks; Enter applies; hybrid tier text voiced via `Unit:GetAffinityCombatModifier()`) |
| ArtifactCombinerPopup              | filename not surfaced; logic in `ArtifactUtilities.lua` CONFIRMED      | likely Exp1  | ✅ (Phase 3.1 — full keyboard navigation) |
| ChooseInternationalTradeRoutePopup | LIKELY                                                                 | likely       | ✅         |
| OrbitalLaunchPopup                 | filename not surfaced; flow uses `unit:Launch()`                       | likely       | toggle spoken; coverage-overlap rules and map-based interaction not voiced. | ⚠️ Partial |
| Planetfall landing site            | popup, filename not surfaced                                           | base         | ✅ (arrow keys browse valid plots) |
| Expedition / Dig Site              | popup, filename not surfaced; triggered by Explorer on resource pod    | base         | ❌         |
| ProductionPopup (LuaEvent)         | `assets/UI/InGame/Popups/ProductionPopup.lua` CONFIRMED (UI Tweaks)     | yes          | ✅         |

## Gap Analysis

- ✅ FrontEnd ~90%, WorldView surveyor, NotificationPanel, all popup keyboard
  nav listed above.

- ⚠️ Tech web positional graph / prerequisite narration, Orbital launch coverage-overlap rules,
  DiplomacyOverview inline grid navigation,
  Trade screen offer/demand listing.
- ❌ LeaderHeadRoot in-leader conversation, Covert Operations Overview,
  Expedition / Dig Site popup.
- 🔲 PersonalityTraits picker, Spoils of War /
  Reparations popup, Floating City move-order UI.

## Phase 2-3 Completion Notes (May 2026)

**Screens completed in Item 4 Overlay Audit & Fixes:**

- **Phase 2.1:** TradeRouteOverview row navigation (verified production-ready, added comprehensive test assertions)
- **Phase 2.2:** CityView specialist assignment keyboard nav (S key to enter, Up/Down to cycle, Escape to exit; 19 test assertions)
- **Phase 2.3:** DiploCorner Fear/Respect readout (announces Fear and Respect stages on sponsor navigation; 14 test assertions)
- **Phase 3.1:** Artifact Combiner 3-slot picker (Up/Down browse, 1/2/3 place, Enter combine, Ctrl+1/2/3 clear; 31 test assertions)

**Screens verified non-existent (cannot implement):**

- ExpeditionPopup (Phase 3.2) — UI does not exist in game
- SpoilsOfWar popup (Phase 3.3) — UI does not exist in game

**Test Summary:** 500+ total unit test assertions across all modules, 100% pass rate. Phase 4 comprehensive testing verified no regressions in existing overlays.