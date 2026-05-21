# Civilization: Beyond Earth — Technology Web (Tech Tree) audit

Sources (vanilla install):

- `assets/UI/InGame/TechTree/TechTree.lua`
- `assets/UI/InGame/TechTree/TechTree.xml`

Rising Tide ships a parallel copy under `assets/DLC/Expansion1/UI/InGame/TechTree/` (same structure). The basegame screen is **not** `assets/UI/InGame/TechTree.lua`; it lives in the **`TechTree/`** subfolder alongside `TechHelpInclude.lua`, `TechButtonInclude.lua`, etc.

---

## 1. How individual tech nodes are represented as controls

- **Dynamic instances, not one XML control id per tech.** Nodes are spawned from XML **`<Instance>`** prototypes:
  - **`TechWebNodeInstance`** — “full” row node (`technology` row where **`LeafTech`** is false in database).
  - **`TechWebLeafInstance`** — compact leaf nodes (**`LeafTech`** true).

- **Lua `InstanceManager` roots** attach to **`Controls.TechTreeDragPanel`** (`TechTree.lua`):

  | Manager variable | Instance name | Spawn root control |
|------------------|----------------|--------------------|
  | **`g_TechInstanceManager`** | `TechWebNodeInstance` | `TechButton` |
  | **`g_LeafInstanceManager`** | `TechWebLeafInstance` | `TechButton` |

- **Runtime table:** **`g_techButtons[ tech.ID ]`** holds each instance; each slot stores **`instance.tech`** and the spawned controls.

- **Representative controls inside each node** (`TechTree.xml`):

  | ID | Widget | Role |
  |----|--------|------|
  | **`TechButton`** | `Button` | Primary hit target; **`SetVoid1(tech.ID)`** / **`SetVoid2(freeTechs)`** payload for click callbacks |
  | **`NodeName`** | `TextButton` | Uppercased, truncated localized name plus optional **`(turns)`** suffix |
  | **`TechPortrait`** | `Image` | Icon from technology atlas |
  | **`TechQueueLabel`** | `Label` | Queue ordinal, FREE, or LOCKED states |
  | **`B1`…`B6`** | `Button` | Unlock “chicklet” previews (wired via **`TechButtonInclude`**) |
  | **`AdvisorStack`** + built **`AdvisorRecommendInstance`** | Containers | Advisor recommend glyphs + tooltips |
  | **`Tear`**, **`bg`**, **`AffinityRing`** | Art | State / affinity chrome |

Filtered-out nodes render on **`FilteredDragPanel`** behind **`FilteredTechWall`** when a filter Pulldown option is active.

---

## 2. How selection / queue changes propagate (functions & Events)

### Clicks → network

- **`OnClickTech`** (left-click on **`TechButton`**, **`NodeName`**, or small buttons) guards against post-drag accidental picks (**`m_isClickBlockedByRecentDrag`**).
- Normal path: **`Network.SendResearch(eTech, g_player:GetNumFreeTechs(), -1, UIManager:GetShift())`** (`shift` tweaks queue-append semantics per comments).
- **No synchronous `RefreshDisplay()`** inside **`OnClickTech`**; comments state the engine has not committed the selection yet → UI waits on dirty callbacks.

### Engine → UI redraw

Subscriptions at bottom of **`TechTree.lua`** (initialization):

- **`Events.SerialEventResearchDirty.Add(OnEventResearchDirty)`** — while open, sets **`g_NeedsNodeArtRefresh`** and calls **`RefreshDisplay()`** (primary “research changed” notifier).
- **`Events.TechAcquired.Add(OnTechAcquired)`** — may flag **`g_NeedsFullRefresh`** for special **`REFRESH_ALL_IDS`** techs (`Memetwork` note in source).
- **`Events.GameplaySetActivePlayer.Add(OnTechTreeActivePlayerChanged)`** — persists Pulldown filter per player then **`OnClose()`**.
- **`Events.SerialEventGameMessagePopup.Add(OnDisplay)`** — queues popup (`InGameUtmost` vs **`PopupPriority.TechTree`**), **`SerialEventToggleTechWeb(true)`**, **`RefreshDisplay()`**, optional **`PanToTech`** via **`popupInfo.Data2`**.
- **`LuaEvents.TechTreePanToPercent`** / **`LuaEvents.LoadScreen_TechTreeGivenTimeSliceRemotely`** — pacing / remote streaming of node creation during load.

