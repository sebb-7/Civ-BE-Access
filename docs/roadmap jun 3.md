# CivBE-Access roadmap — 3 June 2026

This document updates the **Accessibility Coverage Audit** plan (`accessibility_coverage_audit_c67b5fd6.plan.md` in your Cursor plans folder) with work completed through **3 June 2026**. Use it with [`docs/roadmap-checklist.md`](roadmap-checklist.md), [`docs/PATTERNS.md`](PATTERNS.md), [`docs/screen_inventory.md`](screen_inventory.md), and [`CHANGELOG.md`](../CHANGELOG.md).

**Scope of this pass:** Global coverage, event routing, scanner cognition stack, speech ingress, and regression hardening — not full screen-track Phase 0–3 completion.

---

## Executive summary

| Track | Audit finding (original) | Status after Jun 3 work |
|-------|--------------------------|-------------------------|
| **Gameplay cognition** | Tab menu mirrored `GameInfoActions` only; no UnitTruth, landmarks, orbital modes, rich dossier | **Largely addressed** — `UnitTruth` + `ActionCollector`, landmarks/orbital in menu, scanner plot buckets, `unit_dossier` speech |
| **Event / speech routing** | `GameEvents` and overlays spoke directly; risk of duplicate or silent state | **Addressed** — `EventStream` normalizes engine events; `EventSpeech` is sole GameEvents→speech bridge; popups stay in `EventPopupService` |
| **Scanner** | No expedition/orbital/neutral buckets; browser spoke locally | **Addressed** — `ScannerContext` + `ScannerNav` + intent subcats; categories in `CivBEMap_Scanner` |
| **Screen / popup track** | Diplomacy modal bridge, virtues browse, F8/F4 grids, orbital view speech | **Mostly open** — same Phase 0–3 backlog as audit |

---

## Current architecture (built)

Deterministic pipeline; no parallel AI or UI redesign layer.

```mermaid
flowchart TB
  subgraph input [Input]
    HS[HandlerStack]
    SN[ScannerNav]
    UA[UnitActions / MapCursor]
  end
  subgraph cognition [Cognition]
    UT[UnitTruth.resolve]
    AC[ActionCollector.collect]
    SC[ScannerContext hierarchy]
    WV[WorldVisibility]
  end
  subgraph events [Events]
    GE[GameEvents hooks]
    ES[EventStream emit/dedupe]
    EP[EventPopupService popups]
    EVS[EventSpeech]
  end
  subgraph speech [Speech]
    SP[Speech.announce / render]
    MB[MessageBuffer]
  end
  HS --> SN
  SN --> SC
  SC --> WV
  UA --> AC
  AC --> UT
  GE --> ES
  ES --> Consistency[SystemConsistency]
  Consistency --> EVS
  EP --> SP
  EVS --> SP
  UA --> SP
  SP --> MB
```

**Boot order** ([`CivBEAccess_InGame_Boot.lua`](../src/dlc/UI/InGame/CivBEAccess_InGame_Boot.lua)): `WorldVisibility` → map/scanner stack → `Unit` → `UnitTruth` → `SystemConsistency` → `ActionCollector` → `EventStream` → `EventSpeech` → `GameEvents` → `UnitActions`. Turn speech removed from boot (owned by `EventStream`).

**Invariant:** `speakInterrupt` / `speakQueued` / `SpeakAccessible` only in [`CivBEAccess_Speech.lua`](../src/dlc/UI/FrontEnd/CivBEAccess_Speech.lua) (FrontEnd + InGame copies); other modules use `Speech.announce(kind, data)`.

---

## Completed — global coverage & cognition (Jun 3)

### New modules (untracked until committed)

