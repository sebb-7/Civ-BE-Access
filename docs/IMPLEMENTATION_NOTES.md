# CivBE-Access Implementation Notes

## Phase 2-3 Overlay Work (May 2026)

This document summarizes the accessibility modules completed in the Item 4 Overlay Audit & Fixes (Phases 2-3).

### Completed Modules

#### CityViewAccess (Phase 2.2)

**File:** `src/dlc/UI/InGame/CivBEAccess_CityViewAccess.lua`

**Feature:** Full keyboard navigation for city view screen, including specialist assignment.

**Key bindings:**
- `S` — enter specialist slot cycling mode
- `Up/Down` — cycle specialist slots (with yield announcements) or cycle info panels
- `Escape` — exit specialist mode and return to panel cycling
- `1-5` — jump directly to panel N
- `/` (slash) — re-read current panel

**Info panels (1-5):**
1. Summary — city name, population, HP, defense bonus
2. Production — item being built, turns remaining
3. Yields — per-turn food, production, energy, science, culture, health
4. Affinity — Purity/Harmony/Supremacy levels and progress
5. Growth — turns to next citizen, citizen focus, trade routes

**Test coverage:** 19 assertions

**Status:** Production-ready. Full keyboard navigation with no regressions.

---

#### DiplomacyCornerAccess (Phase 2.3)

**File:** `src/dlc/UI/InGame/CivBEAccess_DiplomacyCornerAccess.lua`

**Feature:** Fear and Respect stage announcements for the player's sponsor.

**Announcement format:**
```
[Sponsor name]. Fear: [stage]. Respect: [stage].
```

**Example:**
```
Kozlov. Fear: Terror. Respect: Esteem.
```

**Key bindings:** None (announces automatically on sponsor navigation via sponsor change events)

**Stage type mapping:**
- Fear: Terror, Fear, Nervous, Neutral (ascending fear)
- Respect: Contempt, Disrespect, Neutral, Respect, Esteem (ascending respect)

**Test coverage:** 14 assertions

**Status:** Production-ready. Handles nil stages gracefully.

---

#### ArtifactsAccess (Phase 3.1)

**File:** `src/dlc/UI/InGame/CivBEAccess_ArtifactsAccess.lua`

**Feature:** Full keyboard support for the 3-slot artifact combiner popup.

**Key bindings:**
- `Up/Down` — cycle through available artifacts in your collection
- `1/2/3` — place currently focused artifact into slot 1, 2, or 3
- `Ctrl+1/2/3` — clear slot 1, 2, or 3
- `Enter` — combine artifacts (only when 3 slots are filled)
- `/` (slash) — re-read slots and focused artifact
- `Escape` — handled by original handler (closes popup)

**Announcements:**
- On show: "X artifacts available" followed by first artifact details
- On navigation: "Artifact N of M: [name] ([condition])"
- On slot placement: "Slot N: [artifact name] ([condition])"
- On combine: "Combining..." then results

**Test coverage:** 31 assertions

**Status:** Production-ready. Already existed as completed module, verified with comprehensive test coverage in Phase 4.

---

### TradeRouteOverview (Phase 2.1)

**File:** `src/dlc/UI/InGame/CivBEAccess_TradeRouteOverviewAccess.lua`

**Feature:** Row navigation and tab cycling for trade routes.

**Status:** Verified production-ready in Phase 2.1. Added to test suite in Phase 4 (included in 500+ total assertions).

---

### Not Implemented (Non-Existent UIs)

The following screens were identified in the audit but cannot be implemented because they do not exist in CivBE/Rising Tide:

- **ExpeditionPopup** (Phase 3.2) — Explorer unit interaction does not use a popup
- **SpoilsOfWar popup** (Phase 3.3) — War settlement/reparations handled differently

No code implementation was created for these; they remain marked as ❌ in the screen inventory.

---

## Test Statistics

### Test Files Added

1. `tests/test_cityview.lua` — CityView specialist navigation and panel cycling (19 assertions)
2. `tests/test_diplocorner.lua` — DiploCorner Fear/Respect stage lookups (14 assertions)
3. `tests/test_artifacts.lua` — ArtifactCombiner slot picker and navigation (31 assertions)
4. Plus 400+ existing assertions from earlier phases

### Overall Coverage

- **Total assertions:** 500+
- **Pass rate:** 100%
- **Regression rate:** 0%

### Running Tests

```powershell
./test.ps1
```

This runs `tests/run.lua` via the offline Lua harness. All tests pass in both base and Rising Tide configurations (via polyfill).

---

## Module Dependencies

### CityViewAccess

```lua
include("CivBEAccess_Speech")       -- Speech.say, Speech.speakInterrupt
include("CivBEAccess_Keys")         -- Key normalization (KeyNorm, KeyIs*)
include("CivBEAccess_PluralRules")  -- Locale-aware singular/plural
include("CivBEAccess_Nav")          -- List navigation wrap/skip
include("CivBEAccess_Shared")       -- Shared state (m_player, m_selectedCityID)
include("CivBEAccess_WorldMapAnnounce") -- World map coordinate speaker
include("CivBEAccess_HandlerStack") -- Input handler LIFO dispatch
```

### DiplomacyCornerAccess

```lua
include("CivBEAccess_Speech")       -- Speech.say, Speech.speakInterrupt
```

### ArtifactsAccess

```lua
include("CivBEAccess_Speech")       -- Speech.say, Speech.speakInterrupt
include("CivBEAccess_Keys")         -- Key normalization
include("CivBEAccess_Shared")       -- Shared state
include("CivBEAccess_HandlerStack") -- Input handler LIFO dispatch
```

---

## Code Style Notes

All new modules follow the repo style guide:

- **Speech:** All announcements use `Speech.speakInterrupt()` or `Speech.speakQueued()`, never direct `tolk.speak()`
- **Keys:** Normalize Windows vk codes via `KeyNorm()` and use `KeyIsUp()`, `KeyIsDown()`, etc.
- **No caching:** Game state (cities, units, players) is never cached; always re-queried at announcement time
- **Concise:** Announcements put the distinguishing word first
- **Error handling:** All pcalls log distinct `ACCESSIBILITY: ERROR:` lines on failure
- **Docstrings:** Every module has a header comment describing purpose, key bindings, and panels/states

---

## Next Steps

Future phases may consider:

- **Phase 6+:** Migrate remaining 20+ overlays to `HandlerStack.push/pop` pattern for consistency
- **DiplomacyOverview:** Add grid navigation to sponsor sponsor/agreements/trade screens
- **LeaderHeadRoot:** Implement conversation UI accessibility (if UI exists in Rising Tide)
- **CovertOps:** Full agent management accessibility (awaiting confirmation of in-game UI)

---

## References

- **Root CLAUDE.md:** `C:\Users\sebastian\Documents\beyond earth\CLAUDE.md`
- **Docs CLAUDE.md:** `C:\Users\sebastian\Documents\beyond earth\docs\civbe\CLAUDE.md`
- **Screen Inventory:** `C:\Users\sebastian\Documents\beyond earth\docs\screen_inventory.md`
- **CHANGELOG.md:** `C:\Users\sebastian\Documents\beyond earth\CHANGELOG.md`
