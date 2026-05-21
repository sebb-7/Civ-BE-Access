# CivBE Events Catalog (Engine Events + GameEvents)

Mirrors `docs/civ5/events-catalog.md`. **Status tags:**

- Confirmed-Same — same name & args as Civ V (verified by post or sample code)
- Confirmed-Changed — same name, different args
- New-CivBE — exists only in CivBE / Rising Tide
- Unverified-Carryover — Civ V event, no CivBE evidence either way
- Dropped — exists in Civ V, confirmed absent in CivBE

**Primary sources:** CivFanatics thread `be-lua-events-find-methods-of-an-instance.538820`
— whoward69 enumeration (post #5), bmaupin GameCore DLL string dump (post #7),
JFD's `OrbitalUnitLaunched` signature (post #4), Faerun's working
`Events.SerialEventUnitCreated` sample (post #1).

## Selection / Cursor

| Event                              | Direction  | Args                                                                                                          | Status          |
|------------------------------------|------------|---------------------------------------------------------------------------------------------------------------|-----------------|
| `Events.UnitSelectionChanged`      | observable | `playerID, unitID, hexX, hexY, hexZ, selected`                                                                | Confirmed-Same  |
| `Events.SerialEventUnitCreated`    | observable | `playerID, unitID, hexVec, unitType, cultureType, civID, primaryColor, secondaryColor, fogState, selected, military, notInvisible`  | Confirmed-Same  |
| `Events.SerialEventUnitFlagSelected` | observable | `unitID`                                                                                                    | Confirmed-Same  |
| `Events.WorldMouseOver`            | observable | `hexX, hexY`                                                                                                  | Confirmed-Same  |
| `Events.SerialEventMouseOverHex`   | observable | `hexX, hexY`                                                                                                  | Confirmed-Same  |

## Turn Lifecycle

| Event                          | Direction  | Args   | Status              |
|--------------------------------|------------|--------|---------------------|
| `Events.ActivePlayerTurnStart` | observable | (none) | Unverified-Carryover (CHANGELOG hooks it for "Turn N each turn start"; works empirically, not in whoward69's list) |
| `Events.ActivePlayerTurnEnd`   | observable | (none) | Unverified-Carryover |
| `Events.LoadScreenClose`       | observable | (none) | Confirmed-Same — used by `CivBEAccess_InGame_Boot` |
| `Events.SequenceGameInitComplete` | observable | (none) | Confirmed-Same |
| `Events.SystemUpdateUI`        | observable | per-frame tick | Confirmed-Same |
| `Events.GameplayFX`            | observable | varies | Confirmed-Same |

## Notifications & Popups

| Event                                  | Direction  | Args                                                                  | Status          |
|----------------------------------------|------------|-----------------------------------------------------------------------|-----------------|
| `Events.NotificationAdded`             | observable | `playerID, notificationID, message, summary, x, y, data1, data2`      | Confirmed-Same  |
| `Events.NotificationRemoved`           | observable | `playerID, notificationID`                                            | Confirmed-Same  |
| `Events.SerialEventGameMessagePopup`   | mixed      | `popupInfo` table with `Type` field                                   | Confirmed-Same signature; ButtonPopupType set Confirmed-Changed |
| `Events.SerialEventGameMessagePopupShown` | observable | `popupInfo`                                                         | Confirmed-Same  |
| `Events.SerialEventGameMessagePopupProcessed` | observable | `popupInfo, result`                                              | Confirmed-Same  |
| `Events.FrontEndPopup`                 | mixed      | varies                                                                | Confirmed-Same  |
| `Events.AdvisorDisplayShow / Hide`     | observable | varies                                                                | Confirmed-Same  |

### CivBE ButtonPopupTypes

Confirmed used (CHANGELOG references):

- `BUTTONPOPUP_CHOOSEPRODUCTION`
- `BUTTONPOPUP_TUTORIAL`
- `BUTTONPOPUP_ADVISOR_INFO` (Expansion1)

**Likely** (Civ V parity; not directly enumerated in any public source):

- `BUTTONPOPUP_CHOOSE_TECH`
- `BUTTONPOPUP_VIRTUES`
- `BUTTONPOPUP_UNIT_UPGRADE`
- `BUTTONPOPUP_TRADE_ROUTE`
- `BUTTONPOPUP_ARTIFACT_COMBINER`

> Civ V's large ButtonPopupType set is **not** a 1:1 carryover — Religion and
> World Congress popups are gone; Affinity, Artifact, and Orbital popups are
> new. The exact count of CivBE's ButtonPopupTypes is not published anywhere
> public; FireTuner inspection is required for an authoritative enumeration.

## Interface Mode / Camera

| Event                            | Direction  | Args            | Status     |
|----------------------------------|------------|-----------------|------------|
| `Events.InterfaceModeChanged`    | observable | `oldMode, newMode` | Confirmed-Same |
| `Events.SerialEventCamera*`      | observable | varies          | Confirmed-Same |
| `Events.SerialEventSetOrbitalView` | mixed    | `bOn`           | **New-CivBE** — toggles Orbital Layer rendering |
| `Events.SerialEventToggleTechWeb` | mixed     | `bOpen`         | **New-CivBE** — toggles Tech Web screen |
| `Events.SetCovertOpsView`        | mixed      | `bOn`           | **New-CivBE** — Covert Operations overlay |
| `Events.SerialEventHexHighlight` | mixed      | `hex, on, style`| Confirmed-Same |

## City / Plot

| Event                              | Direction  | Args                                                                                          | Status          |
|------------------------------------|------------|-----------------------------------------------------------------------------------------------|-----------------|
| `Events.SerialEventCityCreated`    | observable | `hexPos, playerID, cityID, cultureType, eraType, continent, populationSize, size, fowState`    | Confirmed-Same (Faerun's sample uses these args and works) |
| `Events.SerialEventExitCityScreen` | observable | (none)                                                                                        | Confirmed-Same  |
| `Events.SpecificCityInfoDirty`     | observable | `playerID, cityID, type`                                                                      | Confirmed-Same  |
| `Events.HexYieldMightHaveChanged`  | observable | `hexX, hexY`                                                                                  | Unverified-Carryover |
| `Events.SerialEventImprovementCreated` | observable | `hexX, hexY, continent1, continent2, playerID, improvementType, ...`                       | Confirmed-Same  |

## Dropped vs Civ V

`Events.ReligionFounded`, `Events.ReligionEnhanced`, `Events.LeagueProjectCompleted`,
`Events.LeaguePassedResolution`, `Events.LeagueDelegatesChanged`,
`Events.GreatWorkCreated`, `Events.TourismChanged` — all **Dropped** (Religion,
World Congress, Tourism not in CivBE).

## GameEvents (server-authoritative)

Confirmed (whoward69 + bmaupin enumerations):

| GameEvent                          | Args                                                  | Status          |
|------------------------------------|-------------------------------------------------------|-----------------|
| `GameEvents.PlayerDoTurn`          | `playerID`                                            | Confirmed-Same  |
| `GameEvents.PlayerCanResearch`     | `playerID, techID`                                    | Confirmed-Same — used by Tech Web gating |
| `GameEvents.PlayerCanEverResearch` | `playerID, techID`                                    | Confirmed-Same  |
| `GameEvents.TeamSetHasTech`        | `teamID, techID, value`                               | Confirmed-Changed — Civ V used `TeamTechResearched`; CivBE DLL exposes **both** names. Prefer `TeamSetHasTech` for new code. |
| `GameEvents.TeamTechResearched`    | `teamID, techID, change`                              | Confirmed-Same  |
| `GameEvents.TeamMeet`              | `teamA, teamB`                                        | Confirmed-Same  |
| `GameEvents.BuildFinished`         | `playerID, plotX, plotY, improvementID`                | Confirmed-Same  |
| `GameEvents.CityCanConstruct`      | `playerID, cityID, buildingID`                        | Confirmed-Same  |
| `GameEvents.CityCaptureComplete`   | `oldOwnerID, isCapital, x, y, newOwnerID, ...`        | Confirmed-Same  |
| `GameEvents.CityKilled`            | `playerID, cityID`                                    | Confirmed-Same  |
| `GameEvents.CityWillBeKilled`      | `playerID, cityID, ...`                               | Confirmed-Same  |

**New-CivBE:**

| GameEvent                                | Args                                                | Why It Matters                                            |
|------------------------------------------|-----------------------------------------------------|-----------------------------------------------------------|
| `GameEvents.CityMoved`                   | `playerID, cityID, oldX, oldY, newX, newY`          | **Floating cities move** — primary accessibility hook for aquatic gameplay |
| `GameEvents.CityIntrigueLevelChanged`    | `playerID, cityID, newLevel`                        | Covert Ops intrigue 0–5                                   |
| `GameEvents.OrbitalUnitLaunched`         | `playerType, unitType, plotX, plotY`                 | satellite launch (JFD-confirmed signature)                |
| `GameEvents.PersonalityTraitAdded`       | `playerID, traitID`                                 | Rising Tide trait purchase                                |
| `GameEvents.PersonalityTraitRemoved`     | `playerID, traitID`                                 |                                                           |
| `GameEvents.PlayerAdoptPolicy`           | `playerID, policyID`                                | Virtues (Civ V name preserved)                            |
| `GameEvents.PlayerAdoptPolicyBranch`     | `playerID, branchID`                                | Virtue tier unlocks                                       |
| `GameEvents.PlayerFoundStation`          | `playerID, stationID`                               | Stations replace City-States                              |
| `GameEvents.StationTradeRouteCompleted`  | `playerID, stationID`                               |                                                           |
| `GameEvents.StationTradeRouteCircuitCompleted` | `playerID, stationID`                         |                                                           |
| `GameEvents.StationDestroyed / Killed / Withdrawn` | varies                                    |                                                           |
| `GameEvents.OutpostFounded`              | `playerID, x, y`                                    |                                                           |
| `GameEvents.OutpostKilled`               | `playerID, x, y`                                    |                                                           |
| `GameEvents.AlienNestDestroyed`          | `playerID, x, y`                                    |                                                           |
| `GameEvents.CovertAgentArrivedInCity`    | `playerID, agentIdx, cityOwner, cityID`             |                                                           |
| `GameEvents.CovertAgentCompletedOperation` | `playerID, agentIdx, operationType, result`       |                                                           |
| `GameEvents.CovertAgentRecruited`        | `playerID, agentIdx`                                |                                                           |
| `GameEvents.WonderSiteDestroyed`         | `playerID, x, y, wonderType`                        |                                                           |
| `GameEvents.SetAlly`                     | `playerA, playerB`                                  | Rising Tide alliances                                     |
| `GameEvents.GameCoreUpdateEnd`           | (none)                                              |                                                           |
| `GameEvents.GameCoreTestVictory`         | (none)                                              |                                                           |
| `GameEvents.GatherPerTurnReplayStats`    | `playerID`                                          |                                                           |

## Events NOT Found in Any Source (do not assume they exist)

`AffinityLevelChanged`, `FearChanged`, `RespectChanged`,
`DiplomaticCapitalChanged`, `MiasmaChanged`, `PlotMiasmaChanged`,
`ArtifactDiscovered`, `ExpeditionCompleted`, `AquaticCityFounded`,
`VirtueAdopted` — none surfaced in whoward69's or bmaupin's enumerations.

**Mitigation:** for affinity progress, poll `Player:GetAffinityLevel(affinity)`
on `ActivePlayerTurnStart` and diff. For Fear / Respect / Diplomatic Capital,
query the corresponding `Player:GetFearLevel / GetRespectLevel(otherPlayerID)`
and `Player:GetDiplomaticCapital()` on the same tick.

## Gap Analysis

- ✅ Hooked: `Events.LoadScreenClose`, `Events.NotificationAdded`,
  `Events.UnitSelectionChanged`, `Events.SerialEventGameMessagePopup`
  (filtered by Type), `Events.SerialEventCityCreated`,
  `Events.ActivePlayerTurnStart`.
- ⚠️ Partial: `Events.SerialEventSetOrbitalView` hooked but orbital-coverage
  announcement incomplete.
- ❌ Not yet hooked: `GameEvents.CityMoved` (floating cities) — high priority;
  `GameEvents.CityIntrigueLevelChanged`; `GameEvents.OrbitalUnitLaunched`.
- 🔲 Uncharted: Affinity / Fear / Respect / Diplomatic Capital require a
  turn-start polling loop — no push events known.