# CivBE LuaEvents Catalog

Mirrors `docs/civ5/luaevents-catalog.md`. LuaEvents are user-defined pub/sub
channels for cross-Lua-context communication.  They are still the **only**
built-in cross-context channel in CivBE — no new IPC mechanism was added.

Status tags as in `events-catalog.md`.

## Confirmed Carryovers from Civ V

| LuaEvent                                                    | Args                                | Direction | Used By                                          | Status               |
|-------------------------------------------------------------|-------------------------------------|-----------|--------------------------------------------------|----------------------|
| `LuaEvents.AdvisorButtonEvent`                              | `buttonID, ...`                     | mixed     | AdvisorInfoPopup (Expansion1, patched in CHANGELOG) | Confirmed-Same |
| `LuaEvents.ProductionPopup`                                 | `cityID`                            | mixed     | `ProductionPopup.lua` CONFIRMED                  | Confirmed-Same       |
| `LuaEvents.TryQueueTutorial`                                | `tutorialID`                        | mixed     | TutorialPopup                                    | Confirmed-Same       |
| `LuaEvents.TryDismissTutorial`                              | (none)                              | mixed     | TutorialPopup                                    | Confirmed-Same       |
| `LuaEvents.ChatShow`                                        | `messageString, playerID, targetID` | mixed     | MP chat                                          | Unverified-Carryover |
| `LuaEvents.RequestRefreshAdditionalInformationDropdownEntries` | (none)                           | mixed     | InfoCorner dropdown                              | Unverified-Carryover |
| `LuaEvents.OpenAILeaderDiploTrade`                          | `playerID, ...`                     | mixed     | LeaderHeadRoot.lua (LIKELY exists per LoneGazebo EUI fork) | Unverified-Carryover |

## Likely New CivBE LuaEvents

None of the following appear in any public enumeration; they are **inferred**
from CHANGELOG references and the existence of their parent screens. Verify via
FireTuner before code-relying.

| LuaEvent                              | Args                                       | Direction | Status                                            |
|---------------------------------------|--------------------------------------------|-----------|---------------------------------------------------|
| `LuaEvents.TradeRouteSelectionChanged`| `routeID`                                  | mixed     | **New-CivBE** (CHANGELOG references Trade Route popup nav) |
| `LuaEvents.OpenCovertOperations`      | `playerID`                                 | mixed     | Likely New-CivBE                                  |
| `LuaEvents.OpenAgentManagement`       | `playerID, agentIdx`                       | mixed     | Likely New-CivBE                                  |
| `LuaEvents.OpenArtifactCombiner`      | (none)                                     | mixed     | Likely New-CivBE — wraps `ArtifactUtilities.lua` CONFIRMED |
| `LuaEvents.OpenPersonalityTraitPicker`| `playerID`                                 | mixed     | Likely New-CivBE — RT Diplomatic Capital spending |
| `LuaEvents.OpenAgreementsScreen`      | `playerID, otherPlayerID`                  | mixed     | Likely New-CivBE — RT agreements                  |
| `LuaEvents.OpenSpoilsOfWar`           | `winnerID, loserID, warScore`              | mixed     | Likely New-CivBE — RT war-end popup                |
| `LuaEvents.OrbitalViewToggled`        | `bOn`                                      | observable| UI mirror of `Events.SerialEventSetOrbitalView`   |
| `LuaEvents.AffinityLevelChanged`      | `playerID, affinityType, newLevel`         | observable | **Not confirmed** — assume absent; poll instead   |

## Cross-Context Pattern in CivBE-Access

LuaEvents do **not** cross the FrontEnd → InGame Lua-state boundary (the
contexts run in separate Lua states). The mod adds **two host-resident globals**
that *are* available in every Lua state, because the tolk proxy DLL is injected
at load:

- `tolk.speak(text, [interrupt])` — speech output
- `tolk.silence()` — flush speech queue

These are not LuaEvents. They are globals.

For persistent state that must outlive a context boundary (e.g. cursor position
restoration on returning to MainMenu), write JSON to
`Documents\My Games\Sid Meier's Civilization Beyond Earth\CivBEAccess\state.json`
and re-read on context boot. The proxy monitor mirrors `Lua.log` diagnostics into
`CivBEAccess_debug\` but does not speak log lines.

## Gap Analysis

- ✅ Hooked (CHANGELOG-confirmed): `AdvisorButtonEvent`, `ProductionPopup`,
  `TryQueueTutorial`, `TryDismissTutorial`.
- ⚠️ Partial: `TradeRouteSelectionChanged` is hooked but route-result preview
  (yields per turn) is not voiced.
- ❌ Not yet hooked: `OpenCovertOperations`, `OpenArtifactCombiner`,
  `OpenPersonalityTraitPicker`.
- 🔲 Uncharted: confirming each "Likely New-CivBE" name above requires
  FireTuner inspection of a running game; no public source lists them.