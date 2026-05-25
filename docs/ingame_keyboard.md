# `InGame.lua` keyboard & wiring (Expansion1)

Source:  
`C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization Beyond Earth\assets\DLC\Expansion1\UI\InGame\InGame.lua`

---

## 1. KEYBOARD BINDINGS (`InputHandler` → mode handlers)

`InputHandler` (lines 329–340) delegates to `InterfaceModeMessageHandler[currentInterfaceMode][uiMsg]` first, then `DefaultMessageHandler[uiMsg]`, then `VoiceChatInputHandler`.

### `DefaultMessageHandler[KeyEvents.KeyDown]` (lines 79–90)

| Key | Condition | Action |
|-----|-----------|--------|
| `Keys.VK_ESCAPE` | `UI.IsInOrbitalView()` | `Events.SerialEventSetOrbitalView(false)` |
| `Keys.VK_ESCAPE` | else | `Events.SerialEventShowInGameMenu()` |

### `DefaultMessageHandler[KeyEvents.KeyUp]` (lines 102–146)

| Key / input | Condition | Action |
|-------------|-----------|--------|
| `Keys.H` | Shift + `UI:DebugFlag()` | Toggle `ContextPtr` alpha (hide/show UI for debugging) |
| `Keys.VK_OEM_3` (~) | Shift + debug + multiplayer | Toggle `Controls.NetworkDebug` visibility |
| `Keys.VK_OEM_3` (~) | Ctrl + debug + not MP/hotseat | Toggle `Controls.DebugMenu` via `bHideDebug` |
| `Keys.Z` | Ctrl + debug + not MP/hotseat | `Game.ToggleDebugMode()` + visibility/reveal refresh loop |
| `Keys.O` | Shift only (no Ctrl/Alt) | `Events.SerialEventSetOrbitalView(true)` |

### `InterfaceModeMessageHandler[INTERFACEMODE_PLANETFALL][KeyEvents.KeyDown]` (lines 153–160)

| Key | Action |
|-----|--------|
| `Keys.VK_ESCAPE` | Consume key (`return true`) — no orbital/menu escape during planetfall |

*Other interface modes in this file attach mouse/touch handlers only (`LButtonUp`, `RButtonUp`, `PointerUp`), not VK_ keys.*

---

## 2. UNIT CYCLING

`InGame.lua` does **not** call `Game.CycleUnits` or `SelectNextUnit`.

Relevant usages elsewhere (for reference):

| Location | Function | Line (approx.) | Call |
|---------|----------|----------------|------|
| `WorldView\UnitPanel.lua` | `OnCycleLeftClicked` | ~1128–1131 | `Game.CycleUnits(true, true, false)` |
| `WorldView\UnitPanel.lua` | `OnCycleRightClicked` | ~1139–1140 | `Game.CycleUnits(true, false, false)` |
| `WorldView\ActionInfoPanel.lua` | *(handler for stacked-unit UI)* | ~342 | `Game.CycleUnits(true, true, false)` |

`UI.GetHeadSelectedUnit()` appears throughout `InGame.lua` for movement highlights, orbital tools, etc., but not for cycling.

---

## 3. END TURN FLOW

`InGame.lua` does **not** call `Game.DoControl(CONTROL_ENDTURN)` or otherwise end the turn.

- `Events.ActivePlayerTurnEnd.Add(OnActivePlayerTurnEnd)` (~1044): sets busy cursor via `UIManager:SetUICursor(1)` (~1042).
- Actual **end turn** is implemented in `WorldView\ActionInfoPanel.lua`: `OnEndTurnClicked` (~121–205) calls `Game.DoControl(GameInfoTypes.CONTROL_ENDTURN)` when blockers are cleared; if research is blocking it raises `Events.SerialEventGameMessagePopup({ Type = ButtonPopupTypes.BUTTONPOPUP_TECH_TREE, ... })` (~172).
- Multiplayer “unready”: `Network.SendTurnUnready()` (~134–137) when turn-complete already sent.

So the chain from keyboard perspective: **`InGame.lua` `InputHandler` does not bind end-turn**; it flows through other UI (primarily `ActionInfoPanel` mouse bindings on `Controls.EndTurnButton` and related controls).

---

## 4. EVENTS SUBSCRIBED (`Events.*.Add`)

