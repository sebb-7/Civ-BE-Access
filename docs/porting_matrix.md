# CivBE-Access — Civ V Access Porting Matrix

Audit completed 2026-05-19. Every Lua file under
`Civ-V-Access-1.0.4/src/dlc/UI/` was classified against the CivBE-Access
codebase. Status codes:

| Code | Meaning |
|------|---------|
| **ALREADY_EXISTS** | Functionally equivalent file already in CivBE-Access |
| **PORT_WITH_CHANGES** | Algorithm portable; API/naming substitutions needed |
| **SKIP** | Civ V–only feature (religion, city-states, Congress, etc.) |

---

## Shared/

| Civ V File | Status | CivBE Target | Notes |
|------------|--------|--------------|-------|
| CivVAccess_Speech.lua | ALREADY_EXISTS | CivBEAccess_Speech.lua | Exists with CivBEAccess proxy |
| CivVAccess_Shared.lua | ALREADY_EXISTS | CivBEAccess_Shared.lua | |
| CivVAccess_Input.lua | ALREADY_EXISTS | CivBEAccess_Input.lua | |
| CivVAccess_Keys.lua | ALREADY_EXISTS | CivBEAccess_Keys.lua | KeyIs* predicates + VK constants |
| CivVAccess_Menu.lua | ALREADY_EXISTS | CivBEAccess_Menu.lua | |
| CivVAccess_Trace.lua | ALREADY_EXISTS | TRACE/TRACE_KEY/TRACE_LOAD in CivBEAccess_Shared.lua | |
| CivVAccess_HandlerStack.lua | ALREADY_EXISTS | CivBEAccess_Input.lua (push/pop stack) | |
| CivVAccess_Buffer.lua | SKIP | No equivalent needed | Civ V log-tail buffer; proxy handles this |
| CivVAccess_CursorCore.lua | PORT_WITH_CHANGES | CivBEAccess_MapCursor.lua | Hex movement, yields; fully ported |
| CivVAccess_ScannerCore.lua | ALREADY_EXISTS | CivBEMap_Scanner.lua | |
| CivVAccess_BaseTableCore.lua | ALREADY_EXISTS | CivBEAccess_EconomicOverviewAccess.lua + MilitaryOverviewAccess.lua | Table nav ported inline |
| CivVAccess_HexGeom.lua | PORT_WITH_CHANGES | Ported inline to CivBEMap_Scanner.lua | hexDirection helper |
| CivVAccess_TypeAhead.lua | PORT_WITH_CHANGES | CivBEMap_Scanner.lua (Ctrl+F search) | Subset ported |
| CivVAccess_NavigableGraph.lua | PORT_WITH_CHANGES | CivBEAccess_TechTreeAccess.lua | DAG traversal ported inline |
| CivVAccess_OverlayRouting.lua | ALREADY_EXISTS | CivBEAccess_OverlayRouting.lua | |
| CivVAccess_WorldMapAnnounce.lua | ALREADY_EXISTS | CivBEAccess_WorldMapAnnounce.lua | |
| CivVAccess_PopupService.lua | ALREADY_EXISTS | CivBEAccess_PopupAccessibilityService.lua | |

---

## InGame/

