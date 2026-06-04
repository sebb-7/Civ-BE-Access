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

- **New overlay screens MUST use `Screen.new` from `CivBEAccess_ScreenBase`.** Do not hand-write handler tables with `KeyIsEsc(nk) then HandlerStack.pop(...); return true end` — that pattern repeatedly shipped with Escape consumed but the engine popup left visible. The base enforces `engineClose` on Escape, a single-utterance intro (title + count + first item via `CivBEAccess_ScreenIntro`), audible empty-list state ("…Press Escape to close."), and HandlerStack/Foreground/ModalOpen wiring. Subclasses provide only `buildItems`, `formatFocused`, `engineClose`, `titleText`, plus optional `onUp/onDown/onLeft/onRight/onExtraKey/selectFocused/onTeardown/afterHideKey/emptyText/capturesAllInput`. Reference implementations: `CivBEAccess_EconomicOverviewAccess.lua` (queued popup with ShowHideHandler), `CivBEAccess_VirtuesPopupAccess.lua` (event-driven popup with a sub-dialog handled via `onExtraKey` + wrapped `engineClose`), `CivBEAccess_TechTreeAccess.lua` (`onExtraKey` for filter mode + ring nav via `onUp/onDown` overrides).

- **Hex direction movement MUST use `KeyIsHex*` predicates.** CivBE's 6-direction hex cursor (target mode AND world-map cursor) uses `KeyIsHexNW/NE/W/E/SW/SE(nk, shift)` from `CivBEAccess_Keys.lua`. They accept BOTH arrow keys (with Shift on Up/Down for NW/SW diagonals) AND the Civ V Access spatial QEADZC letter layout. Do NOT hard-code `Keys.Q / Keys.E / Keys.VK_NUMPAD*` — those are Windows-VK constants that do not match CivBE's actual delivered codes on the empirically-probed keyboard (Q=17, A=1, no numpad).

- **Alt+letter unit shortcuts must accept BOTH `Keys.<X>` and `VK_LETTER_<X>`.** WorldView's Alt+M/F/S/W/X/H/R/P/U/N shortcuts (move-target, sentry, sleep, wake, skip, heal, ranged, pillage, upgrade, rename) were all dead on the 2026-06-01-probed keyboard because `Keys.M = 77` (Windows VK_M) but the M key emits vk=13 (CivBE alphabetical ordinal). The current code dual-tests both — any new letter shortcut needs the same dual-test or it dies on this keyboard class.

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

## Critical Fixes (2026-05-28)

### EXCEPTION_ACCESS_VIOLATION — HandlerStack.install() must be called at most once per context

**Symptom:** EXCEPTION_ACCESS_VIOLATION at various heap addresses; call stack always terminates in `ForgeUI::ForgeUI_UIManager::AddInputPreProcessor` (= `ContextPtr:SetInputHandler`) with a long recursive chain of `ForgeUI::ButtonControl::SetTextureOffsetVal` above it, indicating a corrupted doubly-linked list of UI controls.

**Root cause:** `ContextPtr:SetInputHandler` (= `AddInputPreProcessor`) traverses the Scaleform control tree's input-preprocessor linked list to remove the old handler before adding the new one. Calling it a **second time** from the same Lua context corrupts the linked-list pointers, because the removal step operates on a stale or partially-initialized node. Any subsequent traversal — including from the crash call itself — walks into freed or uninitialized memory.

**Trigger pattern:** `HandlerStack.install()` was being called every time a popup re-opened:
- `CivBEAccess_AdvisorsAccess.lua`: called `HandlerStack.install()` inside `AdvisorOpen()` → fires via `Events.AdvisorDisplayShow` every time the Advisors panel is shown
- `CivBEAccess_CityViewAccess.lua`: called `HandlerStack.install()` inside `_onEnterCityScreen()` → fires via `Events.SerialEventEnterCityScreen` every time the city screen opens

**Fix:** `HandlerStack.install()` is now idempotent — a local `_isInstalled` flag prevents any second call from reaching `ContextPtr:SetInputHandler`. Since `HandlerStack` is included fresh per Lua context (`if HandlerStack then return end` guard is per-VM), `_isInstalled` is context-local. The first call at safe timing (first show/first event) installs once; all subsequent calls are no-ops.

