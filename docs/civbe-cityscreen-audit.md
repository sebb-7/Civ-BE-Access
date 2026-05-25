# CivBE city screen audit (Steam assets)

Sources: every path under `assets\UI\InGame` whose filename contains `City` (primary implementation: `CityView\CityView.lua` / `CityView.xml`). Companion files such as `CityList`, `CityBannerManager`, plot purchase popups, and city-state dialogs exist but **do not** replace `CityView` for the core city screen UX.

---

## 1. Production queue — listing and selection

- **Capacity:** `MAX_QUEUE_ITEMS = 6` (`CityView.lua`). Queue rows map to XML controls **`b1box`** … **`b6box`**; each row has **`bNimage`**, **`bNname`**, **`bNturns`**, **`bNup`** / **`bNdown`** (reorder), **`bNremove`** (pop from queue).
- **Visibility:** Rows are hidden by default (`ClearCityUIInfo`, start of `OnCityViewUpdate`). When **`g_isProductionQueueOpen`** is true and **`city:GetOrderQueueLength()`** > 0, rows `b1`…`bqLength` are shown; **`bNdown`** hidden on last item; **`bNup`** hidden on first (with extra rules when an item is **maintain**/process — see below).
- **Queue open state:** Checkbox **`ShowQueueProductionButton`** → `RegisterCheckHandler(OnToggleShowProductionQueue)` toggles **`g_isProductionQueueOpen`** and runs `OnCityViewUpdate` plus `LuaEvents.CityQueueDirty`.
- **Queue content:** `UpdateThisQueuedItem(city, queuedItemNumber, queueLength)` reads **`city:GetOrderFromQueue(queuedItemNumber - 1)`** and branches on **`OrderTypes.ORDER_TRAIN` / `ORDER_CONSTRUCT` / `ORDER_CREATE` / `ORDER_MAINTAIN`**, populating name, portrait, turns (or hiding turns for maintains), and tooltips via `GetHelpTextForUnit`, `GetHelpTextForBuilding`, etc.
- **Removing an item:** `OnRemoveClick` → **`Game.SelectedCitiesGameNetMessage(GameMessageTypes.GAMEMESSAGE_POP_ORDER, num)`** with void1 **0–5** on **`b1remove`–`b6remove`**. If queue length is 1, **`b1remove`** is forced hidden.
- **Reordering:** `OnSwapClick` → **`Game.SelectedCitiesGameNetMessage(GameMessageTypes.GAMEMESSAGE_SWAP_ORDER, num)`**; void1 indices wire **swap-with-below** (e.g. `b1down`/`b2up` both use index 0). **`b6down`** callback is commented out.
- **Choose / change production (not queue row “selection”):** **`ProductionButton`** → `OnProductionClick` queues **`BUTTONPOPUP_CHOOSEPRODUCTION`** with **`Data1 = city:GetID()`**, **`Option1 =`** (queue open and queue non-empty), **`Option2 = false`** (build, not rush-buy). Labels switch between choose / change / queue-prod modes based on queue length and `g_isProductionQueueOpen`.
- **Production refresh hook:** **`Events.SpecificCityInfoDirty`** with **`CityUpdateTypes.CITY_UPDATE_TYPE_PRODUCTION`** triggers **`OnCityViewUpdate`**. **`SerialEventCityScreenDirty`** / **`SerialEventCityInfoDirty`** also call **`OnCityViewUpdate`**.
- When queue is full (≥6 items) or **any** queued item is **maintain**, **`ProductionButton`** is **disabled**.

---

## 2. City name, population, health (UI + Lua sources)

**Name**

- **`city:GetNameKey()`** → localized, truncated into **`CityNameTitleBarLabel`** (capital icon width accounted for).

**Population / growth**

- **`Controls.CityPopulation`** ← `math.floor(city:GetPopulation())`.
- **`Controls.CitizensLabel`** ← uppercased **`TXT_KEY_CITIZENS`** with count; tooltip shows food bucket **`city:GetFood()` / `city:GrowthThreshold()`** and **`city:FoodDifference()`**.
- **`Controls.TurnsUntilNewCitizen`** — stagnation / starvation / turns-to-growth text from food state.

**Combat HP (banner)**

- **`OnCitySetDamage(city:GetDamage(), city:GetMaxHitPoints())`** drives **`Controls.HPMeter`** percent and green/yellow/red bar texture (**`city:GetDamage()`**, **`city:GetMaxHitPoints()`**).
- **`Controls.Defense`** shows **`math.floor(city:GetStrengthValue() / 100)`** with tooltip including current/max HP (**`TXT_KEY_NUM_COMBAT_STRENGTH`**, **`TXT_KEY_NUM_CUR_HIT_POINTS`**).

**City “health” (yield / happiness analogue)**

- **Banner:** **`HealthLabel`** uses **`city:GetLocalHealth()`** with good/bad/neutral color and **`[ICON_HEALTH]`** vs **`[ICON_UNHEALTH]`**.
- **Yield strip:** **`HealthPerTurnLabel`** shows **`city:GetLocalHealth()`** again as a per-turn line (**`TXT_KEY_CITYVIEW_PERTURN_TEXT`**) beside energy/science/culture.

**Related refresh**

- Player tint colors refresh many banner controls (**`CitizensLabel`**, growth bar, production bar, prev/next city, etc.) in **`RefreshPlayerColoredItems`** when the active civilization colors change.

---

## 3. Citizen management controls