| Module | Role |
|--------|------|
| [`CivBEAccess_Unit.lua`](../src/dlc/UI/InGame/CivBEAccess_Unit.lua) | Structured `rawSnapshot` / `snapshot` (IDs and keys, no locale strings in core) |
| [`CivBEAccess_UnitTruth.lua`](../src/dlc/UI/InGame/CivBEAccess_UnitTruth.lua) | Visibility + `Game.CanHandleAction` reconciliation; `actionRecords()`; generation bump |
| [`CivBEAccess_ActionCollector.lua`](../src/dlc/UI/Shared/CivBEAccess_ActionCollector.lua) | `collect(unit)` → UnitTruth records |
| [`WorldVisibility.lua`](../src/dlc/UI/Shared/WorldVisibility.lua) | Plot visibility classes for fog-gated scanner/events |
| [`CivBEAccess_ScannerContext.lua`](../src/dlc/UI/InGame/CivBEAccess_ScannerContext.lua) | Backends → fog → sort → hierarchy; `invalidate(epoch)`, `fingerprint()` |
| [`CivBEAccess_ScannerNav.lua`](../src/dlc/UI/InGame/CivBEAccess_ScannerNav.lua) | Navigation via context only; empty subcategory → nav speech |
| [`CivBEAccess_ScannerHandler.lua`](../src/dlc/UI/InGame/CivBEAccess_ScannerHandler.lua) | Key routing into scanner nav |
| [`CivBEMap_ScannerIntent.lua`](../src/dlc/UI/InGame/CivBEMap_ScannerIntent.lua) | Settler/worker recommendation nodes |
| [`CivBEMap_Recommendations.lua`](../src/dlc/UI/InGame/CivBEMap_Recommendations.lua) | Plot scoring for intent |
| [`CivBEMap_ScannerCore.lua`](../src/dlc/UI/InGame/CivBEMap_ScannerCore.lua) | Optional category extensions |
| [`CivBEAccess_EventStream.lua`](../src/dlc/UI/InGame/CivBEAccess_EventStream.lua) | Normalize GameEvents; dedupe; batches; **no speech** |
| [`CivBEAccess_EventSpeech.lua`](../src/dlc/UI/InGame/CivBEAccess_EventSpeech.lua) | Sole GameEvents → `Speech.announce`; uses `Consistency.shouldSpeak` |
| [`CivBEAccess_SystemConsistency.lua`](../src/dlc/UI/Shared/CivBEAccess_SystemConsistency.lua) | UnitTruth-before-events, scanner epoch, batch freeze, speech dedupe, replay fingerprint |

### Modified behavior (existing modules)

| Area | Change |
|------|--------|
| [`CivBEAccess_GameEvents.lua`](../src/dlc/UI/InGame/CivBEAccess_GameEvents.lua) | Side effects only (selection, cursor, menu dismiss); forwards to `EventStream`; no direct `Speech.announce` |
| [`CivBEAccess_UnitActions.lua`](../src/dlc/UI/InGame/CivBEAccess_UnitActions.lua) | Tab menu via `ActionCollector`; landmark `HandleLandmarkAction`; orbital interface modes; `Speech.announce("unit_dossier", …)` |
| [`CivBEMap_Scanner.lua`](../src/dlc/UI/InGame/CivBEMap_Scanner.lua) | Categories: `expedition_sites`, `orbital_coverage`, `orbital_influence`, `neutral_units`; semantic nodes for browser |
| [`CivBEAccess_MessageBuffer.lua`](../src/dlc/UI/InGame/CivBEAccess_MessageBuffer.lua) | Hooks `Speech.announce` + `Speech.say` |
| [`CivBEAccess_Speech.lua`](../src/dlc/UI/FrontEnd/CivBEAccess_Speech.lua) | New kinds: turn, research, city/unit/virtue/diplomacy, scanner placeholders |
| [`CivBEAccess_HandlerStack.lua`](../src/dlc/UI/Shared/CivBEAccess_HandlerStack.lua) | Cross-state screen peek (prior work; still active) |
| FrontEnd access modules | Speech via `announce` / overlay patterns (batch in git) |
| [`CivBEAccess_QuickStart.lua`](../src/dlc/UI/FrontEnd/CivBEAccess_QuickStart.lua) | Keyboard setup bypassing crashing vanilla setup VMs |
| **`CivBEAccess_InterfaceModeSpeech.lua`** | **Removed and re-homed** — `Events.InterfaceModeChanged` is now hooked directly in [`CivBEAccess_Speech.lua:1171–1185`](../src/dlc/UI/FrontEnd/CivBEAccess_Speech.lua) and announces `interface_mode_move_city`, `interface_mode_launch_orbital`, and `interface_mode_orbital_attack` (covers `INTERFACEMODE_ORBITAL_ATTACK` + `INTERFACEMODE_CITY_ORBITAL_ATTACK`). Render branches at lines 939–944. |

### Audit gameplay items — mapped to done / partial