**Note:** **`OnEventGameDataDirty`** exists but **`return`s immediately** — the refresh body is commented out, so **`SerialEventGameDataDirty`** wiring does nothing for this screen in vanilla.

### Current-research ornament

- **`RefreshDisplay`** clears **`g_currentTechButton`**, hides selection chrome, recomputes queue depth, iterates **`GameInfo.Technologies()`** and calls **`RefreshDisplayOfSpecificTech`** for streamed-in nodes only.
- While refreshing, when **`isNowResearching`** matches **`techID`**, **`g_currentTechButton`** references that instance so **`SelectedWebInstance`** (**`g_selectedArt`**) can clamp meter art to node coordinates.

---

## 3. Cost, ETA turns, prerequisites (data paths)

### Visible node string

- **`RefreshDisplayOfSpecificTech`** composes **`techName`**:
  - **`Locale.ConvertTextKey(tech.Description)`**, truncated to **`MAX_TECH_NAME_LENGTH`**.
  - If not owned: **`Locale.ToUpper(techName) .. " " .. GetTurnText(GetResearchTurnsLeft(...))`** where **`GetTurnText`** prints **`(N)`** when **`GetScience() > 0`**.
  - If owned: name only (uppercased).

### Tooltip / long description

Implemented in **`assets/UI/InGame/TechTree/TechHelpInclude.lua`** as **`GetHelpTextForTech(iTechID [, forcedProgressAmount])`**:

- Uses **`Players[Game.GetActivePlayer()]:GetResearchCost`**, **`GetResearchProgress`** (optional forced value when queue juggling overflow).
- Builds **`TXT_KEY_TECH_HELP_COST_WITH_PROGRESS`** localized line for unfinished tech.
- Appends **`GameInfo.Technologies[iTechID].Help`** after affinity lines — Firaxis-authored paragraph text is typically where prereqs / lore live for players (not a Lua graph walk).

Special case: active multi-tech queue adjusts tooltip **`forcedProgressAmount`** (**`researchTowardsThis - overflowResearch`**) inside **`RefreshDisplayOfSpecificTech`**.

### Prerequisites as data

- Connector geometry comes from **`GameInfo.Technology_Connections()`** (**`BuildTechConnections`**) purely for drawn lines between parents/leaves — not spoken text.

### Popup open behavior

**`OnDisplay`** calls **`Events.SerialEventGameMessagePopupShown(m_PopupInfo)`** and **`Game.SetAdvisorRecommenderTech(m_playerID)`** so advisor highlights stay coherent.

---

## 4. Keyboard / accessibility-relevant navigation today

Registered via **`ContextPtr:SetInputHandler(InputHandler)`**:

- **KeyDown:** **Escape** or **Enter** → **`OnClose()`** (exit tech web).
- **Char message id `2` + Return** while **`Controls.SearchEditBox:HasFocus()`** → sets **`m_isEnterPressedInSearch`** and triggers **`OnKeywordSearchHandler`** (re-runs search as if search commit; comment notes hack to select first item).
- **Middle mouse button up** → **`OnClose()`**.
- **Shift** is read only inside **`OnClickTech`** for queue insertion nuance — **not** for keyboard.

**Search UI (`Controls.SearchEditBox` in XML)**

- **`RegisterCharCallback(OnSearchInputHandler)`**
- **`RegisterCommitCallback(OnKeywordSearchHandler)`**
- **`RegisterHasFocusCallback(OnSearchHasFocus)`**

**Absent capabilities important for blind play**

- **No keyboard traversal** among **`g_techButtons`** (no **`Keys.VK_UP/DOWN`** handling in **`InputHandler`**).
- Choosing tech is **mouse / search-result click** oriented; doubling Enter simply closes unless search box focused pathway hits first result.

---

## Practical hooks for announcing gameplay moments related to tech

Combine:

- **`Events.TechAcquired`** (game-wide acquisition, team scoped in handler parameters).
- **`Events.SerialEventResearchDirty`** while **`g_isOpen`** for live web refreshes after **`Network.SendResearch`**.
- Popup lifecycle via **`Events.SerialEventGameMessagePopup` / `.Shown`** (already ties into **`TechTree`**).
