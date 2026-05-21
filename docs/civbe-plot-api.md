# CivBE plot API usage (`assets\\UI\\InGame` Lua)

Source tree: Steam install `Sid Meier's Civilization Beyond Earth\\assets\\UI\\InGame\\**\\*.lua` (**149 files**).


### How this doc was built
- **`Map.*(`**: every distinct `Map` call and `Map.GetPlot` line list.
- **Plot `:Method(`**: substring match on receivers whose **basename** looks like a map plot (`plot`, `mousePlot`, `pDestPlot`, `workingPlot`, `*Plot`, etc.), **excluding** UI widget names containing `PlotButton`, `PlotAnchor`, `BuyPlot`.
- **`receiver:GetPlot():Method()`** chain: extra section (often `unit:GetPlot():GetFeatureType()`, etc.).
- **`:GetNumUnits` / `:GetUnit` line lists**: only lines where the receiver token contains `plot` (filters `pPlayer:GetNumUnits`, etc.).

### Caveats
- Identical method names exist on other userdata (`GetX`, `GetY`, `GetTeam`, etc.).
- Locals named `tile`, `hex`, `cell` are **not** classified as plots here.

## Quick index: distinct `:Method` on plot-like receivers

- `:CalculateYield`
- `:CanSeePlot`
- `:ChangeBuildProgress`
- `:ChangeVisibilityCount`
- `:DefenseModifier`
- `:GetActiveFogOfWarMode`
- `:GetBuildProgress`
- `:GetBuildTime`
- `:GetBuildTurnsLeft`
- `:GetFeatureProduction`
- `:GetFeatureType`
- `:GetHealth`
- `:GetImprovementType`
- `:GetLayerUnit`
- `:GetNumFriendlyUnitsOfType`
- `:GetNumLayerUnits`
- `:GetNumResource`
- `:GetNumUnits`
- `:GetOrbitalUnitInfluencingPlot`
- `:GetOrbitalUnitType`
- `:GetOwner`
- `:GetPlotCity`
- `:GetPlotIndex`
- `:GetPlotMaintenance`
- `:GetPlotStation`
- `:GetPlotStrategicSite`
- `:GetPlotStrategicSiteData`
- `:GetResourceType`
- `:GetRevealedImprovementType`
- `:GetRevealedOwner`
- `:GetRevealedRouteType`
- `:GetSiteName`
- `:GetTeam`
- `:GetTerrainType`
- `:GetUnhealth`
- `:GetUnit`
- `:GetVisibilityCount`
- `:GetWorkingCity`
- `:GetX`
- `:GetY`
- `:GetYield`
- `:GetYieldWithBuild`
- `:HasImprovement`
- `:HasInfluencingOrbitalUnit`
- `:HasMiasma`
- `:IsAdjacentTeam`
- `:IsBuildRemovesFeature`
- `:IsCanyon`
- `:IsCity`
- `:IsEnemyCity`
- `:IsFighting`
- `:IsFreshWater`
- `:IsFriendlyTerritory`
- `:IsHills`
- `:IsImprovementPillaged`
- `:IsLake`
- `:IsMountain`
- `:IsOpenGround`
- `:IsOutpost`
- `:IsOwned`
- `:IsResourceConnectedByImprovement`
- `:IsRevealed`
- `:IsRiver`
- `:IsRoughGround`
- `:IsRoutePillaged`
- `:IsStation`
- `:IsStrategicSite`
- `:IsTradeRoute`
- `:IsUnitBlockingCityWork`
- `:IsVisible`
- `:IsVisibleEnemyUnit`
- `:IsWater`
- `:SetFeatureType`
- `:SetImprovementPillaged`
- `:SetImprovementType`
- `:SetLayerResourceType`
- `:SetMiasma`
- `:SetResourceType`
- `:SetRevealed`
- `:SetRouteType`

## `Map.GetPlot` call sites (substring `Map.GetPlot(`)

