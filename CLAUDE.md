# CivBE-Access — Claude Code Instructions

CivBE-Access is an accessibility layer for Sid Meier's Civilization: Beyond Earth (including the Rising Tide expansion) that makes the game playable for blind users.

**Architecture deep-dive (Havok `include`/VFS stems, Expansion1 override matrix, audited gaps):** [`docs/civbe/CLAUDE.md`](docs/civbe/CLAUDE.md)

**Speech path — HavokScript proxy DLL (required)**: A proxy DLL replaces `HavokScript2013.2.0_Win32_FinalRelease.dll`. It forwards all 725 exports to the renamed real DLL and intercepts `luaL_openlibs` to inject a `tolk` global table (`tolk.speak`, `tolk.output`, `tolk.silence`) into every new Lua state. Lua code calls `tolk.speak("text")` directly — no log file, no listener process, no round-trip latency. **The proxy is required. The mod does not function without it.**

**Primary speech: proxy monitor + `be_listener.py`.** `Speech.say` calls `tolk.speak` and prints `ACCESSIBILITY: …` to `Lua.log`. The proxy monitor thread tails `Lua.log` and speaks those lines via Tolk (last-stable path). **`be_listener.py`** (32-bit, `env32`) is the same log bridge as a fallback — start via `play_game.ps1` and keep its window open.

Speech output is the sole interface — there is no visual fallback. Every decision should be weighed against the fact that if something fails silently or speaks stale data, the player has no way to know.

---

## Architecture Overview

```
Game process (Lua)                       Proxy DLL (in-process)
─────────────────                        ──────────────────────
UI Lua fires event or state change
  → tolk.speak("text")         ──────→  Tolk.dll → screen reader speaks
  → print("ACCESSIBILITY: "..) ──────→  proxy monitor thread tails Lua.log
                                           diagnostic mirror only; not spoken
```

**Player audio path:** `Speech.say` → `tolk.speak` + `print("ACCESSIBILITY: …")` → `Lua.log` → proxy monitor (and optionally **`be_listener.py`**) → Tolk → screen reader. Run `play_game.ps1` or start `env32\Scripts\python.exe be_listener.py` before launching the game.

**Diagnostic logs written by the proxy monitor thread:**

- **`CivBEAccess_debug\proxy_console.log`** — truncated each game launch; `[proxy]`-prefixed lines plus `[proxy] LUA-MIRROR` copies of any Firaxis log line matching error/traceback heuristics.
- **`%TEMP%\proxy_debug.log`** — same content, truncated each DLL attach.
- **`CivBEAccess_debug\civbeaccess_keyboard_trace.log`** — truncated each attach; mirrors `Lua.log` lines containing `CIVBEACCESS_TRACE:` or `ACCESSIBILITY:` for the current session.
- **`CivBEAccess_debug\lua_ndjson_mirror.ndjson`** — truncated each attach; full `Lua.log` lines containing `ACCESSIBILITY_NDJSON:` (DLC telemetry, not speech).

`ACCESSIBILITY_NDJSON:` lines are diagnostic only. `ACCESSIBILITY:` lines in `Lua.log` are copied into `civbeaccess_keyboard_trace.log` for debugging; they are **never** spoken. The proxy monitor does not tail logs for Tolk — only `Speech.say` → in-process `tolk.speak` reaches the screen reader.

---

## Repository Layout