| Audit ID | Item | Status |
|----------|------|--------|
| **gp0-action-collector** | Unified ActionCollector + worker/build at 0 moves | **Done** — UnitTruth legality; relaxed filters in truth layer |
| **gp1-unit-inspect** | UnitInspectAdapter / rich dossier | **Partial** — `unit_dossier` + snapshot; no separate Shift+Slash enemy panel |
| **gp1-expedition-scanner** | Expedition scanner + landmark actions | **Done** — scanner category + landmark records in menu |
| **B5 scanner** | Expedition, orbital plots, neutral units | **Done** |
| **B2 landmarks** | HandleLandmarkAction in Tab menu | **Done** |
| **B2 orbital modes** | Launch / strike in menu | **Done** — menu + ALT types; interface-mode enter speech re-homed into `CivBEAccess_Speech.lua` (see "Modified behavior" row for `InterfaceModeSpeech`) |
| **B4 stack speech** | Stack index on cycle | **Partial** — verify in-game; Enter picker enhanced in UnitActions pass |
| **Global speech** | announce-only outside Speech.lua | **Done** + `tests/test_global_coverage.lua` |
| **EventStream** | Canonical GameEvents gateway | **Done** + `tests/test_event_stream.lua` |
| **Consistency** | Cross-layer regression | **Done** + `tests/test_system_consistency.lua` |

### Tests added (untracked)

- `tests/test_global_coverage.lua`
- `tests/test_event_stream.lua`
- `tests/test_system_consistency.lua`
- `tests/test_scanner_context.lua`, `test_scanner_handler.lua`, `test_scanner_intent.lua`
- `tests/test_unit_truth.lua`, `test_world_visibility.lua`
- Wired in `tests/run.lua`

Run: `.\test.ps1` or `lua tests/run.lua`. Some suites in `run.lua` still fail for **pre-existing** reasons (MainMenu deferred speech, TechTree load in harness, etc.) — treat new suites as the gate for this pass.

### Deploy

After DLC changes: `prep_game.ps1` / `deploy_dlc.py`, restart game. Proxy monitor must honor `[Speech] interrupt=` hints (see CHANGELOG).

---

## Still open — screen track (from audit)

Legend: unchanged priority from original Phase 0–3 plan.

### Phase 0 — Architectural blockers

| Task | Status | Notes |
|------|--------|-------|
| **NonQueuedPanelAdapter** + DiplomacyState modal from WorldView on real visibility | **Open** | `DiplomacyStateAccess` still avoids firing `ModalActive` from passive VM; WorldView has `CivBEAccess_ModalActive` listener but bridge incomplete |
| Screen registry + ghost handlers (Virtues, Production) | **Partial** | Screen registry + TickPump exist; virtues browse/ghost handler not fixed |
| Reconcile `screen_inventory.md` | **Open** | LeaderHead/Covert/orbital rows still stale |
| TextSanitize follow-up | **Open** | [`FOLLOWUP_textsanitize_and_tests.md`](FOLLOWUP_textsanitize_and_tests.md) |

### Phase 1 — High-information screens

| Task | Status |
|------|--------|
| Virtues **browse** mode + `EventPoliciesDirty` rebuild | **Open** — picker-only list when nothing adoptable |
| Diplomacy Overview (F4) grid | **Open** |
| LeaderHeadRoot inject + wire collectors | **Open** — boot-only scaffold |
| Diplomacy states 2–9 | **Open** |
| Orbital: **InterfaceModeSpeech** + Shift+O + coverage speech | **Partial** — mode-enter speech done in `CivBEAccess_Speech.lua` (move_city, launch_orbital, orbital_attack). Shift+O view toggle and full coverage speech still open. |
| DiploTrade dual-list | **Open** |

### Phase 2 — Progression systems

| Task | Status |
|------|--------|
| Victory Progress (F8) | **Open** — `EventStream` may hook test victory; no navigable screen |
| Notification log (F7) navigable | **Partial** — `PopupAccessibilityService` collects lines; not full `Screen.new` |
| Affinity Overview popup | **Open** |
| Tech Web prereq/position speech | **Partial** |
| CityView production queue + plot assign | **Partial** |
| Scanner orbital buckets | **Done** (Phase 2 item satisfied early) |

### Phase 3 — Late-game / optional

Personality traits, floating city keyboard, Save menu, MP lobby, HealthInfo tab, EnemyUnitPanel, doc inventory — all **open** per original audit.

---

## Still open — gameplay polish

| Item | Severity | Notes |
|------|----------|-------|
| Re-home **InterfaceModeSpeech** (launch, orbital attack, city strike, MOVE_CITY) | **Done** | Hook in `CivBEAccess_Speech.lua:1171–1185`; render branches at lines 939–944; covers `INTERFACEMODE_MOVE_CITY`, `INTERFACEMODE_LAUNCH_ORBITAL_UNIT`, `INTERFACEMODE_ORBITAL_ATTACK`, `INTERFACEMODE_CITY_ORBITAL_ATTACK`. |
| Shift+O orbital view toggle speech | Medium | Not implemented |
| Plot surveyor “expedition sites in radius” chord | Medium | Audit `PlotSurveyorExtension` |
| Multi-turn expedition progress speech | Low | No engine event (`ExpeditionCompleted` unverified) |
| Combat preview / results / production overlay routing via EventStream | Medium | Many still `overlay_event` only |
| Dedicated promotion GameEvent speech | Low | Selection/canPromote paths partial |
| In-game verification matrix | Required | Explorer on pod, 0-move worker build, orbital launch, 3-unit stack |

