# CivBE-Access — Core Patterns (from Civ V Access reverse-engineering)

This document captures architectural patterns learned from reading the Civ V Access
source code, translated into CivBE terms. Every pattern here has been verified against
the actual Civ V implementation.

---

## 1. Handler Stack (CivVAccess_HandlerStack → CivBEAccess_InputStack)

### What it does
A LIFO stack of named input handlers. The active overlay is always at the top.
Dispatch walks top-to-bottom; the first handler that consumes the key wins.

### Civ V shape
```lua
-- civvaccess_shared.stack = { handlers = {} }
-- Each handler:
{
  name            = "TechTree",
  capturesAllInput = false,       -- true = eat all unbound keys (modal overlay)
  bindings        = { ... },      -- key→action table
  passthroughKeys = { ... },      -- keys exempt from capturesAllInput
  onActivate      = fn,           -- called when pushed to top
  onSuspend       = fn,           -- called when something pushes above it
  onDeactivate    = fn,           -- called when popped
  _envProbe       = fn,           -- closure; dead if owning Context was wiped
}
```

### CivBE equivalent pattern
CivBE does not have a proxy-owned cross-context table, so the InputStack is
per-context. The WorldViewAccess InputHandler is the permanent floor. Overlays
(TechTree, EconOverview, etc.) install their own ContextPtr:SetInputHandler
and chain to the previous handler on miss.

**Key rule:** Every overlay InputHandler must:
1. Return `true` for consumed keys.
2. Call and return the prior handler's result for pass-through keys.
3. Never return `nil` (CivBE treats nil as false but it is a code smell).

### Arrow keys
Arrow keys (VK 37-40) are **never** bound in WorldViewAccess or BaselineHandler.
They belong exclusively to overlay contexts (tables, tech web, overview screens).
WorldViewAccess has an explicit ARROW_PASSTHROUGH block that logs and returns false.

---

## 2. InputRouter — Two-Pass Dispatch

### What it does
Civ V InputRouter dispatches each key twice: once with the raw keycode, once
with a numpad-mirrored keycode. This lets numpad and letter keys share the same
bindings without duplicating every handler.

### Numpad mirror map (Civ V)
```
NUMPAD7 → Q (NW)   NUMPAD8 → W (N)    NUMPAD9 → E (NE)
NUMPAD4 → A (W)    NUMPAD5 → S        NUMPAD6 → D (E)
NUMPAD1 → Z (SW)   NUMPAD2 → X (S)    NUMPAD3 → C (SE)
```

### CivBE equivalent
CivBE cursor uses Q/E/A/D/Z/C + numpad mirrors directly in WorldViewAccess.
The numpad VK codes used in CivBE: 104=Num8, 102=Num6, 100=Num4, 98=Num2.
Overview screens use Up/Down/Left/Right (37/38/39/40) — NOT numpad — because
those screens have their own ContextPtr.

### Modifier encoding (Civ V)
```lua
-- MOD_NONE=0, MOD_SHIFT=1, MOD_CTRL=2, MOD_ALT=4
local mods = (UI.ShiftKeyDown() and 1 or 0)
           + (UI.CtrlKeyDown() and 2 or 0)
           + (UI.AltKeyDown() and 4 or 0)
```

### CivBE equivalent
```lua
local ctrl  = UIManager:GetControl()
local shift = UIManager:GetShift()
local alt   = UIManager:GetAlt()
-- Never use UI:CtrlKeyDown() — not available in CivBE.
```

---

## 3. Cursor (CivVAccess_CursorCore)

### What it does
Tracks the tile cursor as (x, y) integer coordinates only. **Never** holds a
live plot userdata reference. Re-resolves via `Map.GetPlot(x, y)` at every
operation.

### Why no caching
Plot userdata can become stale across engine ticks. The rule: "the only
acceptable cache is a live engine handle read at speech time." Stale data
spoken to a blind player is worse than no data.

### Initialization
Called from the LoadScreenClose handler ("actually in a game" signal). Falls
back: selected unit → capital → warn and leave unset.

### CivBE equivalent
Same rule applies. Never store city or unit userdata for later use. Always
re-query `Players[Game.GetActivePlayer()]`, `city:GetPopulation()`, etc. at
speech time.

---

## 4. Scanner Architecture (CivVAccess_ScannerCore + backends)

### Four-level hierarchy
```
Category (Ctrl+PgDn/Up)
  └─ Subcategory (Shift+PgDn/Up)
       └─ Item (PgDn/Up)
            └─ Instance (Alt+PgDn/Up)
```

### Entry shape
Every backend produces plain Lua tables — **never** game object references:
```lua
{
  plotIndex   = Map.GetPlot(x, y):GetPlotIndex(),
  backend     = "units",    -- string tag
  data        = { ownerId=0, unitId=42 },  -- IDs only, re-resolved on jump
  category    = "My Units",
  subcategory = "Melee",
  itemName    = "Ranger",
  key         = "units:0:42",   -- unique string for dedup
  sortKey     = 0,
}
```