```
CivBE-Access/
├── CLAUDE.md                    ← this file
├── CHANGELOG.md
├── prep_game.ps1                ← redeploys DLC + reapplies base patches
├── play_game.ps1                ← convenience: always runs prep then launches the game
├── build-proxy.ps1              ← compiles the HavokScript proxy DLL (x86 MSVC)
├── deploy_dlc.py                ← DLC deploy + proxy install/uninstall
│                                    python deploy_dlc.py           → deploy DLC only
│                                    python deploy_dlc.py proxy     → install proxy DLL
│                                    python deploy_dlc.py uninstall-proxy → restore original DLL
│
├── src/
│   ├── proxy/                   ← HavokScript proxy DLL source
│   │   ├── proxy_main.c         ← DllMain, Tolk load, luaL_openlibs intercept, tolk global inject
│   │   ├── proxy_stubs.c        ← generated: 724 naked-JMP stubs + proxy_init_stubs()
│   │   ├── proxy.def            ← generated: EXPORTS mapping mangled names → stubs
│   │   ├── exports.txt          ← raw export list from HavokScript DLL (725 entries)
│   │   ├── generate_stubs.py    ← regenerates proxy_stubs.c and proxy.def from exports.txt
│   │   └── build/               ← compiler output (HavokScript2013.2.0_Win32_FinalRelease.dll)
│   └── dlc/                     ← DLC Lua source (copied to game by deploy_dlc.py)
│       └── UI/
│           ├── FrontEnd/        ← FrontEnd Lua state files (VFS-mounted; included by override or patch)
│           │   ├── CivBEAccess_Speech.lua          ← Speech.say / Speech.silence / Speech.is_proxy_loaded
│           │   ├── CivBEAccess_FrontEnd_Boot.lua   ← FrontEnd boot: wraps FrontEnd ShowHideHandler; announces proxy status
│           │   ├── CivBEAccess_MainMenu.lua         ← main menu virtual cursor (arrow keys + Enter)
│           │   ├── CivBEAccess_LegalScreenAccess.lua ← auto-dismiss timer; included by LegalScreen.lua override
│           │   └── LegalScreen.lua                  ← DLC override of base LegalScreen.lua (auto-loaded by name)
│           ├── Shared/          ← accessible from any Lua state (VFS stem namespace is global)
│           │   ├── CivBEAccess_Shared.lua      ← per-context key/value state store
│           │   └── CivBEAccess_Input.lua       ← named input handler stack; single ContextPtr dispatch
│           └── InGame/          ← InGame Lua state files
│               └── CivBEAccess_InGame_Boot.lua ← InGame boot: hooks Events.LoadScreenClose.Add
│
├── tests/
│   └── run.lua                  ← offline test harness (polyfills CivBE globals; run with lua tests/run.lua)
├── test.ps1                     ← finds lua.exe and runs tests/run.lua
│
├── be_injector.py               ← patches shipping Lua under assets/ (base + Expansion1); Rising Tide duplicates must stay in sync
├── core_logger.py               ← rotating file logger (injector diagnostics)
│
├── be_mod_backups/              ← backups of original base game files (created by prep_game.ps1)
│
├── third_party/
│   └── tolk/                    ← Tolk x86 DLLs bundled into the proxy DLL at build time
│
└── Logs/                        ← injector diagnostic logs (repo-local)
```

---

## Changelog

**Authoritative history:** edits go to **[CHANGELOG.md](./CHANGELOG.md)** under `## [Unreleased]` whenever behaviour changes (`New Features and improvements:` and/or `Bug fixes:`).

**Maintain this convention every time:** do not merge without a changelog line. Entries are player-facing bullet lines (implementation detail stays in commit bodies or PR descriptions).

Recent session notes (mirror of CHANGELOG; **2026-05-13**, local):

| Local time | Area | One-line summary |
|------------|------|---------------------|
| ~5:10 PM | Proxy | Multi-log tails under My Games `\Logs`; error/traceback heuristics append to `%TEMP%\proxy_debug.log`; Tolk inits immediately on monitor thread. |
| ~4:45 PM | Planetfall | Numpad 4/8/6/2 plus key instrumentation where enabled. |
| (DLC shipped with above) | Notification log | Hint after count: notification sidebar / diplomacy panel to open items (`PopupAccessibilityService`). |
| (DLC shipped with above) | Production popup | Keyboard browse with turn estimates and disabled tooltips; Enter queues, Escape dismisses (`ProductionPopupAccess`). |
| ~4:44 PM | Sponsor | Speaks traits / help (`_acc_traits_query`). |
| ~4:43 PM | SinglePlayer | Nil leader lookup no longer breaks Play Now banner. |
| ~4:42 PM | Setup planet | `Refresh`, proxy VK queue + post-`View` drain for keyboard navigation. |

When committing a new feature or bug fix, add an entry to `CHANGELOG.md` under `## [Unreleased]`, beneath one of two section headers: `New Features and improvements:` or `Bug fixes:`. Add the header if it isn't there yet. Keep entries short — one line per change, written from the player's perspective (what changed for them, not implementation details).

---

## Build and Deploy Pipeline

Three scripts cover the full workflow. Always use the scripts; never invoke Python, PowerShell copy commands, or file edits directly.

