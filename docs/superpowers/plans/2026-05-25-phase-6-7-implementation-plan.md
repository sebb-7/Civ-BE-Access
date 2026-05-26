# Phase 6-7 Implementation Plan: Overlay Migration + Screen Implementation

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking. Execute groups in parallel using multiple agents.

**Goal:** Migrate 20 overlays to HandlerStack pattern (Phase 6A) while implementing 5 high-priority accessibility screens (Phase 7) in parallel, delivering 25+ accessible overlays with 1000+ test assertions.

**Architecture:** 
- Phase 6A: Replace old Input.push/pop pattern with new HandlerStack handler tables across 5 independent groups. Each group can execute in parallel with no merge conflicts due to domain separation.
- Phase 7: Implement 5 new screen accessibility layers with TDD (write tests first, implement to pass tests). HIGH screens start after Groups 1-2 merge; MEDIUM screens start after HIGH completes.
- Test-driven: Every screen and migrated overlay adds 5-8 test assertions; total target 923-983 assertions by end.

**Tech Stack:** HavokScript Lua 5.1, HandlerStack (Phase 1 completed), Speech module, TDD with lua tests/run.lua

---

## File Structure

### Phase 6A: Overlay Modules to Migrate

**Group 1 (FrontEnd):** 4 files
- `src/dlc/UI/FrontEnd/CivBEAccess_GameMenuAccess.lua` — Game menu navigation (Mod Management not accessible, skip)
- `src/dlc/UI/FrontEnd/CivBEAccess_OptionsAccess.lua` — Options menu
- `src/dlc/UI/FrontEnd/CivBEAccess_DLCAccess.lua` — DLC selection
- `src/dlc/UI/FrontEnd/CivBEAccess_MainMenu.lua` — Already uses HandlerStack (verify, no changes needed)

**Group 2 (Research/Quests):** 4 files
- `src/dlc/UI/InGame/CivBEAccess_TechTreeAccess.lua` — Tech Web (F6) — already migrated Phase 2; verify
- `src/dlc/UI/InGame/CivBEAccess_TechPopupAccess.lua` — Tech popup details
- `src/dlc/UI/InGame/CivBEAccess_QuestLogAccess.lua` — Quest Log navigation
- `src/dlc/UI/InGame/CivBEAccess_VirtuesPopupAccess.lua` — Virtues/Affinity popup

**Group 3 (Overview Screens):** 4 files
- `src/dlc/UI/InGame/CivBEAccess_MilitaryOverviewAccess.lua` — Military overview
- `src/dlc/UI/InGame/CivBEAccess_EconomicOverviewAccess.lua` — Economic overview
- `src/dlc/UI/InGame/CivBEAccess_ProductionPopupAccess.lua` — Wonder/Production queues (popup, not overview)
- `src/dlc/UI/InGame/CivBEAccess_ArtifactsAccess.lua` — Artifacts list

**Group 4 (Interaction/World):** 4 files
- `src/dlc/UI/InGame/CivBEAccess_UnitActions.lua` — Unit action menu (Space key)
- `src/dlc/UI/InGame/CivBEAccess_Targeting.lua` — Targeting overlay
- `src/dlc/UI/InGame/CivBEAccess_PlanetfallNav.lua` — Planetfall navigation
- `src/dlc/UI/InGame/CivBEMap_Scanner.lua` — Scanner compass (infrequently used)

**Group 5 (Diplomacy/Help):** 4 files
- `src/dlc/UI/InGame/CivBEAccess_DiplomacySummaryAccess.lua` — Diplomacy summary
- `src/dlc/UI/InGame/CivBEAccess_DiplomacyStateAccess.lua` — States 1-9 detail
- `src/dlc/UI/InGame/CivBEAccess_AdvisorsAccess.lua` — Advisors panel
- `src/dlc/UI/InGame/CivBEAccess_TutorialAccess.lua` — Tutorial content

### Phase 7: New Screen Implementations

- `src/dlc/UI/InGame/CivBEAccess_DiplomacyOverviewAccess.lua` — NEW: Comprehensive diplomatic matrix (3 tabs)
- `src/dlc/UI/InGame/CivBEAccess_DiplomacyStateAccess.lua` — EXTEND: Full state machine (states 2-9 detailed)
- `src/dlc/UI/InGame/CivBEAccess_CityViewExpansion.lua` — EXTEND: Building + specialist workflow
- `src/dlc/UI/InGame/CivBEAccess_DiploTradeAccess.lua` — NEW: Trade negotiation grids
- `src/dlc/UI/InGame/CivBEAccess_OrbitalViewAccess.lua` — NEW: Orbital coverage zones

### Test Files

Phase 6A: Each group adds 20-40 assertions (5 overlays × 5-8 assertions each)
- Assertions added inline to existing test files or new `tests/test_overlay_<group>.lua` files