| Line (approx.) | Subscription | Handler |
|----------------|--------------|---------|
| 99 | `Events.SerialEventShowInGameMenu` | `ShowInGameMenu` |
| 360 | `Events.GameOptionsChanged` | `OnGameOptionsChanged` |
| 418 | `Events.SerialEventEnterCityScreen` | `OnEnterCityScreen` |
| 484 | `Events.SerialEventExitCityScreen` | `OnExitCityScreen` |
| 494 | `Events.SerialEventToggleTechWeb` | `OnTechTreeToggled` |
| 506 | `Events.GameplayAlertMessage` | `OnGameplayAlertMessage` |
| 876–878 | `Events.SerialEventGameDataDirty`, `SerialEventHexGridOn`, `SerialEventHexGridOff` | `RefreshOrbitalView` |
| 1026 | `Events.InterfaceModeChanged` | `OnInterfaceModeChanged` |
| 1037 | `Events.SerialEventSetOrbitalView` | `OnSetOrbitalView` |
| 1044 | `Events.ActivePlayerTurnEnd` | `OnActivePlayerTurnEnd` |
| 1065 | `Events.ActivePlayerTurnStart` | `OnActivePlayerTurnStart` |
| 1096 | `Events.GameplaySetActivePlayer` | `OnActivePlayerChanged` |
| 1110 | `Events.UnitSelectionChanged` | `OnUnitSelectionChange` |
| 1128 | `Events.SerialEventMouseOverHex` | `OnMouseOverHex` |
| 1254 | `Events.UnitSelectionCleared` | `OnUnitSelectionCleared` |
| 1264 | `Events.SerialEventUnitDestroyed` | `OnUnitDestroyed` |
| 1330 | `Events.AddPopupTextEvent` | `AddPopupText` |
| 1390 | `Events.UnitHexHighlight` | `OnUnitHexHighlight` |
| 1493 | `Events.ChangeGameState` | `OnChangeGameState` |
| 1504 | `Events.SystemUpdateUI` | `SystemUpdateUIHandler` |
| 1549 | `Events.GameViewTypeChanged` | `OnGameViewTypeChanged` |

**Note:** `LuaEvents.OnRecommendationCheckChanged.Add(SetRecommendationCheck)` (~351) is **LuaEvents**, not `Events`.

---

## 5. INTERFACE MODES REFERENCED

| Context | `INTERFACEMODE_*` |
|---------|-------------------|
| `InterfaceModeMessageHandler` table keys | `DEBUG`, `SELECTION`, `MOVE_TO`, `ROUTE_TO`, `AIRLIFT`, `PARADROP`, `ATTACK`, `RANGE_ATTACK`, `CITY_RANGE_ATTACK`, `CITY_ORBITAL_ATTACK`, `ORBITAL_ATTACK`, `SUPPORT_ACTION`, `AIRSTRIKE`, `AIR_SWEEP`, `REBASE`, `PLACE_UNIT`, `GIFT_UNIT`, `GIFT_TILE_IMPROVEMENT`, `LAUNCH_ORBITAL_UNIT`, `PLANETFALL` |
| Selection / mouse | `SELECTION` — tile clicks → `UI.LocationSelect` |
| Place unit / gift unit | `PLACE_UNIT`, `GIFT_UNIT` — mouse handlers; escape not specialized here |
| Combat / movement helpers | `ATTACK`, `MOVE_TO`, `AIRLIFT`, `PARADROP`, `REBASE`, etc. paired with highlight/show-hide in `OldInterfaceModeChangeHandler` / `NewInterfaceModeChangeHandler` |
| Orbital | `LAUNCH_ORBITAL_UNIT`; `OnMouseOverHex` when mode is launch orbital |
| Planetfall gate | `PLANETFALL` — escape swallowed; also used in `ExitOrbitalView`, `OnActivePlayerTurnStart` |
| City/orbital ranged | `CITY_RANGE_ATTACK`, `CITY_ORBITAL_ATTACK` referenced in selection-change logic |
| Move city | `INTERFACEMODE_MOVE_CITY` appears in **`ProductionPopup.lua`**, not in `InGame.lua` |

---

## 6. INJECTION ANCHOR

Last executable work in load order:

1. `ClearAllHighlights();` (~1538)
2. `Events.GameViewTypeChanged.Add(OnGameViewTypeChanged);` (~1549)
3. Mod UI add-in loop: `table.insert(g_uiAddins, ContextPtr:LoadNewContext(path));` (~1556–1564)

**Recommended safe injection point:** immediately **after** the closing `end` of the `for addin in Modding.GetActivatedModEntryPoints("InGameUIAddin")` loop (~1566), i.e. after all included contexts load—before stray whitespace EOF.

Existing accessibility boot in tree:  
`local _acc_ok, _acc_err = pcall(include, "CivBEAccess_InGame_Boot")` (~1535–1536).
