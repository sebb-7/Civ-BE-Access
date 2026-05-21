# CivBE-Access — Architecture Overview for Claude

This document orients Claude to CivBE-Access. **Read alongside the repo-root `CLAUDE.md`** before changing Lua, the Python injector, or packaging.

## 1. Engine & Lua Runtime

Target: **Sid Meier's Civilization: Beyond Earth — Rising Tide** (`Expansion1`). Base paths remain as fallback where RT does not override.

Lua: **HavokScript** (Firaxis‑modified Lua 5.1). Constraints:

- DLC Lua sandboxes typically treat **`_G` as unusable.** Prefer **plain globals** (`Foo = …`) or **named modules** (`CivBEAccess_Shared`, etc.). Root `CLAUDE.md` mentions proxy‑side shared tables; treat those as DLL/sandbox‑specific, not idiomatic DLC Lua.
- Civ V **`UI:CtrlKeyDown()`** / **`UI:ShiftKeyDown()`** / **`UI:AltKeyDown()`** **do not exist** in CivBE. Use **`UIManager:GetControl()`**, **`UIManager:GetShift()`**, **`UIManager:GetAlt()`**.
- **`pcall`** around **`GameEvents.*.Add`** handlers that touch **`GameInfo`/DB**, or Firaxis disables the hook for the session.
- Determinism: prefer **`ipairs`** on arrays. Avoid **`pairs`** on game‑state collections where MP behaviour matters.
- Random: **`Game.Rand`** / **`Map.Rand`** (seed‑sync). **`math.random`** desynchs MP.

## 2. Havok **`include`** / VFS Stems (CRITICAL)

Later layers shadow earlier installs:

1. `assets/UI/`, `assets/Gameplay/`
2. `assets/DLC/Expansion1/UI/`, `assets/DLC/Expansion1/Gameplay/`
3. **`assets/DLC/DLC_CivBEAccess/`** (this mod — deployed as silent DLC)
4. `Documents/My Games/.../MODS/` (disabled when CivBEAccess runs **as DLC**)

**Firaxis truncation:** many builds resolve `include("Stem")` by **matching only the leading characters of mounted filenames** (documented externally as roughly **first eight**). **Collateral collision example (fixed in this repo):** `CivBEAcc_*` aliases **`CivBEAccess_*`** because both begin with **`CivBEAcc`**. Map scanner shipped as **`CivBEMap_Scanner.lua`** with **`include("CivBEMap_Scanner")`** so the prefix **`CivBEMap`** stays distinct.

**Also avoid prefix collisions:** if one stem is a prefix of another in the **same mounted directory**, the longer file can disappear from the resolver (see repo‑root **`CLAUDE.md`** “stems dropped” warning).

Repo convention: **`CivBEAccess_*`** for most UI modules; use a **`CivBEMap_*`** (or similarly distinct) prefix whenever an additional short prefix cluster would collide.

## 3. Expansion1 Override Pairs

Patching **only** the base file is often a **silent no‑op** for Rising Tide installs. **`be_injector.py`** repeats anchors for **`assets/UI/…`** **and** **`assets/DLC/Expansion1/UI/…`** wherever both ship.

Confirmed in this codebase (non‑exhaustive — see injector list):

| Base | Expansion1 | In `FILES_TO_PATCH` |
|------|-------------|---------------------|
| `UI/InGame/InGame.lua` | `Expansion1/UI/InGame/InGame.lua` | yes |
| `UI/InGame/WorldView/WorldView.lua` | `Expansion1/.../WorldView.lua` | yes |
| `UI/InGame/Popups/TutorialPopup.lua` | `Expansion1/.../TutorialPopup.lua` | yes |

**Gaps (honest audit vs injector):**

| File | Repo status |
|------|--------------|
| `UI/InGame/WorldView/DiploCorner.lua` + RT override | **Not** injected (`docs/screen_inventory.md` — ⚠ Partial). |
| `Expansion1/UI/Advisors/AdvisorInfoPopup.lua` | Firaxis ships **different** Advisor paths (`UI/InGame/Popups/AdvisorInfoPopup.lua` is patched; verify install if RT adds Advisors-only duplicates). |
| `Expansion1/Gameplay/Lua/PersonalityTraits/*` `PersonalitySystem.lua` hooks | Documentation only — **no** injector writes here yet. |