**Lines:** 69

- `CityBannerManager.lua:1747:local plot = Map.GetPlot( gridPosX, gridPosY );`
- `CityBannerManager.lua:1827:local plot = Map.GetPlot( gridPosX, gridPosY );`
- `CityBannerManager.lua:2012:local plot = Map.GetPlot( x, y );`
- `CityBannerManager.lua:2049:local plot		= Map.GetPlot( x, y );`
- `CityBannerManager.lua:2083:local plot		= Map.GetPlot( x, y );`
- `CityBannerManager.lua:2203:local pPlot = Map.GetPlot( iX, iY );`
- `CityList.lua:292:local plot = Map.GetPlot( x, y );`
- `CityList.lua:302:local plot = Map.GetPlot( x, y );`
- `GenericWorldAnchor.lua:55:local pPlot = Map.GetPlot(iPlotX, iPlotY);`
- `GenericWorldAnchor.lua:200:local pPlot = Map.GetPlot(iPlotX, iPlotY);`
- `ImprovementSiteFlagManager.lua:595:local pPlot : table = Map.GetPlot(gridPosX, gridPosY);`
- `ImprovementSiteFlagManager.lua:643:local pPlot = Map.GetPlot(gridPosX, gridPosY);`
- `ImprovementSiteFlagManager.lua:660:local pPlot = Map.GetPlot(gridPosX, gridPosY);`
- `ImprovementSiteFlagManager.lua:710:local pPlot = Map.GetPlot(x, y);`
- `ImprovementSiteFlagManager.lua:751:local pPlot : table = Map.GetPlot(x, y);`
- `InGame.lua:166:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `InGame.lua:182:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `InGame.lua:197:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `InGame.lua:232:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `InGame.lua:301:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `InGame.lua:867:local mousePlot = Map.GetPlot(UI.GetMouseOverHex());`
- `Planetfall.lua:57:local plot = Map.GetPlot(UI.GetMouseOverHex());`
- `PlotHelpManager.lua:118:local plot = Map.GetPlot(m_iCurrentX, m_iCurrentY);`
- `PlotHelpManager.lua:305:local plot = Map.GetPlot( m_iCurrentX, m_iCurrentY );`
- `PlotHelpManager.lua:326:local plot = Map.GetPlot( hexX, hexY );`
- `Popups/ChooseInternationalTradeRoutePopup.lua:401:local plot = Map.GetPlot(tradeRoute.PlotX, tradeRoute.PlotY);`
- `Popups/ChooseInternationalTradeRoutePopup.lua:444:local kPlot = Map.GetPlot( g_selectedPlotX, g_selectedPlotY );`
- `Popups/CityStateDiploPopup.lua:605:local pPlot = Map.GetPlot(iQuestData1, iQuestData2);`
- `Popups/CovertOpsPanel.lua:884:--local plot = Map.GetPlot( x, y );`
- `Popups/CovertOpsPanel.lua:890:plot = Map.GetPlot(x + 2, y);`
- `Popups/CovertOpsPopup.lua:78:local plot = Map.GetPlot(x, y);`
- `Popups/DeclareWarPopup.lua:557:local plot = Map.GetPlot(iX, iY);`
- `Popups/DeclareWarPopup.lua:624:plot = Map.GetPlot(iX, iY);`
- `Popups/DeclareWarPopup.lua:681:local plot = Map.GetPlot(iX, iY);`
- `Popups/QuestLogPopup.lua:521:local plot = Map.GetPlot(plotX, plotY);`
- `Popups/TradeRouteOverview.lua:392:local pDestPlot = Map.GetPlot(v.DestX, v.DestY);`
- `PopupsGeneric/MinorCivEnterTerritoryPopup.lua:10:local plot = Map.GetPlot(iX, iY);`
- `ResourceIconManager.lua:92:local plot = Map.GetPlot( gridX, gridY );`
- `ResourceIconManager.lua:121:local plot = Map.GetPlot( gridX, gridY );`
- `ResourceIconManager.lua:140:local plot = Map.GetPlot( gridX, gridY );`
- `ResourceIconManager.lua:201:local plot = Map.GetPlot( gridX, gridY );`
- `ResourceIconManager.lua:227:local plot = Map.GetPlot( gridX, gridY );`
- `ResourceIconManager.lua:290:local plot = Map.GetPlot( gridX, gridY );`
- `UnitFlagManager.lua:1248:local pCityFlag = UpdateCityCargo( Map.GetPlot( gridPosX, gridPosY ) );`
- `UnitFlagManager.lua:1456:local plot = Map.GetPlot( gridVecX, gridVecY );`
- `UnitFlagManager.lua:1612:local plot = Map.GetPlot( unit:GetX(), unit:GetY() );`
- `UnitFlagManager.lua:1630:local pPlot = Map.GetPlot( ToGridFromHex( hexPos.x, hexPos.y ) );`
- `UnitMemberOverlay.lua:502:local plot = Map.GetPlot( gridVecX, gridVecY );`
- `WorldView/EnemyUnitPanel.lua:2196:local pPlot = Map.GetPlot( hexX, hexY );`
- `WorldView/PathHelpManager.lua:34:local plot = Map.GetPlot( data.x, data.y );`
- `WorldView/PlotHelpText.lua:29:local plot = Map.GetPlot( hexX, hexY );`
- `WorldView/TradeLogic.lua:1927:local pPlot = Map.GetPlot( data1, data2 );`
- `WorldView/UnitPanel.lua:1218:local improvementPlot			= Map.GetPlot(improvementPosition.x, improvementPosition.y);`
- `WorldView/WorldView.lua:294:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `WorldView/WorldView.lua:353:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `WorldView/WorldView.lua:441:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `WorldView/WorldView.lua:462:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `WorldView/WorldView.lua:506:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `WorldView/WorldView.lua:549:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `WorldView/WorldView.lua:578:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `WorldView/WorldView.lua:617:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `WorldView/WorldView.lua:640:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `WorldView/WorldView.lua:718:if (pHeadSelectedUnit:GetPlot() ~= Map.GetPlot( UI.GetMouseOverHex() ) ) then`
- `WorldView/WorldView.lua:723:if (pHeadSelectedUnit:GetPlot() == Map.GetPlot( UI.GetMouseOverHex() ) ) then`
- `WorldView/WorldView.lua:759:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `WorldView/WorldView.lua:842:local plot = Map.GetPlot( UI.GetMouseOverHex() );`
- `YieldIconManager.lua:50:local plot = Map.GetPlot( x, y );`
- `YieldIconManager.lua:74:local plot = Map.GetPlot( x, y );`
- `YieldIconManager.lua:271:local plot = Map.GetPlot( gridX, gridY );`

## Every line containing `:GetTerrainType(`

**Count:** 8

- `PlotMouseoverInclude.lua:121:convertedKey = Locale.ConvertTextKey(GameInfo.Terrains[plot:GetTerrainType()].Description);`
- `Popups/ReplayViewer.lua:1312:TerrainType = plot:GetTerrainType(),`
- `WorldView/EnemyUnitPanel.lua:1184:iModifier = pMyUnit:TerrainAttackModifier(pToPlot:GetTerrainType());`
- `WorldView/EnemyUnitPanel.lua:1187:local terrainTypeBonus = Locale.ConvertTextKey( GameInfo.Terrains[pToPlot:GetTerrainType()].Description );`
- `WorldView/EnemyUnitPanel.lua:1614:iModifier = pTheirUnit:TerrainDefenseModifier(pToPlot:GetTerrainType());`
- `WorldView/EnemyUnitPanel.lua:1617:local typeBonus = Locale.ConvertTextKey(GameInfo.Terrains[pToPlot:GetTerrainType()].Description);`
- `WorldView/EnemyUnitPanel.lua:2015:iModifier = theirUnit:TerrainDefenseModifier(theirPlot:GetTerrainType());`
- `WorldView/EnemyUnitPanel.lua:2018:local typeBonus = Locale.ConvertTextKey(GameInfo.Terrains[theirPlot:GetTerrainType()].Description);`

## Every line containing `:GetFeatureType(`

**Count:** 14

- `PlotMouseoverInclude.lua:48:local iFeature = plot:GetFeatureType();`
- `PlotMouseoverInclude.lua:58:local convertedKey = Locale.ConvertTextKey( GameInfo.Features[plot:GetFeatureType()].Description);`
- `PlotMouseoverInclude.lua:74:local convertedKey = Locale.ConvertTextKey( GameInfo.Features[plot:GetFeatureType()].Description);`
- `Popups/ReplayViewer.lua:1313:FeatureType = plot:GetFeatureType(),`
- `WorldView/EnemyUnitPanel.lua:1171:if (pToPlot:GetFeatureType() ~= -1) then`
- `WorldView/EnemyUnitPanel.lua:1174:iModifier = pMyUnit:FeatureAttackModifier(pToPlot:GetFeatureType());`
- `WorldView/EnemyUnitPanel.lua:1177:local featureTypeBonus = Locale.ConvertTextKey(GameInfo.Features[pToPlot:GetFeatureType()].Description);`
- `WorldView/EnemyUnitPanel.lua:1601:if (pToPlot:GetFeatureType() ~= -1) then`
- `WorldView/EnemyUnitPanel.lua:1604:iModifier = pTheirUnit:FeatureDefenseModifier(pToPlot:GetFeatureType());`
- `WorldView/EnemyUnitPanel.lua:1607:local typeBonus = Locale.ConvertTextKey(GameInfo.Features[pToPlot:GetFeatureType()].Description);`
- `WorldView/EnemyUnitPanel.lua:2002:if (theirPlot:GetFeatureType() ~= -1) then`
- `WorldView/EnemyUnitPanel.lua:2005:iModifier = theirUnit:FeatureDefenseModifier(theirPlot:GetFeatureType());`
- `WorldView/EnemyUnitPanel.lua:2008:local typeBonus = Locale.ConvertTextKey(GameInfo.Features[theirPlot:GetFeatureType()].Description);`
- `WorldView/UnitPanel.lua:1354:local iFeature = unit:GetPlot():GetFeatureType();`

## Every line containing `:GetResourceType(`

**Count:** 12

- `GenericWorldAnchor.lua:113:--local iResource = pTargetPlot:GetResourceType(iActiveTeam);`
- `GenericWorldAnchor.lua:201:local iResource = pPlot:GetResourceType(Game.GetActiveTeam());`
- `PlotMouseoverInclude.lua:191:if (plot:GetResourceType(iActiveTeam) >= 0) then`
- `PlotMouseoverInclude.lua:192:local resourceType = plot:GetResourceType(iActiveTeam);`
- `Popups/CityStateDiploPopup.lua:305:local iResourceType = pTargetPlot:GetResourceType(Game.GetActiveTeam());`
- `Popups/CityStateGreetingPopup.lua:182:local iResourceType = pTargetPlot:GetResourceType(Game.GetActiveTeam());`
- `PopupsGeneric/ConfirmImprovementRebuildPopup.lua:17:local ePlotResource = pPlot:GetResourceType();`
- `PopupsGeneric/ConfirmWonderSitePopup.lua:16:local ePlotResource = pPlot:GetResourceType();`
- `ResourceTooltipGenerator.lua:7:local iResourceID = plot:GetResourceType(Game.GetActiveTeam());`
- `WorldView/UnitPanel.lua:1684:local eResourceType = adjacentPlot:GetResourceType();`
- `WorldView/UnitPanel.lua:1922:local iResourceID = pPlot:GetResourceType(iActiveTeam);`
- `WorldView/UnitPanel.lua:1926:local pResource = GameInfo.Resources[pPlot:GetResourceType(iActiveTeam)];`

## Every line containing `:GetNumUnits(`

**Count:** 12

- `InGame.lua:247:local unitCount = plot:GetNumUnits();`
- `PlotMouseoverInclude.lua:277:local numUnits = plot:GetNumUnits();`
- `UnitFlagManager.lua:656:if( plot:GetNumUnits() > 1 )`
- `UnitFlagManager.lua:658:for i = 0, plot:GetNumUnits() - 1, 1`
- `UnitFlagManager.lua:790:local numUnits = pPlot:GetNumUnits();`
- `UnitFlagManager.lua:1148:local numUnits = pPlot:GetNumUnits();`
- `UnitFlagManager.lua:1632:local count = pPlot:GetNumUnits();`
- `UnitMemberOverlay.lua:506:local unitCount = plot:GetNumUnits();`
- `WorldView/EnemyUnitPanel.lua:2231:local iNumUnits = pPlot:GetNumUnits();`
- `WorldView/EnemyUnitPanel.lua:2296:local iNumUnits = pPlot:GetNumUnits();`
- `WorldView/EnemyUnitPanel.lua:2332:local numUnitsOnPlot = pPlot:GetNumUnits();`
- `WorldView/WorldView.lua:177:local unitCount = plot:GetNumUnits();`

## Every line containing `:GetUnit(`

**Count:** 12

- `InGame.lua:251:local pFoundUnit = plot:GetUnit(i);`
- `PlotMouseoverInclude.lua:279:local unit = plot:GetUnit(i);`
- `UnitFlagManager.lua:662:local test = plot:GetUnit( i );`
- `UnitFlagManager.lua:793:local pPlotUnit = pPlot:GetUnit( i );`
- `UnitFlagManager.lua:1155:local pPlotUnit = pPlot:GetUnit( i );`
- `UnitFlagManager.lua:1178:local pPlotUnit = pPlot:GetUnit( i );`
- `UnitFlagManager.lua:1634:local pUnit = pPlot:GetUnit( i );`
- `UnitMemberOverlay.lua:510:local unit = plot:GetUnit( i );`
- `WorldView/EnemyUnitPanel.lua:2236:pUnit = pPlot:GetUnit(i);`
- `WorldView/EnemyUnitPanel.lua:2301:pUnit = pPlot:GetUnit(i);`
- `WorldView/EnemyUnitPanel.lua:2338:local theirUnit = pPlot:GetUnit(i);`
- `WorldView/WorldView.lua:179:local unit = plot:GetUnit(i);`

## Every line containing `:GetPlotCity(`

**Count:** 15

- `CityBannerManager.lua:1829:local city = plot:GetPlotCity();`
- `CityBannerManager.lua:2020:if (plot:GetPlotCity():IsPuppet() and not player:MayNotAnnex()) then`
- `CityBannerManager.lua:2023:Data1 = plot:GetPlotCity():GetID(),`
- `CityBannerManager.lua:2205:local pCity = pPlot:GetPlotCity();`
- `InGame.lua:208:local city = unitPlot:GetPlotCity();`
- `PlotMouseoverInclude.lua:376:local pCity = plot:GetPlotCity();`
- `Popups/ChooseInternationalTradeRoutePopup.lua:122:local pOriginCity	= pOriginPlot:GetPlotCity();`
- `Popups/ChooseTradeUnitNewHome.lua:114:local pOriginCity = pOriginPlot:GetPlotCity();`
- `Popups/ChooseTradeUnitNewHome.lua:138:pTargetCity = pLoopPlot:GetPlotCity();`
- `Popups/CovertOpsPopup.lua:80:local city = plot:GetPlotCity();`
- `PopupsGeneric/ConfirmWonderSitePopup.lua:29:local pCity = pCityPlot:GetPlotCity();`
- `WorldView/EnemyUnitPanel.lua:2277:--local pCity = pPlot:GetPlotCity();`
- `WorldView/TradeLogic.lua:1929:pCity = pPlot:GetPlotCity();`
- `WorldView/WorldView.lua:278:local city = plot:GetPlotCity();`
- `WorldView/WorldView.lua:852:local city = unitPlot:GetPlotCity();`

## `receiver:GetPlot():Method(` chains

**Distinct methods:** 6 - **Total:** 15

- **`:HasMiasma`** - 4 calls in 1 file(s)
- **`:GetBuildTurnsLeft`** - 3 calls in 3 file(s)
- **`:GetBuildTurnsTotal`** - 3 calls in 3 file(s)
- **`:IsRiverCrossingToPlot`** - 2 calls in 1 file(s)
- **`:IsWater`** - 2 calls in 1 file(s)
- **`:GetFeatureType`** - 1 calls in 1 file(s)

## All `Map.*(` calls (any method)

- **`Map.GetPlot`** - 69 call(s) in 25 file(s)
- **`Map.PlotDistance`** - 13 call(s) in 7 file(s)
- **`Map.GetPlotByIndex`** - 12 call(s) in 8 file(s)
- **`Map.GetPlotXY`** - 9 call(s) in 5 file(s)
- **`Map.GetGridSize`** - 4 call(s) in 4 file(s)
- **`Map.GetNumPlots`** - 4 call(s) in 3 file(s)
- **`Map.PlotXYWithRangeCheck`** - 4 call(s) in 2 file(s)
- **`Map.PlotDirection`** - 3 call(s) in 2 file(s)
- **`Map.UpdateDeferredFog`** - 1 call(s) in 1 file(s)

## Plot-like receivers: `:Method` call counts (heuristic)

**Distinct methods:** 80 - **Total calls:** 488

- **`:GetX`** - 92 calls in 21 file(s)
- **`:GetY`** - 92 calls in 21 file(s)
- **`:GetOwner`** - 20 calls in 9 file(s)
- **`:GetPlotIndex`** - 20 calls in 6 file(s)
- **`:GetPlotCity`** - 15 calls in 10 file(s)
- **`:IsRevealed`** - 15 calls in 7 file(s)
- **`:CalculateYield`** - 13 calls in 4 file(s)
- **`:GetNumUnits`** - 12 calls in 6 file(s)
- **`:GetUnit`** - 12 calls in 6 file(s)
- **`:GetPlotStrategicSite`** - 11 calls in 2 file(s)
- **`:GetResourceType`** - 11 calls in 8 file(s)
- **`:IsCity`** - 9 calls in 5 file(s)
- **`:IsVisible`** - 9 calls in 6 file(s)
- **`:GetFeatureType`** - 8 calls in 3 file(s)
- **`:GetImprovementType`** - 7 calls in 4 file(s)
- **`:IsHills`** - 7 calls in 2 file(s)
- **`:GetNumResource`** - 6 calls in 4 file(s)
- **`:GetTeam`** - 6 calls in 4 file(s)
- **`:IsFriendlyTerritory`** - 6 calls in 1 file(s)
- **`:IsWater`** - 6 calls in 3 file(s)
- **`:GetPlotStation`** - 4 calls in 3 file(s)
- **`:GetTerrainType`** - 4 calls in 2 file(s)
- **`:HasImprovement`** - 4 calls in 3 file(s)
- **`:IsFighting`** - 4 calls in 1 file(s)
- **`:SetImprovementType`** - 4 calls in 1 file(s)
- **`:ChangeBuildProgress`** - 3 calls in 1 file(s)
- **`:GetActiveFogOfWarMode`** - 3 calls in 2 file(s)
- **`:GetOrbitalUnitInfluencingPlot`** - 3 calls in 2 file(s)
- **`:GetYield`** - 3 calls in 1 file(s)
- **`:IsOpenGround`** - 3 calls in 1 file(s)
- **`:IsRoughGround`** - 3 calls in 1 file(s)
- **`:IsStation`** - 3 calls in 3 file(s)
- **`:IsStrategicSite`** - 3 calls in 2 file(s)
- **`:SetResourceType`** - 3 calls in 1 file(s)
- **`:ChangeVisibilityCount`** - 2 calls in 1 file(s)
- **`:DefenseModifier`** - 2 calls in 1 file(s)
- **`:GetBuildProgress`** - 2 calls in 2 file(s)
- **`:GetBuildTurnsLeft`** - 2 calls in 2 file(s)
- **`:GetOrbitalUnitType`** - 2 calls in 1 file(s)
- **`:GetPlotMaintenance`** - 2 calls in 2 file(s)
- **`:GetSiteName`** - 2 calls in 2 file(s)
- **`:GetWorkingCity`** - 2 calls in 1 file(s)
- **`:GetYieldWithBuild`** - 2 calls in 2 file(s)
- **`:HasMiasma`** - 2 calls in 2 file(s)
- **`:IsEnemyCity`** - 2 calls in 2 file(s)
- **`:IsOutpost`** - 2 calls in 2 file(s)
- **`:IsOwned`** - 2 calls in 2 file(s)
- **`:IsTradeRoute`** - 2 calls in 1 file(s)
- **`:IsVisibleEnemyUnit`** - 2 calls in 2 file(s)
- **`:SetLayerResourceType`** - 2 calls in 1 file(s)
- **`:SetMiasma`** - 2 calls in 1 file(s)
- **`:SetRevealed`** - 2 calls in 1 file(s)
- **`:CanSeePlot`** - 1 calls in 1 file(s)
- **`:GetBuildTime`** - 1 calls in 1 file(s)
- **`:GetFeatureProduction`** - 1 calls in 1 file(s)
- **`:GetHealth`** - 1 calls in 1 file(s)
- **`:GetLayerUnit`** - 1 calls in 1 file(s)
- **`:GetNumFriendlyUnitsOfType`** - 1 calls in 1 file(s)
- **`:GetNumLayerUnits`** - 1 calls in 1 file(s)
- **`:GetPlotStrategicSiteData`** - 1 calls in 1 file(s)
- **`:GetRevealedImprovementType`** - 1 calls in 1 file(s)
- **`:GetRevealedOwner`** - 1 calls in 1 file(s)
- **`:GetRevealedRouteType`** - 1 calls in 1 file(s)
- **`:GetUnhealth`** - 1 calls in 1 file(s)
- **`:GetVisibilityCount`** - 1 calls in 1 file(s)
- **`:HasInfluencingOrbitalUnit`** - 1 calls in 1 file(s)
- **`:IsAdjacentTeam`** - 1 calls in 1 file(s)
- **`:IsBuildRemovesFeature`** - 1 calls in 1 file(s)
- **`:IsCanyon`** - 1 calls in 1 file(s)
- **`:IsFreshWater`** - 1 calls in 1 file(s)
- **`:IsImprovementPillaged`** - 1 calls in 1 file(s)
- **`:IsLake`** - 1 calls in 1 file(s)
- **`:IsMountain`** - 1 calls in 1 file(s)
- **`:IsResourceConnectedByImprovement`** - 1 calls in 1 file(s)
- **`:IsRiver`** - 1 calls in 1 file(s)
- **`:IsRoutePillaged`** - 1 calls in 1 file(s)
- **`:IsUnitBlockingCityWork`** - 1 calls in 1 file(s)
- **`:SetFeatureType`** - 1 calls in 1 file(s)
- **`:SetImprovementPillaged`** - 1 calls in 1 file(s)
- **`:SetRouteType`** - 1 calls in 1 file(s)
