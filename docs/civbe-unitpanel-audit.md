# CivBE unit action panel audit (Steam assets)

**Scope:** filenames under `assets\UI\InGame` containing **`Unit`** or **`Action`**. **`Hud`** returned **zero** matches; **`WorldView\ActionInfoPanel`** is documented briefly as the **end-turn / global action strip**, not per-unit buttons.

Files touched directly for mapping:

| File | Role |
|------|------|
| `WorldView\UnitPanel.lua`, `WorldView\UnitPanel.xml` | Primary selected-unit panel + dynamic action grids |
| `WorldView\ActionInfoPanel.lua`, `ActionInfoPanel.xml` | End turn and turn-state prompts |
| `WorldView\EnemyUnitPanel.lua`, `EnemyUnitPanel.xml` | Enemy / alternate combat-summary panel (minimal button wiring in Lua for this audit) |
| `UnitList.lua`, `UnitList.xml` | Unit list sidebar; reacts to **`UI.GetHeadSelectedUnit()`** and **`Events.UnitSelectionChanged`** |

Other **`Unit*`** matches (`UnitFlagManager`, `UnitUpgradeHelper`, orbit/trade/set-name popups) are ancillary to this panel.

---

## 1. Unit action button IDs and handlers

### Dynamic actions (spawned instances)

Most “action buttons” are **not** unique static IDs. **`UnitPanel.lua`** uses **`InstanceManager`** templates:

| Manager | Anchor stack | Slot |
|---------|----------------|------|
| **`g_PrimaryIM`** | `Controls.PrimaryStack` | **`OrderPriority > 100`** in **`GameInfoActions`** |
| **`g_SecondaryIM`** | `Controls.SecondaryStack` | **`OrderPriority`** ≤ **100** |
| **`g_BuildIM`**, **`g_PromotionIM`** | **`Controls.WorkerActionPanel`** (inside **`BuildPanel`**) | Build / promotion / route actions |
| Template | XML instance **`UnitAction`**, anchor control **`UnitActionButton`** |

**Per-instance wiring (same pattern for primary, secondary, build, promotions):**

- **`instance.UnitActionButton:RegisterCallback(Mouse.eLClick, OnUnitActionClicked)`**
- **`instance.UnitActionButton:SetVoid1(iAction)`** where **`iAction`** indexes **`GameInfoActions`**.

**Handlers:**

- **`OnUnitActionClicked(action)`** — if **`GameInfoActions[action].SubType == PROMOTION`** plays a confirm sound; then **`Game.HandleAction(action)`**.
- **`OnLandmarkActionClicked`** — **`pActivePlayer:HandleLandmarkAction(action, plotIndex)`**; plot from **`UI.GetSelectionPlot()`** unless **`SetVoid2(improvementPlot:GetPlotIndex())`** in **`UpdateImprovementActions`**.

Landmark-improvement actions also use **`UnitAction`** instances with **`OnLandmarkActionClicked`**.

### Special static case: founding a city

- When **`GameInfoActions[iAction].Type == "MISSION_FOUND"`**, **`g_BuildCityControlMap`** binds **`Controls.BuildCityButton`** as the **`UnitActionButton`** stand-in (**`BuildCityButton:SetHide(false)`**). Same **`OnUnitActionClicked`** registration path applies once **`instance`** points at **`g_BuildCityControlMap`** ( **`UnitPanel.lua`** ~206–282).

### Other static **`UnitPanel`** callbacks

| Control ID | Handler | Behavior |
|------------|---------|----------|
| **`CycleLeft`** | **`OnCycleLeftClicked`** | **`Game.CycleUnits(true, true, false)`** |
| **`CycleRight`** | **`OnCycleRightClicked`** | **`Game.CycleUnits(true, false, false)`** |
| **`UnitNameButton`** | **`OnUnitNameClicked`** | **`UI.LookAtSelectionPlot()`** |
| **`RenderedUnitPortrait`** | **`OnRenderedUnitPortraitClicked`** | **`UI.LookAtSelectionPlot()`** |

**Commented:** **`RecommendedActionButton`** + **`Controls.UnitPortraitButton` RClick** paths are disabled in current Lua.

### **`ActionInfoPanel`** (not unit-specific)

Major controls: **`EndTurnButton`** (LC **`OnEndTurnClicked`**, RC **`OnEndTurnRightClicked`**), **`PleaseWait_Round`**, **`EndTurnButton_Round`**, **`UnitNeedsOrders_Round`** — all LClick **`OnEndTurnClicked`**. This manages **next turn**, **waiting**, **needs orders**, **science/production/virtue** flashing overlays—not individual unit orders.

