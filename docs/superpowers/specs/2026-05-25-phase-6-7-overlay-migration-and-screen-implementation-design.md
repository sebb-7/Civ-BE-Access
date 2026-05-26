# Phase 6-7 Design: Overlapping Parallel Overlay Migration + High-Priority Screen Implementation

**Date:** May 25, 2026  
**Project:** CivBE-Access (Civilization: Beyond Earth Accessibility Mod)  
**Status:** Design approved, ready for implementation plan

---

## Executive Summary

**Goal:** Migrate ~20 overlays to the new HandlerStack input pattern (Phase 6) while simultaneously implementing 5 high-priority accessibility screens (Phase 7), using an overlapping parallel approach to reduce timeline from 15 hours to ~10-11 hours.

**Scope:**
- **Phase 6A:** Parallel migration of 20 overlays in 5 independent groups (4 overlays each)
- **Phase 6B/7:** Overlapping implementation of 5 high-priority screens (DiplomacyOverview, DiplomacyState, CityView expansion, DiploTrade, Orbital View)
- **Testing:** Test-driven development throughout; 100-160 new assertions for Phase 6, 85 new assertions for Phase 7
- **Civ V Pattern Porting:** Opportunistic lightweight porting of portable Civ V Access patterns to CivBE (PlotComposers, GenericPopupAccess, CursorCore, etc.)

**Expected outcome:** 25+ overlays + 5 new screens, all with keyboard navigation and speech accessibility, 1000+ total test assertions, production-ready.

---

## 1. Architecture & Execution Model

### 1.1 Overlapping Parallel Approach

```
TIMELINE:
─────────────────────────────────────────────────────────────────

Phase 6A Groups (Parallel):
├─ Group 1 (FrontEnd): GameMenu, OptionsMenu, DLC, MainMenu      [1-1.5h]
├─ Group 2 (Research): TechWeb, TechPopup, QuestLog, Virtues     [1-1.5h]
├─ Group 3 (Overview): Military, Economic, Wonder, Production    [1-1.5h]
├─ Group 4 (Interaction): Units, Targeting, Planetfall, Scanner  [1-1.5h]
└─ Group 5 (Diplomacy): DiplomacySummary, State, Advisors, Help  [1-1.5h]

Groups 1-2 complete → Merge to main ────┐
                                         ├─→ Phase 7 HIGH (3h-4h)
                                         │   ├─ DiplomacyOverview [2h]
                                         │   ├─ DiplomacyState [1.5h]
                                         │   └─ CityView expansion [1.5h]
                                         │
Phase 6A Groups 3-5 complete ───────────┘   Phase 7 MEDIUM (2h-3h)
in parallel with Phase 7 HIGH               ├─ DiploTrade [1.5h]
                                            └─ OrbitalView [1.5h]

Total wall-clock: ~10-11 hours (vs 15h sequential)
```

### 1.2 Execution Groups

**Phase 6A Group Independence:**

| Group | Overlays | Domain | Dependencies |
|-------|----------|--------|--------------|
| **1** | GameMenu, OptionsMenu, DLC, MainMenu | FrontEnd/Menus | Speech, Keys |
| **2** | TechWeb, TechPopup, QuestLog, Virtues | Research/Quests | Speech, HandlerStack |
| **3** | Military, Economic, Wonder, Production | Overview Screens | Speech, Shared |
| **4** | UnitActions, Targeting, Planetfall, Scanner | World Interaction | GameInfo, PlotComposers |
| **5** | DiplomacySummary, State, Advisors, Tutorial | Diplomacy/Help | Diplomacy API, Speech |

Groups are domain-separated, minimal file overlap → parallelizable without merge conflicts.

**Phase 7 Screen Timing:**
- Phase 7 HIGH starts: After Groups 1-2 merge to main
- Phase 7 MEDIUM starts: After Phase 7 HIGH completes
- No dependency on Groups 3-5 completing (they run in parallel, no blocking)

---

## 2. Phase 6A: Overlay Migration Strategy

### 2.1 Migration Pattern (Per Overlay)

**Current Pattern (before):**
```lua
include("CivBEAccess_Input")  -- old central Input.install() pattern

function ShowHideHandler(...)
  Input.push(InputHandler, "OverlayName")  -- manual push
end

function HideHandler(...)
  Input.pop("OverlayName")  -- manual pop
end
```

**New Pattern (after):**
```lua
include("CivBEAccess_HandlerStack")  -- new pattern

local _handler = {
  name = "OverlayName",
  capturesAllInput = false,
  onActivate = function(self) _rebuild() end,
  onDeactivate = function(self) end,
  handleKey = function(uiMsg, wParam, lParam) return _onInput(uiMsg, wParam, lParam) end,
}

function ShowHideHandler(...)
  HandlerStack.push(_handler)  -- declarative push
end

function HideHandler(...)
  HandlerStack.pop("OverlayName")  -- pop by name
end
```