---

## Coverage matrix (updated highlights)

Full matrix lives in the audit plan; rows most affected by Jun 3 work:

| Domain | Screen / system | Was | Now |
|--------|-----------------|-----|-----|
| World map | Map scanner | A (units only) | **A+** — expedition, orbital plots, neutral units, intent subcats |
| World map | Unit panel / selection | B | **B+** — dossier + EventStream turn/research/alerts |
| World map | Targeting | B | B — move/ranged; orbital modes via actions not full mode speech |
| World map | Interface mode speech | B | **B** — re-homed into `CivBEAccess_Speech.lua` (move_city, launch_orbital, orbital_attack) |
| World map | Orbital view (Shift+O) | C | C |
| HUD | Notifications | B | **B+** — paced `NotificationAdded` via EventStream |
| Gameplay | Tab action menu | B | **A−** — landmarks + UnitTruth legality |
| Popups | Event splashes | A | A — `EventPopupService` unchanged role |

---

## Gameplay blocker ranking (revised)

| Rank | Blocker | Jun 3 |
|------|---------|-------|
| 1 | Landmark/expedition in Tab menu | **Resolved** |
| 2 | Worker/build at 0 moves | **Resolved** (UnitTruth) |
| 3 | Orbital launch/strike menu + speech | **Partial** |
| 4 | Unit dossier orbit/combat context | **Partial** |
| 5 | Stack index on cycle | **Partial** |
| 6 | Scanner expedition/orbital | **Resolved** |
| 7 | Diplomacy NavKey bridge | **Open** |
| 8 | Virtues browse-empty | **Open** |
| 9 | Victory F8 | **Open** |

---

## Recommended next implementation order

1. **Phase 0** — DiplomacyState `ModalActive` from WorldView visibility; virtues ghost handler + registry close parity.
2. ~~Restore InterfaceModeSpeech~~ — **done**, re-homed into `CivBEAccess_Speech.lua`. Remaining orbital gap is Shift+O view toggle and full coverage speech.
3. **Phase 1** — Virtues browse + DiplomacyOverview + LeaderHead inject.
4. **Phase 2** — Victory Progress F8, Notification log `Screen.new`, CityView queue.
5. **In-game matrix** — checklist at bottom of [`roadmap-checklist.md`](roadmap-checklist.md) plus expedition/orbital/stack cases from audit §Verification.

---

## Verification checklist (this pass)

- [ ] `python tools/verify_injector_anchors.py`
- [ ] `lua tests/test_global_coverage.lua` (and event/consistency/scanner suites)
- [ ] Deploy DLC + proxy; confirm `EventStream` / `UnitTruth` load lines in log
- [ ] Tab on explorer at pod → landmark action listed and executable
- [ ] Worker with 0 moves → build still listed if `CanHandleAction` true
- [ ] Scanner → Expedition sites / Orbital coverage / Neutral units subcats non-empty when map state allows
- [ ] Turn start/end and research complete spoken once (no duplicate within dedupe window)
- [ ] Open diplomacy actions panel → arrows forwarded (after Phase 0 fix)

---

## Doc reconciliation (unchanged targets)

| Document | Action |
|----------|--------|
| [`screen_inventory.md`](screen_inventory.md) | Mark Covert ✅, LeaderHead partial, virtues browse ⚠️, orbital scanner ✅, InterfaceModeSpeech ❌ until restored |
| [`civbe-hotkey-reference.md`](civbe-hotkey-reference.md) | Document scanner intent chords when stable |
| [`cib-findings.md`](cib-findings.md) | CityView “minimal print” — update to CityViewAccess reality |

---

## Reference — original audit sections

For full detail (unit field matrix, diplomacy FSM, virtues root-cause, orbital API table, dependency mermaid, missing screen IDs M1–M16, partial inventory P1–P12), see the plan file:

**`accessibility_coverage_audit_c67b5fd6.plan.md`** (Cursor plans — full audit text)

---

*Last updated: 3 June 2026 — reflects workspace state including untracked `src/dlc/UI` modules and tests listed above.*
