# CivBE orbital units audit (`assets\\UI\\InGame` Lua)

Steam tree scanned: **`…\Sid Meier's Civilization Beyond Earth\assets\UI\InGame\**\*.lua`** (recursive). There are **no** files whose names contain **`Orbital`** or **`Satellite`**.

---

## 1. Files that mention orbital / satellite / launch / recall

### By keyword (orbit, satellite, deorbit)

| Pattern | Hits | Representative files |
|--------|------|-------------------------|
| `orbit` / `Orbital` / `orbital` | Many | `InGame.lua`, `WorldView.lua`, `UnitPanel.lua`, `Bombardment.lua`, … |
| `satellite` | 1 comment | `Popups\\UnitUpgradePopup.lua` (~\"Ignore satellites…\") |
| `deorbit` / `DEORBIT` | Notifications + perk help | `WorldView\\NotificationPanel.lua`, `InfoTooltipInclude.lua` |
| `Launch` (`LaunchButton`, orbital launch UX) | Split sense | Expedition **loadout** `Loadout\\LoadoutRoot.lua` uses **Launch** for **expedition / loadout**, not orbital combat. **Orbital** placement uses **`INTERFACEMODE_LAUNCH_ORBITAL_UNIT`** (`InGame.lua`, `WorldView.lua`). |
| `recall` / `Recall` | **None** | No matches under InGame Lua for unit recall wording. Early deorbit may be surfaced only as engine missions / **`Game.HandleAction`** (not named \"recall\" in this Lua tree). |

### Lua files that materially implement orbital UX (recommended reading order)

- **`InGame.lua`** — orbital **hex highlight** styles, **`EnterOrbitalView` / `ExitOrbitalView`**, **`HighlightOrbitalCoveragePlots`**, **`HighlightOrbitalEffectPlots`**, **`INTERFACEMODE_LAUNCH_ORBITAL_UNIT`** mouse-over, **`Shift+O`** shortcut, **`g_PerPlayerOrbitalViewSettings`**, clears on Escape when in orbital view.
- **`WorldView\\WorldView.lua`** — **`OrbitalAttack`**, **`MISSION_ORBITAL_ATTACK`**, city **`TASK_ATTACK_ORBITAL`**, **`INTERFACEMODE_ORBITAL_ATTACK` / CITY / LAUNCH_ORBITAL** input routing, **`missionTypeLButtonUpHandler`** (reads **`GameInfo.InterfaceModes[mode].Mission`** for launch missions).
- **`Bombardment.lua`** — **`BeginOrbitalAttack` / `EndOrbitalAttack`**, **`OrbitalStrikeHighlight`** (unit **`OrbitalAttackRange`**, **`CanAttackOrbitalAt`**; city **`GetOrbitalStrikeRange`**, **`CanAttackOrbitalAt`**).
- **`WorldView\\DiploCorner.lua`** — **`OrbitalViewButton`** → **`Events.SerialEventSetOrbitalView(true)`**, **`OrbitalTail`** visibility vs **`UI.IsInOrbitalView()`**, Planetfall quirks.
- **`UnitFlagManager.lua`** — orbital flags under **`Controls.OrbitalFlags`**, **`UnitFlagOrbital`** art, **`InOrbitOffset`** when **`unit:IsInOrbit()`**, **`OnSetOrbitalView`** subscription.
- **`WorldView\\UnitPanel.lua`** — movement box uses orbit **duration**, **`INTERFACEMODE_ORBITAL_ATTACK`** tooltip **`unit:OrbitalAttackRange()`**, skips landmark actions when **`unit:IsInOrbit()`**.
- **`PlotMouseoverInclude.lua`** — **`plot:GetOrbitalUnitInfluencingPlot()`** merged into rollover unit list; **`IsInOrbit`** tag in unit text.
- **`CityBannerManager.lua`** — **anti-orbital strike** (`ShouldShowAntiOrbitalStrikeButton`, **`city:CanAttackOrbitalNow()`**) → **`INTERFACEMODE_CITY_ORBITAL_ATTACK`**.
- **`StationHelper.lua`** — **`GetOrbitalUnitInfluencingPlot`**, **`GetOrbitalUnitType`**, **`GameInfo.OrbitalUnits`** for station trade yield mod.
- **`Popups\\MilitaryOverview.lua`** — separate **`OrbitalStack`** for **`unit:IsOrbitalUnit()`**, no movement in list.
- **`WorldView\\EnemyUnitPanel.lua`** — **`GetCombatModFromOrbitalUnits()`** breakdown row.
- **`TechTree\\TechFilterFunctions.lua`** — **`TECHFILTER_ORBITAL`**, **`GameInfo.OrbitalUnits`**, **Lasercom Satellite** prerequisite hook.
- **`InfoTooltipInclude.lua`** — **`GetTurnsUnitAllowedInOrbit`**, **`GameInfo.OrbitalUnits`** effect range/duration strings, orbital coverage / virtues / perks (incl. **`AllowManualDeorbit`** flag name in DB-derived help).
- **`WorldView\\NotificationPanel.lua`** — types **`GROUND_CAN_ATTACK_ORBITAL`**, **`ORBITAL_CAN_ATTACK_GROUND`**, **`CLOSE_TO_DEORBIT`**.
- **`LeaderHead\\DiscussionDialog.lua`** — diplo strings / events for **orbital deployment** warnings and promises.

---

## 2. How orbital units differ from surface units in Lua (API surface observed in UI)

Observations are **from call sites only** — the CvUnit / CvCity bindings live in native code.

### Unit-level flags and state

| API (as used) | Typical meaning in UI |
|---------------|----------------------|
| **`unit:IsOrbitalUnit()`** | Class taxonomy: orbital stack in military overview; uses **`OrbitalFlag`** visuals; orbital coverage plot logic keys off **`GetOrbitalUnitType()`**. |
| **`unit:IsInOrbit()`** | **Deployed**: flag Y offset; orbital view draws **effect** footprints; mouseover suffix **orbit**; **`UpdateUnitActions`** skips **landmark** actions on ground plots. Immobile orbital **not yet launched** stays surface-side (`CanLaunchIntoOrbit` branch in **`UnitPanel`**). |
| **`unit:GetOrbitalUnitType()`** | Indexes **`GameInfo.OrbitalUnits[…]`** (e.g. **`EffectRange`**, **`FloatsIntoOrbit`**, **`StationTradeYieldMod`** usage path). |

### Orbital placement and attack (missions / modes)

| API / constant | Role |
|----------------|------|
| **`InterfaceModeTypes.INTERFACEMODE_LAUNCH_ORBITAL_UNIT`** | Placement mode; highlight valid/invalid launch cells (**`CanLaunchIntoOrbitTo`**) and eventually **`Game.SelectionListGameNetMessage(..., eInterfaceModeMission, …)`** from **`missionTypeLButtonUpHandler`** where **`GameInfo.InterfaceModes[mode].Mission`** maps to the engine mission enum. |
| **`unit:CanLaunchIntoOrbit()`** / **`CanLaunchIntoOrbitTo(x,y)`** | UI gating for status text vs launch highlights. |
| **`InterfaceModeTypes.INTERFACEMODE_ORBITAL_ATTACK`** | Ground **unit** anti-orbital strike; **`MISSION_ORBITAL_ATTACK`** pushed on valid plot. |
| **`InterfaceModeTypes.INTERFACEMODE_CITY_ORBITAL_ATTACK`** | City **`TASK_ATTACK_ORBITAL`** instead of **`PUSH_MISSION`**. |
| **`unit:CanAttackOrbital()`**, **`CanAttackOrbitalAt(x,y)`**, **`OrbitalAttackRange()`** | Range ring + **`UnitPanel`** disabled help (**`TXT_KEY_ORBITAL_ATTACK_NONE_IN_RANGE`**). |

### Influence on tiles and other systems

| API | Role |
|-----|------|
| **`unit:GetOrbitalEffectRange()`** | Drives **`HighlightOrbitalEffectPlots`** (square radius via **`Map.PlotXYWithRangeCheck`**). |
| **`plot:GetOrbitalUnitInfluencingPlot()`**, **`plot:HasInfluencingOrbitalUnit()`** | Rollover + overlap highlight layering. |

### Combat preview

| API | Role |
|-----|------|
| **`unit:GetCombatModFromOrbitalUnits()`** | Shown as a modifier bucket in **`EnemyUnitPanel`**. |

### Buildings / empire

| API / data | Role |
|------------|------|
| **`Players[player]:GetOrbitalCoveragePlots()`** | Tiles where the player **may** place orbitals (**`HighlightOrbitalCoveragePlots`**); indices via **`Map.GetPlotByIndex`**. |
| **`GameInfo.Units`** row **`Orbital`** link → **`GameInfo.OrbitalUnits`** | Tooltip composition in **`InfoTooltipInclude`**. |
| **`building.OrbitalCoverageChange`**, virtues / perks | Text-only modifiers in **`InfoTooltipInclude`** (coverage radius, duration, production). |

**Practical distinction vs surface**: UI treats orbitals as **deployment-stateful** (**`IsInOrbit`**), **placement-constrained** (coverage + **`CanLaunchIntoOrbitTo`**), **mostly non-moving** (**duration replaces movement fraction** while in orbit), and **strike-targetable** (**`MISSION_ORBITAL_ATTACK`** / **`TASK_ATTACK_ORBITAL`**).

---

## 3. Orbital view / layer — not a second map, but a highlight + flag mode

There is **no** separate orbital **camera** Lua in this folder; orbit is surfaced as:

1. **`UI.IsInOrbitalView()`** — polled everywhere (Escape handling, diplomacy corner tail, **`OnSetOrbitalView`**).
2. **`Events.SerialEventSetOrbitalView(bool [, …])`** — authoritative toggle; **`InGame.lua`** listens and calls **`EnterOrbitalView` / `ExitOrbitalView`**. **`UnitFlagManager.lua`** subscribes to adjust UI.
3. **User triggers**
   - **`WorldView\\DiploCorner.lua`** — **`OrbitalViewButton`**.
   - **`InGame.lua` `KeyEvents.KeyUp`** — **`Shift+O`** turns **on** orbital view (`SerialEventSetOrbitalView(true)`). (Escape still exits it when active.)
   - **`DefaultMessageHandler`** Escape — exits orbital view if active **before** opening in-game menu.
4. **`EnterOrbitalView`** draws:
   - **Coverage** overlays via **`OrbitalCoverage` / `OrbitalCoverageInactive` / special `OrbitalRocktopusMarker`** for **`FloatsIntoOrbit`** units on their own tile.
   - Every **in-orbit** unit’s **effect footprint** (**`OrbitalEffectSelf` / `OrbitalEffectOther`**).
5. **`RefreshOrbitalView`** hooks **`SerialEventGameDataDirty`**, grid on/off hex events, so highlights stay current.
6. **Hotseat persistence**: **`g_PerPlayerOrbitalViewSettings`** reapplies orbital view preference on active player switches (`InGame.lua`).

**Related:** **`INTERFACEMODE_LAUNCH_ORBITAL_UNIT`** **forces orbital view partly off**: handlers call **`Events.SerialEventSetOrbitalView(false, true/false)`** with two args (signature matches engine event — placement mode interacts with orbital layer).

---

## 4. Orbital unit range and duration — where Lua reads them

### Duration (remaining life in orbit)

| Source | Location |
|--------|----------|
| **`unit:GetTurnsAllowedInOrbit()`** | **`WorldView\\UnitPanel.lua`** (`UpdateUnitStats`) — numerator/denominator with **`ICON_ORBITAL_DURATION`**. |
| **`unit:GetTurnsInOrbit()`** | Same — elapsed vs total; tooltip **`TXT_KEY_UPANEL_UNIT_ORBITAL_DURATION_TT`**. |
| **`Players:GetTurnsUnitAllowedInOrbit(unitTypeId, …)`** | **`InfoTooltipInclude.lua`** production / purchase help (**`TXT_KEY_PRODUCTION_ORBITAL_DURATION`**). |

### Operational / combat range

| Quantity | Lua usage |
|-----------|-----------|
| **Orbital effect radius** (`EffectRange` in **`GameInfo.OrbitalUnits`**) | Shown in production tooltips (**`TXT_KEY_PRODUCTION_ORBITAL_EFFECT_RANGE`**); **runtime** **`unit:GetOrbitalEffectRange()`** for **`HighlightOrbitalEffectPlots`**. |
| **Anti-orbital strike radius** (`OrbitalAttackRange`) | **`Bombardment.OrbitalStrikeHighlight`**, **`UnitPanel`** disabled strings. |
| **City orbital strike radius** | **`city:GetOrbitalStrikeRange()`** alongside **`city:CanAttackOrbital()` / `CanAttackOrbitalAt`**. |

### Database / perk / policy hooks (text-facing)

Help text references DB columns such as **`OrbitalProductionModifier`**, **`OrbitalDurationModifier`**, **`OrbitalCoverageModifier`**, **`OrbitalCoverageRadiusChange`**, **`AllowManualDeorbit`**, **`RangeAgainstOrbitalChange`** — authored in **`InfoTooltipInclude.lua`** (no extra Lua imperative logic beyond assembling strings).

---

## 5. "Satellite" and "Recall" wording

- **Satellite**: only a **developer comment** in **`UnitUpgradePopup.lua`** filtering candidates; gameplay uses **orbital** vocabulary and **`GameInfo.OrbitalUnits`**, not separate "Satellite" type names in Lua paths (except **`UNIT_LASERCOM_SATELLITE`** as a **`GameInfo.Units`** key in **`TechFilterFunctions.lua`**).

- **Recall**: **no** `Recall`/`recall` token in **`InGame` Lua**. Bringing a unit down is likely **`Game.HandleAction` / missions** surfaced as generic **`GameInfoActions`** buttons (would appear dynamically in **`UnitPanel`** without matching this substring scan).

---

## 6. Quick reference — engine events tied to orbital UX

| Event | Subscribers / emitters seen |
|-------|------------------------------|
| **`Events.SerialEventSetOrbitalView`** | `InGame.lua` (emitter + handler `OnSetOrbitalView`), `DiploCorner.lua`, `UnitFlagManager.lua` |
| **`Events.SerialEventHexHighlight` / `Events.ClearHexHighlightStyle`** | Multiple **`g_Orbital*`** highlight style keys in **`InGame.lua`** |
| **`Events.InterfaceModeChanged`** | Orbital modes chain into **`Bombardment`** / orbital view refresh |