### Jump
Re-resolves the plot from `plotIndex` at jump time. Uses `UI.LookAt(plot, 0)`
then fires the appropriate select event. Never stores the live plot across calls.

### CivBE categories (confirmed from CivBEMap_Scanner.lua)
- My Units
- My Cities
- Resources
- Stations (orbital)
- Enemy Units
- Improvements

### Key bindings (CivBE scanner)
VK_PRIOR=33, VK_NEXT=34. Modifier flags from `UIManager:GetControl/Shift/Alt`.

---

## 5. BaseTable — 2D Cursor Table Viewer

### What it does
A 2D grid: row 0 = column headers (Enter cycles sort), rows 1..N = data.
Tracks `_row`, `_col`, `_lastSpokenRow`, `_lastSpokenCol`.

### Speech format (from BaseTableCore.lua)
```
Normal mode:   "rowLabel, columnName, cellValue"
               — elides rowLabel if row didn't change
               — elides columnName if col didn't change
Verbose mode:  appends ", row R of N, column C of M"
```

The CivBE overview modules use a simplified version of this format:
```
"cellValue. Row R of N. Column C of N: columnName."
```
This is acceptable for CivBE — it always includes position (no elision), which
is simpler and works without a Verbosity preference system.

### Column definition shape
```lua
{
  name        = "Population",          -- spoken as column header
  fn          = function(row) ... end, -- returns string cell value (live query)
  -- enterAction = function(row) ... end  -- optional; default re-speaks
}
```

### No caching
`fn` (or Civ V's `getCell`) is called **live on every navigation move**.
The row is the raw data object; the column function queries the game API each time.

---

## 6. Tech Research Commit

### Civ V pattern (from ChooseTechLogic.lua)
```lua
Network.SendResearch(techID, numFreeTechs, stealingTargetID, false)
-- Fourth arg false = normal queue; Shift+Enter = append to queue
```

### CivBE equivalent (from TechTreeAccess.lua)
```lua
-- CivBE uses OnClickTech(techID, 0) — a Lua function in TechTree.lua
-- not the Network.SendResearch pattern from Civ V.
pcall(OnClickTech, techRow.ID, 0)
```

---

## 7. Show/Hide Wrapping Pattern

Every access module wraps the target context's ShowHideHandler and InputHandler:

```lua
local _origShow = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
  if _origShow then
    local ok, err = pcall(_origShow, bIsHide, bInitState)
    if not ok then print("ACCESSIBILITY: ERROR: ShowHide: " .. tostring(err)) end
  end
  if not bIsHide then
    -- rebuild data, announce intro, speak first item
  else
    -- cleanup
  end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

local _origInput = InputHandler
function InputHandler(uiMsg, wParam, lParam)
  if uiMsg ~= KeyEvents.KeyDown then
    if _origInput then return _origInput(uiMsg, wParam, lParam) end
    return false
  end
  TRACE_KEY("Module", wParam)
  -- handle keys, return true on consume
  if _origInput then return _origInput(uiMsg, wParam, lParam) end
  return false
end
ContextPtr:SetInputHandler(InputHandler)
```

---

## 8. TRACE System (CivBEAccess_Shared.lua)

```lua
TRACE("Module", "EVENT", "key=%s val=%d", tostring(k), v)
TRACE_KEY("Module", wParam)    -- at top of every InputHandler
TRACE_LOAD("Module")           -- at top of every module file
```

Output format: `CIVBEACCESS_TRACE: [Module] EVENT key=foo val=42`

**HavokScript (Lua 5.1) note:** Use `unpack(args, 2)` NOT `table.unpack(args, 2)`.
`table.unpack` is Lua 5.2+. Using it silently produces "function expected instead of nil"
and breaks every TRACE() call that uses format strings.

---

## 9. Guard Pattern

Every module file starts with:
```lua
if ModuleName then return end
ModuleName = true
```

This prevents double-loading in CivBE's VFS (which can include the same stem
multiple times if listed in multiple DLC packages).

---

## 10. Speech Rules

- Always `Speech.say(text, interrupt)` — never `tolk.speak()` directly.
- `interrupt=true` for navigation (cancels prior utterance).
- `interrupt=false` for intro speech (queued, doesn't cancel prior).
- One logical announcement = one `Speech.say()` call.
- Put distinguishing word first: "Ranger. Row 2 of 5." not "Row 2 of 5: Ranger."
- No "press X to do Y" hints except for non-obvious or unusual controls.

---

## 11. pcall Discipline

- Wrap every game API call that takes a game object argument.
- Wrap `ShowHideHandler` original calls.
- On error: `print("ACCESSIBILITY: ERROR: context: " .. tostring(err))`.
- Never drop errors silently.
- Do NOT pcall-wrap plain Lua logic (table lookups, arithmetic) — let those
  crash so the error reaches Lua.log.