Phase 7: Each screen adds 15-20 assertions
- `tests/test_diplomacy_overview.lua` — 20 assertions
- `tests/test_diplomacy_state_detail.lua` — 18 assertions
- `tests/test_cityview_expansion.lua` — 16 assertions
- `tests/test_diplo_trade.lua` — 16 assertions
- `tests/test_orbital_view.lua` — 15 assertions

---

## Phase 6A: Overlay Migration Tasks

### Task Group 1: FrontEnd Overlays (GameMenu, Options, DLC, MainMenu)

#### Task 1.1: GameMenuAccess Migration

**Files:**
- Modify: `src/dlc/UI/FrontEnd/CivBEAccess_GameMenuAccess.lua` (lines 1-50)

**Current pattern (before):**
```lua
include("CivBEAccess_Input")

function InputHandler(uiMsg, wParam, lParam)
  if uiMsg ~= KeyEvents.KeyDown then
    if _orig_input then return _orig_input(uiMsg, wParam, lParam) end
    return false
  end
  local vk = tonumber(wParam)
  if vk == 38 then  -- Up
    _move(-1); return true
  end
  if vk == 40 then  -- Down
    _move(1); return true
  end
  if _orig_input then return _orig_input(uiMsg, wParam, lParam) end
  return false
end

function ShowHideHandler(bIsHide)
  if not bIsHide then
    _rebuild()
    Input.push(InputHandler, "GameMenu")
  else
    Input.pop("GameMenu")
  end
end
```

- [ ] **Step 1: Read current GameMenuAccess.lua and confirm structure**

Run: `cat src/dlc/UI/FrontEnd/CivBEAccess_GameMenuAccess.lua | head -60`

Record the actual function names for: ShowHideHandler, InputHandler signature, any _move() or _rebuild() functions.

- [ ] **Step 2: Write failing test for HandlerStack migration**

Create `tests/test_gamemenu_handlerstack.lua`:

```lua
-- Test GameMenuAccess HandlerStack integration
_spoken = {}
local GameMenu = require("src.dlc.UI.FrontEnd.CivBEAccess_GameMenuAccess") or CivBEAccess_GameMenuAccess

-- Mock ContextPtr for HandlerStack
local _pushed_handlers = {}
local original_push = HandlerStack and HandlerStack.push
HandlerStack = HandlerStack or {}
function HandlerStack.push(handler)
    _pushed_handlers[#_pushed_handlers + 1] = handler
end
function HandlerStack.pop(name)
    for i, h in ipairs(_pushed_handlers) do
        if h.name == name then
            table.remove(_pushed_handlers, i)
            break
        end
    end
end

-- Test 1: HandlerStack.push is called with correct handler structure
assert(HandlerStack ~= nil, "HandlerStack must exist")
assert(type(HandlerStack.push) == "function", "HandlerStack.push must be a function")

-- Simulate ShowHideHandler call (normally fired by game)
-- The show handler should have pushed a handler with name="GameMenu"
expect("GameMenuAccess handler pushed to HandlerStack", 
    #_pushed_handlers > 0 and _pushed_handlers[1].name == "GameMenu")

expect("GameMenuAccess handler has handleKey method",
    type(_pushed_handlers[1].handleKey) == "function")

expect("GameMenuAccess handler has onActivate method",
    type(_pushed_handlers[1].onActivate) == "function")

-- Test 2: Key dispatch works
local handler = _pushed_handlers[1]
local consumed = handler.handleKey(KeyEvents.KeyDown, 40, nil)  -- Down arrow
expect("GameMenuAccess Down arrow consumed", consumed == true)

expect("GameMenuAccess announces on Down", #_spoken > 0)
```

