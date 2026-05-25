# Contributing to CivBE-Access

Thank you for your interest in improving CivBE-Access. This document explains the architecture, constraints, and code patterns that guide all contributions.

## Quick Start for Contributors

1. **Read CLAUDE.md first** — it contains critical architectural constraints that you must follow
2. **Understand the dual-context model** — FrontEnd and InGame are separate Lua states
3. **Never use `_G`** — it is nil in CivBE's HavokScript
4. **Always test with Rising Tide** — base game support is not tested
5. **Follow both base and Expansion1 patching** when modifying files that exist in both paths

## Core Architecture

### HavokScript and Lua Constraints

CivBE uses **HavokScript 2013**, a Firaxis-modified Lua 5.1 runtime with significant differences from standard Lua:

- **`_G` is nil** — You cannot use `_G` for shared state. Use named modules or proper Lua scoping instead.
- **No access to `lua_pushcclosure`** — Use `luaL_register` to push C functions (this is how `tolk` is injected).
- **Context isolation** — FrontEnd and InGame are completely separate Lua states. Cross-context communication requires LuaEvents, not shared globals.
- **`include()` uses stem matching** — `include("CivBEAccess_MainMenu")` works; full paths don't. Stems are matched by first ~8 characters, so avoid prefix collisions (use distinct prefixes like `CivBEMap_` for modules that would collide with `CivBEAccess_`).

### The Proxy DLL (Required)

The **HavokScript proxy DLL** is mandatory for speech. It:

1. Replaces the real `HavokScript2013.2.0_Win32_FinalRelease.dll`
2. Forwards all 725 exports to the original (renamed as `*_real.dll`)
3. Intercepts `luaL_openlibs` to inject a `tolk` global table into each new Lua state
4. Bundles Tolk and its 32-bit dependencies (x86 only)

**Never assume the proxy is installed.** Always guard `tolk` calls:

```lua
if tolk and type(tolk.speak) == "function" then
    tolk.speak("text", true)  -- true = interrupt prior speech
end
```

### Speech Output

Speech uses **two paths**:

1. **Direct call (primary)**: `tolk.speak(text, interrupt)` via the proxy
2. **Diagnostic fallback**: `print("ACCESSIBILITY: " .. text)` (for error checking, not user speech)

Always use the `Speech` module from `CivBEAccess_Speech.lua`:

```lua
include("CivBEAccess_Speech")
Speech.say("text", interrupt)  -- wraps both tolk + print with proper error handling
Speech.silence()
```

Never call `tolk.speak` or `print` directly from feature code.

## Input Handling

### Modifier Keys (Not Civ V)

**CivBE has no `UI:CtrlKeyDown()` method.** Use these instead:

```lua
local ctrl  = UIManager:GetControl()  -- returns true if Ctrl held
local shift = UIManager:GetShift()    -- returns true if Shift held
local alt   = UIManager:GetAlt()      -- returns true if Alt held
```

### Arrow Keys Are Reserved

Arrow keys (VK_UP=38, VK_DOWN=40, VK_LEFT=37, VK_RIGHT=39) **must NEVER be consumed by world-map handlers**. They are exclusively for menu and overlay navigation:

- **Tech Web (F6)**: Up/Down browse techs
- **Quest Log (F7)**: Up/Down browse quests
- **Overviews (F2/F3)**: Vertical scrolling
- **All popups**: Menu navigation

The **world-map cursor** uses:
- **Q/E/A/D/Z/C** for movement
- **Numpad 7/9/4/6/1/3** equivalents
- **Arrow keys must pass through** to overlays

### Return Value Contract

Input handlers must follow strict return semantics:

```lua
function InputHandler(uiMsg, wParam, lParam)
    if uiMsg == KeyEvents.KeyDown then
        if someCondition then
            DoSomething()
            return true   -- KEY CONSUMED (don't chain to vanilla)
        end
    end
    return false          -- KEY NOT CONSUMED (pass to vanilla)
end
```

**Never return `nil` for consumed keys** — the game interprets nil as "not handled" and continues the event chain.

## Common Lua Patterns

### Pattern: Virtual Cursor in Menus

When implementing menu navigation (main menu, popups, etc.):

```lua
local g_focus = 1      -- 1-indexed
local g_items = {...}  -- table of menu items

function _moveFocus(delta)
    if #g_items == 0 then return false end
    g_focus = ((g_focus - 1 + delta) % #g_items) + 1
    _announceFocus()
    return true
end

function InputHandler(uiMsg, wParam, lParam)
    if uiMsg == KeyEvents.KeyDown then
        if _arrowUpLike(wParam) then
            return _moveFocus(-1)
        elseif _arrowDownLike(wParam) then
            return _moveFocus(1)
        elseif _enterLike(wParam) then
            _activateItem(g_items[g_focus])
            return true
        end
    end
    return false
end
```