**Rule:** `HandlerStack.install()` must only reach `ContextPtr:SetInputHandler` once per Lua context. Safe timing for the first call:
- **Popup contexts with ShowHideHandler** (EconOverview, MilOverview, etc.): call inside ShowHideHandler on first `not isHide` — deferred until the popup is actually shown, not during file load.
- **Popup contexts with no ShowHideHandler** (CityView, Advisors): call inside the first-show event (`SerialEventEnterCityScreen`, `AdvisorDisplayShow`) — also safe since the control tree is built before these events fire.
- **Never at file-load time** in contexts where `ContextPtr:SetInputHandler` is already called at load time (InGame.lua line 345, CityView.lua line 284, Advisors.lua line 324, etc.) — a second call during the same load traversal corrupts the tree.

### CityView: SerialEventEnterCityScreen.Add vs. wrapping OnEnterCityScreen global

**Issue:** `CivBEAccess_CityViewAccess.lua` was wrapping the `OnEnterCityScreen` global function, but the city screen never announced on entry.

**Root cause:** `CityView.lua` line 1949: `Events.SerialEventEnterCityScreen.Add(OnEnterCityScreen)` — this call captures the **function reference** at that point, not the global name. Reassigning the global `OnEnterCityScreen` afterwards (our wrapper) has no effect on the event — it still calls the original captured reference.

**Fix:** Use `Events.SerialEventEnterCityScreen.Add(_onEnterCityScreen)` to register our own separate listener alongside the original. Both fire when the city screen opens.

**General rule:** When a CivBE Lua file does `Events.SomeEvent.Add(globalFn)` during file load, wrapping `globalFn` in a DLC injection (which runs later) will NOT intercept the event. Always add a new listener with `.Add` instead.

### InGame context: OnEnterCityScreen is also defined there (different Lua VM)

`InGame.lua` line 368 also defines `OnEnterCityScreen()` — this one hides WorldView and shows the CityView control panel. It is NOT registered via the `SerialEventEnterCityScreen` event (the InGame VM subscribes separately). The CityView VM has its own `OnEnterCityScreen` registered at CityView.lua line 1930. These are in different Lua states and do not interfere.

### Comprehensive InGame Screen Inventory (2026-05-28)

All screens accessible from the InGame HUD, with popup types and accessibility module coverage:

| Screen | Trigger | Popup Type | Acc. Module | Key nav |
|--------|---------|-----------|-------------|---------|
| Economic Overview | TopPanel energy icon / F2? | `BUTTONPOPUP_ECONOMIC_OVERVIEW` | `CivBEAccess_EconomicOverviewAccess` | ✓ |
| Military Overview | DiploCorner menu | `BUTTONPOPUP_MILITARY_OVERVIEW` | `CivBEAccess_MilitaryOverviewAccess` | ✓ |
| Tech Web | TopPanel science icon / F6? | `BUTTONPOPUP_TECH_TREE` | `CivBEAccess_TechTreeAccess` | ✓ |
| Virtues | TopPanel culture icon | `BUTTONPOPUP_CHOOSEPOLICY` | `CivBEAccess_VirtuesPopupAccess` | ✓ |
| Trade Route Overview | TopPanel trade icon | `BUTTONPOPUP_TRADE_ROUTE_OVERVIEW` | `CivBEAccess_TradeRouteOverviewAccess` | ✓ |
| Diplomacy Overview / Summary | TopPanel diplo icon | `BUTTONPOPUP_DIPLOMACY_OVERVIEW` / `BUTTONPOPUP_DIPLOMACY_SUMMARY` | `CivBEAccess_DiplomacySummaryAccess` | ✓ |
| Quest Log | DiploCorner menu | `BUTTONPOPUP_QUEST_LOG` | `CivBEAccess_QuestLogAccess` | ✓ |
| Covert Ops | DiploCorner / button | (ShowHideHandler, no popup type) | `CivBEAccess_CovertOpsAccess` | ✓ |
| Artifacts Overview | DiploCorner menu | `BUTTONPOPUP_ARTIFACTS_OVERVIEW` | `CivBEAccess_ArtifactsAccess` | ✓ |
| Unit Upgrade | DiploCorner menu | `BUTTONPOPUP_UNIT_UPGRADE` | `CivBEAccess_UnitUpgradeAccess` | ✓ |
| City View | Tile Enter → City screen menu item | `SerialEventEnterCityScreen` | `CivBEAccess_CityViewAccess` | ✓ (5 panels) |
| Advisors Panel | Game fires at turn events | `Events.AdvisorDisplayShow` | `CivBEAccess_AdvisorsAccess` | ✓ |
| Advisor Info Article | Advisor panel → concept link | `BUTTONPOPUP_ADVISOR_INFO` | `CivBEAccess_AdvisorInfoAccess` | ✓ |
| Production Popup | City screen / city menu | `BUTTONPOPUP_CHOOSEPRODUCTION` | `CivBEAccess_ProductionPopupAccess` | ✓ |
| Trade Route Popup | Unit action | (ChooseInternationalTradeRoute) | `CivBEAccess_TradeRouteAccess` | ✓ |
| Diplomacy State | Leader portrait click | `LuaEvents.DiplomacyUI_StateChanged` | `CivBEAccess_DiplomacyStateAccess` | ✓ |
| Game Menu | Escape key | `SerialEventShowInGameMenu` | `CivBEAccess_GameMenuAccess` | ✓ |
| Tutorial Popup | Game events | `BUTTONPOPUP_TUTORIAL` | `CivBEAccess_TutorialAccess` | ✓ |
| **Affinity Overview** | TopPanel affinity icons | `BUTTONPOPUP_AFFINITY_OVERVIEW` | ❌ **NOT COVERED** | — |
| **Artifacts Library** | DiploCorner → Artifacts | `BUTTONPOPUP_ARTIFACTS_LIBRARY` | ❌ **NOT COVERED** | — |
| Religion Overview | TopPanel faith icon | `BUTTONPOPUP_RELIGION_OVERVIEW` | ❌ NOT COVERED (unused in RT) | — |

**F-key mappings:** The C++ engine fires `Events.SerialEventGameMessagePopup` with the appropriate popup type when F-keys are pressed. The Lua InGame.lua InputHandler only handles Escape and debug keys — all other shortcut keys are processed by C++. Actual F-key → popup mappings depend on the game's internal key configuration (not configurable from Lua).

### AdvisorInfo article navigation: keyboard-only

`CivBEAccess_AdvisorInfoAccess.lua` provides keyboard navigation (Up/Down to cycle slots, Enter to activate). Mouse clicks on concept links still work (mouse events bypass the Lua InputHandler). However, mouse navigation does **not** trigger speech — the player must use keyboard to have items announced. After a mouse click, press Ctrl+/ (slash) to re-read the current article.

The related-concept activation uses `ConceptSelected(idx - 2)` where `idx` is 1-based slot number and related concepts start at slot 2. ConceptSelected is 0-based, so slot 2 → `ConceptSelected(0)` (first related concept). This is correct.

---

## Critical Fixes (2026-06-02)

### DEBUGGER GROUND TRUTH (read this before theorizing about the new-game crash again)

**The crash dialog's `ForgeUI_UIManager::AddInputPreProcessor` / `SetInputHandler` text is a SYMBOLIZATION
ARTIFACT, not the real fault.** CivBE ships only export symbols, so every crash frame is resolved to the
nearest *exported* name plus a huge offset (e.g. `+0x197f`, `+0x85d24`) — the names are essentially
wrong. Three fixes targeting `SetInputHandler` failed because that mechanism was never implicated.