### `deploy_dlc.py`
Writes `DLC_CivBEAccess.CivBEPkg`, auto-detects the Steam install path from the registry, and copies `src/dlc/` into `<game>\assets\DLC\DLC_CivBEAccess\`. Run whenever any file under `src/dlc/` changes.

### `tools/build_localization_index.py`
Compiles the extracted English TXT_KEY corpus (`docs/txt-keys/text-keys.md`) into compiled Lua lookup tables (`generated/CivBE_LocalizationIndex.lua`, mirrored under `src/dlc/UI/Shared/` for DLC deploy). Re-run whenever the markdown corpus changes, then redeploy DLC.

### `prep_game.ps1`
1. Calls `deploy_dlc.py` to redeploy the DLC.
2. Reapplies all base game patches from `patches/` (creating/refreshing backups in `be_mod_backups/`).

Re-run after any Steam "Verify integrity" or game update that may have reverted patched files. Steam can revert base game files at any time; the patches must be reapplied afterward.

### `play_game.ps1`
Convenience wrapper: always runs `prep_game.ps1` then launches the game. Use this for daily play.

**Daily iteration when only Lua/DLC changed**: `./deploy_dlc.py` then launch the game.
**Full redeploy including patches**: `./prep_game.ps1`.
**Play**: `./play_game.ps1`.

---

## DLC Package Format

CivBE uses `.CivBEPkg` files with `<CivBEPackage>` as the root element. This is **not** the same as Civ V's `.Civ5Pkg` / `<Civ5Package>`. Using the wrong root element will cause the package to be silently ignored.

Minimal working manifest:
```xml
<?xml version="1.0" encoding="utf-8"?>
<CivBEPackage>
  <GUID>{YOUR-GUID-HERE}</GUID>
  <Version>1</Version>
  <Priority>100</Priority>
  <PTags>
    <Tag>Version</Tag>
  </PTags>
  <Name>
    <Value language="en_US">CivBE-Access</Value>
  </Name>
  <Description>
    <Value language="en_US">Accessibility bridge for Civilization: Beyond Earth</Value>
  </Description>
  <UISkin name="BaseGame" set="BaseGame" platform="Common">
    <Skin>
      <Directory>UI/FrontEnd</Directory>
    </Skin>
  </UISkin>
</CivBEPackage>
```

The manifest mounts all three DLC UI directories. Every directory that has Lua files must be listed — files in unlisted directories are silently ignored:

```xml
  <UISkin name="BaseGame" set="BaseGame" platform="Common">
    <Skin>
      <Directory>UI/FrontEnd</Directory>
      <Directory>UI/Shared</Directory>
      <Directory>UI/InGame</Directory>
    </Skin>
  </UISkin>
