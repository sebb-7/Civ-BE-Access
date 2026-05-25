# Remaining Expansion1 `UI/InGame` screens — accessibility roadmap

Game root surveyed:  
`C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization Beyond Earth\assets\DLC\Expansion1\UI\InGame\`

---

## 1. Every `.lua` file under `InGame` (recursive, sorted)

| Path relative to `InGame\` |
|----------------------------|
| `Bombardment.lua` |
| `CityBannerManager.lua` |
| `CityView\CityView.lua` |
| `Diplomacy\AgreementBuilder.lua` |
| `Diplomacy\AgreementsOverview.lua` |
| `Diplomacy\DiplomacyOverview.lua` |
| `Diplomacy\DiplomacyUIUtilities.lua` |
| `Diplomacy\States\DiplomacyState_Actions.lua` |
| `Diplomacy\States\DiplomacyState_Affinity.lua` |
| `Diplomacy\States\DiplomacyState_Agreements.lua` |
| `Diplomacy\States\DiplomacyState_Confrontation.lua` |
| `Diplomacy\States\DiplomacyState_Relationship.lua` |
| `Diplomacy\States\DiplomacyState_Traits.lua` |
| `Diplomacy\States\DiplomacyState_War.lua` |
| `Diplomacy\TraitsOverview.lua` |
| `Diplomacy\WarSpoilsBuilder.lua` |
| `GameMenu.lua` |
| `HallOfFame.lua` |
| `ImprovementSiteFlagManager.lua` |
| `InfoTooltipInclude.lua` |
| `InGame.lua` |
| `LeaderHead\DiploTrade.lua` |
| `LeaderHead\DiscussionDialog.lua` |
| `LeaderHead\LeaderHeadRoot.lua` |
| `Menus\SaveMenu.lua` |
| `Planetfall.lua` |
| `PlayerPerkHelper.lua` |
| `PlotHelpManager.lua` |
| `PlotMouseoverInclude.lua` |
| `Popups\AffinityLevelUpPopup.lua` |
| `Popups\ArtifactAcquiredPopup.lua` |
| `Popups\ArtifactsOverview.lua` |
| `Popups\ArtifactsPopup.lua` |
| `Popups\BalanceAnalytics.lua` |
| `Popups\BarbarianCampPopup.lua` |
| `Popups\ChooseInternationalTradeRoutePopup.lua` |
| `Popups\CovertOpsPanel.lua` |
| `Popups\CovertOpsPopup.lua` |
| `Popups\DiplomacySummaryPopup.lua` |
| `Popups\DiploPopup.lua` |
| `Popups\EconomicGeneralInfo.lua` |
| `Popups\EconomicOverview.lua` |
| `Popups\HealthInfo.lua` |
| `Popups\MarvelDiscoveredPopup.lua` |
| `Popups\ProductionPopup.lua` |
| `Popups\QuestLogPopup.lua` |
| `Popups\QuestObjectiveReceivedPopup.lua` |
| `Popups\TradeRouteHelpers.lua` |
| `Popups\TradeRouteOverview.lua` |
| `Popups\TutorialPopup.lua` |
| `Popups\UnitUpgradePopup.lua` |
| `Popups\VirtuesPopup.lua` |
| `PopupsGeneric\ConfirmWonderSitePopup.lua` |
| `ResourceIconManager.lua` |
| `ResourceTooltipGenerator.lua` |
| `TechTree\TechButtonInclude.lua` |
| `TechTree\TechFilterFunctions.lua` |
| `TechTree\TechHelpInclude.lua` |
| `TechTree\TechTree.lua` |
| `TopPanel.lua` |
| `UnitFlagManager.lua` |
| `WorldView\ActionInfoPanel.lua` |
| `WorldView\Advisors.lua` |
| `WorldView\DiploCorner.lua` |
| `WorldView\DiploMessageLog.lua` |
| `WorldView\DiploMessagePanel.lua` |
| `WorldView\EnemyUnitPanel.lua` |
| `WorldView\MiniMapPanel.lua` |
| `WorldView\MPList.lua` |
| `WorldView\PlotHelpText.lua` |
| `WorldView\UnitPanel.lua` |
| `WorldView\WorldView.lua` |
| `YieldIconManager.lua` |

*(Total: 73 files — includes `Menus\`, `PopupsGeneric\`, not only `Popups\`.)*

---

## 2. Popups — first-pass accessibility notes

*(First ~30 lines reviewed per file header/comments + known popup roles.)*

| File | What it does | Blocking | Priority |
|------|----------------|----------|----------|
| TutorialPopup.lua | Scripted tutorial steps over the map/UI | Often yes until dismissed | Medium |
| ProductionPopup.lua | City production picker (units/buildings/wonders/processes) | Yes when production required | High |
| UnitUpgradePopup.lua | Unit upgrade / perk selection grid | Yes when upgrade prompt blocks turn | High |
| ArtifactsPopup.lua | Artifact library, combining, rewards | Sometimes (player-driven) | Medium |
| BalanceAnalytics.lua | Prints analytics to log — not player UI | No | Low |
| HealthInfo.lua | Economic overview tab — health/unhealth breakdown | No | Medium |
| BarbarianCampPopup.lua | Alien nest clear rewards | Acknowledgement | Medium |
| QuestObjectiveReceivedPopup.lua | Quest objective storytelling / acknowledgement | Often soft-blocking | Medium |
| DiploPopup.lua | Relationship / deal-history diplomacy sub-panel | Contextual | Medium |
| ArtifactsOverview.lua | Summary of perks/buildings/wonders from artifacts | No | Low |
| MarvelDiscoveredPopup.lua | Marvel quest discovery splash | Acknowledgement | Low |
| VirtuesPopup.lua | Virtue (policy) picker | Yes when culture virtue pick pending | High |
| QuestLogPopup.lua | Quest log / victory filters | No | Low |
| AffinityLevelUpPopup.lua | Affinity level-up splash | Acknowledgement | Medium |
| CovertOpsPanel.lua | Spy HQ / missions / black market detail UI | Strategic optional | Medium |
| EconomicGeneralInfo.lua | Empire cities list → jump to production | No | Medium |
| ChooseInternationalTradeRoutePopup.lua | Pick trade route destination | Yes when establishing route | High |
| TradeRouteOverview.lua | Lists active/available routes | No | Medium |
| TradeRouteHelpers.lua | Tooltip/sort helpers for trade UIs | N/A | Low |
| CovertOpsPopup.lua | Covert ops shell around `CovertOpsPanel` | Optional | Medium |
| EconomicOverview.lua | Tabbed economy (general + health) | No | Medium |
| DiplomacySummaryPopup.lua | Leader list, scores, wonder counts | No | Low |
| ArtifactAcquiredPopup.lua | “You got an artifact” splash | Acknowledgement | Medium |

---

## 3. CityView

| File | What it does | Blocking | Priority |
|------|----------------|----------|----------|
| CityView.lua | Full city screen: citizen management, purchase, production panel, yields | Required for detailed city control | High |

---

## 4. WorldView

| File | What it does | Blocking | Priority |
|------|----------------|----------|----------|
| WorldView.lua | Strategic map input modes, paths, ranged attacks, founding, etc. | Core navigation/combat | High |
| DiploMessageLog.lua | Sliding log of diplomacy messages | No | Low |
| DiploMessagePanel.lua | Incoming communiqués / diplomatic messages | Sometimes until dismissed | Medium |
| EnemyUnitPanel.lua | Combat preview vs enemy unit | Contextual | Medium |
| UnitPanel.lua | Selected-unit actions, promotions, cycling controls | Required for unit orders | High |
| DiploCorner.lua | Corner menus — tech web, quests, diplomacy shortcuts | Gateway to major panels | High |
| MPList.lua | Multiplayer player/status list | MP-only utility | Medium |
| MiniMapPanel.lua | Minimap rendering & legend | Navigation aid | High |
| ActionInfoPanel.lua | End-turn cluster; blocked-turn indicators | Required to advance turns | High |
| Advisors.lua | Advisor modal messaging | Sometimes modal | Medium |
| PlotHelpText.lua | Hover tile info panel | Informational | Low |

---

### Priority legend

- **High:** Needed to finish turns, resolve blocking prompts, command units, or open critical choosers from the map.
- **Medium:** Strongly affects strategy but usually optional at any instant.
- **Low:** Cosmetic, reference, debug, or purely informational.