### Pattern: Key Detection (Dual VK / Keys Constants)

Keys may arrive as either numeric VK codes or `Keys.VK_*` constants. Always check both:

```lua
local VK_UP = 38

local function _arrowUpLike(wParam)
    -- Check Keys constants first (can be nil)
    if Keys and Keys.VK_UP ~= nil and wParam == Keys.VK_UP then
        return true
    end
    -- Fall back to numeric comparison
    local n = tonumber(wParam) or wParam
    return n == VK_UP
end
```

### Pattern: Wrapping Vanilla Handlers

When extending vanilla input/show-hide handlers:

```lua
local _origInput = InputHandler

function InputHandler(uiMsg, wParam, lParam)
    if uiMsg == KeyEvents.KeyDown then
        if myCustomKey(wParam) then
            myCustomAction()
            return true
        end
    end
    -- Fall through to vanilla
    if _origInput then return _origInput(uiMsg, wParam, lParam) end
    return false
end

ContextPtr:SetInputHandler(InputHandler)
```

**Always `pcall` the original handler** if it may fail:

```lua
local _origShowHide = ShowHideHandler

function ShowHideHandler(bIsHide, bIsInit)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, bIsHide, bIsInit)
        if not ok then
            print("ACCESSIBILITY: ERROR in show handler: " .. tostring(err))
        end
    end
    -- Custom logic here
end

ContextPtr:SetShowHideHandler(ShowHideHandler)
```

### Pattern: Cross-Context Communication (LuaEvents)

FrontEnd and InGame are separate Lua states. To send messages between them, use LuaEvents:

```lua
-- In FrontEnd (or any context):
local ok, err = pcall(function()
    if LuaEvents.MyEventName then
        LuaEvents.MyEventName("argument1", "argument2")
    end
end)

-- In InGame (or the receiving context):
if LuaEvents then
    pcall(function()
        LuaEvents.MyEventName.Add(function(arg1, arg2)
            -- Handle event
        end)
    end)
end
```

**Register event listeners early** (often in `Initialize()` or module load) so they exist before firing.

### Pattern: Game State Access

Never cache game state. Always re-query at announcement time:

```lua
-- WRONG — stale data
local lastResearch = player:GetCurrentResearch()
function AnnounceResearch()
    Speech.say(lastResearch, true)  -- might be outdated
end

-- CORRECT — fresh data every time
function AnnounceResearch()
    local current = player:GetCurrentResearch()
    Speech.say(current, true)
end
```

## File Organization

### File Naming and VFS Stems

CivBE's VFS indexes Lua files by the first ~8 characters of their filename stem (without extension). This can cause collisions:

**DON'T**: Both `CivBEAccess_World.lua` and `CivBEAccess_Wor ld_Map.lua` collide on `CivBEAccess_Wor`.

**DO**: Use distinct prefixes for separate modules:

- `CivBEAccess_*` for main accessibility modules
- `CivBEMap_*` (or other distinct prefix) for map-specific modules like scanner

### File Organization within src/dlc

```
src/dlc/
├── UI/FrontEnd/           ← FrontEnd-context modules (menus, pre-game)
│   ├── CivBEAccess_MainMenu.lua
│   ├── CivBEAccess_SelectPlanetAccess.lua
│   └── ...
├── UI/Shared/             ← Accessible from all contexts (VFS stem global namespace)
│   ├── CivBEAccess_Shared.lua          (key-value store)
│   ├── CivBEAccess_Input.lua           (input handler stack)
│   ├── CivBEAccess_Speech.lua          (speech module)
│   └── ...
└── UI/InGame/             ← InGame-context modules (world map, overlays)
    ├── CivBEAccess_WorldViewAccess.lua
    ├── CivBEAccess_TechTreeAccess.lua
    ├── CivBEMap_Scanner.lua            (distinct prefix to avoid collision)
    └── ...
```

## Patching Rules

### Base Game vs. Expansion1

The `be_injector.py` script patches two paths for files that exist in both:

1. `assets\UI\...` (base game)
2. `assets\DLC\Expansion1\UI\...` (Rising Tide)

**When modifying a file that needs patching**, you must update **BOTH** rules in `be_injector.py`. See the `FILES_TO_PATCH` list and look for patterns with both paths (e.g., `TechTree.lua` has two rules).

**Rising Tide is tested daily.** If your change breaks RT, it fails QA.