```

Key differences from Civ V:
- Root element: `<CivBEPackage>` not `<Civ5Package>`
- File extension: `.CivBEPkg` not `.Civ5Pkg`
- UISkin `set` attribute: `"BaseGame"` for base game content, `"RisingTide"` for the Rising Tide expansion — not `"Expansion2"` (that's Civ V BNW)
- Directories listed under `<Skin>` as `<Directory>` children (not per-file `<Gameplay>` or `<TextData>` entries)
- `<TextData>` ingestion via the package manifest is unreliable in CivBE — serve mod strings from Lua directly

**Never rotate the GUID** after first deploy — doing so will cause the game to treat it as a different DLC and may invalidate existing saves.

---

## Base Game File Patches

The DLC package alone cannot intercept the legal screen or guarantee the main menu handler is installed before those Contexts load. Two base game files are patched directly:

### `assets\UI\FrontEnd\LegalScreen.lua`
Patched to auto-continue after ~0.5 s and print `ACCESSIBILITY: Auto-continue Legal Screen`.

Key fix: `ContextPtr:SetUpdate(nil)` is invalid in CivBE and produces a Lua error. Use `ContextPtr:ClearUpdate()` to cancel an update callback.

### `assets\UI\FrontEnd\MainMenu.lua`
Patched to add at the **bottom** (after all Firaxis functions are defined):
```lua
pcall(include, "CivBEAccess_MainMenu")
```
The `pcall` is not optional. Without it, a missing or erroring DLC file crashes the entire main menu Lua context and the game is unplayable. `CivBEAccess_MainMenu.lua` must be included **after** the base game's click handler functions are defined (`SinglePlayerClick`, `MultiplayerClick`, etc.) because `ActivateFocus` looks them up in `_G` at call time — but still, keeping the include at the bottom removes any ambiguity about load order.

`CivBEAccess_MainMenu.lua` wraps `ShowHideHandler` and re-registers it with `ContextPtr:SetShowHideHandler` itself, so no separate install call is needed.

Patched files are generated from `patches/` and backed up to `be_mod_backups/` by `prep_game.ps1`. Steam "Verify integrity" will revert them — re-run `prep_game.ps1` afterward.

---

## Main Menu Lua (`CivBEAccess_MainMenu.lua`)

### Real button IDs
CivBE's main menu is `assets\UI\FrontEnd\MainMenu.lua` + `MainMenu.xml`. There is no `MainMenuView.lua` and no `Controls.ButtonStack`. The real button control names are:

| Action          | Control name         | Click handler       |
|-----------------|----------------------|---------------------|
| Single Player   | `SinglePlayerButton` | `SinglePlayerClick` |
| Multiplayer     | `MultiplayerButton`  | `MultiplayerClick`  |
| Mods            | `ModsButton`         | `ModsButtonClick`   |
| Options         | `OptionsButton`      | `OptionsClick`      |
| Other / Extras  | `OtherButton`        | `OtherClick`        |
| DLC             | `DLCButton`          | `OnDLCClick`        |
| Quit            | `ExitButton`         | `OnExitGame`        |

Always verify control names against `MainMenu.xml` before shipping. Do not guess or adapt from Civ V.

### Enter key handling
The Enter key handler must call the real Firaxis click function for the currently selected item (e.g., `SinglePlayerClick()`). It must **not** merely consume `VK_RETURN` without acting — doing so breaks keyboard activation for the selected item and silently removes keyboard navigation for sighted users as well.

### Virtual cursor pattern
The cursor is a mod-side index into an ordered list of menu items. Arrow keys move the index; Enter activates the current item by calling its Firaxis handler directly. On each cursor move, announce the focused item via `Speech.say(label, true)`.

Key handler registration uses the `Input` module:
```lua
include("CivBEAccess_Input")
Input.install()          -- registers single _dispatch with ContextPtr:SetInputHandler
Input.push(fn, "name")  -- pushes a named handler onto the stack
Input.pop("name")        -- pops it on hide
```

`Input.install()` is idempotent within a context — safe to call in every show handler. The single `_dispatch` function always routes KeyDown events to the top of the handler stack.

---

## Game Logs

### CivBE log locations
```
%USERPROFILE%\Documents\My Games\Sid Meier's Civilization Beyond Earth\Logs\Lua.log
%USERPROFILE%\Documents\My Games\Sid Meier's Civilization Beyond Earth\Logs\Database.log
```
Other text logs in the same `Logs` folder (`APP.log`, `xml.log`, `UserInterface.log`, `modding.log`, `Localization.log`, `init_host.log`, `system_init.log`) can carry engine/UI errors unrelated to Lua.

### Proxy diagnostic mirror (`proxy_debug.log` + CivBEAccess_debug)
When the **HavokScript proxy DLL** is installed, the monitor thread tails the logs above from **My Games `\Logs`** (opening each file once it appears, tail-from-end like `Lua.log`, with the same truncation/reset behaviour when Firaxis rotates a file).

**Where to grep after a crash or layout bug:**
- **`%TEMP%\proxy_debug.log`** — **truncates** each time `HavokScript*.dll` loads (short session scrape).
- **`Documents\My Games\Sid Meier's Civilization Beyond Earth\CivBEAccess_debug\proxy_console.log`** — **truncates each game launch** along with **`proxy_console_exe.log`** (exe-folder fallback); copies the same **`[proxy]`** lines plus **`[proxy] LUA-MIRROR …`** Firaxis **`Logs\*.log`** diagnostics.
- **`CivBEAccess_debug\lua_ndjson_mirror.ndjson`** — **truncates each attach**; full **`Lua.log`** lines containing **`ACCESSIBILITY_NDJSON:`** (DLC telemetry from `CivBEAccess_DbgNdjson.lua`; does **not** speak).
- **`CivBEAccess_debug\civbeaccess_keyboard_trace.log`** — **truncates each attach**; copies **`Lua.log`** lines containing **`CIVBEACCESS_TRACE:`** or **`ACCESSIBILITY:`**, so Frontend, PreGame, InGame speech and keyboard traces accumulate for **that session only**.
- **`CivBEAccess_debug\telemetry_ndjson.ndjson`** (when Lua `io.open` works) — deleted on DLL attach before the DLC may recreate it; clears cross-session buildup.
- Lines that look like **errors or tracebacks** (Lua tracebacks, `attempt to …`, `: error`, `fatal`, `[error]`, `ACCESSIBILITY: ERROR`, and other heuristic matches; benign “Filtering out … .lua” map spam is suppressed) are prefixed **`[proxy] LUA-MIRROR <filename>:`** and written via **`log_write`** to **`%TEMP%\proxy_debug.log`** and **`CivBEAccess_debug\proxy_console.log`**.

Tolk initializes on the monitor thread before `Lua.log` exists so early-boot speech is not gated on the game log appearing.

---

## Code Style

### Accessibility output — always use Speech.say()
All speech must go through `Speech.say(text, interrupt)` from `CivBEAccess_Speech.lua`. Never call `tolk.speak` or `print("ACCESSIBILITY:")` directly from feature code.

```lua
-- CORRECT — uses the Speech module
include("CivBEAccess_Speech")
Speech.say("Single Player", true)     -- interrupt=true for navigation
Speech.silence()

-- WRONG — bypasses the Speech module; does not get error handling
if tolk then tolk.speak("Single Player", true) end
print("ACCESSIBILITY: Single Player")
```

`Speech.say` calls `tolk.speak` (with pcall) so errors are logged rather than silently swallowed. `Speech.is_proxy_loaded()` returns true when the tolk global is available (i.e., proxy is installed and loaded).

For reference, the Speech module calls these Tolk APIs internally:
- `tolk.speak(text, interrupt)` — speaks immediately via the screen reader; `interrupt=true` cuts off prior speech.
- `tolk.output(text, interrupt)` — speaks + braille simultaneously.
- `tolk.silence()` — silences the current utterance.