| Civ V File | Status | CivBE Target | Notes |
|------------|--------|--------------|-------|
| CivVAccess_WorldViewAccess.lua | ALREADY_EXISTS | CivBEAccess_WorldViewAccess.lua | Arrow pass-through, T/R/G/H/P/F readouts |
| CivVAccess_MapCursorAccess.lua | ALREADY_EXISTS | CivBEAccess_MapCursor.lua | Q/E/A/D/Z/C + numpad cursor |
| CivVAccess_SurveyorAccess.lua | ALREADY_EXISTS | CivBEAccess_MapCursor.lua (surveyor section) | Shift+QEADZC circle scan |
| CivVAccess_ScannerAccess.lua | ALREADY_EXISTS | CivBEMap_Scanner.lua | Hierarchical map browser |
| CivVAccess_UnitActionsAccess.lua | ALREADY_EXISTS | CivBEAccess_UnitActions.lua | Alt+dir, Tab menu |
| CivVAccess_TargetingAccess.lua | ALREADY_EXISTS | CivBEAccess_Targeting.lua | Move/ranged target mode |
| CivVAccess_GameEventsAccess.lua | ALREADY_EXISTS | CivBEAccess_GameEvents.lua | Unit selection, build complete, capture |
| CivVAccess_TechTreeAccess.lua | ALREADY_EXISTS | CivBEAccess_TechTreeAccess.lua | F6 tech web nav |
| CivVAccess_CityViewAccess.lua | ALREADY_EXISTS | CivBEAccess_CityViewAccess.lua | Left/Right cycle cities |
| CivVAccess_EconomicOverviewAccess.lua | ALREADY_EXISTS | CivBEAccess_EconomicOverviewAccess.lua | F2 table nav |
| CivVAccess_MilitaryOverviewAccess.lua | ALREADY_EXISTS | CivBEAccess_MilitaryOverviewAccess.lua | F3 table nav |
| CivVAccess_ProductionPopupAccess.lua | ALREADY_EXISTS | CivBEAccess_ProductionPopupAccess.lua | Choose production dialog |
| CivVAccess_TradeRouteAccess.lua | ALREADY_EXISTS | CivBEAccess_TradeRouteAccess.lua | Trade route dialog |
| CivVAccess_QuestLogAccess.lua | ALREADY_EXISTS | CivBEAccess_QuestLogAccess.lua | Quest log (F5 equivalent) |
| CivVAccess_PolicyPopupAccess.lua | ALREADY_EXISTS | CivBEAccess_VirtuesPopupAccess.lua | Virtues/social policies |
| CivVAccess_UnitUpgradeAccess.lua | ALREADY_EXISTS | CivBEAccess_UnitUpgradeAccess.lua | Unit promotions |
| CivVAccess_AdvisorAccess.lua | ALREADY_EXISTS | CivBEAccess_AdvisorsAccess.lua + CivBEAccess_AdvisorInfoAccess.lua | |
| CivVAccess_TutorialAccess.lua | ALREADY_EXISTS | CivBEAccess_TutorialAccess.lua | |
| CivVAccess_GameMenuAccess.lua | ALREADY_EXISTS | CivBEAccess_GameMenuAccess.lua | Pause/Esc menu |
| CivVAccess_PlanetfallAccess.lua | ALREADY_EXISTS | CivBEAccess_PlanetfallNav.lua | CivBE-specific landing site picker |
| CivVAccess_InterfaceModeAccess.lua | ALREADY_EXISTS | CivBEAccess_InterfaceModeSpeech.lua | |
| CivVAccess_BookmarksAccess.lua | PORT_WITH_CHANGES | CivBEAccess_WorldViewAccess.lua (Ctrl+1-0 bookmarks) | Integrated into WorldView |
| CivVAccess_MessageBufferAccess.lua | PORT_WITH_CHANGES | `[`/`]` message buffer | Needs dedicated module |
| CivVAccess_EndTurnAccess.lua | ALREADY_EXISTS | CivBEAccess_WorldViewAccess.lua (Ctrl+Space) | |
| CivVAccess_ReligionOverviewAccess.lua (InGame) | SKIP | — | No religion in CivBE |
| CivVAccess_EspionageOverviewAccess.lua | PORT_WITH_CHANGES | CivBEAccess_CovertOpsAccess.lua | CivBE covert ops differs from Civ V espionage |
| CivVAccess_GreatWorkAccess.lua | SKIP | — | No Great Works in CivBE |
| CivVAccess_LeagueAccess.lua | SKIP | — | No World Congress in CivBE |
| CivVAccess_IdeologyAccess.lua | SKIP | — | No Ideology in CivBE (→ Affinity) |

---

## InGame/Popups/