### Injector Pattern Format

Rules must be exact. They use regex patterns and optional markers:

```python
{
    "path": "assets\\UI\\SomeFile.lua",
    "pattern": r"unique_string_in_file\(\);",  # Must uniquely match once
    "marker": "pcall(include, \"MyModule\")",  # Optional unique marker
    "injection": "\nlocal ok, err = pcall(include, \"MyModule\")\n...",
    "multiline": False,  # Set True if pattern spans lines
}
```

Always verify the pattern matches **exactly once** in the target file. Use `tools/verify_injector_anchors.py` to validate:

```bash
python tools/verify_injector_anchors.py
```

## Code Style and Error Handling

### Speech and Logging

All speech goes through `Speech.say()`. Errors go through logging or `ACCESSIBILITY: ERROR:` lines:

```lua
include("CivBEAccess_Speech")

local ok, err = pcall(SomeFunction)
if not ok then
    -- Log the error
    print("ACCESSIBILITY: ERROR in SomeFunction: " .. tostring(err))
    return
end

-- Announce to user
Speech.say("Action completed.", true)
```

### Silent Failures Are Worst

Never drop errors silently:

```lua
-- WRONG — user gets no feedback if this fails
pcall(function() ContextPtr:SetUpdate(nil) end)

-- CORRECT — error is logged
local ok, err = pcall(function() ContextPtr:ClearUpdate() end)
if not ok then print("ACCESSIBILITY: ERROR clearing update: " .. tostring(err)) end
```

### Comments: State, Not History

Comments describe the current state, not what changed. Avoid comments about previous fixes:

```lua
-- WRONG: "Fixed SetUpdate(nil); now uses ClearUpdate()"
-- CORRECT: "ClearUpdate() is required; SetUpdate(nil) errors in CivBE."
ContextPtr:ClearUpdate()
```

## Architecture Gotchas

1. **`ContextPtr:SetUpdate(nil)` is invalid.** Use `ContextPtr:ClearUpdate()`.
2. **`_G` is nil in HavokScript.** Use named module globals or proper scoping.
3. **DLC files may not mount before legal screen.** This is why `LegalScreen.lua` is patched directly.
4. **`Controls.X` lookup is by XML ID.** `Controls` is not iterable; use `Controls.ControlName` syntax.
5. **Tolk is x86 in-process.** The HavokScript proxy DLL bundles Tolk; no separate Python listener process.
6. **Civ V code doesn't port directly.** Always check CivBE's actual APIs before adapting from Civ V.

## Testing

### Offline Lua Tests

Run tests without launching the game:

```bash
./test.ps1
```

This runs `tests/run.lua` with a polyfilled CivBE environment.

### In-Game Testing

Always test both **base game** and **Rising Tide** because file paths differ. Use `CIVBE_GAME_ROOT` env var if your install is non-standard:

```bash
set CIVBE_GAME_ROOT=C:\path\to\game
python be_injector.py
python tools/verify_injector_anchors.py
```

## Changelog

When you make a change, add an entry to **`CHANGELOG.md`** under `## [Unreleased]`:

```markdown
## [Unreleased]

### New Features and improvements:
- Added feature X

### Bug fixes:
- Fixed issue Y (issue #123)
```

Entries are player-facing bullet points. Implementation details go in commit messages.

## Common Mistakes

| Mistake | Why It Breaks | Fix |
|---------|---------------|-----|
| Calling `tolk.speak()` without guarding nil | Proxy not installed → runtime error | Check `if tolk then` first |
| Using `UI:CtrlKeyDown()` from Civ V | Method doesn't exist in CivBE | Use `UIManager:GetControl()` |
| Consuming arrow keys in cursor handler | Breaks all overlay navigation | Reserve arrows for menus only |
| Caching game state in mod globals | Stale data spoken to player | Query state at announcement time |
| Patching only base game, not Expansion1 | Feature broken on Rising Tide installs | Patch both paths in injector |
| Using `_G` for shared state | `_G` is nil in CivBE | Use named module globals |
| `include("UI/Folder/File")` with path | VFS only indexes by stem, not path | Use `include("File")` bare stem |
| Returning `nil` from input handler | Game chains to vanilla even if consumed | Return `true` for consumed, `false` for pass-through |
| Not wrapping Firaxis calls in `pcall` | Single error crashes the context | Always `pcall(Firaxis.Function, ...)` |

## Questions?

Refer to **CLAUDE.md** for detailed architecture. Read the actual game files (`assets/UI/*.lua`) when you need to verify structure — don't assume Civ V parallels.

Happy contributing!