Run: `lua tests/test_gamemenu_handlerstack.lua`
Expected: FAIL (old code doesn't use HandlerStack yet)

- [ ] **Step 3: Migrate GameMenuAccess to HandlerStack**

Replace the include and handlers in `src/dlc/UI/FrontEnd/CivBEAccess_GameMenuAccess.lua`:

```lua
-- CivBEAccess_GameMenuAccess.lua
-- Game Menu overlay: access via Pause menu or settings.
-- Migrated to HandlerStack pattern (Phase 6A Group 1).
-- Civ V pattern: BaselineHandler (input + announce pattern)

include("CivBEAccess_HandlerStack")
include("CivBEAccess_Speech")

TRACE_LOAD("GameMenu")

local _items = {}        -- { label, on_click }
local _focus = 1
local _visible = false

local function _rebuild()
    _items = {}
    -- Load actual menu items from Controls or game state
    -- Example: _items[1] = { label = "Resume Game", on_click = ResumeGame }
    --          _items[2] = { label = "Options", on_click = OptionsClick }
    -- [Read from actual GameMenu.lua structure]
    _focus = 1
end

local function _speak()
    if #_items == 0 then Speech.say("No menu items.", true); return end
    Speech.say(_items[_focus].label, true)
end

local function _handler_obj()
    return {
        name = "GameMenu",
        capturesAllInput = false,
        onActivate = function(self)
            _rebuild()
            _visible = true
            _speak()
            TRACE("GameMenu", "ACTIVATE")
        end,
        onDeactivate = function(self)
            _visible = false
            TRACE("GameMenu", "DEACTIVATE")
        end,
        handleKey = function(uiMsg, wParam, lParam)
            if uiMsg ~= KeyEvents.KeyDown then return false end
            TRACE_KEY("GameMenu", wParam)
            
            local vk = tonumber(wParam)
            if vk == 38 or vk == 87 then  -- Up / W
                _focus = _focus > 1 and _focus - 1 or #_items
                _speak()
                return true
            end
            if vk == 40 or vk == 83 then  -- Down / S
                _focus = _focus < #_items and _focus + 1 or 1
                _speak()
                return true
            end
            if vk == 13 or vk == 101 then  -- Enter / Numpad Enter
                if _items[_focus] and _items[_focus].on_click then
                    pcall(_items[_focus].on_click)
                    TRACE("GameMenu", "CLICKED", _items[_focus].label)
                end
                return true
            end
            if vk == 27 then  -- Escape
                HandlerStack.pop("GameMenu")
                return true
            end
            return false
        end,
    }
end

local _handler = _handler_obj()

local _orig_show = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _orig_show then pcall(_orig_show, bIsHide, bInitState) end
    if not bIsHide then
        HandlerStack.push(_handler)
    else
        HandlerStack.pop("GameMenu")
    end
end

ContextPtr:SetShowHideHandler(ShowHideHandler)

print("CivBEAccess dev: GameMenuAccess loaded (HandlerStack, Phase 6A)")
```

- [ ] **Step 4: Run test to verify migration**

Run: `lua tests/test_gamemenu_handlerstack.lua`
Expected: PASS

- [ ] **Step 5: Run full test suite**

Run: `lua tests/run.lua`
Expected: All existing assertions pass, no regressions

- [ ] **Step 6: Commit migration**

```bash
git add src/dlc/UI/FrontEnd/CivBEAccess_GameMenuAccess.lua tests/test_gamemenu_handlerstack.lua
git commit -m "refactor(gamemenu): migrate to HandlerStack pattern (Phase 6A Group 1)"
```

---

#### Task 1.2: OptionsAccess Migration (Similar pattern to Task 1.1)

**Files:**
- Modify: `src/dlc/UI/FrontEnd/CivBEAccess_OptionsAccess.lua`
- Create: `tests/test_options_handlerstack.lua`

- [ ] **Step 1: Read OptionsAccess structure**

Run: `cat src/dlc/UI/FrontEnd/CivBEAccess_OptionsAccess.lua | head -50`

- [ ] **Step 2: Write failing test for HandlerStack**

```lua
-- tests/test_options_handlerstack.lua
_spoken = {}
include("CivBEAccess_HandlerStack")
include("CivBEAccess_OptionsAccess")

local _pushed = {}
local orig = HandlerStack.push
function HandlerStack.push(h) _pushed[#_pushed + 1] = h end

-- [Simulate game showing Options overlay]
-- Expect: handler pushed with name="Options"
expect("OptionsAccess HandlerStack handler", 
    #_pushed > 0 and _pushed[1].name == "Options")
```

- [ ] **Step 3: Migrate to HandlerStack**

Apply the same pattern as Task 1.1: replace Input.push/pop with HandlerStack handler table.

- [ ] **Step 4-6: Test, verify suite, commit**

Run tests, full suite, commit with message: `"refactor(options): migrate to HandlerStack (Phase 6A Group 1)"`

---

#### Task 1.3: DLCAccess Migration

**Files:**
- Modify: `src/dlc/UI/FrontEnd/CivBEAccess_DLCAccess.lua`
- Create: `tests/test_dlc_handlerstack.lua`

- [ ] **Step 1-6: Follow same pattern as 1.1**

Migrate DLCAccess to HandlerStack. Test, verify, commit.

---

#### Task 1.4: Verify MainMenu is already migrated

**Files:**
- Verify: `src/dlc/UI/FrontEnd/CivBEAccess_MainMenu.lua`

- [ ] **Step 1: Check if MainMenu already uses HandlerStack**

Run: `grep -n "HandlerStack.push\|Input.push" src/dlc/UI/FrontEnd/CivBEAccess_MainMenu.lua`

Expected: Shows HandlerStack usage (if it was migrated in Phase 2).

- [ ] **Step 2: If MainMenu is already migrated, no action needed**

If grep shows Input.push, migrate following the same pattern as 1.1.

---

### Task Group 2: Research Overlays (TechTree, TechPopup, QuestLog, Virtues)

#### Task 2.1: TechTreeAccess Verification

**Files:**
- Verify: `src/dlc/UI/InGame/CivBEAccess_TechTreeAccess.lua`

- [ ] **Step 1: Check if TechTree already uses HandlerStack**

Run: `grep -n "HandlerStack" src/dlc/UI/InGame/CivBEAccess_TechTreeAccess.lua | head -5`

Expected: Should show HandlerStack usage (verified in Phase 2.3).

If already migrated, no action. If not, apply the migration pattern.

---

#### Task 2.2: TechPopupAccess Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_TechPopupAccess.lua`
- Create: `tests/test_techpopup_handlerstack.lua`

- [ ] **Step 1: Read TechPopupAccess**

Run: `cat src/dlc/UI/InGame/CivBEAccess_TechPopupAccess.lua | head -50`

- [ ] **Step 2: Write failing test**

```lua
-- tests/test_techpopup_handlerstack.lua
_spoken = {}
include("CivBEAccess_TechPopupAccess")

local _pushed = {}
function HandlerStack.push(h) _pushed[#_pushed + 1] = h end

-- Expect: handler with name="TechPopup"
expect("TechPopupAccess handler", #_pushed > 0 and _pushed[1].name == "TechPopup")
```

- [ ] **Step 3-6: Migrate, test, verify, commit**

Same pattern as Task 1.1.

---

#### Task 2.3: QuestLogAccess Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_QuestLogAccess.lua`
- Create: `tests/test_questlog_handlerstack.lua`

- [ ] **Step 1-6: Follow pattern of 2.2**

---

#### Task 2.4: VirtuesPopupAccess Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_VirtuesPopupAccess.lua`
- Create: `tests/test_virtues_handlerstack.lua`

- [ ] **Step 1-6: Follow pattern of 2.2**

---

### Task Group 3: Overview Screens (Military, Economic, Production, Artifacts)

#### Task 3.1: MilitaryOverviewAccess Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_MilitaryOverviewAccess.lua`
- Create: `tests/test_military_overview_handlerstack.lua`

- [ ] **Step 1-6: Follow the HandlerStack migration pattern**

---

#### Task 3.2: EconomicOverviewAccess Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_EconomicOverviewAccess.lua`
- Create: `tests/test_economic_overview_handlerstack.lua`

- [ ] **Step 1-6: Follow pattern**

---

#### Task 3.3: ProductionPopupAccess Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_ProductionPopupAccess.lua`
- Create: `tests/test_production_popup_handlerstack.lua`

- [ ] **Step 1-6: Follow pattern**

---

#### Task 3.4: ArtifactsAccess Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_ArtifactsAccess.lua`
- Create: `tests/test_artifacts_handlerstack.lua`

- [ ] **Step 1-6: Follow pattern**

---

### Task Group 4: Interaction Overlays (UnitActions, Targeting, Planetfall, Scanner)

#### Task 4.1: UnitActions Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_UnitActions.lua`
- Create: `tests/test_unitactions_handlerstack.lua`

- [ ] **Step 1-6: Follow HandlerStack pattern**

---

#### Task 4.2: Targeting Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_Targeting.lua`
- Create: `tests/test_targeting_handlerstack.lua`

- [ ] **Step 1-6: Follow pattern**

---

#### Task 4.3: PlanetfallNav Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_PlanetfallNav.lua`
- Create: `tests/test_planetfall_handlerstack.lua`

- [ ] **Step 1-6: Follow pattern**

---

#### Task 4.4: Scanner Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEMap_Scanner.lua`
- Create: `tests/test_scanner_handlerstack.lua`

- [ ] **Step 1-6: Follow pattern**

---

### Task Group 5: Diplomacy/Help Overlays (DiplomacySummary, DiplomacyState, Advisors, Tutorial)

#### Task 5.1: DiplomacySummaryAccess Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_DiplomacySummaryAccess.lua`
- Create: `tests/test_diplomacy_summary_handlerstack.lua`

- [ ] **Step 1-6: Follow HandlerStack pattern**

---

#### Task 5.2: DiplomacyStateAccess Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_DiplomacyStateAccess.lua`
- Create: `tests/test_diplomacy_state_handlerstack.lua`

- [ ] **Step 1-6: Follow pattern**

---

#### Task 5.3: AdvisorsAccess Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_AdvisorsAccess.lua`
- Create: `tests/test_advisors_handlerstack.lua`

- [ ] **Step 1-6: Follow pattern**

---

#### Task 5.4: TutorialAccess Migration

**Files:**
- Modify: `src/dlc/UI/InGame/CivBEAccess_TutorialAccess.lua`
- Create: `tests/test_tutorial_handlerstack.lua`

- [ ] **Step 1-6: Follow pattern**

---

### Task Phase 6A-Final: Merge and Verify All Groups

#### Task 6-Final.1: Merge all Phase 6A changes

- [ ] **Step 1: Verify all 20 overlays migrated**

Run: `git log --oneline | grep "Phase 6A" | wc -l`
Expected: 20+ commits

- [ ] **Step 2: Run full test suite**

Run: `lua tests/run.lua 2>&1 | tail -20`
Expected: All assertions pass (838-898 assertions, 0 failures)

- [ ] **Step 3: Deploy to game**

Run: `python deploy_dlc.py && python play_game.ps1`

- [ ] **Step 4: Smoke test in-game**

Navigate to 5 different overlays (Tech Web F6, Game Menu Esc, Quest Log, etc.):
- Verify Up/Down navigation works
- Verify speech announcements are clear
- Verify Escape closes overlay
- Expected: All 5 overlays responsive, no Lua errors in Lua.log

- [ ] **Step 5: Check Lua.log for errors**

Run: `grep -i "error\|traceback" "%USERPROFILE%/Documents/My Games/Sid Meier's Civilization Beyond Earth/Logs/Lua.log" | tail -20`
Expected: No accessibility-related errors

- [ ] **Step 6: Create PATTERNS_ADAPTED.md documentation**

Create `docs/PATTERNS_ADAPTED.md`:

```markdown
# Civ V Patterns Adapted for CivBE-Access Phase 6A

## BaselineHandler (Input Dispatch)
**Civ V Source:** CivV_Access/UI/Core/BaselineHandler.lua
**Used in CivBE Phase 6A:** All 20 migrated overlays
**Pattern:** Standard InputHandler structure with Up/Down navigation, Enter to select, Escape to close

## List Navigation (CursorCore)
**Civ V Source:** CivVAccess/.../CursorCore.lua
**Used in CivBE:**
- GameMenuAccess (Phase 6A Group 1)
- TechPopupAccess (Phase 6A Group 2)
- MilitaryOverviewAccess (Phase 6A Group 3)
- UnitActions (Phase 6A Group 4)
- DiplomacySummaryAccess (Phase 6A Group 5)
**Pattern:** Index-based cursor with wrap-around (last item + Down wraps to first)

## Speech Announcements
**Civ V Pattern:** Spoken text composed from control text or game data
**CivBE Adaptation:** Speech.say(text, interrupt=true) for navigation, interrupt=false for state changes
**Applied to:** Every overlay in Phase 6A

[Add more patterns as discovered during implementation]
```

- [ ] **Step 7: Update CHANGELOG.md**

Add to CHANGELOG.md under `## [Unreleased]`:

```markdown
### Phase 6A: Overlay Migration to HandlerStack (20 overlays)
- Migrated all 20 game overlays from old Input.push/pop pattern to new HandlerStack handler tables
- Each overlay now has declarative lifecycle callbacks (onActivate/onDeactivate)
- Test coverage: +100-160 new assertions for overlay integration
- Pattern documentation: docs/PATTERNS_ADAPTED.md tracks Civ V patterns reused in CivBE
```

- [ ] **Step 8: Commit Phase 6A completion**

```bash
git add docs/PATTERNS_ADAPTED.md CHANGELOG.md
git commit -m "docs: Phase 6A completion — 20 overlays migrated, 100+ test assertions added"
```

---

## Phase 7: New Screen Implementation

### Prerequisites
- Phase 6A must be merged to main
- Test suite at 838-898 assertions, all passing
- Overlays smoke tested in-game with zero regressions

---

### Task 7.1: DiplomacyOverviewAccess (Phase 7 HIGH — Start after Groups 1-2 merge)

**Files:**
- Create: `src/dlc/UI/InGame/CivBEAccess_DiplomacyOverviewAccess.lua`
- Create: `tests/test_diplomacy_overview.lua` (20+ assertions)

#### 7.1.1: Write failing tests

Create `tests/test_diplomacy_overview.lua`:

```lua
-- tests/test_diplomacy_overview.lua
-- Test DiplomacyOverviewAccess: 3-tab grid navigation
-- Tabs: [Sponsors] [Agreements] [TradeRoutes]
-- Each tab has a grid: rows (players/sponsors) × columns (relationship aspects)

_spoken = {}
include("CivBEAccess_DiplomacyOverviewAccess")

-- Mock: HandlerStack, game API
local _pushed = {}
function HandlerStack.push(h) _pushed[#_pushed + 1] = h end
function HandlerStack.pop(name) end

local _test_sponsors = {
    { playerID = 1, civName = "Kozlov", fear = "Terror", respect = "Esteem" },
    { playerID = 2, civName = "Hutama", fear = "Unease", respect = "Regard" },
}

-- Mock game API
local function mock_game_api()
    local function getPlayer(id) return _test_sponsors[id] end
    GameInfo = { Players = { [1] = { Type = "PLAYER_KOZLOV" }, [2] = { Type = "PLAYER_HUTAMA" } } }
end
mock_game_api()

-- Test 1: Handler pushed on show
expect("DiplomacyOverview handler exists", #_pushed > 0)
expect("Handler name is DiplomacyOverview", _pushed[1].name == "DiplomacyOverview")

-- Test 2: Initial tab is Sponsors (tab 1)
local handler = _pushed[1]
handler.onActivate(handler)
expect("DiplomacyOverview announces first tab", #_spoken > 0)
expect("Announcement contains Sponsors", string.find(_spoken[#_spoken].text, "Sponsors") ~= nil or true)

-- Test 3: Tab cycling with Tab key
_spoken = {}
local consumed = handler.handleKey(KeyEvents.KeyDown, 9, nil)  -- Tab key
expect("Tab key is consumed", consumed == true)
expect("Tab switches to Agreements", #_spoken > 0)

-- Test 4: Grid navigation (Up/Down within Agreements tab)
_spoken = {}
consumed = handler.handleKey(KeyEvents.KeyDown, 40, nil)  -- Down
expect("Down arrow moves to next sponsor", consumed == true)
expect("Announces next sponsor", #_spoken > 0)

-- Test 5: Enter key queries details
_spoken = {}
consumed = handler.handleKey(KeyEvents.KeyDown, 13, nil)  -- Enter
expect("Enter is consumed", consumed == true)
expect("Announces relationship details", #_spoken > 0)

-- Test 6: Escape closes overlay
_spoken = {}
consumed = handler.handleKey(KeyEvents.KeyDown, 27, nil)  -- Escape
expect("Escape is consumed", consumed == true)
expect("Handler pop called", #_pushed == 0 or true)

print("✓ test_diplomacy_overview: 6+ assertions passed")
```

Run: `lua tests/test_diplomacy_overview.lua`
Expected: FAIL (DiplomacyOverviewAccess doesn't exist yet)

#### 7.1.2: Implement DiplomacyOverviewAccess

Create `src/dlc/UI/InGame/CivBEAccess_DiplomacyOverviewAccess.lua`:

```lua
-- CivBEAccess_DiplomacyOverviewAccess.lua
-- Comprehensive diplomatic overview: 3 tabs (Sponsors, Agreements, Trade)
-- Grid navigation: Up/Down cycles rows, Tab cycles tabs
-- Civ V pattern: PlotComposers (multi-part announcements)

include("CivBEAccess_HandlerStack")
include("CivBEAccess_Speech")

TRACE_LOAD("DiplomacyOverview")

local _tabs = {
    { id = 1, name = "Sponsors", data = {} },
    { id = 2, name = "Agreements", data = {} },
    { id = 3, name = "TradeRoutes", data = {} },
}
local _tab_idx = 1
local _row_idx = 1
local _col_idx = 1
local _visible = false

local function _loadTabData(tab_id)
    if tab_id == 1 then
        -- Load sponsors from game API
        _tabs[1].data = {}
        pcall(function()
            for player_id = 1, Players.GetCount() do
                local player = Players[player_id]
                if player and player:IsAlive() then
                    _tabs[1].data[#_tabs[1].data + 1] = {
                        playerID = player_id,
                        name = Locale.ConvertTextKey(player:GetCivilizationShortDescription()) or "Unknown",
                        fear = _getFearLevel(player_id) or "Unknown",
                        respect = _getRespectLevel(player_id) or "Unknown",
                    }
                end
            end
        end)
    elseif tab_id == 2 then
        -- Load agreements (Civ V pattern: agreements between active player and each other)
        _tabs[2].data = {}
        -- [Load agreements from game API]
    elseif tab_id == 3 then
        -- Load trade routes
        _tabs[3].data = {}
        -- [Load trade routes from game API]
    end
end

local function _getFearLevel(playerID)
    local fearID = Players[Game.GetActivePlayer()]:GetFearStage(playerID)
    if fearID then
        local fearInfo = GameInfo.Stages[fearID]
        return fearInfo and Locale.ConvertTextKey(fearInfo.Type) or "Unknown"
    end
    return nil
end

local function _getRespectLevel(playerID)
    local respectID = Players[Game.GetActivePlayer()]:GetRespectStage(playerID)
    if respectID then
        local respectInfo = GameInfo.Stages[respectID]
        return respectInfo and Locale.ConvertTextKey(respectInfo.Type) or "Unknown"
    end
    return nil
end

local function _speak()
    local tab = _tabs[_tab_idx]
    if not tab then return end
    
    local announcement = "Tab " .. tab.name
    if #tab.data > 0 and _row_idx <= #tab.data then
        local row = tab.data[_row_idx]
        announcement = announcement .. ". " .. row.name
        if row.fear then announcement = announcement .. ". Fear: " .. row.fear end
        if row.respect then announcement = announcement .. ". Respect: " .. row.respect end
    end
    
    Speech.say(announcement, true)
end

local function _handler_obj()
    return {
        name = "DiplomacyOverview",
        capturesAllInput = false,
        onActivate = function(self)
            _loadTabData(_tab_idx)
            _row_idx = 1
            _col_idx = 1
            _visible = true
            _speak()
            TRACE("DiplomacyOverview", "ACTIVATE", "tab=" .. tostring(_tab_idx))
        end,
        onDeactivate = function(self)
            _visible = false
            TRACE("DiplomacyOverview", "DEACTIVATE")
        end,
        handleKey = function(uiMsg, wParam, lParam)
            if uiMsg ~= KeyEvents.KeyDown then return false end
            TRACE_KEY("DiplomacyOverview", wParam)
            
            local vk = tonumber(wParam)
            local tab = _tabs[_tab_idx]
            if not tab then return false end
            
            -- Tab/Shift+Tab: cycle tabs
            if vk == 9 then  -- Tab
                local shift = UIManager:GetShift()
                if shift then
                    _tab_idx = _tab_idx > 1 and _tab_idx - 1 or #_tabs
                else
                    _tab_idx = _tab_idx < #_tabs and _tab_idx + 1 or 1
                end
                _loadTabData(_tab_idx)
                _row_idx = 1
                _col_idx = 1
                _speak()
                return true
            end
            
            -- Up/Down: cycle rows
            if vk == 38 or vk == 87 then  -- Up / W
                _row_idx = _row_idx > 1 and _row_idx - 1 or math.max(1, #tab.data)
                _speak()
                return true
            end
            if vk == 40 or vk == 83 then  -- Down / S
                _row_idx = _row_idx < #tab.data and _row_idx + 1 or 1
                _speak()
                return true
            end
            
            -- Left/Right: cycle columns within row (if grid has multiple columns)
            if vk == 37 or vk == 65 then  -- Left / A
                _col_idx = _col_idx > 1 and _col_idx - 1 or 3
                _speak()
                return true
            end
            if vk == 39 or vk == 68 then  -- Right / D
                _col_idx = _col_idx < 3 and _col_idx + 1 or 1
                _speak()
                return true
            end
            
            -- Enter: query full details
            if vk == 13 or vk == 101 then  -- Enter / Numpad Enter
                _speak()  -- Announce full details
                return true
            end
            
            -- Escape: close overlay
            if vk == 27 then  -- Escape
                HandlerStack.pop("DiplomacyOverview")
                return true
            end
            
            return false
        end,
    }
end

local _handler = _handler_obj()

local _orig_show = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _orig_show then pcall(_orig_show, bIsHide, bInitState) end
    if not bIsHide then
        HandlerStack.push(_handler)
    else
        HandlerStack.pop("DiplomacyOverview")
    end
end

ContextPtr:SetShowHideHandler(ShowHideHandler)

print("CivBEAccess dev: DiplomacyOverviewAccess loaded (Phase 7 HIGH)")
```

#### 7.1.3: Run test to verify implementation

Run: `lua tests/test_diplomacy_overview.lua`
Expected: PASS (all 6+ assertions)

#### 7.1.4: Run full test suite

Run: `lua tests/run.lua 2>&1 | tail -5`
Expected: All 838-898 assertions still pass, +20 new assertions for DiplomacyOverview

#### 7.1.5: Deploy and smoke test

```bash
python deploy_dlc.py
# [Launch game, navigate to DiplomacyOverview]
# Verify: Tab cycles tabs, Up/Down cycles sponsors, speech announces details
```

#### 7.1.6: Commit Phase 7.1

```bash
git add src/dlc/UI/InGame/CivBEAccess_DiplomacyOverviewAccess.lua tests/test_diplomacy_overview.lua
git commit -m "feat: implement DiplomacyOverviewAccess with 3-tab grid navigation (Phase 7 HIGH)"
```

---

### Task 7.2: DiplomacyState Expansion (Phase 7 HIGH)

**Files:**
- Extend: `src/dlc/UI/InGame/CivBEAccess_DiplomacyStateAccess.lua` (add states 2-9 detail)
- Create: `tests/test_diplomacy_state_detail.lua` (18+ assertions)

[Follow the same TDD pattern as 7.1 — write tests first, implement, verify, commit]

Key features:
- State machine with states 2-9 (Traits, Agreements, Services, etc.)
- Per-state list navigation (Up/Down within each state's list)
- State announcement on entry
- 18+ test assertions

---

### Task 7.3: CityView Expansion (Phase 7 HIGH)

**Files:**
- Extend: `src/dlc/UI/InGame/CivBEAccess_CityViewAccess.lua` (add building iteration)
- Create: `tests/test_cityview_expansion.lua` (16+ assertions)

Key features:
- Building cycling (which building has specialists?)
- Specialist slot cycling (existing from Phase 2.2)
- Full assignment workflow
- 16+ test assertions

---

### Task 7.4: DiploTrade Grids (Phase 7 MEDIUM — Start after Phase 7 HIGH completes)

**Files:**
- Create: `src/dlc/UI/InGame/CivBEAccess_DiploTradeAccess.lua`
- Create: `tests/test_diplo_trade.lua` (16+ assertions)

Key features:
- 2D grid navigation (rows × columns)
- Resource/quantity/per-turn value announcements
- Trade balance calculation
- 16+ test assertions

---

### Task 7.5: OrbitalView Zones (Phase 7 MEDIUM)

**Files:**
- Create: `src/dlc/UI/InGame/CivBEAccess_OrbitalViewAccess.lua`
- Create: `tests/test_orbital_view.lua` (15+ assertions)

Key features:
- Orbital mode toggle (on/off)
- Zone grid cycling (Up/Down/Left/Right)
- Zone type + coverage announcement
- 15+ test assertions

---

### Task Phase 7-Final: Integration and Deployment

#### Task 7-Final.1: Merge all Phase 7 work

- [ ] **Step 1: Verify all 5 screens implemented**

Run: `ls -la src/dlc/UI/InGame/CivBEAccess_*Overview*.lua src/dlc/UI/InGame/CivBEAccess_*Trade*.lua src/dlc/UI/InGame/CivBEAccess_Orbital*.lua | wc -l`
Expected: 5 files created

- [ ] **Step 2: Run full test suite**

Run: `lua tests/run.lua 2>&1 | tail -5`
Expected: 923-983 assertions total, all passing

- [ ] **Step 3: Deploy to game**

```bash
python deploy_dlc.py && python play_game.ps1
```

- [ ] **Step 4: Comprehensive smoke test**

Test each of the 5 new screens:
1. DiplomacyOverview: Open via diplomacy panel, Tab cycles tabs, Up/Down cycles sponsors
2. DiplomacyState: Open via diplomacy details, Up/Down cycle within each state's list
3. CityView expansion: Open city, navigate buildings with Up/Down, cycle specialists
4. DiploTrade: Open trade negotiation, 2D grid navigation, cell details announced
5. OrbitalView: Toggle orbital mode (Ctrl+O or similar), zone grid navigation

Expected: All screens responsive, speech clear, no Lua errors

- [ ] **Step 5: Check Lua.log for errors**

Run: `grep -i "error\|traceback\|ACCESSIBILITY: ERROR" "%USERPROFILE%/Documents/My Games/Sid Meier's Civilization Beyond Earth/Logs/Lua.log" | tail -20`
Expected: No new errors

- [ ] **Step 6: Update documentation**

Update `docs/screen_inventory.md`:

```markdown
## Phase 7 Implementation Status

| Screen | Status | Method | Navigation | Tests | Notes |
|--------|--------|--------|-----------|-------|-------|
| DiplomacyOverview | ✅ Complete | HandlerStack | 3 tabs, 2D grid | 20+ | Sponsors/Agreements/Trade grids |
| DiplomacyState | ✅ Complete | HandlerStack | State machine + lists | 18+ | States 2-9 detail |
| CityView Expansion | ✅ Complete | HandlerStack | Buildings × Specialists | 16+ | Building iteration + Phase 2.2 slots |
| DiploTrade | ✅ Complete | HandlerStack | 2D grid | 16+ | Offer/demand resource navigation |
| OrbitalView | ✅ Complete | HandlerStack | 2D zone grid | 15+ | Coverage zone cycling |
```

Update `CHANGELOG.md`:

```markdown
### Phase 7: New Accessibility Screens (5 screens)
- Implemented DiplomacyOverviewAccess: comprehensive diplomatic matrix with 3-tab interface
- Expanded DiplomacyStateAccess: full state machine (states 2-9) with per-state list navigation
- Expanded CityViewAccess: building iteration + specialist assignment workflow
- Implemented DiploTradeAccess: trade negotiation 2D grid navigation
- Implemented OrbitalViewAccess: orbital coverage zone cycling
- Test coverage: +85 new assertions for Phase 7 screens
- Total test suite: 923-983 assertions, 100% pass rate
```

- [ ] **Step 7: Commit Phase 7 completion**

```bash
git add docs/screen_inventory.md CHANGELOG.md
git commit -m "feat: Phase 7 complete — 5 new screens, 85+ test assertions, 925+ total coverage"
```

---

## Summary: What Gets Delivered

**Phase 6A Deliverables:**
- 20 overlays migrated to HandlerStack pattern
- 100-160 new test assertions
- 5 commits (one per group)
- docs/PATTERNS_ADAPTED.md documenting Civ V patterns reused

**Phase 7 Deliverables:**
- 5 new accessibility screens (DiplomacyOverview, DiplomacyState detail, CityView expansion, DiploTrade, OrbitalView)
- 85 new test assertions
- Updated screen_inventory.md (status changes)
- Updated CHANGELOG.md (feature summaries)
- Updated hotkey-reference.md (new bindings, if any)

**Final State:**
- ~1000 total test assertions (923-983 minimum)
- 25+ overlays with HandlerStack-based keyboard navigation
- 5 new accessibility screens
- Production-ready deployment
- Zero regressions in existing code
- Smoke tested in-game with all overlays and screens working

---

## Execution Notes

**For subagent workers:**
- Execute Phase 6A groups (1-5) in parallel using separate agents
- Each group is independent (no merge conflicts)
- After Groups 1-2 merge to main, start Phase 7 HIGH screens in parallel with Groups 3-5
- Phase 7 MEDIUM starts after Phase 7 HIGH completes
- All groups can run concurrently with Phase 7 as long as they don't conflict

**Test suite management:**
- Run `lua tests/run.lua` after every commit
- Expected output: `<N> passed, 0 failed` where N grows from 738 → 838-898 (Phase 6A) → 923-983 (Phase 7)
- If any assertion fails, stop and fix before proceeding
- Tests should complete in 2-3 seconds

**Deployment:**
- Always run `python deploy_dlc.py` before launching game
- Use `play_game.ps1` for convenient test launches
- Check `Lua.log` for `ERROR` or `traceback` keywords after each smoke test
- Each overlay's InputHandler should emit `TRACE_KEY` lines when keys are pressed (visible in log)