**How to get the real fault (tools, all present/working):**
- Capture a FULL dump at the moment of the access violation with procdump (the game's own crash handler
  swallows the exception, so WER usually saves nothing): `tools/catch_crash.ps1` runs
  `procdump -ma -e 1 -f C0000005 -n 5 -w CivilizationBE_DX11.exe Logs\dumps` in a loop (re-arms across
  relaunches; first-chance because the game catches the AV first). Dumps land in `Logs\dumps\`.
- Analyze with x86 `cdb`: `"C:\Program Files (x86)\Windows Kits\10\Debuggers\x86\cdb.exe" -z <dump>
  -y "srv*C:\Symbols*https://msdl.microsoft.com/download/symbols" -c "!analyze -v; .ecxr; kb 60; lm; q"`.
- The benign exceptions to ignore: `0x406D1388` (Miles audio set-thread-name) and `E06D7363` (C++/wil).

**Real fault (deterministic, identical across separate launches — dumps `*_213625` and `*_213708`):**
- `HavokScript..._real!hksi_lua_rawget_array_lud+0x2e` reading `[esi+8]` with `esi` = a **garbage Lua
  table pointer** that lands in a `MEM_RESERVE` (reserved-but-uncommitted) page — i.e. past the live Lua
  heap. These HavokScript frames have *small* offsets, so the names are RELIABLE.
- Called from `luaL_unref+0x35` → the Lua VM **releasing a reference** against a **corrupted/freed
  reference table**.
- Caller chain is a recursive control-tree walk ending in `ForgeUI::ControlBase::~ControlBase` /
  `ScrollPanelControl::CalculateInternalSize` → this is **UI teardown of a FrontEnd ScrollPanel**: as its
  child controls are destroyed during the FrontEnd→InGame transition, each `luaL_unref`s its Lua ref and
  the Lua state's ref table is already corrupt → read AV.
- The proxy's `luaL_unref` export forwards **correctly** to the real DLL (verified in-dump: proxy stub
  `jmp [..]` → `_real!luaL_unref` `0x07691b00`), and **no mod/proxy/Tolk frame is on the stack**. So this
  is genuine **Lua reference/heap corruption at teardown**, not proxy drift and not our native code.

**Decoded the registers against luaL_unref's disassembly (definitive):**
`luaL_unref(L=0x2b8bdf98, t=0xffffd8f0, ref=0x17f)`. `0xffffd8f0` == `LUA_REGISTRYINDEX` (-10000) and
`L=0x2b8bdf98` is the lua_State. The fault `mov edx,[esi+8]` is reading `[L+8]` where L points into a
**decommitted** page (was committed, now freed). So a ForgeUI control is destroyed while holding a
pointer to an **already-freed lua_State**, and its destructor unref's against the dead state → UAF.

**Screen identified from the dump:** the crashing control's inline name is `…sets/UI/FrontEnd/PreGameScreen`
(child control named `ModdingGameSetupScreen`). i.e. the **FrontEnd/PreGameScreen** setup context — the
exact screen `CivBEAccess_PreGameAccess.lua` hooks. So: **PreGameScreen's lua_State is torn down before
its control tree finishes destructing during the transition into the game.**

**Instrumented runs (v21/v22) — our hide path is PROVEN CLEAN, crash is cross-context teardown:**
- Trace markers show that on game start we call `Events.SerialEventStartGame()` from inside our own
  `ContextPtr:SetUpdate` pump; it returns ok, then PreGameScreen hides. Our hide handler runs
  `HandlerStack.pop` (SetInputHandler) and the `SetShowHideHandler` restore and BOTH complete —
  `HIDE_DONE` prints every time. The crash is in NATIVE teardown AFTER `HIDE_DONE`.
- v22 added: at hide, drop our SetUpdate pump + queued jobs (`_deferJobs={}` + `ContextPtr:ClearUpdate()`)
  BEFORE teardown. Crash STILL happens after `HIDE_CLEARED_PUMP` + `HIDE_DONE`. So leaving a fully
  detached, clean context does NOT prevent the crash → our PreGameScreen hide path is not the cause.
- Control-name walk in the dump: the crashing tree spans MULTIPLE FrontEnd contexts destroyed together —
  `Assets/UI/FrontEnd/Modding/ModsSinglePlayer`, `Assets/UI/FrontEnd/PreGameScreen`,
  `Assets/UI/FrontEnd/FrontEnd`. A control in this bulk teardown unref's against the already-freed
  PreGameScreen `lua_State`. This is a CROSS-CONTEXT Lua-state lifetime/ordering problem, not a single
  screen, and not our input handling.
- Post-mortem analysis has bottomed out on causation: a snapshot can't show whether our cross-VM Lua
  activity (shared globals `AccSelectPlanetTryKeyDown`/`_acc_planet_folder`/`ACCBE_*`, LuaEvent closures,
  driving `SerialEventStartGame` from a context update) reorders the teardown, vs. a base-game bug in
  modded-FrontEnd teardown. Confirmation requires a live A/B (mod on vs off) or comparing our game-start
  sequence to vanilla's `OnStart` (what cleanup vanilla does before `SerialEventStartGame` that we skip).

**Earlier open question (superseded by the instrumented runs above):** whether our mod's manipulation of the PreGameScreen context
(`SetInputHandler`, `SetShowHideHandler` restore, `ContextPtr:SetUpdate`/`ClearUpdate` frame-defer pumps,
`Events`/`LuaEvents`) perturbs the teardown ordering / holds a ref that delays control destruction past
the state free, vs. a base-game/driver bug (AMD `amdxx32`/`atidxx32` loaded). Decisive confirmation is an
A/B isolation (mod on vs off), NOT another blind code change. Candidate fix once confirmed: on
PreGameScreen hide/teardown, proactively `ClearUpdate()` and drop every ref the mod added BEFORE the
state is freed.

### New-game crash (earlier theory, did NOT fix it): FrontEnd setup screens installed input synchronously during tree construction

**Symptom (persisted after the GameMenu fix below):** new-game `EXCEPTION_ACCESS_VIOLATION`,
`ForgeUI_UIManager::AddInputPreProcessor → ButtonControl::GetText → hksi_lua_touserdata`, recursing
through `ScrollPanelControl::CalculateInternalSize` / `SetTextureOffsetVal` / `~ControlBase`, reading
a **freed** address (e.g. `0x2a4ae708`). Reproduces across different maps/sponsors/planets, so it is
structural, not content-specific.

**What was ruled out this round (with evidence — do not re-chase these):**
- **Proxy stub drift / forwarding misalignment.** Installed proxy SHA256 == build output; `exports.txt`
  parsed against the real DLL's PE export table = **725 names, 0 ordered mismatches, 0 set diffs**
  (`tools/_check_exports.py`). `fp_table[721]` = 725 − 4 intercepts. The proxy is correct.
- **Proxy injection.** `proxy_console.log` shows one bootstrap `luaL_openlibs` and **zero** `setfenv` /
  `luaopen_base` calls; injection reaches only the bootstrap state, never UI VMs.
- **Our InGame Lua.** `Lua.log` for the crash run shows **only** FrontEnd contexts and no include
  errors — no WorldView/InGame boot ever runs before the crash.
- The faulting module per the Windows event log is `civilizationbe_dx11.exe` / the real Havok DLL —
  pure C++ building the InGame UI.

**Root cause:** the four crashing setup screens (`PreGameScreen`, `SelectPlanet`, `SelectSponsor`,
`AdvancedSetup`) called `HandlerStack.install()` **synchronously inside `ShowHideHandler`** on the first
`not isHide`. Unlike InGame popups — which are fully constructed before their show event fires, making
on-show install the documented-safe timing — a FrontEnd **setup** screen's control tree is still being
assembled when its `ShowHideHandler` runs during the multi-panel setup flow. Calling
`ContextPtr:SetInputHandler` (= `AddInputPreProcessor`) at that moment edits the process-wide UIManager
input-preprocessor list while the tree is half-built, corrupting it. The corruption is latent; it
surfaces when the engine later walks/edits that list while building the InGame UI → access violation.
The proven-working FrontEnd screens (`SinglePlayer` via `_deferAfterShow`, `MainMenu` via
`_deferFrames(...,3)`) had already learned to **defer** the install a few frames; the four crashing
screens did not.

**Superseded approach (did NOT fix it — kept here so we don't re-try it):** an earlier round added
`HandlerStack.uninstall(restoreFn)` (a `_did_set` flag + `CivBEAccess_InputRelease` LuaEvent) and called
it from each screen's **hide** branch to "restore the base handler so our closure isn't left dangling."
This failed because (a) the engine already removes a destroyed context's input handler, so a dangling
closure was never the real cause, and (b) `uninstall` issues *another* `SetInputHandler` on hide, which
cannot un-corrupt a list already corrupted at synchronous-install time. `HandlerStack.uninstall` remains
defined but is no longer called.

**Fix (current):** defer the install. Each of the four screens now sets a shown-flag and wraps its
`HandlerStack.install(...)` + `push(...)` in `_deferFrames(function() if not <shown> then return end …
end, 3)`, so `SetInputHandler` only fires ~3 frames after show — after the FrontEnd control tree has
finished building — and is skipped entirely if the screen hid before the timer elapsed. This matches the
already-proven `SinglePlayer`/`MainMenu` pattern. (`SinglePlayer` already deferred via `_deferAfterShow`;
only its stale `uninstall` call was removed. `AdvancedSetup` gained a local `_deferFrames` helper.)

**Rule:** in a **FrontEnd setup** context, never call `HandlerStack.install()` / `Input.install()`
synchronously inside `ShowHideHandler` — defer it a few frames (guarded by a shown-flag) so the control
tree is complete before `SetInputHandler` touches the global input list. On-show install is only safe for
contexts (InGame popups) whose tree is fully built before the show event fires.

### New-game crash root cause: GameMenu installed its handler during InGame UI construction

**Symptom:** New-game crash with the native signature
`ForgeUI_UIManager::AddInputPreProcessor -> ButtonControl::GetText -> SetTextureOffsetVal`
reading corrupted memory. `Lua.log` / `stopwatch.log` show the process dies right at the end of
`CvMapGenerator - GenerateRandomMap()` / `GetGameInitialItemsOverrides()` — i.e. the **C++ engine is
building the InGame UI contexts immediately after map generation**, before any InGame Lua print.

**Why earlier theories were wrong (read the logs, not the file comments):**
- The `keyboard_trace.log` ends at `Loading game.` + `POP PreGameAccess`. There is **no**
  `[Boot] HandlerStack loaded; install deferred`, no `InGame boot registered`, no `WorldView
  INSTALL_DEFERRED` line. The InGame boot (injected at the bottom of `InGame.lua`) **never runs**, so
  removing `HandlerStack.install()` from `CivBEAccess_InGame_Boot` (a prior attempt) could not fix it.
- `proxy_console.log` shows exactly one `proxy_luaL_openlibs` (bootstrap state) and **zero**
  `lua_setfenv` / `hksi_lua_setfenv` / `luaopen_base` calls. The injection hooks never fire in
  practice (CivBE calls those internally, bypassing the export table), so injection is **not** the
  corruption source, and the forwarding table is fine (`fp_table[721]` = 725 − 4 intercepts, DLL
  built from current stubs — no drift).

**Actual root cause:** `CivBEAccess_GameMenuAccess.lua` called `HandlerStack.install()` at **file-load
time**. `GameMenu.lua` (`assets\UI\InGame\Menus\GameMenu.lua`, mirrored in Expansion1) is one of the
InGame UI contexts the engine constructs right after map generation, and it already calls
`ContextPtr:SetInputHandler( InputHandler )` at load. `be_injector.py` inserts our
`include("CivBEAccess_GameMenuAccess")` immediately after that line, so our `install()` fired a
**second** `SetInputHandler` during the same construction traversal → `AddInputPreProcessor` walked a
half-built control tree and corrupted it. The crash happens in the GameMenu context, which is a
different Lua state than InGame — that is why no InGame boot trace appears before the crash.

**Fix:** `CivBEAccess_GameMenuAccess.lua` now `HandlerStack.push(_handler)` at load (push never touches
`SetInputHandler`) and defers `HandlerStack.install()` to `LuaEvents.CivBEAccess_GameReady` (fired from
`LoadScreenClose` after every InGame context finishes constructing), logging
`[GameMenu] INSTALL_DEFERRED ok via GameReady`. This matches `WorldViewAccess`, `TechPopupAccess`,
`ProductionPopupAccess`, `UnitUpgradeAccess`, and `VirtuesPopupAccess`.

**Rule:** never call `HandlerStack.install()` at file-load time in **any** InGame context whose base
file already calls `ContextPtr:SetInputHandler` at load — including the popup/menu contexts that are
constructed at new-game start (GameMenu, WorldView, TechPopup, ProductionPopup, UnitUpgrade, Virtues).
Push at load if you like, but defer the install to `CivBEAccess_GameReady` or the context's first-show
event. When diagnosing a new-game crash, trust `keyboard_trace.log` / `stopwatch.log` over file
comments: if a context's boot trace is absent, the crash is in a *sibling* context that constructed
earlier, not the one you are reading.

**Cleanup (not the crash, but kept):** `CivBEAccess_InGame_Boot.lua` also no longer calls
`HandlerStack.install()` at load; it only includes `CivBEAccess_HandlerStack` and initializes the
shared LuaEvents. The actual InGame world-map install stays deferred in `WorldViewAccess`.

### FrontEnd sibling-VM input mutex — use logical install scopes, not `ContextPtr` strings

**Symptom:** Setup flow logs showed multiple `HandlerStack INSTALL ok` lines for the same logical popup, especially `SelectSponsor`, with different `ctx=LuaContext: ...` values. Those duplicate installs can reach `ContextPtr:SetInputHandler` from sibling FrontEnd Lua VMs and risk the `AddInputPreProcessor` / `ButtonControl::GetText` corruption signature.

**Root cause:** `tostring(ContextPtr)` is the Lua proxy object's address in the current VM, not a stable identity for the underlying popup. Sibling VMs for the same logical screen can therefore report different strings. The previous LuaEvents mutex was scoped to that per-VM string, so no sibling ever matched another sibling's claim.

**Important evidence:** LuaEvents do cross these setup VMs. The live trace shows triple `SectionChanged`, `PLANET_CONFIRMED`, and `PREP_GAME_START` lines at the same timestamps. The failed part was the identity key, not LuaEvents delivery.

**Fix:** `HandlerStack.install(scope)` now accepts a stable logical scope. FrontEnd setup screens pass scopes such as `FrontEnd.SelectSponsor`, `FrontEnd.PreGameScreen`, `FrontEnd.SelectPlanet`, and `FrontEnd.AdvancedSetup`. The first installed sibling answers `CivBEAccess_InputQuery(scope)`; later siblings skip `SetInputHandler` and log `skip (sibling owns scope ... via LuaEvent)`.

**Rule:** for any FrontEnd popup that can be pre-created as sibling VMs, pass an explicit stable scope to `HandlerStack.install` / `Input.install`. Do not use `tostring(ContextPtr)` as a cross-VM identity.

---

## Critical Fixes (2026-05-31)

### EXCEPTION_ACCESS_VIOLATION on new game / Setup mode — proxy stub-table drift

**Symptom:** Crash when starting a new game / entering Setup mode. Stack: `AddInputPreProcessor → ButtonControl::GetText → SetTextureOffsetVal` (deep recursion) `→ TextControl::PerspectiveRender → read of corrupted address` — i.e. a corrupted UI control tree, the same signature as the 2026-05-28 `SetInputHandler` double-install crash but from a different cause.

**Root cause:** the proxy DLL forwards 725 HavokScript exports through a naked-JMP table (`fp_table` in `proxy_stubs.c`). `generate_stubs.py` **skips** every export listed in its `INTERCEPTS` set (`continue`), so each added intercept shifts all later `fp_table` indices down by one. The deployed binary had been built from a 3-intercept table (`fp_table[722]`); the source `INTERCEPTS` had since grown to 4 entries (`fp_table[721]`). Every forwarded call past the new intercept therefore jumped one slot off — into an adjacent real function — silently corrupting state (here, the UI control tree during Setup-screen construction).

**Disproved theory:** the crash was first attributed to a sibling-VM `ContextPtr:SetInputHandler` double-install. An INSTALL_PROBE diagnostic showed `CivBEAccess`, `tolk`, and `TryClaimInstall` are **nil / never run in every Lua VM** (FrontEnd and InGame alike), ruling that out.

**Fix:** rebuild with `build-proxy.ps1 -Regenerate` so `proxy_stubs.c`/`proxy.def` are regenerated from the current `INTERCEPTS` set and the table realigns.

**Rule:** **Never add or remove an entry in `generate_stubs.py`'s `INTERCEPTS` set without rebuilding via `build-proxy.ps1 -Regenerate`.** A plain `build-proxy.ps1` reuses the stale generated stubs and silently drifts the forwarding table. Treat any "random" corruption crash after touching intercepts as table drift until proven otherwise.

### Announcements stomping each other — proxy monitor ignored the interrupt hint

**Symptom:** In a burst of announcements only the **last** survived. E.g. "Select landing site. 6 valid locations. Arrow keys to browse…" plus ~5 follow-ups, but only "new victories updated" was heard. The Options menu stopped announcing the category (gameplay/graphics/general) because the next line cut it off.

**Root cause:** the audible path is the **log-bridge** (`print("ACCESSIBILITY: …")` → `Lua.log` → tailing speaker → Tolk); in-process `tolk.speak` is a no-op because `tolk` is nil in every VM. **Two** speakers tail that log with different semantics:
- `be_listener.py` — **honors** the per-line interrupt hint.
- the proxy monitor thread (`gwatch_dispatch_line` in `proxy_main.c`) — was hard-coding `Tolk_Speak(w, 1)`, so **every** line interrupted the previous one.

The Speech module already emits a `CIVBEACCESS_TRACE: [Speech] SPEAK … interrupt=true|false` trace line immediately before each `ACCESSIBILITY:` line; the monitor was discarding it.

**Fix:** the monitor now parses the preceding `[Speech] SPEAK … interrupt=true|false` line and passes that intent into `Tolk_Speak`, and de-dupes exact repeats within 350 ms — matching the `be_listener.py` contract. `Speech.speakNavigation` was re-tagged `interrupt=true` (a focus move should replace the prior announcement, not queue behind it).

**Rule:** the two log-bridge speakers must stay behaviourally identical. Any change to interrupt/dedup semantics in `be_listener.py` must be mirrored in `gwatch_dispatch_line`, and vice versa. The authoritative interrupt intent is the `[Speech] SPEAK … interrupt=` trace line — speakers read it, they do not decide on their own.

**Known feature gap (not a regression):** `SelectSponsorAccess` (and the colonist/loadout screens) announce the *prompt* ("choose colonist") but never emit an explicit selection confirmation ("sponsor 1 selected"). No `ACCESSIBILITY:` line for the confirmation exists at HEAD. If a confirmation is wanted, it must be added as a new announcement.

### `CivBEAccess` / `tolk` are nil in every UI Lua state — injection never reaches UI VMs

`CivBEAccess` and `tolk` are **nil in every UI Lua state** (confirmed live: MainMenu, SinglePlayer, GameMenu, InGame ×4, DiplomacyState, Advisors via the `HandlerStack INSTALL_PROBE` line). The mod works because speech rides the log-bridge, not the in-process `tolk` global.

**Root cause:** `proxy.def` is stale vs `generate_stubs.py`'s 4-entry `INTERCEPTS`. `hksi_lua_setfenv` (the function CivBE calls to sandbox each UI context, per the `proxy_main.c` comment) and `luaopen_base` are forwarded to the real DLL (`stub_571`/`stub_703`) instead of hooked, so injection lands only in the single bootstrap state that goes through the host-called `luaL_openlibs`.

**Definitive fix (multi-part, not free):** `build-proxy.ps1 -Regenerate` to wire all 4 intercepts — but *sufficiency is unproven* (`hksi_*` may be called internally inside HavokScript and bypass export replacement; a trampoline hook would then be needed). Turning injection on also **activates dormant subsystems**: in-process `tolk.speak` → double speech with the log-bridge, and `TryClaimInstall` gating (currently nil, so all sibling VMs install `SetInputHandler` and it does *not* crash). Pursue as its own validated track. Full write-up: **`docs/civbe/proxy-injection-findings.md`**.

**Consequence:** `CivBEAccess.GetTickCount` is nil in UI VMs. `CivBEAccess_TickPump` now clocks off the accumulated `ContextPtr:SetUpdate` frame delta (seconds → ms), not `GetTickCount`. `CivBEAccess_Screen` is per-state only (`_have_c()` always false; `Screen_*` C primitives are not implemented in `civbeaccess_lib.c`).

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