Never build one logical announcement across multiple `Speech.say` calls — each call is one speech unit. Interrupt the previous if the new announcement supersedes it (`interrupt=true`).

### Lua files
One feature per file where possible. File names must match the `include` stem — CivBE's VFS indexes by bare stem, identical to Civ V. Stems that are prefixes of other stems in the same VFS directory will be silently dropped; pick distinct stems.

### No inline user-facing string literals
Compose spoken text from the game's own label strings where they exist (e.g., `Controls.SinglePlayerButton:GetText()`). Only hardcode when no game data source exists, and add a comment explaining why.

### No caching game state
Do not copy game data into mod-side tables or upvalues for later use. Always re-query the game at announcement time. Stale data spoken to a blind player is worse than no data.

### Concise announcements
These rules apply to mod-authored text only; never alter, truncate, or reword game text.
- No positional item counts ("3 of 10") unless position is the information being conveyed
- No navigation hints ("press Enter to select") except for non-obvious or unusual controls
- No redundant context ("You are now in…")
- Put the distinguishing word first — the user can interrupt after the first syllable
  - WRONG: `"menu item: Single Player"` — user must wait through "menu item"
  - CORRECT: `"Single Player"` — first word is the information
- Avoid em-dash — screen readers announce it as "dash" and interrupt speech flow

### No silent failures
Every `pcall` / error branch must print a distinct `ACCESSIBILITY: ERROR: …` line (visible in `proxy_console.log` and the keyboard trace) with enough context to locate the failure. Never drop an error on the floor.

---

## Architecture Gotchas

- **`ContextPtr:SetUpdate(nil)` is invalid in CivBE.** Use `ContextPtr:ClearUpdate()` instead. Passing `nil` produces a Lua error that can silently break the calling Context.

- **DLC UI files may not mount before the legal screen loads.** The legal screen fires early in the boot sequence, before DLC packages are guaranteed to have mounted their UI directories. This is why `LegalScreen.lua` is patched directly rather than relying on a DLC override.

- **`include` uses bare stems only.** `include("CivBEAccess_MainMenu")` works; `include("UI/FrontEnd/CivBEAccess_MainMenu")` fails. The VFS indexes by bare filename stem.

- **CivBE Lua.log line format includes context prefix.** Every `print()` call produces `[time] ContextName: your message`. Diagnostic log searches must use substring matching, not line-start matching — `ACCESSIBILITY:` appears mid-line.

- **`pcall(include, …)` in MainMenu.lua is load-order insurance.** The DLC may not have mounted when MainMenu.lua first executes. The `pcall` prevents a missing-file error from crashing the main menu context entirely; `CivBEAccess_MainMenu_Install()` must be called after the pcall succeeds, not unconditionally.

- **`Controls.X` lookup is by XML ID string.** `Controls` is not a Lua table; `pairs()` does not iterate it. Access children by their XML `ID` attribute via `Controls.ControlName` syntax. Verify all control names against the actual `.xml` file before shipping.

- **CivBE does not use the Civ V `set="Expansion2"` convention.** The Rising Tide expansion uses `set="RisingTide"`. Do not copy Civ V manifest snippets verbatim — the UISkin attributes differ between games.

- **HavokScript exports are C++ mangled, not `extern "C"`.**  All 725 exports use MSVC C++ name mangling (e.g. `?luaL_openlibs@@YAXPAUlua_State@@@Z`). `GetProcAddress` must use the full mangled name. The proxy.def file maps mangled export names to stub functions; it is generated by `generate_stubs.py` from `exports.txt`. Do not edit proxy_stubs.c or proxy.def by hand.

- **`lua_pushcclosure` is not exported by HavokScript.** The standard Lua 5.1 `lua_pushcclosure` is absent from the export table. Pushing C functions must go through `luaL_register` (exported as `?luaL_register@@YAXPAUlua_State@@PBDPBUluaL_Reg@@@Z`), which handles C function registration internally. This is why the tolk global is injected via `luaL_register(L, "tolk", g_tolk_funcs)` rather than via `lua_createtable` + `lua_pushcfunction`.

- **`lua_pushlstring` / `lua_pushstring` are not exported.**  Use `lua_pushfstring(L, "%s", str)` or a `luaL_Buffer` if you need to push strings from C. Both `?lua_pushfstring@@...` and the luaL_Buffer functions are available.

- **Proxy DLL must be x86 (32-bit).**  CivBE is a 32-bit process. Build with `vcvarsall.bat x86`. A 64-bit proxy DLL will fail to load (`ERROR_BAD_EXE_FORMAT`). Tolk.dll is also x86-only.