- **AI focus (“governor”):** **`FoodFocusButton`**, **`ProductionFocusButton`**, **`EnergyFocusButton`**, **`ResearchFocusButton`**, **`CultureFocusButton`** — each **`SetVoid1(CityAIFocusTypes.*)`** and **`RegisterCallback(Mouse.eLClick, CitizenFocusChanged)`**. Active focus shows **`XF...Selected`** overlays. **`CitizenFocusChanged`** calls **`Network.SendSetCityAIFocus(city:GetID(), focus)`**; resetting focus path calls **`OnResetForcedTiles`** first when focus is **`NO_CITY_AI_FOCUS_TYPE`**.
- **Health focus:** **`HealthFocusButton`** exists with **`HealthPerTurnLabel`** inside; **`RegisterCallback` for CitizenFocusChanged is commented TODO** — no working health-focus toggle in Lua.
- **Reset forced tiles:** **`ResetButton`** → **`CitizenFocusChanged(NO_CITY_AI_FOCUS_TYPE)`**; **`OnResetForcedTiles`** sends **`TASK_CHANGE_WORKING_PLOT`** with plot index **`0`** to clear assignments.
- **Per-plot citizen toggles:** World-anchored **`PlotButtonInstance`** controls: **`PlotButtonClicked(iPlotIndex)`** sends **`Network.SendDoTask(..., TASK_CHANGE_WORKING_PLOT, iPlotIndex, ...)`** when `iPlotIndex > 0`. City-center uses **`TASK_CHANGE_WORKING_PLOT` with `-1`** void and **`OnResetForcedTiles`** pattern for reset icon. Vanilla registers these with **`Mouse.eLCLick`** (sic) as in **`CityView.lua`** lines ~2073–2186.
- **Slackers / unemployed:** **`UnemployedCitizens`**, **`NumUnemployedCitizens`**, **`UnemployedCitizensLabel`** display **`city:GetSpecialistCount(DEFAULT_SPECIALIST)`**. **`OnSlackersSelected`** ( **`TASK_REMOVE_SLACKER`** ) is defined but **no `RegisterCallback` found** in `CityView.lua` for that grid — likely dead code or wired outside this file.

**Specialists**

- Buildings with **`SpecialistType`** spawn **`BuildingSpecialistsInstance`** rows; **`OnAddSpecialist`** / **`OnRemoveSpecialist`** on **`specialist.Backing`** (when **`city:IsNoAutoAssignSpecialists()`**) call **`Game.SelectedCitiesGameNetMessage`** with **`TASK_ADD_SPECIALIST`** / **`TASK_REMOVE_SPECIALIST`**.

---

## 4. Tab / panel switching

There are **no named tabs** like a pivot control; folding is implemented as toggles:

- **`ShowQueueProductionButton`** — show queue rows vs collapsed production strip.
- **`ShowQueueBuildWondersButton`** — **`RegisterCheckHandler(OnToggleShowCityContents)`** toggles **`g_isCityContentsListOpen`** and **`BuildingListBackground`** visibility (buildings/wonders/specialists scroll list).

**Sections within the buildings list**

- **`OnImprovementProjectsHeaderSelected`**, **`OnWondersHeaderSelected`**, **`OnBuildingsHeaderSelected`**, **`OnSpecialistsHeaderSelected`** flip boolean **open** flags and rerun **`OnCityViewUpdate`** (accordion-style headings).

**Interface modes**

- Entering city screen: **`OnEnterCityScreen`** sets **`UI.SetInterfaceMode(INTERFACEMODE_PURCHASE_PLOT)`** for buy-plot UX and highlights purchasable tiles in **`UpdateHexHighlights`**.
- **`INTERFACEMODE_WONDER_PLOT_SELECTION`** is called out in input handling (Escape/Return swallowing differs).

**City “view only”**

- **`UI.IsCityScreenViewingMode()`** disables citizen focus buttons, **`ResetButton`**, buy/work plot buttons (**`DoTestViewingModeOnly`**), hides **edit**, and restricts production/purchase (see **`OnSpecificCityInfoDirty`** tail).

---

## 5. Purchase / buy controls

- **Purchase units/buildings:** **`PurchaseButton`** → **`OnPurchaseButton`**: same popup as production (**`BUTTONPOPUP_CHOOSEPRODUCTION`**) but **`Option2 = true`** (rush-buy / purchase mode). **`Option1`** mirrors production (queue-aware).
- **Buy adjacent tiles:** When in purchase-plot interface mode and not viewing-only, **`g_BuyPlotButtonIM`** spawns **`BuyPlotAnchoredButton`** per eligible plot → **`OnConfirmBuyPlotButtonClicked`** → **`LuaEvents.RaiseConfirmPlotPurchase`**. **`CityConfirmPlotPurchase`** overlay (**`CityConfirmPlotPurchase.lua`**) completes purchase via **`LuaEvents.DoPlotPurchase`** → **`Network.SendCityBuyPlot`** (**`BuyPlotAnchorButtonClicked`**).
- **`ProductionButton`** / **`PurchaseButton`** disabled when the city owner is not the active player.

---

## File index (`*City*` under InGame)

| Area | Paths |
|------|--------|
| Core screen | `CityView/CityView.lua`, `CityView.xml`, `CityView/CityConfirmPlotPurchase.*` |
| Lists / overlays | `CityList.*`, `CityBannerManager.*` |
| Naming / diplomacy | `Popups/SetCityName.*`, city-state popups, `CityStateStatusHelper.lua` |
| Generic popups | `PopupsGeneric/AnnexCityPopup`, `CityPlotManagementPopup`, `ConfirmCityTaskPopup`, `PuppetCityPopup` |