**Key differences:**
- Replace `Input.push/pop` with `HandlerStack.push/pop`
- Handler is a table (not a function), with explicit lifecycle callbacks
- `onActivate` / `onDeactivate` for per-overlay state management
- `handleKey` returns true/false (consumed/pass-through)

### 2.2 Civ V Pattern Porting (Opportunistic)

During migration, check each overlay against Civ V Access for portable patterns:

**Patterns to look for:**

| Pattern | Civ V Example | Usage | CivBE Adaptation |
|---------|---------------|-------|------------------|
| **PlotComposers** | Yield announcements in multiple contexts | List composition → speech | Already using in Phase 2.2; apply to new grids |
| **GenericPopupAccess** | Button monkey-patch for keyboard capture | Popup button navigation | Already verified in Phase 3.1; reuse template |
| **CursorCore** | Cycling through list with announcement | Navigation + speech | Already used in TradeRoute; use as template |
| **BaselineHandler** | Standard input handler structure | Every overlay's handler | Adapt for HandlerStack (already done in Phase 2-3) |
| **UILabelHelper** | Convert control IDs to human text | Announcements | Use Locale.ConvertTextKey pattern (proven) |

**Migration process for each overlay:**
1. **Pattern check** (5 min): Look at Civ V equivalent, extract pattern
2. **Adapt pattern** (if applicable, 10 min): Modify for CivBE APIs
3. **Implement migration** (20-30 min): Replace Input with HandlerStack
4. **Test** (10-15 min): Run full test suite, verify no regressions

**Documentation:**
- Add comment block at top of each migrated file documenting which Civ V patterns were (or were not) adapted
- Keep running list: `docs/PATTERNS_ADAPTED.md` — maps Civ V pattern → CivBE overlay using it

### 2.3 Testing Strategy (Phase 6A)

**Per overlay:**
- Existing tests: should still pass (0 regressions)
- New tests: 5-8 assertions covering HandlerStack integration:
  - Push/pop handler lifecycle
  - Key dispatch to handler
  - State cleanup on pop
  - Escape/Enter key handling
  - Edge cases (rapid show/hide, overlapping handlers)

**Expected test additions:**
- 5-8 assertions × 20 overlays = 100-160 new assertions
- Total Phase 6A: existing 738 + 100-160 = 838-898 assertions

**Integration testing per group:**
- After Group 1-2 merge: smoke test in-game (4 overlays each)
- After Groups 3-5 merge: full smoke test (all 25+ overlays)

---

## 3. Phase 7: High-Priority Screen Implementation

### 3.1 Phase 7 HIGH-Impact Screens (Start after Group 1-2 merge)

**3.1.1 DiplomacyOverview (2 hours)**

**Purpose:** Complete view of diplomatic relationships, agreements, and trade.

**Architecture:**
- 3-tab interface: Sponsors, Agreements, Trade Routes
- Grid navigation: Up/Down cycles rows, Left/Right cycles columns
- Per-cell details: Fear/Respect, agreement terms, trade balance

**Key features:**
- **Tab cycling:** Tab/Shift+Tab switches between 3 tabs
- **Grid navigation:** Up/Down/Left/Right within grid
- **Detailed announcement:** On focus, announce full context (e.g., "Kozlov (Sponsor). Fear: Terror. Respect: Esteem. Trade: 50 gold per turn")
- **Civ V pattern:** Reuse `PlotComposers`-style multi-part announcements for grid cells

**Implementation approach:**
- Read DiplomacyOverview.lua (game file) to understand grid structure
- TDD: Write tests for tab cycling, grid navigation, announcement format
- Implement HandlerStack handler with 3 sub-handlers (one per tab)
- Test: 20+ assertions

**Target test assertions:** 20+

---

**3.1.2 DiplomacyState States 2-9 (1.5 hours)**

**Purpose:** Detailed diplomacy state machine (Traits, Agreements, Services, etc.).

**Architecture:**
- State-dependent panels (which panels visible depends on current state)
- List navigation within each panel (Up/Down cycles options)
- State announcement on entry (e.g., "Traits panel. 5 traits available")

**Key features:**
- **State machine:** States 0-9; only some visible at once
- **List navigation:** Up/Down within current panel's list
- **Conditional display:** Only announce visible states/options
- **Civ V pattern:** Adapt `BaselineHandler` state-machine pattern from Civ V Diplomacy

**Implementation approach:**
- Map each state (0-9) to a panel/list
- TDD: Tests for state transitions, list navigation per state
- Implement multi-handler with per-state handlers
- Test: 18+ assertions

**Target test assertions:** 18+

---