- **tolk global injection happens in luaL_openlibs, not at state creation.**  The proxy intercepts `luaL_openlibs` (called once per Lua state after creation) rather than `lua_newstate`, because `luaL_register` requires the standard libraries to already be open. Do not call `luaL_register` from `lua_newstate` — it will crash.

- **Always use `Speech.say()`, never `tolk.speak()` directly.** The proxy is required, but `Speech.say` adds pcall error handling and the diagnostic print path. Direct `tolk.speak` calls bypass both.

- **`Events.LoadScreenClose` fires from Lua, not C++.** Confirmed in `assets/UI/FrontEnd/LoadScreen.lua` line 252: `Events.LoadScreenClose()` is called directly from Lua when the load animation ends. Subscribe in InGame context via `Events.LoadScreenClose.Add(handler)`. This is the correct hook point for "game world is ready" announcements. Never subscribe to this event in the FrontEnd context — it fires from InGame/LoadScreen, not from the FrontEnd state.

- **InGame DLC files must be in `src/dlc/UI/InGame/` and mounted via the manifest.** The manifest must list `<Directory>UI/InGame</Directory>` in its `<UISkin>` block or InGame Lua files will not load. Each CivBE Lua context (FrontEnd, InGame) is an isolated Lua state — globals set in FrontEnd are not visible in InGame and vice versa. The proxy injects `tolk` into each state independently.

- **`KeyEvents.KeyDown` and `Keys.VK_*` confirmed available in both FrontEnd and InGame.** `Keys.VK_UP` (38), `Keys.VK_DOWN` (40), `Keys.VK_RETURN` (13), `Keys.VK_ESCAPE` (27), `Keys.VK_LEFT` (37), `Keys.VK_RIGHT` (39) are all usable. The pattern `ContextPtr:SetInputHandler(fn)` is confirmed in FrontEnd (LoadScreen.lua) and InGame (WorldView.lua line 912).

- **FrontEnd.lua and CityView.lua injector patterns currently unmatched.** The text-injection pipeline logs "Pattern not found" for these two files. Those hooks are inactive. When extending coverage to those screens, read the actual CivBE file content first; do not assume structural similarity to Civ V equivalents.

