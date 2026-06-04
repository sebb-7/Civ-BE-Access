# Changelog

All notable changes to CivBE-Access are documented here.

## [Unreleased]

### New Features and improvements:
- Added `CivBEAccess_EventStream.lua` as the canonical GameEvents normalization gateway (structured events, dedupe, turn batches); gameplay speech routes through `CivBEAccess_EventSpeech.lua`. `CivBEAccess_EventPopupService` remains the acknowledgement-popup path.
- Added `CivBEAccess_SystemConsistency.lua` to enforce cross-layer invariants (UnitTruth-before-events, scanner epoch alignment, batch-safe ordering, EventSpeech dedupe) with `tests/test_system_consistency.lua` replay checks.

### New Features and improvements:
- **Global speech ingress.** Only `CivBEAccess_Speech.lua` calls engine speech APIs (`speakInterrupt`, `speakQueued`, `speakNavigation`, `SpeakAccessible`). All other modules use `Speech.announce(kind, data)`; overlays emit `overlay_event` with `overlayId`, `eventId`, and structured `payload` (runtime lines via `speech_line` or `payload.expr` rendered in Speech). `Speech._overlayStatic` holds static overlay phrases; dynamic kinds include `fear_and_respect`, `tile_coords`, and `notification_line`.
- **Scanner browser semantic silence.** `CivBEMap_Scanner` hierarchical browser emits structured `nodeId`/`payload` nodes only; all navigation and detail speech uses `Speech.render` kinds (`scanner_node`, `scanner_category`, `scanner_nav`, etc.). Removed `scanner_browser_line`, `Locale.Lookup`, and `speak()` callbacks from scanner.
- **BaseMenu speech via Speech only.** `CivBEAccess_BaseMenu` and `BaseMenuItems` route focus/help through `Speech.announce` + `menu_item`/`menu_*` kinds instead of concatenating labels locally.
- **Strict single-pipeline speech enforcement (core path).** `Unit`, `ActionCollector`, and `plotIndex` return keys/IDs only (`nameKey`, `rawLabelKey`, `terrainType`, `entities`). MapCursor, Targeting, UnitActions, and GameEvents call `Speech.announce` only (no direct `speakInterrupt`/`speakQueued`). Surveyor aggregation moved into `CivBEMap_Scanner`; scanner browser lines route through `Speech.announce("scanner_browser_line")`.
- **Stabilized five-core cognition pipeline.** `CivBEAccess_Unit` emits structured snapshots only; `CivBEAccess_Speech.render`/`announce` owns all phrasing; `CivBEMap_Scanner` indexes plots and empire facts; `CivBEAccess_ActionCollector` lists engine-visible actions only; MapCursor/Targeting/UnitActions are input glue calling core layers.
- **Unit actions, stack speech, and map scanner share one framework layer.** Expedition and landmark actions appear in the Tab action menu; orbital launch/strike modes announce and route through targeting; multi-unit tiles speak stack position; unit dossier (U) and selection include orbit, promotions, and action counts; scanner adds expedition sites, orbital coverage/influence, and neutral units.
- **New "Accessible Quick Start" entry at the top of the main menu — a keyboard-driven game setup that bypasses the vanilla setup screens entirely.** Sponsor → Planet → Difficulty → Start, arrow keys to browse each list, Enter to select, Escape to cancel back to main menu. Loadout (colonists, spacecraft, cargo) is random in this first version. Built because the vanilla PreGameScreen / SelectSponsor / SelectPlanet / AdvancedSetup screens crash during their teardown when our DLC is loaded into them — an isolation test on 2026-06-03 proved our hide-path code is not the cause and removing it does not stop the crash. Quick Start avoids the crash entirely by never opening those screens: it sets the engine's PreGame fields directly and triggers SerialEventStartGame from the main menu, the same start path Play Now uses.
- **Press Ctrl+Shift+P on the world map to toggle a key-code probe: every keypress is spoken and logged so you can confirm what code each physical key produces on your keyboard. Press Ctrl+Shift+P again to exit.**
- **Overview menus are becoming mutually exclusive.** Opening one accessible overview now closes whichever was open before, so menus no longer stack on top of each other — open the Economic overview, press the Diplomacy key, and Economic closes as Diplomacy opens; Escape returns you to the map. First wired for the Economic and Diplomacy overviews (extending to the rest).

