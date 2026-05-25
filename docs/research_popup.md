# Research / Tech Tree popup (Rising Tide — Expansion1)

## Canonical implementation path

`C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization Beyond Earth\assets\DLC\Expansion1\UI\InGame\TechTree\TechTree.lua`

There is **no** separate `SciencePanel.lua` in Expansion1 `UI/InGame`; the tech web **is** `TechTree.lua`.

---

## Related files (`BUTTONPOPUP_TECH_TREE` or research UI)

| File | Role |
|------|------|
| `TechTree\TechTree.lua` | Popup handler, UI, filters, search, commit |
| `TechTree\TechHelpInclude.lua` | Tooltip/help math (`GetResearchCost`, progress, etc.) |
| `TechTree\TechButtonInclude.lua` | Shared tech button helpers |
| `TechTree\TechFilterFunctions.lua` | Filter predicates |
| `TopPanel.lua` | Raises `{ Type = BUTTONPOPUP_TECH_TREE, Data2 = -1 }` |
| `WorldView\ActionInfoPanel.lua` | When turn blocked on research → queues tech tree popup |
| `WorldView\DiploCorner.lua` | Advisor/menu entry → `Popup(ButtonPopupTypes.BUTTONPOPUP_TECH_TREE, ...)` |
| `Popups\UnitUpgradePopup.lua` | Can open tech web focused on a tech |
| `InGame.lua` | `Events.SerialEventToggleTechWeb` — toggles scroll/state flag only |

---

## Open / close

| Action | Function | Notes |
|--------|----------|-------|
| Open | `OnDisplay(popupInfo)` | Registered via `Events.SerialEventGameMessagePopup.Add(OnDisplay)` inside `Initialize()` (~1973). Validates `popupInfo.Type == BUTTONPOPUP_TECH_TREE`, calls `Events.SerialEventToggleTechWeb(true)`, `UIManager:QueuePopup`, `RefreshDisplay()`, optional `PanToTech` via `Data2`. |
| Close | `OnClose()` (~1174–1179) | `UIManager:DequeuePopup(ContextPtr)`, `Events.SerialEventGameMessagePopupProcessed.CallImmediate(BUTTONPOPUP_TECH_TREE, 0)`, `Events.SerialEventToggleTechWeb(false)`. Bound to `Controls.CloseButton` and double-click on tech nodes (`Mouse.eLDblClick`). |

---

## Reading current / selected research

- Active tech ID: `g_player:GetCurrentResearch()` (see e.g. `RefreshDisplayOfSpecificTech`, ~766).
- Queue position: `g_player:GetQueuePosition(techID)`.
- Progress / cost: `g_player:GetResearchProgress`, `GetResearchCost`, `GetResearchTurnsLeft`, `GetOverflowResearch`.
- Team ownership of completed tech: `activeTeam:GetTeamTechs():HasTech(techID)`.

---

## Committing a tech choice

- Primary API: **`Network.SendResearch(eTech, g_player:GetNumFreeTechs(), -1, queueShiftBool)`** inside `OnClickTech` (~431–439).
  - Shift held → last-queue semantics via `queueShiftBool == true`.
  - Otherwise `false` for normal selection.
- Audio feedback: `Events.AudioPlay2DSound("AS2D_INTERFACE_TECH_WEB_CONFIRM")`.

---

## Input handler (exact registration)

```lua
ContextPtr:SetInputHandler( InputHandler );
```

(`TechTree.lua` ~1211–1212)

Behavior summary:

- When `g_isOpen` and `KeyEvents.KeyDown`: **`VK_ESCAPE`** or **`VK_RETURN`** → `OnClose()`, `return true`.
- Debug profiling (`m_profiling`): **`Keys.C`**, **`Keys.D`** → profile helpers.
- When `g_isOpen` and `uiMsg == 2` (CHAR) with **`VK_RETURN`** while search edit focused → triggers search refresh (`m_isEnterPressedInSearch`, `OnKeywordSearchHandler`).
- **`MouseEvents.MButtonUp`** → `OnClose()`.

---

## Show / hide handler (exact registration)

```lua
ContextPtr:SetShowHideHandler( ShowHideHandler );
```

(`TechTree.lua` ~1229)

On show (non-init): increments turn timer semaphore, forces `UI.SetInterfaceMode(INTERFACEMODE_SELECTION)`, clears selected cities. On hide: decrements semaphore.

---

## RegisterCallback control IDs (representative)

- `Controls.CloseButton` → `OnClose`
- Per-tech instances: `TechButton`, `NodeName` → `OnClickTech`, `OnClose` (double-click), `GetTechPedia` (right-click)
- `Controls.SearchResult1` … `Controls.SearchResult5` → pan-to-tech callbacks
- Filter dropdown entries: dynamically built `controlTable.Button` → `OnFilterClicked`
- `Controls.ClickAfterDragBlocker` → `RegisterEndCallback(OnDragCompleteAllowClicks)`
- `Controls.TechTreeDragPanel` → `SetDragCallback(OnDragChange)`

*(Small unlock buttons added via `AddCallbackToSmallButtons`.)*

---

## Injection anchor (`TechTree.lua`)

Final chunk statement: **`Initialize();`** (~1976) — run after all helpers and nested includes are defined. Append accessibility/bootstrap immediately **after** this line for safest ordering.