- **Steam "Verify integrity" reverts base game patches.** `prep_game.ps1` (or `play_game.ps1`) must be re-run after any Steam update or cache verification. Consider adding a freshness check to `play_game.ps1` that warns if the patched files appear to have been reverted (e.g., compare a known line's presence).

---

## Critical Fixes (2026-05-18)

### InputHandler Pattern for Overlay Navigation
**Issue:** InputHandler wrappers were inconsistently handling key delegation, causing Escape and other keys to not reach the original handler.

**Root cause:** Returning `false` from an InputHandler does not automatically invoke the original handler — it merely indicates "I didn't handle this key." The original handler must be called explicitly.

**Fix:** All overlay InputHandlers now follow this defensive delegation pattern:
```lua
local _origInput = InputHandler
local function _onInput(uiMsg, wParam, lParam)
    -- Only handle KeyDown; delegate everything else
    if uiMsg ~= KeyEvents.KeyDown then
        if _origInput then return _origInput(uiMsg, wParam, lParam) end
        return false
    end
    
    -- Check context-specific visibility; delegate if not visible
    if not _webVisibleForInput() then
        if _origInput then return _origInput(uiMsg, wParam, lParam) end
        return false
    end
    
    -- Handle consumed keys (return true)
    if isUp then _move(-1); return true end
    if isDown then _move(1); return true end
    if isEnter then _selectFocused(); return true end
    
    -- Delegate Escape to original handler (critical!)
    if isEsc then
        if _origInput then return _origInput(uiMsg, wParam, lParam) end
        return false
    end
    
    -- Swallow unrecognized keys so they don't reach WorldView
    if _origInput then return _origInput(uiMsg, wParam, lParam) end
    return true
end

function InputHandler(uiMsg, wParam, lParam)
    return _onInput(uiMsg, wParam, lParam)
end
```

**Applied to:**
- `CivBEAccess_TechTreeAccess.lua` (Tech Web F6 navigation)

**Key learning:** Always explicitly call `_origInput` for keys you don't recognize, and especially for Escape, which Firaxis handlers expect to intercept for context-specific cleanup.

### Broken Lua API Calls
**Issue:** Several API methods were called with wrong method names or arguments, causing silent nil returns instead of errors.

**Findings:**

| API | Wrong | Correct | Files |
|-----|-------|---------|-------|
| Unit HP | `unit:GetCurrHitPoints()` | `unit:GetMaxHitPoints() - unit:GetDamage()` | GameEvents, MapCursor, UnitActions, Scanner |
| Plot Resource | `plot:GetResourceType(-1)` | `plot:GetResourceType(Game.GetActiveTeam())` | MapCursor (2×), PlanetfallNav, Scanner |
| Plot Coastal | `plot:IsCoastalLand()` | `plot:IsCoastalLand(0)` | (checked, not used) |

**Why:** CivBE's C++ model stores damage separately from max HP. The `-1` team constant does not exist in the typed argument API — use `Game.GetActiveTeam()` or the named `NO_TEAM` constant.

**Fixed:**
- `src/dlc/UI/InGame/CivBEAccess_GameEvents.lua:97`
- `src/dlc/UI/InGame/CivBEAccess_MapCursor.lua:90,183,412`
- `src/dlc/UI/InGame/CivBEAccess_PlanetfallNav.lua:109`
- `src/dlc/UI/InGame/CivBEAccess_UnitActions.lua:320`
- `src/dlc/UI/InGame/CivBEMap_Scanner.lua:131,308`

All 8 calls now call the correct C++ API methods.

---

## CivBE-Specific API Reference

Authoritative discoveries from building the Wave B–D accessibility modules. These are confirmed CivBE API shapes — do not guess or adapt from Civ V equivalents without verifying against the actual game files.

### City Cycling

```lua
-- Advance to next / previous owned city and announce it
Game.DoControl(GameInfoTypes.CONTROL_NEXTCITY)   -- move to next city
Game.DoControl(GameInfoTypes.CONTROL_PREVCITY)   -- move to previous city
-- No return value. After calling, query the selected city:
local city = UI.GetHeadSelectedCity()
```

### Player: Unit HP

CivBE stores damage separately from max HP. Never use `GetCurrHitPoints()` (does not exist).

```lua
local hp = unit:GetMaxHitPoints() - (unit.GetDamage and unit:GetDamage() or 0)
```

### Diplomacy: Fear and Respect

Called on the **target** player object, passing the **observer** player ID.

```lua
local fearStageID    = Players[targetID]:GetFearStage(observerID)
local respectStageID = Players[targetID]:GetRespectStage(observerID)
-- Both return a numeric stage ID (may be nil if not applicable).
-- Resolve to a human-readable level via:
local stage = GameInfo.Stages[stageID]  -- has .UIOrder (0-N) and .Type string
```

### Diplomacy: Relationship Level

```lua
-- Returns a RelationshipLevel row (has .ID and .Type)
local relInfo = GameInfo.RelationshipLevels[Game.GetRelationship(targetPlayerID, myPlayerID)]
-- .ID is 0-based; map to label:  { [0]="Neutral", [1]="Friendly", [2]="Allied",
--                                   [3]="Hostile", [4]="Denounced", [5]="At War" }
```

### Diplomacy: Contact Check

```lua
local myTeam    = Teams[Players[Game.GetActivePlayer()]:GetTeam()]
local otherTeam = Players[otherID]:GetTeam()
if myTeam:HasMet(otherTeam) then ... end
```

### Diplomacy: State Machine

The diplomacy popup fires `LuaEvents.DiplomacyUI_StateChanged(state, selectedPlayer)` on every panel transition. `state` is a numeric ID matching the `g_diplomacyUIStates` global defined in `DiplomacyState_Actions.lua`:

```lua
-- g_diplomacyUIStates (confirmed from game file):
-- ACTIONS=1, TRAITS=2, AGREEMENTS=3, AGREEMENTS_FROM_ALL_SERVICES=4,
-- ALL_SERVICES=5, RELATIONSHIP=6, CONFRONTATION=7, AFFINITY=8, WAR=9
local STATE_NAMES = {
    [1]="Actions", [2]="Traits", [3]="Agreements",
    [4]="All Services", [5]="Services", [6]="Relationship",
    [7]="Confrontation", [8]="Affinity", [9]="War"
}
```

The action list is populated by repeated calls to a global `AddAction(label, fn)` as the panel builds. Wrap `AddAction` before `Initialize()` runs to capture it.

### Covert Ops: Agent API

```lua
local agents = Players[Game.GetActivePlayer()]:GetCovertAgents()
-- agents is an array (1-based) of agent userdata objects.
for _, agent in ipairs(agents) do
    agent:GetName()                    -- string
    agent:GetRank()                    -- numeric rank
    agent:IsDead()                     -- bool
    agent:CanTravel()                  -- bool (can be assigned a city)
    agent:IsDoingCounterIntelligence() -- bool
    agent:GetCity()                    -- city userdata or nil (current assignment)
end
```

### Artifacts: Collection API

```lua
local raw = Players[Game.GetActivePlayer()]:GetArtifactData()
-- raw is an array of tables: { Type = "ARTIFACT_X", Index = <integer> }
for _, ad in ipairs(raw) do
    local info      = GameInfo.Artifacts[ad.Type]         -- GameInfo row
    local name      = Locale.ConvertTextKey(info.Description)
    local condition = player:GetArtifactValueAtIndex(ad.Index)
    -- condition: 0 = poor, 1 = average, 2 = good
end
```

Artifact slot interaction: `OnClickDropArea(slotNum)` selects a slot; `OnClickCombine()` triggers the combine action. Both are globals in `ArtifactsPopup.lua`.

### Trade Routes: Data API

```lua
local player = Players[Game.GetActivePlayer()]
player:GetAllActiveTradeRoutes()         -- routes you have sent
player:GetAllPotentialTradeRoutes(false) -- routes available to send
player:GetTradeRoutesToYou()             -- routes others have sent to your cities

-- Each route entry (stored in g_Data in TradeRouteOverview.lua):
-- .OriginSiteName    string  — origin city/station name
-- .DestSiteName      string  — destination city/station name
-- .FromCiv           string  — origin player civilization name
-- .ToCiv             string  — destination player civilization name
-- .TurnsLeft         number  — turns remaining (-1 if unknown)
-- .OriginPlayerID    number
-- .DestPlayerID      number
```

`g_Data` is a global in `TradeRouteOverview.lua` refreshed by `RefreshYourTR()`, `RefreshAvailableTR()`, `RefreshTRWithYou()`.

### ButtonPopupTypes: Lookup Pattern

Never use hardcoded numeric IDs for popup types — they can differ between base game and Rising Tide. Always look up by name:

```lua
local popupType = ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_SOMETHING"]
if popupType and popupInfo.Type == popupType then ... end
```

### EventPopupService: Popup Data Fields

When handling `Events.SerialEventGameMessagePopup`, the `popupInfo` table carries:

| Field | Type | Used by |
|-------|------|---------|
| `popupInfo.Type` | number | All — matched against `ButtonPopupTypes[name]` |
| `popupInfo.Data1` | number | Affinity type ID, tech ID, wonder ID, notification ID |
| `popupInfo.Data2` | number | Affinity level reached, era number |
| `popupInfo.Data3` | number | Secondary numeric payload (rarely used) |
| `popupInfo.Text`  | string | Artifact name, marvel name, quest title — where available |

Confirmed popup types handled by `CivBEAccess_EventPopupService.lua`:
- `BUTTONPOPUP_AFFINITY_ADVANCEMENT` — affinity level-up; Data1=affinityType, Data2=level
- `BUTTONPOPUP_ARTIFACT_ACQUIRED` — artifact found; Text=artifact name
- `BUTTONPOPUP_MARVEL_DISCOVERED` — marvel; Text=marvel name
- `BUTTONPOPUP_QUEST_OBJECTIVE_COMPLETE` — quest step; Text=quest title
- `BUTTONPOPUP_ALIEN_NEST_CLEARED` — cleared an alien nest
- `BUTTONPOPUP_NEW_ERA` — new era; Data1=era row ID
- `BUTTONPOPUP_TECH_AWARD` — free tech awarded
- `BUTTONPOPUP_WONDER_COMPLETED_ACTIVE_PLAYER` — wonder completed; Data1=wonder ID
- `BUTTONPOPUP_QUEST_COMPLETE` — quest finished; Text=quest title
- `BUTTONPOPUP_GOODY_HUT_REWARD` — explored a ruin

### Player: Planetfall Status

```lua
local hasLanded = Players[Game.GetActivePlayer()]:HasMadePlanetfall()
```

---

## Common LLM Antipatterns

### Comments referring to what changed
Comments should describe the current state, not the change history. Consider whether a comment is needed at all.

**WRONG**: `-- Removed SetUpdate(nil). Now uses ClearUpdate().`
**CORRECT**: `-- ClearUpdate() is required; SetUpdate(nil) is invalid in CivBE and errors.`

### Defensive nil handling
Excessive nil-checking hides bugs. Only nil-check where nil is a legitimate, expected state (e.g., after a lookup that can genuinely miss, or for `Controls.X` during early show). Let code crash otherwise — a crash reaches `Lua.log`; a silently swallowed nil does not.

**WRONG**:
```lua
if Controls.SinglePlayerButton ~= nil then
  local text = Controls.SinglePlayerButton:GetText()
  if text ~= nil then
    print("ACCESSIBILITY: " .. text)
  end
end
```

**CORRECT**:
```lua
print("ACCESSIBILITY: " .. Controls.SinglePlayerButton:GetText())
```

### Assuming Civ V structure in CivBE
The two games share a Lua/XML foundation but differ in manifest format, UISkin naming, log line format, available Lua APIs, and control names. When in doubt, read the actual CivBE file from `assets\UI\` rather than adapting a Civ V solution.

### Assuming the listener is still active
`be_listener.py` is optional when the proxy monitor is running (both tail `ACCESSIBILITY:` — you may hear duplicates if both are active). Prefer proxy monitor speech for daily play; keep the listener as backup if the monitor thread fails to start.