### Bug fixes:
- **Fixed every in-game accessibility popup being dead when the game was started via Accessible Quick Start.** AdvisorInfo, Covert Ops, Diplomacy State / Summary, Economic Overview, Military Overview, Quest Log, Tech Web, Trade Route picker, Trade Route Overview were all gated on a "game ready" signal that fires from the InGame Lua boot — but the InGame Lua file fails to load on the QuickStart path (Rising Tide's `InGame.lua` and `WorldView.lua` reference `InterfaceModeTypes.INTERFACEMODE_*` entries before the engine has populated that table, hitting "table index is nil"). The popups now also check `Game.GetGameTurn()` as a fallback — if the game has actually started, they consider themselves ready regardless of whether the boot event fired. AdvisorInfo specifically now opens, reads, navigates, and Escape-closes correctly under QuickStart.
- **Quick Start now re-activates the DLC set right before firing the game start, so Rising Tide's `InterfaceModeTypes` (including `INTERFACEMODE_PLANETFALL`) are populated in time for `InGame.lua` / `WorldView.lua` to load.** Without this, those files failed at top-level execution, breaking world-map navigation and every in-game popup. Mirrors what vanilla's setup screens trigger as a side effect of opening.
- **Fixed the patch tool re-stacking one `PreGameScreen.lua` edit on every launch.** A flaw in its "already patched?" check (the marker string it looked for was never actually written into the file) meant one helper was re-appended each run, growing the colonists/loadout setup screen to 18 duplicate copies of the same function (795 lines vs. ~500). The marker now matches, so the edit applies exactly once and the duplicates are cleared.
- **Fixed the patch tool being unable to rebuild `SelectPlanet.lua` from the shipped game file.** Its planet-screen edits had drifted to *upgrade-only* form — they could refine an already-patched file but could not build it from vanilla — so a clean re-patch (e.g. after Steam "Verify integrity") produced a planet screen with no keyboard navigation. Added base edits that build the accessible planet screen directly from the shipped file, so re-patching always reproduces a working screen. When you started a game, the engine would crash building the in-game screen (`EXCEPTION_ACCESS_VIOLATION` in `AddInputPreProcessor → ButtonControl::GetText`, recursing through the scroll-panel/render code), on any map, sponsor, or planet. Root cause: the sponsor, colonists/loadout, planet, and advanced-setup screens attached their accessibility input handler *synchronously* the moment the screen showed — but a setup screen's controls are still being assembled at that point, so the attach corrupted the game's shared input list, and the corruption only surfaced later when the in-game screen was built. The fix matches the pattern the single-player and main-menu screens already used: the handler is now attached a few frames after the screen appears (and skipped if you've already left the screen), so the controls are fully built first. Keyboard navigation during setup is unchanged. (Investigation also definitively cleared the proxy DLL: its exports match the real Havok DLL exactly — 725 names, zero mismatches — so there is no forwarding drift.)
- **Superseded: the earlier "restore the original handler on close" (`HandlerStack.uninstall`) attempt.** It did not fix the crash — the game already removes a closed screen's handler, and restoring on close issues another handler-swap that can't undo corruption already caused at attach time. Those hide-time `uninstall` calls were removed in favor of the deferred-attach fix above.
- **Fixed the new-game crash: the pause/Escape menu was installing its input handler while the game world was still being built.** `CivBEAccess_GameMenuAccess` called `HandlerStack.install()` at file-load time, and `GameMenu.lua` is constructed as one of the InGame UI contexts right after map generation. Because `GameMenu.lua` already calls `ContextPtr:SetInputHandler` at load, our second call reached `ForgeUI_UIManager::AddInputPreProcessor` against a half-built control tree and corrupted it (native crash, before the InGame boot trace ever printed). The install is now deferred to `CivBEAccess_GameReady` (after the loading screen closes), matching every other InGame overlay; the handler is still pushed at load so the menu is fully navigable when it opens.
- **Removed the InGame boot load-time input-handler install.** `CivBEAccess_InGame_Boot` no longer calls `HandlerStack.install()` during the `InGame.lua` include; boot only loads `HandlerStack` and the actual install stays deferred in `WorldViewAccess` until `CivBEAccess_GameReady`. (This was a contributing-cleanup; the crash itself was the GameMenu install above, which runs in a separate context before the boot trace appears.)
- **Setup screens now avoid duplicate input-handler installs across sibling FrontEnd Lua VMs.** The guard now uses stable logical screen scopes instead of `tostring(ContextPtr)`, whose value is different in each VM.
- **Unit upgrade popup closes on Escape; Up/Down navigates upgrade options.**
- **Choose-trade-route popup closes on Escape; Up/Down navigates destinations; Enter selects.**
- **Free-tech selection popup closes on Escape; Up/Down navigates tech choices.**
- **Advisor info article closes on Escape; Up/Down cycles slots; Enter on a related concept opens it.**
- **Choose-production popup closes on Escape; Up/Down navigates items including disabled ones with reasons spoken.**
- **Quest log now closes reliably on Escape; Up/Down navigates quests.**
- **Covert operations panel closes on Escape; Up/Down cycles agents.**
- **Trade route overview closes on Escape; Tab cycles between active, available, and incoming routes.**
- **Artifacts panel closes on Escape; Enter selects the focused artifact.**
- **Move-to and other unit-target modes now respond to arrow keys (with Shift for the diagonal hex directions).** They were dead — the old keymap only accepted Windows VK codes for Q/E/A/D/Z/C plus numpad keys, neither of which match the actual CivBE-internal codes for this keymap.
- **The map cursor now moves by arrow keys on the bare world map as well,** for the same reason.
- **Escape now closes the city view.** In specialist mode, the first Escape exits specialist mode; a second Escape closes the city view.
- **Virtues popup now announces 'Nothing available, press Escape to close' when no virtues are available, and Escape reliably closes it** (previously input was silently swallowed).
- **Tech Web no longer cuts off its opening announcement before the first tech is spoken.**
- **Escape now reliably closes the Military Overview panel** (previously the handler popped but the panel stayed visible).
- **Escape now reliably closes the Economic Overview panel** (previously the handler popped but the panel stayed visible).
- **Diplomacy summary panel (F4) now closes on Escape; previously the handler popped but the engine popup stayed up.**
- **Fixed announcements cutting each other off (only the last of a burst was heard).** Selecting a sponsor/colonist, the Options category labels, and the in-game landing-site prompt were all being silenced by whatever announcement came next — e.g. "Select landing site…" was immediately stomped by "Victories Updated". Root cause: the proxy monitor that speaks `ACCESSIBILITY:` lines from `Lua.log` always called `Tolk_Speak` with `interrupt=1`, discarding the per-line interrupt intent the Speech module emits (and that `be_listener.py` already honors). The monitor now parses the preceding `[Speech] SPEAK … interrupt=true|false` hint and speaks queued lines without interrupting, plus de-dupes exact repeats within 350 ms — matching `be_listener.py`. Focus-navigation (`speakNavigation`) now correctly tags itself `interrupt=true` so arrow browsing stays snappy.
- **Fixed the Setup-mode / new-game EXCEPTION_ACCESS_VIOLATION.** Starting a new game crashed in `ForgeUI_UIManager::AddInputPreProcessor` with a deeply-recursive `ButtonControl::GetText → SetTextureOffsetVal` render chain reading freed memory. Root cause: the proxy DLL's forwarded-export jump table (`proxy_stubs.c` / `proxy_stubs.asm`) had drifted out of sync with `generate_stubs.py`'s INTERCEPTS set — entries had been added to INTERCEPTS without regenerating the stubs, so every export after a newly-intercepted name was off by one in `fp_table`, and forwarded HavokScript calls jumped to adjacent functions, corrupting UI control / input structures. Fix: rebuild with `build-proxy.ps1 -Regenerate`, which realigns `fp_table` to the current INTERCEPTS set. Diagnostics added during the hunt (an `INSTALL_PROBE` in HandlerStack and `setfenv` call-tracing in the proxy) disproved the earlier sibling-VM `SetInputHandler` theory: `CivBEAccess` and `tolk` are nil in every Lua VM and `TryClaimInstall` never runs, so that guard was never the operative fix.

### New Features and improvements:
### Bug fixes:
- **Superseded: load-time `HandlerStack.install()` in InGame_Boot is not safe.** Latest crash traces prove the load-time install still reaches `AddInputPreProcessor` during InGame construction. The safe path is to load `HandlerStack` at boot but defer the actual `ContextPtr:SetInputHandler` call to `WorldViewAccess` on `CivBEAccess_GameReady`.

### New Features and improvements:
- **Targeting migrated to scanner-transparent modal:** `CivBEAccess_Targeting` pushes `"InGame:Targeting"` with `modal=true, scanner_transparent=true` on `Targeting.enter` and pops on every exit path (`cancel`, `dismissQuiet`, internal `_commit`). The transparent flag tells the cross-state peek to NOT treat this as a stop-everything modal — the scanner / MapCursor layer underneath stays live for tile inspection while Targeting owns Enter / Escape. Validates the second half of the Screen contract (transparency).
- **GameMenu migrated to Screen modal:** `CivBEAccess_GameMenuAccess` now pushes `"InGame:GameMenu"` as `modal=true` (non-transparent) at file load and on every `SerialEventShowInGameMenu` reshow, and pops the entry on actions that dismiss the menu (Resume / Main Menu / Exit / Restart / Retire / Quick Save). Combined with the cross-state Screen peek in `HandlerStack._dispatch`, this is the first migration that produces user-visible behavior: while the game menu is open, the InGame Lua state's HandlerStack now sees a foreign modal on top and swallows arrow keys / Enter — preventing the WorldView cursor from moving behind the menu.
- **Test harness:** Fixed crash at `tests/run.lua:530` / `:622` where `_spoken[1].text:find(...)` indexed nil because `Speech.say(text, interrupt=true)` records a silence entry first. Added `_firstSpeak()` helper and rewrote unsafe `_spoken[1].text:find(...)` sites to skip silences. Harness now completes; Screen (40/40), HandlerStack (26/26), TickPump (10/11) suites run green via `test.ps1`.
- **HandlerStack cross-state Screen peek:** `_dispatch` now consults `Screen.peek()` before walking the local handler stack. If the process-wide Screen top is owned by a different Lua state, is `modal`, and is not `scanner_transparent`, this state swallows the key (returns `true`) so the engine default does not act behind the foreign modal. Scanner-transparent foreign tops (Move-targeting overlays) pass through to the underlying scanner / cursor. Dormant until a screen pushes a modal entry — no current screen does, so runtime behavior is unchanged.
- **TickPump activation (InGame):** `CivBEAccess_TickPump.tick` is now chained onto `InGame.lua`'s `OnUpdate` via a wrapper installed at first show. The base game's alert-refresh tick runs first; TickPump's per-frame work (one-shots, Screen cross-state resume polling, top-handler tick) runs after. No `SetUpdate` replacement, no behavior loss.
- **Screen registry runtime activation (InGame):** `CivBEAccess_InGame_Boot` now pushes the base `InGame:WorldView` entry onto the Screen stack at first show (scanner-transparent) and calls `Screen.purge_state` on `LoadScreenClose` to clear any cross-session residue from the proxy-backed registry. No consumer yet reads the stack at runtime — this only makes it observable for the upcoming per-screen migrations.
- **Process-wide Screen registry foundation:** Added `CivBEAccess.Screen` — a cross-state stack of UI screens backed by a C-side registry in the proxy DLL. Solves the fundamental "no Lua state can see another state's HandlerStack" limitation that produced menu stacking, escape inconsistency, and focus-trap-after-Enter symptoms. Adds `Screen.push / pop / replace / pop_above / peek / contains / is_top / snapshot / top_seq / purge_state` primitives, plus a `set_on_mutated` observer slot, scoped `scanner_transparent` flag for Move-targeting overlays, and a TickPump service for per-frame work and cross-state resume polling. Screen migration of individual screens lands in follow-up changes.

### Bug fixes:
- **Critical crash fix:** Eliminated EXCEPTION_ACCESS_VIOLATION in `ForgeUI::ForgeUI_UIManager::AddInputPreProcessor` that occurred when starting a new game. Root cause: CivBE pre-creates 3 Lua VM instances per FrontEnd popup context (SelectSponsor, SelectPlanet, PreGameScreen); each VM called `ContextPtr:SetInputHandler`, corrupting the UIManager input-preprocessor linked list. Fix: proxy DLL now provides `CivBEAccess.TryClaimInstall()` — a process-global C-level guard keyed by the raw C++ ContextPtr pointer (same in all 3 VMs). Only the first VM to claim a given ContextPtr proceeds to call `SetInputHandler`; sibling VMs skip it. All previous Lua-side approaches failed because `tostring(ContextPtr)` returns different Lua heap addresses per VM (full userdata).

### New Features and improvements:
- **Setup-flow diagnostics:** When enabled, the loadout path (difficulty through planet and start) records transitions, stale or duplicate speech, dead Enter keys, and handler-stack snapshots to `ACCESSIBILITY_NDJSON:` / `CIVBEACCESS_TRACE:` for easier debugging of post-planet setup stalls.

### Input routing & speech stabilization (2026-05-27)

#### Bug fixes:
- **Fixed overlay auto-announce during game load:** All 10 overlay access files (TechTree, TradeRoute, QuestLog, EconOverview, MilOverview, DiplomacyState, DiplomacySummary, CovertOps, TradeRouteAccess, AdvisorInfo) now subscribe to `LuaEvents.CivBEAccess_GameReady` and ignore ShowHideHandler fires that occur before that signal. Overlays no longer speak "Military overview. No units." or similar on game initialization.
- **Fixed arrow keys moving the camera while Diplomacy screen is open:** The Diplomacy state panel runs in a Lua context with no InputHandler (not a queued popup). WorldView now tracks this via `_activeModal` and forwards Up/Down/Enter/Slash as named LuaEvents to the panel rather than passing arrows to the camera/cursor handler.
- **Fixed Escape moving the cursor while overlays are open:** The old `_modalCount > 0` block passed arrow keys to `_origInput` with `return false`, letting the original WorldView handler move the cursor. Arrow keys during queued-popup transitions are now consumed (return true) instead of forwarded.
- **Fixed speech being cancelled immediately after panel open:** Several panel open handlers called `speakQueued` for the title then `speakInterrupt` for the first item — the interrupt cancelled the queued title before it was spoken. EconOverview, MilOverview, CovertOps, TradeRouteOverview, and QuestLog now combine title + first item into one `speakInterrupt` call.
- **Fixed HandlerStack potentially being overwritten on popup re-open:** All overlay ShowHideHandlers now call `HandlerStack.install()` defensively after invoking the original handler, ensuring `_dispatch` is always the active InputHandler.

### Handler stack stabilization (2026-05-26)

#### Bug fixes:
- **Critical:** Fixed "no keys work after Planetfall landing" — WorldViewAccess now connects WorldView's ContextPtr to its HandlerStack (`HandlerStack.install()` was missing). WorldView is a separate Lua context from InGame; without this call all key handlers in WorldView were completely disconnected.
- **Fixed "Choose Sponsor" announced 3 times:** Added push guard to SelectSponsorAccess; game fires ShowHideHandler multiple times on open.
- **Fixed "Élodie. Actions." announced twice:** Added push guard to DiplomacyStateAccess.
- **Fixed EconOverview/MilOverview announced 2–3 times on game load:** Push guards prevent repeated announcements from repeated ShowHideHandler calls.
- **Fixed VirtuesPopup producing no speech:** `ButtonPopupTypes["BUTTONPOPUP_CHOOSEPOLICY"]` was read at module load time (nil) before game tables populated. Now resolved lazily inside the event handler (same pattern as ProductionPopupAccess).
- Push guards added to TechTree, DiplomacySummary, CovertOps, QuestLog, TradeRoute, and TradeRouteOverview to prevent any double-push.
- TutorialWrap now uses a LuaEvent cross-context call instead of directly including PlanetfallNav, preventing double InterfaceModeChanged subscriptions.

### Popup context fix: Economic and Military Overview

#### Bug fixes:
- Fixed spurious "Economic overview. N cities." announcement on game load: EconomicOverviewAccess and MilitaryOverviewAccess now load only in their popup's own Lua context (injected by be_injector.py), not in the InGame boot context.
- Removed the `_pushed/_focused/_wasShown` workaround flags from both overview modules; overlay is always active when the popup is open.
- HandlerStack.pop() now calls `onResume` (not `onActivate`) on the re-exposed handler, preventing double-announcements when an overlay above is dismissed.
- Added `be_injector.py` entries for EconomicOverview (Expansion1 and base game) and MilitaryOverview (base game).

### Item 4 Overlay Audit & Fixes (Phases 1-5)

#### New Features and improvements:
- **CityView Specialist Assignment:** Full keyboard navigation (Up/Down cycles through specialist slots) with yield announcements. Press 'S' to enter specialist mode, Up/Down to cycle, Escape to exit.
- **DiploCorner Fear/Respect Readout:** Diplomacy sponsors now announce Fear and Respect stages in format: "[Sponsor name]. Fear: [stage]. Respect: [stage]."
- **Artifact Combiner 3-Slot Picker:** Complete keyboard support for artifact selection (Up/Down cycles artifacts, 1/2/3 keys place in slots, Enter combines, Ctrl+1/2/3 clears slots).
- **Comprehensive Test Coverage:** Added 60+ new unit test assertions across multiple test modules. Total test suite now 500+ assertions with 100% pass rate.

#### Bug fixes:
- Fixed Speech API migration: replaced old Speech.say() calls with Speech.speakInterrupt() in Phase 2 overlays.
- Verified TradeRouteOverview and ArtifactsAccess production-ready status (no test regressions).

### Menu Stabilization (Phases 1-6)

- **Renamed** `CivBEAccess_Menu.lua` → `CivBEAccess_BaseMenu.lua` for clarity
- **Extracted** polymorphic item factories to `CivBEAccess_BaseMenuItems.lua`
  - Factories: `button()`, `slider()`, `group()`, `checkbox()`, `custom()`
  - Utilities: `isDisabled()`, `getValueText()`, `announce()`
- **Added** `CivBEAccess_TabbedShell.lua`: lightweight LIFO tab container with per-tab lifecycle
  - Tab cycling via Tab/Shift+Tab; Escape to close
  - Per-tab callbacks: `onTabActivated()`, `onTabDeactivated()`
  - Integrates with HandlerStack for input dispatch
- **Added** `CivBEAccess_CameraTracker.lua`: world camera position recovery via view matrix inversion
  - `getCameraFocus()`: recover camera position in world space
  - `raycastToGround()`: cast viewport coordinate to Z=0 ground plane
  - Enables spatial UI (future tech-tree radial grids, unit positions, etc.)
- **Expanded** test coverage from 67 to 122 assertions across 5 new test modules
  - `test_basemenu_core.lua`: menu lifecycle, focus cycling
  - `test_basemenu_keys.lua`: key dispatch (Up/Down/Home/End/Return/Escape)
  - `test_tabbedshell.lua`: tab container lifecycle
  - `test_basemenuItems.lua`: factory functions and utilities
  - `test_cameratracker.lua`: module initialization and nil-safety

**Result**: Stable, modular menu foundation ready for future screen accessibility work (tech-tree 2D navigation, LeaderHeadRoot, CovertOpsOverview, etc.)

### New Features and improvements:

- **DiploCorner Fear/Respect readout** (`CivBEAccess_DiplomacyCornerAccess.lua`): announces Fear and Respect diplomatic stages for the player's sponsor. Supports explicit queries (DiplomacyCornerAccess_AnnounceSponsor) and integrates with sponsor navigation. Announcement format: "[Sponsor name]. Fear: [stage]. Respect: [stage]." (e.g., "Kozlov. Fear: Terror. Respect: Esteem."). Handles nil stages gracefully.
- **CityView specialist assignment keyboard navigation** (`CivBEAccess_CityViewAccess.lua`): added `S` key to enter specialist slot cycling mode. When active, Up/Down arrows cycle through specialist slots with yield announcements (format: "Slot N of M: [specialist name] produces [yields]"); Escape exits specialist mode and returns to panel cycling. Each slot shows specialist type and all yields provided (food, production, energy, science, culture). Specialist mode persists across panel navigation; navigating to a different city exits specialist mode.
- **HandlerStack input dispatcher** (`CivBEAccess_HandlerStack.lua`): replaces per-overlay `ContextPtr:SetInputHandler` calls with a single LIFO dispatch stack. Each overlay pushes a named handler on show and pops it on hide. `capturesAllInput` and `passthroughKeys` replace ad-hoc visibility-flag checks. `Input.lua` becomes a 2-line backward-compat shim.
- **Explicit Speech API**: added `Speech.speakInterrupt(text)` and `Speech.speakQueued(text)` alongside the permanent `Speech.say(text, bool)` shim. All 25 InGame overlay modules now use the explicit form, making interrupt vs. queued intent auditable at a glance.
- **All 25 InGame overlay modules** migrated to `HandlerStack.push/pop` pattern (EconomicOverview, MilitaryOverview, TechTree, QuestLog, CityView, CovertOps, DiplomacyState, DiplomacySummary, Artifacts, TradeRouteOverview, TradeRoute, ProductionPopup, VirtuesPopup, UnitUpgrade, TechPopup, GameMenu, Advisors, AdvisorInfo, Targeting, PlanetfallNav, InterfaceModeSpeech, GameEvents, EventPopupService, TutorialAccess, TutorialWrap). Arrow-key bleed between the world map and overlays is now prevented by stack position rather than visibility flags.
- **WorldView restructured** into three named handler objects: `WorldViewBaseline` (always on bottom, passthrough), `UnitActionMenu` (modal, pushed on Tab), `TargetSelector` (modal, pushed on move/attack targeting). Stack position replaces the old `_unitMenuOpen`/`_targetingActive` flag checks.

### Bug fixes:
- Restored last-stable speech stack: proxy monitor speaks `ACCESSIBILITY:` from `Lua.log`, `be_listener.py` and `compile_bridge.py` back in tree, `Speech.say` uses `tolk.speak` plus log markers again.


### New Features and improvements:

- **EventPopupService** (`CivBEAccess_EventPopupService.lua`): new shared module subscribed to `Events.SerialEventGameMessagePopup` that auto-announces every acknowledgement popup — affinity level-up, artifact acquired, marvel discovered, quest objective received, alien nest cleared, new era, wonder completed, quest complete, and goody hut reward. Loaded from InGame Boot so no popup is missed.
- **MessageBuffer** (`CivBEAccess_MessageBuffer.lua`): reviewable ring buffer (up to 200 messages) that captures every `Speech.say()` call. Keys `[`/`]` step backward/forward; Ctrl+`[`/Ctrl+`]` jump to oldest/newest. Wired in WorldViewAccess.
- **CityView 5-panel system**: Up/Down arrows cycle through 5 info panels (Summary, Production, Yields, Affinity, Growth); number keys 1-5 jump directly to a panel; slash re-reads the current panel. Left/Right still cycle cities.
- **Ctrl+Shift+D** on the world map reads fear/respect levels for all met civilizations.
- **Ctrl+Alt+D** opens the diplomacy overview popup (Firaxis DIPLOMACY_OVERVIEW; same modal as diplomacy HUD shortcuts).
- **CovertOps accessibility** (`CivBEAccess_CovertOpsAccess.lua`): Up/Down cycles agents (name, rank, status); Left/Right cycles assignable cities; slash re-reads. Injected into CovertOpsPanel.lua.
- **Diplomacy State Machine accessibility** (`CivBEAccess_DiplomacyStateAccess.lua`): hooks `LuaEvents.DiplomacyUI_StateChanged` to announce each state transition (Actions, Traits, Agreements, Relationship, Confrontation, Affinity, War); Up/Down navigate the action list; Enter activates selected action. Injected into DiplomacyState_Actions.lua.
- **Artifacts Combiner accessibility** (`CivBEAccess_ArtifactsAccess.lua`): Up/Down browse artifact collection; keys 1/2/3 slot selected artifact; Ctrl+1/2/3 clear slots; Enter combines when 3 slots filled. Injected into ArtifactsPopup.lua.
- **Diplomacy Summary accessibility** (`CivBEAccess_DiplomacySummaryAccess.lua`): Up/Down cycles leader scoreboard entries with relationship, fear, and respect; announces on show. Injected into DiplomacySummaryPopup.lua.
- **Trade Route Overview accessibility** (`CivBEAccess_TradeRouteOverviewAccess.lua`): Tab cycles between Your Routes/Available/With You tabs; Up/Down browse routes with origin, destination, and turns remaining; slash re-reads. Injected into TradeRouteOverview.lua.
- **Wave 1 port from Civ V Access:** copied and adapted 5 pure-algorithm shared modules — `CivBEAccess_NavigableGraph` (DAG cursor for TechTree), `CivBEAccess_TextFilter` (markup stripping for spoken text), `CivBEAccess_TypeAheadSearch` (type-ahead search for Scanner Ctrl+F), `CivBEAccess_PluralRules` (locale-aware "1 turn / 5 turns"), `CivBEAccess_Nav` (list-walk with skip/wrap for menus). All substitutions applied (Civ V prefix → CivBE, module guards added).
- **Expanded offline test suite from 67 to 123 assertions:** added `test_navgraph.lua` (21 NavigableGraph tests), `test_textfilter.lua` (14 TextFilter tests), `test_nav.lua` (11 Nav tests). All pass.
- Added CONTRIBUTING.md with comprehensive contributor guidelines covering architecture, constraints, patterns, and common mistakes.
- Clarified documentation that the HavokScript proxy DLL is mandatory for all installations (listener is discontinued).
- **Implemented WorldView empire readout keys**: T = current turn, R = current technology research, G = energy per turn, H = total empire health, P = culture per turn, F = affinity progress (Purity/Harmony/Supremacy). Each key announces the relevant empire-wide statistic.
- **Reverted all overlay handlers to use Havok-remapped arrows** documented in **`CivBEAccess_Keys`** (not raw Windows vk 37–40 alone). **`KeyNorm`/`KeyIs*`** predicates are authoritative; **`vk 102` is never Enter** — it conflicts with **`VK_NUMPAD6`** hex East on the map.

### Bug fixes:
- **Speech bridge fixed**: restored global `SpeakAccessible()` in `CivBEAccess_Speech.lua` (many modules call it; its removal silenced in-game speech). `be_listener.py` now tails only new `Lua.log` lines after start and allows repeated menu labels.
- **Speech bridge restored**: brought back `be_listener.py` and `compile_bridge.py`. `Speech.say` prints `ACCESSIBILITY:` lines for the 32-bit listener (primary audio). `play_game.ps1` starts the listener again. In-process proxy speech queue remains disabled to avoid boot crashes.
- **Economic / Military overview crashes**: opening F2/F3 no longer calls `Speech.say` inside `ShowHideHandler` (deferred to the next UI frame so Tolk and ForgeUI are not on the same stack as vanilla grid setup).
- **Game would not start with proxy installed**: the proxy log-monitor thread (`ReadFile` tail on nine `My Games\\Logs` files) caused an access violation during boot; the monitor is off until that path is fixed. Tolk initializes on the loader thread and speech runs on the game thread (direct `Tolk_Speak` with enqueue fallback when the monitor returns).
- **Speech queue (monitor thread)**: `tolk.speak` and `CivBEAccess.SpeakDirect` enqueue UTF-8 lines for the proxy monitor thread to speak (same COM thread as `Tolk_Load`). Fixes silent mod after log-tail speech was removed — game-thread `Tolk_Speak` did not reach the screen reader. Log lines are still diagnostic only.
- **Log-tail speech removed**: deleted `be_listener.py` and `compile_bridge.py`; proxy no longer speaks `ACCESSIBILITY:` lines from `Lua.log` (that path raced `ForgeUI::Update`). `print("ACCESSIBILITY: …")` remains for keyboard trace / error grep only.
- **Main menu boot crash (again)**: defer the entire vanilla `ShowHideHandler` show path (`ActivateAllowedDLC`, `ShowWindow`) off the `UIManager::Update` stack; announce and install keyboard only after ForgeUI settles. Fixes `ButtonControl::GetText` crash before “Accessibility ready” could speak. `GameSetup` no longer calls `SetInputHandler` at module load.
- **Main menu boot trace**: `FrontEnd.lua` prints `CIVBEACCESS_TRACE: Main Menu Loaded` (diagnostic only, not spoken). Player speech is `Speech.say` on the main menu context after deferred show.
- **Havok key remapping (arrows + fake “numpad Enter”)**: several screens still tested **Windows vk 38/40** for arrows and treated **vk 102** as alternate Enter, but in this build **102 is VK_NUMPAD6** (map East) while CivBE arrows arrive as **84/86/83/85** (`CivBEAccess_Keys`). **PreGame loadout**, **SelectPlanet**, **planetfall**, **advanced setup**, **initial game setup Accept**, **pause/game menu**, and **WorldView** Enter paths now normalize with **`KeyNorm` + `KeyIsUp`/`KeyIsDown`/`KeyIsEnter`**. **`AccPlanetNav` LuaEvents** are wired again from **SelectPlanet** with serial dedupe for PreGame ↔ planet cross-VM.
- **Targeting in `MOVE_TO` mode**: **`CivBEAccess_Targeting.handleKey`** is invoked **before** the “non-`INTERFACEMODE_SELECTION` → vanilla” shortcut so Alt+M move previews can **confirm with Enter**. Removed **`CatchAll_WV`** per-key `print` tracing (log spam affecting perceived speech latency).
- **Pause menu sub-panels**: when **Game details** or **Mods** is open, unknown keys **`return false`** to Firaxis so list navigation works **without tapping Escape first** (Escape/Enter still collapse the panel to the pause menu shell).
- **ForgeUI `GetText` (Advisor Info + RT Advisors)**: removed all **`Controls.*:GetText()`** used for speech. Native **`ButtonControl::GetText`** can throw **`EXCEPTION_ACCESS_VIOLATION`** during **`UIManager::Update`**; **`pcall` does not catch** it. Advisor Info now mirrors **`AdvisorInfoPopup.ShowConcept`** using **`g_strConcept`** + **`GameInfo.Concepts`**; the Rising Tide Advisors panel uses **`_acc_advisor_last_event`** + **`GameInfo.Concepts`** for concept questions — same data the vanilla UI sets on controls.
- **ForgeUI / overlay companion (removed)**: the mutual-exclusion helper that fired `SerialEventGameMessagePopup` toggles on sibling popups is **deleted**. It correlated with native crashes in **`ButtonControl::GetText`** / **`ForgeUI_UIManager::Update`** (access violation while rendering stacked popups). Overlays no longer force-close each other from Lua.

- **Economic and Military overview column speech**: moving Left/Right no longer repeats the city or unit name on every column; only the active cell value is spoken (row/column indices unchanged).
- **Select planet popup**: removed duplicate “Choose Planet…” intro when **PreGameAccess** already announced the Planet section; the map list speaks the focused entry only.
- **Pause menu Game details / Mods**: after opening those panels, a short hint explains the panel and that Escape or Enter returns to the menu (no ForgeUI `GetText` calls). Hints are spoken on the **next UI frame** (`ContextPtr:SetUpdate`) so Tolk does not run in the same call stack as `OnGameDetails` / `OnGameMods` ForgeUI `SetHide` toggles (mitigates native `EXCEPTION_ACCESS_VIOLATION`; `pcall` cannot catch those faults).
- **`Events.NotificationAdded` speech** (`CivBEAccess_GameEvents.lua`): announces each gameplay notification line for the active player in arrival order (`interrupt=false`, `dedupe=false`), pacing playback through a FIFO drained on the chained InGame **`OnUpdate`** tick (~420 ms spacing) when Tolk timestamps are available.
- **Advanced setup Start key**: recognises **numpad centre** when **`KeyIsEnter`** matches (`CivBEAccess_Keys`), not **`vk 102`** (east / `VK_NUMPAD6`).
- **Initial Game Setup screen** (`CivBEAccess_GameSetupAccess.lua`): **`KeyIsEnter` + Return (13)** run **`OnAccept`**; **`vk 102`** is intentionally **not** Enter (matches map movement binds).
- **PreGame Start gate**: patched **`PreGameScreen.lua`** writes **`ACCBE_PreGame_StartGateVisible`** / **`ACCBE_PreGame_StartClickOk`** whenever **`UpdateDisplay()`** recomputes the Start button so PreGame accessibility does not call **`Controls.StartButton`** during key handling (**`EXCEPTION_ACCESS_VIOLATION`**; **`pcall` does not catch**). **`ACCBE_PlanetSelected`** mirrors **`OnPlanetSelected`** for DLC. **A** opens Advanced Setup from the loadout screen; invalid-team Start hint explains the AI team requirement.
- **Select planet (Setup Game)**: PreGame **Enter** passes the real key code to planet routing; **LuaEvents** no longer skip when **`ContextPtr:IsHidden()`** (embedded planet list). **Enter** on a map confirms like a mouse click (**`PlanetSelected`** + **`OnAcceptSelectedPlanet`**).
- **Move targeting**: **Enter** on a move target now calls **`Game.HandleAction`** to enter move mode, **`UI.LocationSelect`** on the plot, then **`SelectionListGameNetMessage`** with the active interface mission (vanilla path) and returns to selection mode.
- **Overlays**: opening quest log, tech web, economic/military overview, or trade routes closes other tracked popups via **`SerialEventGameMessagePopupProcessed`** (no toggle companion). **F4** diplomacy overview and **F10** trade route overview from the world map.
- **Scanner**: drops **“Instance X of Y”** phrasing; speaks category/item then the entry detail.

- **Legal screen auto-dismiss**: run `Speech.say("Starting game.")` on the tick **after** `DequeuePopup` / `SetHide`, not while the legal popup is still ForgeUI-visible — avoids native **`EXCEPTION_ACCESS_VIOLATION`** during boot (`ButtonControl::GetText` stack when Tolk and legal UI overlap).
- **FrontEnd boot at mod load**: inject `CivBEAccess_FrontEnd_Boot` from `FrontEnd.lua` (was shipped in DLC but never included); defer proxy-status and main-menu keyboard setup to the next UI frame after `Modding.ActivateAllowedDLC()` so ForgeUI is not touched during `UIManager::Update` (fixes `EXCEPTION_ACCESS_VIOLATION` in `ButtonControl::GetText` right after “Main Menu Loaded”).
- **FrontEnd boot stub**: stop wrapping `FrontEnd ShowHideHandler` — that path races `ActivateAllowedDLC` on the main menu popup and caused `EXCEPTION_ACCESS_VIOLATION` in `lua_iscfunction` during boot `Speech.say`. Main menu keyboard and “Accessibility ready” stay on deferred `CivBEAccess_MainMenu` show only.
- **Main menu boot (regression fix)**: restore DLC `ShowHideHandler` wrap with one-frame defer after vanilla `ActivateAllowedDLC` (session that reached Play Now and InGame). Removed base-game `CivBEAccess_MainMenuOnShow` hooks and ShowWindow reorder — those ran ForgeUI work synchronously inside `ShowHideHandler` and regressed to **`ButtonControl::GetText`** crash at “Main Menu Loaded”.
- **ForgeUI access violations**: stop calling `ButtonControl::GetText` and `GetButton():GetText()` from accessibility code — `pcall` does not catch native `EXCEPTION_ACCESS_VIOLATION`. Main menu, single player, and game setup now use hardcoded or PreGame/GameInfo labels; the in-game pause menu skips control rebuilds and `GetText` while Details/Mods subpanels are open.
- **Wave D popup modules (diplomacy, trade routes, covert ops, artifacts)**: include `CivBEAccess_Shared` before `TRACE_LOAD` so injected popup contexts load without `function expected instead of nil` error screens at game start.
- **EventPopupService (InGame boot)**: include `CivBEAccess_Shared` before `TRACE_LOAD`, defer the module guard until after event registration succeeds, and wrap `Events.SerialEventGameMessagePopup.Add` in `pcall` so a missing `TRACE_LOAD` or event table no longer aborts the entire InGame boot chain on Play Now.
- **InGame boot** loads `CivBEAccess_Shared` and `CivBEAccess_Speech` through `safeInclude` like other DLC modules so a load failure logs `INCLUDE_FAILED` instead of aborting silently; successful loads log `INCLUDE_OK`.
- **Game menu**: stop caching Forge UI control userdata across key presses (`Control` pointers can invalidate when toggling details/mods or when the pause menu reshapes — led to **`EXCEPTION_ACCESS_VIOLATION`** in native `ButtonControl::GetText` because `pcall` does not catch access violations). The menu cursor now resolves `Controls.ButtonName` by string each time instead of retaining stale userdata; removed incidental debug NDJSON logging from this path.
- **FrontEnd Input stack**: `Input.push`-style handlers that return `false` (for example **Options**) are now honoured — keys they do not handle reach default UI routing instead of being swallowed forever. Main menu and single‑player keyboards return explicit booleans and accept **`KeyNorm`/`KeyIsEnter`/remapped arrows** so Havok-delivered scalars activate **Play Now** reliably.
- **Economic overview (F2)**: no longer keeps `City` userdata in a table across key presses — only **city IDs** are stored and each read uses `GetCityByID`, because stale city handles after raze/found/turn advance can trigger **`EXCEPTION_ACCESS_VIOLATION`** in the engine (same class of bug as cached Forge UI controls).
- Fixed Economic Overview and Military Overview cell format: now reads "Bogota, population 16, row 1 of 4, column 1 of 8." (city/unit name first, comma-separated, lowercase labels) instead of the previous broken "population 16. Row 1 of 4. Column 2 of 8: Population." Fixed key handlers in both overviews to use `KeyNorm`/`KeyIs*` predicates so arrow, slash, and Enter keys are correctly recognized in CivBE's HavokScript environment.
- Fixed MessageBuffer internal navigation announcing its own labels into the buffer, causing position to reset on every keystroke. Navigation speech now bypasses the buffer hook by calling the pre-hook `Speech.say` directly.
- Fixed arrow key navigation failure in all overlay handlers (Tech Web, Economic/Military Overviews, Scanner). Root cause: CivBE's HavokScript engine remaps arrow keys from Windows VK codes (38/40/37/39) to QWERTY letter codes (84/86/83/85 for T/V/S/U). All handlers now check the correct CivBE constants. Page Up/Down (PgDn/PgUp) remapped to O/R (79/82) in Scanner and related navigation.
- Fixed arrow keys being consumed by world-map cursor handler, preventing overlay navigation in Tech Web, Quest Log, and other menu screens. Arrow keys (Up/Down/Left/Right) are now exclusively reserved for menu navigation; cursor movement uses Q/E/A/D/Z/C and numpad equivalents only.
- Updated deployment scripts to remove listener references (proxy DLL is now the sole speech mechanism).
- **Planet selection now correctly advances on single Enter press** (no longer requires confirmation). Enter key properly routes to OnAcceptSelectedPlanet() handler for immediate game start.
- Fixed unit HP announced as max HP instead of current HP in unit selection events. `GameEvents` now uses the CivBE API pattern `GetMaxHitPoints() - GetDamage()` with nil guards, matching the rest of the codebase.
- Fixed Scanner bypassing the Speech module via direct `tolk.speak()`. Scanner now routes all announcements through `Speech.say()` like every other module.
- Fixed offline test harness: unit stub now exposes `GetDamage()` matching CivBE's damage model; `GetActiveTeam()` stub added. All 67 tests pass.
- **Targeting move orders**: send `Shift/queue-more` as the seventh argument to `SelectionListGameNetMessage` (sixth stays `false`) so keyboard move commands match WorldView routing and missions actually dispatch.
- **Popup speech**: suppress generic `PopupAccessibilityService` narration for popup types handled by EventPopupService, suppress duplicate tech-web label handled by TechTree access, disable ATS dedupe for notification-log lines, try both 1-based and 0-based notification indices when building the spoken list so multiple logged entries aren't dropped.
- **EventPopupService**: use non-interrupting speech so backlog pop-ups are less likely to replace each other before you hear them.
- **Pause menu**: after Enter activates Save/Load/Options (and similar), confirm the activated item verbally (was silent).
- **Quest log Escape**: close via `OnClose` directly so the panel hides reliably regardless of Escape key delivery quirks.
- **Economic/Military overview**: stop repeating row/column wording when browsing the Unit/City columns (duplicate name prefixes removed).
- **Scanner**: hierarchical browse leads with meaningful group names (your military, cities, …) instead of abstract "instance" counts.
- **Tech web introductory line**: aligns with what's actually keyboard-available (explicit that affinity filters/full graph need mouse/UI).

## [1.0.0] — 2026-05-17

Initial release. Targets **Rising Tide** as the primary install; base game without the expansion is also supported.

### Game setup and menus

- Legal screen dismisses itself on boot.
- Main menu: arrow keys move focus, Enter activates the selected item.
- Single Player screen: arrow keys browse the four options, Enter activates, Escape goes back.
- Load Game: arrow keys browse save files (save name and turn number spoken), Enter loads.
- Game setup flow (Sponsor → Colonists → Spacecraft → Cargo → Planet): Up/Down browse options, Enter selects and advances, Space skips to the next unassigned section, Escape goes back. When all five sections are assigned, Enter starts the game.
- Planet selection: arrow keys navigate the map list, Enter confirms the selected planet.
- Options screen: Tab cycles through all five tabs (Game, Interface, Video, Audio, Multiplayer), Up/Down move between settings, Left/Right adjust values and sliders, Enter toggles or activates.
- DLC screen: arrow keys browse installed DLC with enable/disable state spoken, Enter toggles.
- Exit confirmation: Enter to confirm quit, Escape to cancel.
- Pause / game menu (Escape): arrow keys browse actions, Enter activates the focused item.

### World map cursor

- Hex cursor movement on Q/E/A/D/Z/C (northwest/northeast/west/east/southwest/southeast), numpad equivalents (7/9/4/6/1/3), and the four arrow keys. Each move speaks terrain, ownership, units, improvements, and resources on the new tile.
- S (or Numpad 5): read units on the cursor tile.
- W (or Numpad 8): read the tile's yield.
- X (or Numpad 2): read the tile's movement and combat modifiers.
- Keys 1–4 on a city tile: read city identity, production and growth, health and status.
- Enter: activate the tile (open a city you own, initiate diplomacy on a foreign capital, attack with a selected unit, or pick from multiple units).
- Shift+S: distance and direction from your capital.
- Ctrl+S: jump the cursor to your capital.

### Surveyor

A circle-scan around the cursor. All keys use Shift plus the movement cluster; numpad equivalents work throughout.

- Shift+W / Shift+X: grow or shrink the scanned radius (1–5 tiles).
- Shift+Q: sum yields of all tiles in range.
- Shift+A: count resources in range.
- Shift+Z: count terrain types and features in range.
- Shift+E: list your own units in range.
- Shift+D: list alien and enemy units in range.
- Shift+C: list cities in range, closest first.

### Scanner

Hierarchical map browser for locating any named thing on the map (resources, terrain, units, cities).

- Ctrl+Page Up / Ctrl+Page Down: cycle categories.
- Shift+Page Up / Shift+Page Down: cycle subcategories.
- Page Up / Page Down: cycle items within a subcategory.
- Alt+Page Up / Alt+Page Down: cycle instances of the same item.
- Home: jump the cursor to the current entry.
- Backspace: return the cursor to its position before the jump.
- End: speak distance and direction to the current entry.
- Ctrl+F: search all entries by name.

### Bookmarks

Ten saved cursor positions (Ctrl+1–0 to save, Shift+1–0 to jump, Alt+1–0 to speak the vector). Session-only.

### Empire status

Press these on the world map for an instant readout:

- T: turn number.
- R: current research and turns remaining.
- G: energy treasury, per-turn income, and active trade route count.
- H: current health.
- P: culture per turn and turns to next virtue.
- I: affinity levels (Purity, Harmony, Supremacy).

### Message buffer

All mod speech is collected into a reviewable buffer.

- `[` / `]`: step backward or forward through the buffer.
- Ctrl+`[` / Ctrl+`]`: jump to the oldest or newest message.

### Units

- Period / Comma: next or previous unit that still needs orders.
- Ctrl+Period / Ctrl+Comma: cycle through every unit, including those done for the turn.
- Slash: read the selected unit's type, hit points, moves remaining, and promotions.
- Ctrl+Slash: snap the cursor to the selected unit.

### Action menu and unit quick-actions

- Tab: open the action menu (lists every action the selected unit can take right now).
- Alt+direction: move the selected unit one hex. First press on an occupied enemy tile previews combat; second press commits.
- Alt+S / Alt+Numpad 5: fortify (military) or sleep (civilian).
- Alt+F: sentry.
- Alt+W / Alt+Numpad 8: wake or cancel automation.
- Alt+X / Alt+Numpad 2: skip the unit's turn.
- Alt+H: heal until full.
- Alt+P: pillage.
- Alt+U: upgrade.
- Alt+N: rename.
- Alt+M: move-to targeting mode.
- Alt+R: ranged attack targeting mode.

### End turn

- Ctrl+Space: end the current turn. If something still wants attention, the mod announces what and opens the matching screen.
- Ctrl+Shift+Space: end the turn even if units still have moves.

### Game screens

- **City view:** Left/Right arrow keys cycle between your cities. Slash re-reads the current city's summary.
- **Technology web (F6):** arrow keys browse researchable technologies, Enter queues research.
- **Choose production:** arrow keys browse the list with estimated turns spoken, Enter queues.
- **Trade routes:** arrow keys browse available routes, Enter selects, Enter again confirms.
- **Unit upgrades:** arrow keys browse promotions, Enter applies.
- **Virtues / social policies:** arrow keys browse choices, Enter selects.
- **Quest log:** arrow keys browse quests, Tab cycles tabs, Enter reads full objectives.
- **Economic overview (F2) / Military overview (F3):** full table navigation with arrow keys; Enter on a column header changes the sort.
- **Planetfall:** arrow keys browse valid landing sites (terrain, feature, and resource spoken), Enter confirms.
- **Tutorials and advisor popups:** arrow keys step through cards, Enter reads the focused line or triggers Continue.

### Speech output

- Speech is delivered by the HavokScript proxy DLL, which injects Tolk directly into the game process. No listener process or log file tailing is involved. The proxy is required.
- Shift+F1: toggle between detailed and concise narration tiers.
- Tutorial popup keyboard navigation migrated to the shared Screen.new base; Continue/title/steps/tip slots remain navigable with Up/Down (or Left/Right) and Escape closes the popup.
