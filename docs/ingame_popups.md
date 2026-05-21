# Expansion1 `UI/InGame/Popups` — popup inventory

Source directory:  
`C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization Beyond Earth\assets\DLC\Expansion1\UI\InGame\Popups\`

## Summary table

| File | BUTTONPOPUP_ handled | SetInputHandler | SetShowHideHandler | VK_ keys in handler | Key open fn | Key close fn | RegisterCallback control IDs (representative) |
|------|----------------------|-----------------|-------------------|---------------------|-------------|--------------|-----------------------------------------------|
| TutorialPopup.lua | `BUTTONPOPUP_TUTORIAL` | yes — `ContextPtr:SetInputHandler(InputHandler);` | no | `VK_ESCAPE`, `VK_RETURN` | *(none — keys only dismiss)* | `HideWindow` | `ProceedButton` |
| ProductionPopup.lua | `BUTTONPOPUP_CHOOSEPRODUCTION`; also emits `BUTTONPOPUP_CHOOSE_PLOT_PROJECT_SITE` | yes — `ContextPtr:SetInputHandler( InputHandler );` | yes — `ContextPtr:SetShowHideHandler( ShowHideHandler );` | `VK_ESCAPE` (move-city mode via `RestoreSelectionMode`); `VK_ESCAPE`, `VK_RETURN` (default → `OnClose`) | *(none)* | `OnClose` / `RestoreSelectionMode` | `MoveCityButton`, `UnitButton`, `BuildingsButton`, `WondersButton`, `OtherButton`, `CancelButton`, instance `InvisibleCivilopediaButton`, `Button`, `PlotSelectAnchoredButton`, … |
| UnitUpgradePopup.lua | `BUTTONPOPUP_UNIT_UPGRADE` (+ ignores competing popups except `BUTTONPOPUP_TUTORIAL`) | yes — `ContextPtr:SetInputHandler( OnInput );` | *(uses `SetHideHandler`, not SetShowHideHandler)* | `VK_ESCAPE` | *(none)* | `Close` | `AcceptUpgradeButton`, `IgnoreUpgradeButton`, instance callbacks, `CloseButton`, `UpgradeCloseButton`, … |
| ArtifactsPopup.lua | `BUTTONPOPUP_ARTIFACTS_LIBRARY`; guards also mention `BUTTONPOPUP_TUTORIAL`, `BUTTONPOPUP_TECH_AWARD` | yes — `ContextPtr:SetInputHandler( OnInput );` | *(uses `SetHideHandler`)* | `VK_ESCAPE` | *(none)* | *(closes via handler calling hide path — `OnClose`/`HideWindow` pattern)* | `CombineButton`, `CloseButton`, `RewardsButton`, drop/card controls, drag callbacks |
| BalanceAnalytics.lua | *(none — analytics script)* | no | no | *(none)* | *(none)* | *(none)* | *(none)* |
| HealthInfo.lua | *(none — Economic Overview tab)* | no | yes — `ContextPtr:SetShowHideHandler( ShowHideHandler );` | *(none)* | *(none)* | *(none)* | `TradeRouteToggle`, `CityHealthToggle`, `CityUnhealthToggle` |
| BarbarianCampPopup.lua | `BUTTONPOPUP_BARBARIAN_CAMP_REWARD` | yes — `ContextPtr:SetInputHandler(InputHandler);` | yes — `ContextPtr:SetShowHideHandler( ShowHideHandler );` | `VK_ESCAPE`, `VK_RETURN` | *(none)* | `ClosePopup` | `CloseButton` |
| QuestObjectiveReceivedPopup.lua | `BUTTONPOPUP_QUEST_OBJECTIVE_RECEIVED` | yes — `ContextPtr:SetInputHandler(InputHandler);` | yes — `ContextPtr:SetShowHideHandler(ShowHideHandler);` | `VK_ESCAPE`, `VK_RETURN` | *(none)* | `HideWindow` | `CloseButton`, `ConfirmButton` |
| DiploPopup.lua | `BUTTONPOPUP_DIPLOMACY` | yes — `ContextPtr:SetInputHandler( InputHandler );` | yes — `ContextPtr:SetShowHideHandler(ShowHideHandler);` | `VK_ESCAPE` | *(none)* | `OnClose` | `CloseButton` |
| ArtifactsOverview.lua | `BUTTONPOPUP_ARTIFACTS_OVERVIEW` | yes — `ContextPtr:SetInputHandler( InputHandler );` | yes — `ContextPtr:SetShowHideHandler( ShowHideHandler );` | `VK_ESCAPE`, `VK_RETURN` | *(none)* | `OnClose` | `CloseButton`, `PerksButton`, `BuildingsButton`, `WondersButton` |
| MarvelDiscoveredPopup.lua | `BUTTONPOPUP_MARVEL_DISCOVERED` | yes — `ContextPtr:SetInputHandler(InputHandler);` | commented only — `--ContextPtr:SetShowHideHandler(ShowHideHandler);` | `VK_ESCAPE`, `VK_RETURN` | *(none)* | `HideWindow` | `CloseButton`, `ConfirmButton` |
| VirtuesPopup.lua | `BUTTONPOPUP_CHOOSEPOLICY` | yes — `ContextPtr:SetInputHandler(InputHandler);` | yes — `ContextPtr:SetShowHideHandler(ShowHideHandler);` | `VK_ESCAPE`, `VK_RETURN` | *(none)* | `HideWindow` | dynamic `VirtueButton`, `YesButton`, `NoButton`, `CloseButton`, … |
| QuestLogPopup.lua | `BUTTONPOPUP_QUEST_PROMPT`; primary gate `BUTTONPOPUP_QUEST_LOG` | yes — `ContextPtr:SetInputHandler(InputHandler);` | yes — `ContextPtr:SetShowHideHandler(ShowHideHandler);` | `VK_ESCAPE`, `VK_RETURN` | *(none)* | `OnClose` | `CloseButton`, dynamic `expandButton`, `focusButton`, … |
| AffinityLevelUpPopup.lua | `BUTTONPOPUP_AFFINITY_LEVEL_UP` | yes — `ContextPtr:SetInputHandler(InputHandler);` | yes — `ContextPtr:SetShowHideHandler( ShowHideHandler );` | `VK_ESCAPE`, `VK_RETURN` | *(none)* | `ClosePopup` | `CloseButton` |
| CovertOpsPanel.lua | *(none — embedded under Covert Ops popup)* | no | yes — `ContextPtr:SetShowHideHandler( ShowHideHandler );` | *(none)* | *(none)* | *(none)* | many: `Assign`, `Cancel`, `Spy`, `City`, `BlackMarket`, `QuantityDown`, `QuantityUp`, `SelectProjectButton`, `Project`, `Operation`, toggles, … |
| EconomicGeneralInfo.lua | *(none — opens production via)* `BUTTONPOPUP_CHOOSEPRODUCTION` | no | yes — `ContextPtr:SetShowHideHandler( ShowHideHandler );` | *(none)* | *(none)* | *(none)* | `CityToggle`, `TradeToggle`, `BuildingsToggle`, sort headers, `ProdButton`, … |
| ChooseInternationalTradeRoutePopup.lua | `BUTTONPOPUP_CHOOSE_INTERNATIONAL_TRADE_ROUTE` | yes — `ContextPtr:SetInputHandler( InputHandler );` | yes — `ContextPtr:SetShowHideHandler( ShowHideHandler );` | `VK_ESCAPE` | *(none)* | `OnClose` | `TradeOverviewButton`, `CloseButton`, `ConfirmYes`, `ConfirmNo`, list `Button`, `GoToCity`, … |
| TradeRouteOverview.lua | `BUTTONPOPUP_TRADE_ROUTE_OVERVIEW` | yes — `ContextPtr:SetInputHandler( InputHandler );` | yes — `ContextPtr:SetShowHideHandler( ShowHideHandler );` | `VK_ESCAPE` → `OnClose`; `VK_RETURN` swallowed (`return true`) | *(none)* | `OnClose` | sort header `Button`, `CloseButton`, tab rows |
| TradeRouteHelpers.lua | *(none — shared helpers)* | no | no | *(none)* | *(none)* | *(none)* | *(none)* |
| CovertOpsPopup.lua | `BUTTONPOPUP_ESPIONAGE_OVERVIEW` | yes — `ContextPtr:SetInputHandler( InputHandler );` | yes — `ContextPtr:SetShowHideHandler( ShowHideHandler );` | `VK_ESCAPE` | *(none)* | `OnClose` | `CloseButton` |
| EconomicOverview.lua | `BUTTONPOPUP_ECONOMIC_OVERVIEW` | yes — `ContextPtr:SetInputHandler( InputHandler );` | yes — `ContextPtr:SetShowHideHandler( ShowHideHandler );` | `VK_ESCAPE`, `VK_RETURN` | *(none)* | `OnClose` | `CloseButton` |
| DiplomacySummaryPopup.lua | `BUTTONPOPUP_DIPLOMACY_SUMMARY`; queues `BUTTONPOPUP_DIPLOMACY_OVERVIEW` | yes — `ContextPtr:SetInputHandler(InputHandler);` | yes — `ContextPtr:SetShowHideHandler(ShowHideHandler)` *(no trailing semicolon in source)* | `VK_ESCAPE`, `VK_RETURN`, `VK_F4` (branch when `not m_shownInGame`) | *(none)* | `OnClose` | trait/instance `Button`, `CloseButton`, `SortByLeaderButton`, `SortByScoreButton`, `SortByWondersButton` |
| ArtifactAcquiredPopup.lua | `BUTTONPOPUP_ARTIFACT_ACQUIRED` | yes — `ContextPtr:SetInputHandler( InputHandler );` | yes — `ContextPtr:SetShowHideHandler( ShowHideHandler );` | `VK_ESCAPE`, `VK_RETURN` | *(none)* | `OnClose` | `ViewArtifactsButton`, `AcceptButton` |

## Injection anchor (last meaningful chunk-level statement)

Safe pattern: append **after** the final registrations / `Initialize()` so every `function` above is defined.

| File | Injection anchor (description) |
|------|-------------------------------|
| TutorialPopup.lua | End of file after `UpdateWindow` — final executable UI work inside `ShowWindow` chain; chunk ends after `UpdateWindow`’s closing `end` (EOF ~line 232). Prefer **after** all functions including `UpdateWindow`. |
| ProductionPopup.lua | `Initialize();` (final line ~1799). |
| UnitUpgradePopup.lua | `Initialize();` (~1812). |
| ArtifactsPopup.lua | `Initialize();` (~1106). |
| BalanceAnalytics.lua | `Initialize();` (~282). |
| HealthInfo.lua | `ContextPtr:SetShowHideHandler( ShowHideHandler );` (~703). |
| BarbarianCampPopup.lua | `Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged);` (~101). |
| QuestObjectiveReceivedPopup.lua | Final line inside `ShowWindow`: `Events.SerialEventGameMessagePopupShown(m_PopupInfo);` — chunk ends EOF (~279); inject **after** this function. |
| DiploPopup.lua | `Initialize();` (~116). |
| ArtifactsOverview.lua | Final closing `end` of `UpdateScreen` (~234); `Events.GameplaySetActivePlayer.Add(OnClose)` runs earlier at load—inject **EOF after `UpdateScreen`**. |
| MarvelDiscoveredPopup.lua | End of `ShowWindow`: `UIManager:QueuePopup(...)` (~137); inject EOF after `ShowWindow`. |
| VirtuesPopup.lua | `Events.GameplaySetActivePlayer.Add(OnVirturesActivePlayerChanged);` (~574). |
| QuestLogPopup.lua | `Controls.FilterShowFailed:RegisterCheckHandler( OnFilterFailed );` (~762). |
| AffinityLevelUpPopup.lua | `Events.GameplaySetActivePlayer.Add(OnActivePlayerChanged);` (~120). |
| CovertOpsPanel.lua | `LuaEvents.CovertOpsCloseAnyOpenPulldowns.Add( OnCovertOpsCloseAnyOpenPulldowns );` then `Initialize();` (~1344–1347). |
| EconomicGeneralInfo.lua | `ContextPtr:SetShowHideHandler( ShowHideHandler );` (~707). |
| ChooseInternationalTradeRoutePopup.lua | `Initialize();` (~534). |
| TradeRouteOverview.lua | `Initialize();` after `RegisterSortOptions();` (~530). |
| TradeRouteHelpers.lua | EOF after last helper (`SortByResourceDelta`) — no init call. |
| CovertOpsPopup.lua | `Events.ActivePlayerTurnEnd.Add( OnActivePlayerTurnEnd );` (~124). |
| EconomicOverview.lua | `Initialize();` (~131). |
| DiplomacySummaryPopup.lua | `Controls.SortByWondersButton:RegisterCallback(Mouse.eLClick, OnSortByWonders);` (~493). |
| ArtifactAcquiredPopup.lua | `Events.GameplaySetActivePlayer.Add(OnClose);` (~145). |