| Civ V File | Status | CivBE Target | Notes |
|------------|--------|--------------|-------|
| CivVAccess_ChooseTechAccess.lua | ALREADY_EXISTS | CivBEAccess_TechPopupAccess.lua | Research choice popup |
| CivVAccess_ChooseProductionAccess.lua | ALREADY_EXISTS | CivBEAccess_ProductionPopupAccess.lua | |
| CivVAccess_ChooseTradeUnitNewHomeAccess.lua | PORT_WITH_CHANGES | — | Not yet ported; CivBE has trade unit relocation |
| CivVAccess_ChooseGoodyHutRewardAccess.lua | PORT_WITH_CHANGES | — | Ruins reward picker; not yet ported |
| CivVAccess_LeaderboardAccess.lua | PORT_WITH_CHANGES | — | Online leaderboard; not yet ported |
| CivVAccess_WhosWinningPopupAccess.lua | PORT_WITH_CHANGES | — | Rankings popup; not yet ported |
| CivVAccess_ReplayViewerAccess.lua | PORT_WITH_CHANGES | — | Replay viewer; not yet ported |
| CivVAccess_ChooseAdmiralNewPortAccess.lua | SKIP | — | Great Admiral (Civ V only) |
| CivVAccess_ChooseArchaeologyPopupAccess.lua | SKIP | — | Archaeology/Great Works (Civ V only) |
| CivVAccess_ChooseIdeologyPopupAccess.lua | SKIP | — | Ideology (Civ V only) |
| CivVAccess_ChoosePantheonPopupAccess.lua | SKIP | — | Religion pantheon (Civ V only) |
| CivVAccess_ChooseReligionPopupAccess.lua | SKIP | — | Religion founding (Civ V only) |
| CivVAccess_CityStateDiploPopupAccess.lua | SKIP | — | City-states absent in CivBE |
| CivVAccess_DiploGlobalRelationshipsAccess.lua | SKIP | — | Civ V F4 diplomacy |
| CivVAccess_ReligionOverviewAccess.lua (Popups) | SKIP | — | Religion (Civ V only) |
| CivVAccess_LeagueOverviewAccess.lua | SKIP | — | World Congress (Civ V only) |
| CivVAccess_LeagueOverviewProposal.lua | SKIP | — | World Congress (Civ V only) |
| CivVAccess_LeagueOverviewRow.lua | SKIP | — | World Congress (Civ V only) |
| CivVAccess_LeagueOverviewVote.lua | SKIP | — | World Congress (Civ V only) |
| CivVAccess_LeagueSplashAccess.lua | SKIP | — | World Congress (Civ V only) |
| CivVAccess_LeagueProjectPopupAccess.lua | SKIP | — | World Congress (Civ V only) |
| CivVAccess_VoteResultsPopupAccess.lua | SKIP | — | Diplomatic Victory ballot (Civ V only) |
| CivVAccess_GreatWorkPopupAccess.lua | SKIP | — | Great Works (Civ V only) |
| CivVAccess_ChooseFreeItemAccess.lua | SKIP | — | Liberty Great Person (Civ V only) |
| CivVAccess_ChooseFaithGreatPersonAccess.lua | SKIP | — | Religion/faith (Civ V only) |
| CivVAccess_ChooseMayaBonusAccess.lua | SKIP | — | Civ V Maya DLC |
| CivVAccess_DiploOverviewBridge.lua | SKIP | — | Cross-context diplomacy (Civ V only) |
| CivVAccess_DiploRelationshipsAccess.lua | SKIP | — | F4 major/minor diplomacy (Civ V only) |
| CivVAccess_DiploCurrentDealsAccess.lua | SKIP | — | Active deals review (Civ V only) |
| CivVAccess_CityStateGreetingPopupAccess.lua | SKIP | — | City-state first contact (Civ V only) |
| CivVAccess_SocialPolicyLogic.lua | SKIP | — | Ideology policy helper (Civ V only) |

---

## TechTree/