**3.1.3 CityView Specialist Expansion (1.5 hours)**

**Purpose:** Extend Phase 2.2 work with full building/specialist management.

**Architecture:**
- Building cycling (which building has specialists?)
- Specialist slot cycling (existing, Phase 2.2)
- Full assignment workflow (view slots → select specialist → confirm)

**Key features:**
- **Building list:** Up/Down cycles through buildings with specialists
- **Specialist slots:** (already done Phase 2.2, reuse)
- **Assignment UI:** Show available specialists, let player assign
- **Civ V pattern:** Reuse `CursorCore` for building list cycling

**Implementation approach:**
- Extend `CivBEAccess_CityViewAccess.lua` from Phase 2.2
- Add building iteration layer above specialist slots
- TDD: Tests for building cycling, combined building+specialist workflow
- Test: 16+ assertions

**Target test assertions:** 16+

---

### 3.2 Phase 7 MEDIUM-Impact Screens (Start after HIGH completes)

**3.2.1 DiploTrade Grids (1.5 hours)**

**Purpose:** Offer/demand list navigation for trade negotiations.

**Architecture:**
- Grid layout: rows (offers) × columns (resource, quantity, value)
- Up/Down cycles rows, Left/Right cycles columns
- Cell announcements (e.g., "Gold: 100 gold per turn")

**Key features:**
- **Grid cycling:** Full 2D navigation
- **Cell details:** Resource type + quantity + per-turn value
- **Trade balance:** Announce net difference (e.g., "You gain 50 gold per turn")
- **Civ V pattern:** Reuse `PlotComposers` for multi-part grid cell announcements

**Implementation approach:**
- Read DiploTrade.lua (game file) for grid structure
- TDD: Tests for 2D navigation, cell announcement format
- Implement 2D cursor (track row + column)
- Test: 16+ assertions

**Target test assertions:** 16+

---

**3.2.2 Orbital View Map Interaction (1.5 hours)**

**Purpose:** Coverage zone navigation for orbital infrastructure (satellites, weapons, etc.).

**Architecture:**
- Orbital mode toggle (on/off, spoken)
- Coverage zone grid: Up/Down/Left/Right cycles zones
- Zone type + coverage radius announcement

**Key features:**
- **Mode toggle:** Ctrl+O or similar to enter orbital mode
- **Grid navigation:** Up/Down/Left/Right cycles through zones
- **Zone announcement:** Type (Solar, Weapons, Healing), coverage area
- **Civ V pattern:** Adapt `CursorCore` for spatial grid navigation

**Implementation approach:**
- Read Orbital View code (game file) for zone structure
- TDD: Tests for mode toggle, zone cycling, zone announcement
- Implement 2D zone cursor
- Test: 15+ assertions

**Target test assertions:** 15+

---

### 3.3 Testing Strategy (Phase 7)

**Per screen:**
- TDD: Write failing tests first (navigation, speech announcements, edge cases)
- Implement to make tests pass
- Self-review: Verify announcements clear, no duplicates, proper Civ V patterns used
- Run full suite: Verify no regressions in Phase 6 migrated overlays

**Test categories:**
- **Navigation:** Grid cycling, wrap-around, boundary cases
- **Speech:** Format matches spec, no duplicates, contextually appropriate
- **Integration:** Works alongside other overlays, proper input dispatch
- **Edge cases:** Empty lists, single-item lists, nil values

**Expected test additions:**
- 20 + 18 + 16 + 16 + 15 = 85 new assertions (Phase 7 alone)

**Total test coverage:**
- Phase 6A: 838-898 assertions
- Phase 7: +85 assertions
- **Final: ~923-983 total assertions, 100% pass rate**

---

## 4. Risk Mitigation & Contingencies

### 4.1 Known Risks