## 4. Shared State Modules (repo)

Plain globals declared from DLC **`include`**:

- **`CivBEAccess_Shared`**, **`CivBEAccess_Speech`**, **`CivBEAccess_Input`**
- **`CivBEAccess_FrontEnd_Boot`**, **`CivBEAccess_InGame_Boot`**

## 5. Injector & Verify Tooling

- **`be_injector.py`** maintains an ordered list **`FILES_TO_PATCH`** (flat list of rule dicts: `path`, `pattern`, `marker`/`injection`/`replacement`, …). Paths are **`assets\…`** relative strings.
- **`tools/verify_injector_anchors.py`** — validates every rule against a **`CIVBE_GAME_ROOT`** install (patterns uniquely match once or marker/`satisfied_pattern` present).

## 6. Listener Fallback

**This repository:** player speech is **`Speech.say` → `tolk.speak`** in-process (HavokScript proxy). **`print("ACCESSIBILITY: …")`** is diagnostic only (keyboard trace / `proxy_console.log`); it is **not** spoken. The discontinued **`be_listener.py`** log tail is removed.

Some other accessibility mods use **`[CivBEAcc]`** or **accessibleOutput**; those are **not** this exe’s defaults.

## 7. What Is Deliberately NOT Here

- Full **mechanical** encyclopaedia (affinities, miasma, stations, covert …) lives in Wikis/player docs.
- **Hotkey prose** catalogue: **`docs/outkey-reference.md`** in this tree.

## 8. When to Refresh Docs

Refresh **`docs/civbe/CLAUDE.md`**, **`docs/civbe-events-catalog.md`**, **`docs/screen_inventory.md`** after Firaxis deltas, injector path churn, handler‑stack semantics, or major new UI hooks.

## 9. Core Patterns (from Civ V Access reverse-engineering)

See **`docs/PATTERNS.md`** for the full write-up. Key rules:

### Handler chain
Every access module wraps `ShowHideHandler` and `InputHandler` via the same pattern:
```lua
local _origShow = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
  if _origShow then pcall(_origShow, bIsHide, bInitState) end
  if not bIsHide then _rebuild(); _speak() end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

local _origInput = InputHandler
function InputHandler(uiMsg, wParam, lParam)
  if uiMsg ~= KeyEvents.KeyDown then
    if _origInput then return _origInput(uiMsg, wParam, lParam) end
    return false
  end
  TRACE_KEY("Module", wParam)
  local nk = KeyNorm(wParam)   -- from CivBEAccess_Keys.lua
  -- handle keys, return true on consume
  if _origInput then return _origInput(uiMsg, wParam, lParam) end
  return false
end
ContextPtr:SetInputHandler(InputHandler)
```

### Arrow keys
Arrow keys (VK 37-40) are **never consumed** by WorldViewAccess. They pass
through to the active overlay. WorldViewAccess has an ARROW_PASSTHROUGH block
that logs and returns false. Cursor uses Q/E/A/D/Z/C + numpad only.

### Key constants
`CivBEAccess_Keys.lua` exports `VK_*` constants and `KeyNorm()`, `KeyModifiers()`,
`KeyIsUp/Down/Left/Right/Enter/Esc/Slash/PgUp/PgDn/Home/End/Back()` as plain globals.
Use these instead of `Keys.VK_*` to guard against nil constants in HavokScript.

### No game object caching
Never store city, unit, or plot userdata across calls. Always re-query at speech time.
Only (x, y) integer coordinates or (ownerId, unitId) integer pairs may be stored.

### Speech
Always `Speech.say(text, interrupt)`. Never `tolk.speak()` directly.
Put the distinguishing word first. One announcement = one `Speech.say()` call.

### HavokScript (Lua 5.1) gotchas
- Use `unpack(t, i)` NOT `table.unpack(t, i)` — `table.unpack` is Lua 5.2+.
- `_G` is nil. Use plain globals only.
- `ContextPtr:ClearUpdate()` to cancel an update callback, NOT `SetUpdate(nil)`.

## 10. Known Gaps / Backlog

- Workshop + silent‑DLC coexistence — no `--mod-mode` deploy fork.
- **DiploCorner** — accessibility remains partial until a DLC layer lands + injector anchors.
- **Injector self‑test wiring** beyond `tools/verify_injector_anchors.py` (optional CI glue).