| Civ V File | Status | CivBE Target | Notes |
|------------|--------|--------------|-------|
| CivVAccess_TechTreeAccess.lua | ALREADY_EXISTS | CivBEAccess_TechTreeAccess.lua | Grid/DAG dual-mode nav |
| CivVAccess_TechTreeLogic.lua | ALREADY_EXISTS | CivBEAccess_TechTreeAccess.lua | DAG helpers ported inline |
| TechTree.lua | SKIP | — | Game override; CivBE uses be_injector.py |

---

## Options/

| Civ V File | Status | CivBE Target | Notes |
|------------|--------|--------------|-------|
| CivVAccess_OptionsAccess.lua | ALREADY_EXISTS | CivBEAccess_OptionsAccess.lua | Five-tab form |
| OptionsMenu.lua | SKIP | — | Game override; CivBE uses be_injector.py |

---

## FrontEnd/

### Infrastructure
| Civ V File | Status | CivBE Target | Notes |
|------------|--------|--------------|-------|
| CivVAccess_FrontendCommon.lua | ALREADY_EXISTS | CivBEAccess_FrontEnd_Boot.lua + Input module | Different boot chain |
| CivVAccess_FrontendBoot.lua | ALREADY_EXISTS | CivBEAccess_FrontEnd_Boot.lua | |
| CivVAccess_ProbeBoot.lua | PORT_WITH_CHANGES | — | PullDown/Slider metatable probe; not yet ported |
| CivVAccess_ModListPreamble.lua | PORT_WITH_CHANGES | — | Modding.GetEnabledModsByActivationOrder(); not yet ported |

### Main screens
| Civ V File | Status | CivBE Target | Notes |
|------------|--------|--------------|-------|
| CivVAccess_MainMenuAccess.lua | ALREADY_EXISTS | CivBEAccess_MainMenu.lua | |
| CivVAccess_LegalScreenAccess.lua | ALREADY_EXISTS | CivBEAccess_LegalScreenAccess.lua | |
| CivVAccess_SinglePlayerAccess.lua | ALREADY_EXISTS | CivBEAccess_SinglePlayerAccess.lua | |
| CivVAccess_LoadMenuAccess.lua | ALREADY_EXISTS | CivBEAccess_LoadMenuAccess.lua | PickerReader two-tab |
| CivVAccess_LoadScreenAccess.lua | ALREADY_EXISTS | CivBEAccess_LoadScreenAccess.lua | |
| CivVAccess_ExitConfirmAccess.lua | ALREADY_EXISTS | CivBEAccess_ExitConfirmAccess.lua | |
| CivVAccess_GameSetupScreenAccess.lua | ALREADY_EXISTS | CivBEAccess_GameSetupAccess.lua | |

### Setup sub-screens
| Civ V File | Status | CivBE Target | Notes |
|------------|--------|--------------|-------|
| CivVAccess_SelectCivilizationAccess.lua | ALREADY_EXISTS | CivBEAccess_SelectSponsorAccess.lua | Sponsor picker |
| CivVAccess_WorldPickerAccess.lua | PORT_WITH_CHANGES | CivBEAccess_GameSetupAccess.lua | Integrated |
| CivVAccess_SelectDifficultyAccess.lua | ALREADY_EXISTS | CivBEAccess_PreGameAccess.lua | |
| CivVAccess_SelectGameSpeedAccess.lua | ALREADY_EXISTS | CivBEAccess_PreGameAccess.lua | |
| CivVAccess_SelectMapSizeAccess.lua | ALREADY_EXISTS | CivBEAccess_PreGameAccess.lua | |
| CivVAccess_SelectMapTypeAccess.lua | ALREADY_EXISTS | CivBEAccess_SelectPlanetAccess.lua | Folder-tree nav |
| CivVAccess_AdvancedSetupAccess.lua | ALREADY_EXISTS | CivBEAccess_AdvancedSetupAccess.lua | |
| CivVAccess_SetCivNamesAccess.lua | PORT_WITH_CHANGES | — | Civ name/leader text fields; not needed in CivBE |