| Risk | Likelihood | Impact | Mitigation |
|------|-----------|--------|-----------|
| Phase 6 migration breaks Phase 7 | Medium | High | Tests run after each group merge; Phase 7 doesn't depend on specific Phase 6 overlays |
| Merge conflicts between parallel groups | Low | Medium | Groups touch different domains; minimal file overlap |
| Test suite grows unwieldy (1000+ assertions) | Low | Low | Tests structured by module; no monolithic file; run in ~2-3s |
| Civ V pattern porting reveals API gaps | Low | Medium | Opportunistic porting (don't force); CivBE APIs proven in Phase 2-3 |
| Phase 7 screens have unexpected dependencies | Medium | Medium | Start Phase 7 early; discover dependencies while Phase 6 still running |

### 4.2 Contingencies

**If Phase 6 group has regressions:**
- Don't merge to main until fixed
- Fix in isolation, re-run tests, then merge
- Parallel groups can continue (they're independent)

**If Phase 7 screen can't start on time:**
- Start next Phase 7 screen instead (5 screens, can reorder if needed)
- No blocking dependencies

**If test suite becomes too slow:**
- Split into fast (unit) + slow (integration) tracks
- Run fast tests frequently, slow tests before major merges

---

## 5. Success Criteria

### 5.1 Phase 6A Success

- ✅ All 20 overlays migrated to HandlerStack pattern
- ✅ All tests pass (0 regressions, 838-898 assertions)
- ✅ In-game smoke test: all 25+ overlays navigate correctly
- ✅ Civ V patterns documented in code comments + `docs/PATTERNS_ADAPTED.md`
- ✅ No new Lua.log errors introduced

### 5.2 Phase 7 Success

- ✅ All 5 screens implemented (DiplomacyOverview, DiplomacyState, CityView, DiploTrade, OrbitalView)
- ✅ All tests pass (0 regressions, ~923-983 assertions total)
- ✅ In-game smoke test: all screens navigate, speech clear and contextual
- ✅ No regressions in Phase 6 migrated overlays
- ✅ Updated CHANGELOG.md with Phase 6-7 summaries

### 5.3 Integration Success

- ✅ Full mod deployment: 73 DLC files + all new overlays
- ✅ No new console errors
- ✅ Speech announcements working correctly (no duplicates, proper interrupt mode)
- ✅ All key bindings documented (hotkey-reference.md updated)

---

## 6. Timeline & Effort Estimates

| Phase | Effort | Wall-Clock | Notes |
|-------|--------|-----------|-------|
| **6A Group 1** | 1.5h | 1.5h (parallel start) | FrontEnd overlays |
| **6A Group 2** | 1.5h | 1.5h (parallel with 1) | Research overlays |
| **6A Group 3** | 1.5h | 1.5h (parallel with 1-2) | Overview overlays |
| **6A Group 4** | 1.5h | 1.5h (parallel with 1-2) | Interaction overlays |
| **6A Group 5** | 1.5h | 1.5h (parallel with 1-2) | Diplomacy overlays |
| **6A Merge/Test** | 1-2h | (overlaps with 3-5) | Verify no regressions |
| **7 HIGH** | 5h | 3-4h (starts after 6A Groups 1-2) | 3 screens |
| **7 MEDIUM** | 3h | 2-3h (starts after 7 HIGH) | 2 screens |
| **Final Integration/Testing** | 1-2h | (overlaps) | Full smoke test |
| **TOTAL** | ~16-17h effort | **~10-11h wall-clock** | Parallel execution |

---

## 7. Deliverables

### Phase 6A
- 20 migrated overlays in `src/dlc/UI/`
- 100-160 new test assertions
- Documentation: `docs/PATTERNS_ADAPTED.md` (Civ V patterns used)
- 5 commits (one per group)

### Phase 7
- 5 new screen implementations
- 85 new test assertions
- Updated CHANGELOG.md (Phase 6-7 feature summaries)
- Updated docs/hotkey-reference.md (new key bindings)
- Updated docs/screen_inventory.md (status changes)

### Final
- ~1000 total test assertions (923-983 minimum)
- 25+ overlays with keyboard navigation
- 5 new accessibility screens
- Production-ready deployment
- Zero regressions in existing code

---

## 8. Civ V Pattern Porting Documentation

**Location:** `docs/PATTERNS_ADAPTED.md` (to be created during Phase 6-7)

**Format:**
```markdown
# Civ V Patterns Adapted for CivBE-Access

## PlotComposers (Yield/Detail Announcements)
- **Civ V source:** CivV_Access/UI/Core/PlotComposers.lua
- **Used in CivBE:**
  - Phase 2.2: CityView specialist assignment (yields per specialist)
  - Phase 3.1: Artifact Combiner (artifact conditions)
  - Phase 7: DiploTrade grids (trade cell details)
- **Pattern:** Multi-part announcement (label + parts joined with ": ")

## CursorCore (List Navigation)
- **Civ V source:** CivVAccess/.../CursorCore.lua
- **Used in CivBE:**
  - Phase 2.1: TradeRouteOverview (row cycling)
  - Phase 7: CityView building selection (new in Phase 7)
  - Phase 7: OrbitalView zone cycling (new in Phase 7)
- **Pattern:** Index-based cursor with announce + wrap-around

[... more patterns ...]
```

---

## 9. Next Steps After Approval

1. ✅ Design approved by user
2. ⏭️ Write detailed implementation plan (writing-plans skill)
3. ⏭️ Execute Phase 6A (subagent-driven-development with parallel agents)
4. ⏭️ Execute Phase 7 (subagent-driven-development)
5. ⏭️ Final integration & smoke testing
6. ⏭️ Finalize documentation & commit

---

**Design Status:** Ready for implementation planning and execution.