---

## 2. How the selected unit is tracked in Lua

- **Authoritative game API:** **`UI.GetHeadSelectedUnit()`** wherever the UI needs the current selection (**`OnInfoPaneDirty`**, tooltips **`TipHandler`**, etc.).
- **Panel-local comparison:** **`g_lastUnitID`** (initialized **-1**). **`OnInfoPaneDirty`** compares **`unit:GetID()`** to **`g_lastUnitID`** to detect changes and collapse stacks / fire **`Events.UnitSelectionChanged`** (see §4).

**Improvement fallback:** **`UI.GetSelectedImprovementType()`** + **`UI.GetSelectedImprovementPlotX/Y`** when no unit/city heads the selection (**`UnitPanel.lua`** continuation after unit branch).

**City selection:** **`UI.GetHeadSelectedCity()`** switches the panel to **`UpdateCityPortrait`** / hides unit stats.

---

## 3. Unit stats — health, moves, strength (Lua accessors)

Declared in **`UpdateUnitStats`** / **`UpdateUnitHealthBar`** (**`WorldView\UnitPanel.lua`**):

| Display control | Source |
|-----------------|--------|
| **Movement / status** | **`unit:MovesLeft()`**, **`unit:MaxMoves()`** scaled by **`GameDefines.MOVE_DENOMINATOR`**; air uses **`unit:Range()`**; orbital uses **`GetTurnsAllowedInOrbit` / `GetTurnsInOrbit`**; immobile branch tests **`unit:IsImmobile()`**, **`IsOrbitalUnit`**, **`IsTrade`** |
| **Melee/ranged strength** | **`Controls.UnitStatStrength`** from **`unit:GetCombatStrength()`** (non-embarked, non-air); air uses **`GetRangedCombatStrength`** |
| **Ranged box** | **`unit:GetCombatStrength`** vs **`unit:GetFireSupportUnitStrength`**, embarked damage, **`GetRangedCombatStrength`**, **`CargoSpace()`** overrides label |
| **Health bar** | **`unit:GetDamage()`** vs **`GameDefines.MAX_HIT_POINTS`** (**`MaxDamage`**); **`Controls.GreenBar` / `YellowBar` / `RedBar`** segmented by percent; tooltip **`TXT_KEY_UPANEL_SET_HITPOINTS_TT`** |

Promotion icons: **`g_EarnedPromotionIM`** over **`EarnedPromotionInstance`** iterating **`GameInfo.UnitPromotions`**.

---

## 4. How unit selection changes are signaled

**Refresh driver**

- **`Events.SerialEventUnitInfoDirty.Add(OnInfoPaneDirty)`** — main pump that hides/show the panel, swaps unit vs improvement vs city portrait, calls **`UpdateUnitActions`**, **`UpdateUnitPortrait`**, **`UpdateUnitPromotions`**, **`UpdateUnitStats`**, **`UpdateUnitHealthBar`**, **`UpdatePerkIcons`**.

- **`Events.UnitSelectionChanged`** — **`OnInfoPaneDirty`** fires this when **`g_lastUnitID`** differs from **`unit:GetID()`**: first notifies **deselection** of the old id (coordinates zeroed), then **selection** of the new **`unitID`** with hex from **`ToHexFromGrid(unit:GetX/GetY)`**. When **`unit` is nil**, it fires **deselection** for **`g_lastUnitID`** if that was not **-1**.

**List UI**

- **`UnitList.lua`** calls **`Events.UnitSelectionChanged.Add(OnChangeEvent)`** and uses **`UI.GetHeadSelectedUnit()`** to show/hide each row **`SelectionFrame`**.

**Flag correlation**

- **`Events.SerialEventUnitFlagSelected(Game:GetActivePlayer(), unitID)`** when the list activates the row matching the selected unit (**`UnitList.lua`** ~54–59).

**Cycling**

- **`Game.CycleUnits`** drives engine/unit selection updates; the panel refreshes via **`SerialEventUnitInfoDirty`**.

**Turn gating**

- **`bOkayToProcess`** is false between **`Events.ActivePlayerTurnEnd`** and **`ActivePlayerTurnStart`** to block stray action clicks during turn rollover.

---

## Design note for accessibility

There is **no stable per-action XML ID**. Screen readers mirroring **`UnitPanel`** must either query **dynamic stacks** (**`PrimaryStack`**, **`SecondaryStack`**, **`WorkerActionPanel`**) after **`UpdateUnitActions`**, or derive labels from **`GameInfoActions`** + **`Game.CanHandleAction`**, keyed by **`GetVoid1()`** index on each spawned **`UnitActionButton`**.