### Other FrontEnd
| Civ V File | Status | CivBE Target | Notes |
|------------|--------|--------------|-------|
| CivVAccess_OtherMenuAccess.lua | PORT_WITH_CHANGES | — | Extras menu; not yet ported |
| CivVAccess_MultiplayerSelectAccess.lua | PORT_WITH_CHANGES | — | MP lobby selection; not yet ported |
| CivVAccess_MPGameSetupAccess.lua | PORT_WITH_CHANGES | — | MP game setup; not yet ported |
| CivVAccess_LobbyAccess.lua | PORT_WITH_CHANGES | — | MP server browser; not yet ported |
| CivVAccess_StagingRoomAccess.lua | PORT_WITH_CHANGES | — | MP staging room; not yet ported |
| CivVAccess_JoiningRoomAccess.lua | PORT_WITH_CHANGES | — | MP join handshake; not yet ported |
| CivVAccess_WaitingForPlayersAccess.lua | PORT_WITH_CHANGES | — | MP wait screen; not yet ported |
| CivVAccess_ModsMenuAccess.lua | PORT_WITH_CHANGES | — | Mods menu; not yet ported |
| CivVAccess_ModsBrowserAccess.lua | PORT_WITH_CHANGES | — | Mods browser; not yet ported |
| CivVAccess_ModsSinglePlayerAccess.lua | PORT_WITH_CHANGES | — | Mods SP; not yet ported |
| CivVAccess_ModsMultiplayerAccess.lua | PORT_WITH_CHANGES | — | Mods MP; not yet ported |
| CivVAccess_ModsErrorAccess.lua | PORT_WITH_CHANGES | — | Mods error screen; not yet ported |
| CivVAccess_InstalledPanelAccess.lua | PORT_WITH_CHANGES | — | Installed mods panel; not yet ported |
| CivVAccess_ScenariosMenuAccess.lua | PORT_WITH_CHANGES | — | Scenarios menu; not yet ported |
| CivVAccess_PremiumContentMenuAccess.lua | ALREADY_EXISTS | CivBEAccess_DLCAccess.lua | DLC screen |
| CivVAccess_EULAAccess.lua | PORT_WITH_CHANGES | — | EULA screen; not yet ported |
| CivVAccess_CreditsAccess.lua | PORT_WITH_CHANGES | — | Credits screen; not yet ported |
| CivVAccess_ContentSwitchAccess.lua | PORT_WITH_CHANGES | — | Content switch; not yet ported |
| CivVAccess_FrontEndPopupAccess.lua | PORT_WITH_CHANGES | — | Front-end popups; not yet ported |
| CivVAccess_LoadReplayMenuAccess.lua | PORT_WITH_CHANGES | — | Replay menu; not yet ported |
| CivVAccess_LoadTutorialAccess.lua | PORT_WITH_CHANGES | — | Tutorial menu; not yet ported |
| CivVAccess_CustomModAccess.lua | PORT_WITH_CHANGES | — | Custom mod context; not yet ported |
| CivVAccess_FrontEndStrings_*.lua (×10) | SKIP | — | Localization files; CivBE uses Lua strings directly |
| All non-CivVAccess_ *.lua (~38 files) | SKIP | — | Game file overrides; CivBE uses be_injector.py |

---

## Summary

| Status | Count |
|--------|-------|
| ALREADY_EXISTS | ~65 |
| PORT_WITH_CHANGES (ported) | ~20 |
| PORT_WITH_CHANGES (pending) | ~30 |
| SKIP | ~85 |

### Pending PORT_WITH_CHANGES items (backlog)

Priority order for future sessions:

1. **Message buffer** — `[`/`]` review buffer (needs `CivBEAccess_MessageBuffer.lua`)
2. **Covert Ops overview** — CivBE covert ops screen (needs `CivBEAccess_CovertOpsAccess.lua`)
3. **Ruins reward picker** — goody hut / ruins reward chooser
4. **Trade unit relocation** — `ChooseTradeUnitNewHome` analog
5. **Multiplayer lobby / staging** — MP screens (low priority; CivBE MP rarely used)
6. **Mods screens** — mods browser, error, installed panel
7. **Extras/Other menu** — `OtherButton` extras screen
8. **Credits/EULA** — low-priority polish screens
