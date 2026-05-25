# CivBE-Access Hotkey Reference

Last updated: 2026-05-15. Target: Civilization: Beyond Earth — Rising Tide (Expansion1).

Mirrors `docs/civ5/hotkey-reference.md`. Engine bindings are pulled from
`assets/Gameplay/XML/Interface/CivBEControls.xml`, `CivBECommands.xml`,
`CivBEMissions.xml`, `CivBEAutomates.xml`, `CivBEBuilds.xml`, `CivBEInterfaceModes.xml`
(plus the `assets/DLC/Expansion1/Gameplay/XML/Interface/*` overrides).
CivBE-Access bindings live in `assets/DLC/CivBEAccess/UI/CivBEAccess_Input.lua`.

## 1. Engine — General (CivBEControls.xml)

Sources: Civ:BE Quick Reference manual PDF
(`http://cdn.akamai.steamstatic.com/steam/apps/65980/manuals/Civilizaton_Beyond_Earth_Extended_Manual.pdf`),
Civilization Wiki "Control bindings (CivBE)" page, and gameserrors.com hotkey list.

| Key             | Action                       |
|-----------------|------------------------------|
| F1              | Civilopedia                  |
| F2              | Economic Overview            |
| F3              | Military Overview            |
| F4              | Diplomacy Overview           |
| F5              | Virtues Screen               |
| F6              | Tech Web                     |
| F7              | Notification Log             |
| F8              | Victory Progress             |
| F9              | Quest Overview               |
| F10             | Trade Overview               |
| F11             | Quick Save                   |
| Ctrl+F11        | Quick Load                   |
| Ctrl+E          | Covert Operations Overview    |
| Ctrl+S          | Save Game                    |
| Ctrl+L          | Load Game                    |
| Esc             | In-Game Menu                 |
| Enter / Ctrl+Sp | End Turn                     |
| `.`             | Next Unit                    |
| `,`             | Previous Unit                |
| Insert          | City View                    |
| Home            | Select Capital               |
| `]`             | Next City                    |
| `[`             | Previous City                |
| Page Up         | Zoom In                      |
| Page Down       | Zoom Out                     |
| Shift+G         | Toggle Hex Grid              |
| Shift+Y         | Toggle Yield Icons           |
| Shift+R         | Toggle Resource Icons        |
| Shift+O         | Toggle Orbital View          |

> ⚠️ **Carryover note from Civ V:** Civ V used plain `G` and `Y`. CivBE shifted
> both to Shift+G / Shift+Y  to free `G/Y` for the Civilian Build cluster
> (Generator / Biowell). The `CONTROL_TOGGLE_*` entries live in
> `CivBEControls.xml`.  The Shift+O Orbital View binding is **not** in that file;
> its source location is undisclosed  per the CivFanatics "Hotkey Bindings" thread. 

## 2. Engine — Civilian Unit Builds (CivBEBuilds.xml)

| Key            | Build                                         |
|----------------|-----------------------------------------------|
| B              | Found City (Colonist)                          |
| A              | Auto-Build Improvements (Worker auto-mode)    |
| R              | Build Road                                    |
| E              | Build Magrail (tech-gated late game)          |
| Shift+Ctrl+R   | Route-to Mode                                 |
| Alt+I          | Clear Marsh / Forest                          |
| S              | Clear or Add Miasma                           |
| L              | Build Farm                                    |
| G              | Build Generator                               |
| **W**          | Build Manufactory — plain W,  NOT Shift+W      |
| O              | Build Node                                    |
| U              | Build Dome (aquatic)                          |
| Y              | Build Biowell                                 |
| Q              | Build Academy                                 |
| D              | Build Array                                   |
| I              | Improve Strategic Resource (context-sensitive |
|                |   for Titanium / Petroleum / Firaxite /       |
|                |   Xenomass / Floatstone / Geothermal etc.)    |
| P              | Repair Tile                                   |
| T              | Build Terrascape (Purity-gated)               |

## 3. Engine — Combat & Commands (CivBECommands.xml / CivBEMissions.xml)

| Key      | Action                |
|----------|-----------------------|
| Ctrl+A   | Attack                |
| B        | Ranged Attack         |
| S        | Set Up Artillery      |
| H        | Fortify Until Healed  |
| Alt+R    | Air Rebase Mode       |
| S (air)  | Air Strike Mode       |
| Alt+S    | Air Sweep             |
| I        | Intercept             |
| M        | Move                  |
| E        | Explore (auto)        |
| F        | Sleep                 |
| A        | Alert                 |
| Space    | Do Nothing            |
| Delete   | Disband Unit          |
| Backspace| Cancel Last Mission   |

## 4. CivBE-Access Custom Bindings

All bindings route through `CivBEAccess_Input` (named handler stack registered
via `ContextPtr:SetInputHandler`). Modifier state is read via
`UIManager:GetControl()` / `UIManager:GetShift()` / `UIManager:GetAlt()` —
**never** the non-existent `UI:CtrlKeyDown` API.

| Key                   | Context             | Action                                                                                            | Rationale                                                                            |
|-----------------------|---------------------|---------------------------------------------------------------------------------------------------|--------------------------------------------------------------------------------------|
| Q / E                 | WorldView           | Move soft cursor NW / NE                                                                          | hex-aware cursor (six directions on one hand)                                        |
| A / D                 | WorldView           | Move soft cursor W / E                                                                            |                                                                                      |
| Z / C                 | WorldView           | Move soft cursor SW / SE                                                                          |                                                                                      |
| Shift+Q               | WorldView           | Surveyor: announce yields (Food / Production / **Energy** / Science / Culture)                    | "Energy" replaces Civ V's Gold across all readouts                                   |
| Shift+A               | WorldView           | Surveyor: resources (Titanium / Petroleum / Firaxite / Xenomass / Floatstone)                     |                                                                                      |
| Shift+Z               | WorldView           | Surveyor: terrain + **miasma boolean**                                                            | miasma is the on/off overlay that subsumes Civ V's terrain-feature reading           |
| Shift+E               | WorldView           | Surveyor: own units on plot                                                                       |                                                                                      |
| Shift+D               | WorldView           | Surveyor: enemy units / aliens / siege worms                                                      |                                                                                      |
| Shift+C               | WorldView           | Surveyor: cities / outposts / **stations** (stations replace Civ V city-states)                   |                                                                                      |
| Shift+W / Shift+X     | WorldView           | Surveyor radius grow / shrink                                                                     | does not collide with W=Manufactory                                                  |
| Ctrl+1..9, Ctrl+0     | WorldView           | Save bookmark at cursor (slots 1–10)                                                              |                                                                                      |
| Shift+1..9, Shift+0   | WorldView           | Jump cursor to bookmark                                                                           |                                                                                      |
| Alt+1..9, Alt+0       | WorldView           | Speak distance + direction to bookmark                                                            |                                                                                      |
| Page Up / Page Down   | WorldView           | Scanner: scan nearby plots within radius                                                          |                                                                                      |
| `[` / `]`             | Any                 | Message buffer prev / next                                                                        | re-reads queued speech                                                               |
| Numpad 7/8/9/4/6/1/2/3| WorldView           | Cursor movement aliases of Q/W/E/A/D/Z/X/C                                                        | laptop ANSI fallback                                                                 |
| Ctrl+R                | InGame              | **Affinity readout** — Purity / Harmony / Supremacy levels                                        | replaces Civ V Religion Overview (Ctrl+R was Religion)                               |
| Ctrl+Shift+D          | InGame              | **Diplomacy Fear / Respect readout** for every met sponsor                                        | Rising Tide system; queries `Player:GetFearLevel / GetRespectLevel(otherPlayerID)`   |
| Ctrl+Shift+O          | InGame              | Toggle Orbital Layer announcement mode (speak satellites on plot)                                 | complements engine Shift+O                                                           |
| Ctrl+Shift+A          | InGame              | **Artifact Combiner status** — count of Old Earth / Alien / Progenitor artifacts + active preview |                                                                                      |
| Ctrl+T                | Tech Web            | Speak current node + **GridRadius tier (0–4)** + `PlayerCanResearch` gating                       | CivBE Tech Web is radial, not linear                                                 |
| Up / Down             | Popups              | Browse list entries (Virtues / UnitUpgrade / TradeRoute / Tutorial / Advisor / Production)        | replaces Civ V `SocialPolicyPopup` nav (Virtues popup is keyboard-navigable)         |
| Enter                 | Popups              | Confirm choice                                                                                    |                                                                                      |
| Escape                | Popups              | Dismiss where the game allows                                                                     |                                                                                      |

## 5. Screen Reader Conflicts

| Reader   | Reserved Key       | Resolution                                                                                  |
|----------|--------------------|---------------------------------------------------------------------------------------------|
| NVDA     | Insert (desktop)   | NVDA modifier conflicts with `Insert` = City View. Switch NVDA to laptop layout (CapsLock). |
| JAWS     | Insert + CapsLock  | Same; switch JAWS to laptop layout.                                                         |
| Narrator | CapsLock           | No conflict with CivBE engine.                                                              |

Civ V conflict list carries over verbatim — CivBE did not introduce new reserved
keys.

## 6. Unbound Engine Keys (Safe Targets)

After auditing CivBEControls.xml / CivBECommands.xml / CivBEBuilds.xml:

- Ctrl+H, Ctrl+J, Ctrl+K, Ctrl+M, Ctrl+N, Ctrl+P, Ctrl+U, Ctrl+W, Ctrl+Y
- All Alt+letter combinations **except** Alt+I (Clear Marsh), Alt+R (Air Rebase),
  Alt+S (Air Sweep)
- All Ctrl+Alt+* combinations
- F12 (no engine claim)
- Backtick / Tilde (only used by FireTuner when `EnableTuner = 1`)

> ⚠️ **New engine claim vs Civ V:** `Ctrl+E` (Covert Operations Overview) is new
> in CivBE and was free in Civ V. Relocate any Civ5-Access binding that used
> Ctrl+E.

## 7. Source Files

- `assets/Gameplay/XML/Interface/CivBEControls.xml`
- `assets/Gameplay/XML/Interface/CivBECommands.xml`
- `assets/Gameplay/XML/Interface/CivBEMissions.xml`
- `assets/Gameplay/XML/Interface/CivBEBuilds.xml`
- `assets/Gameplay/XML/Interface/CivBEAutomates.xml`
- `assets/Gameplay/XML/Interface/CivBEInterfaceModes.xml`
- `assets/DLC/Expansion1/Gameplay/XML/Interface/*` (Rising Tide overrides — same
  filenames)
- `assets/DLC/CivBEAccess/UI/CivBEAccess_Input.lua` (this mod)

## 8. Gap Analysis: Fixed vs Rework Needed

- ✅ **Confirmed working** (CHANGELOG): six-direction Q/E/A/D/Z/C cursor, full
  Shift+Q/A/Z/E/D/C surveyor, Shift+W/X radius, Ctrl/Shift/Alt 1–9/0 bookmarks,
  Page Up/Down scanner, `[`/`]` message buffer, numpad aliases, all listed popup
  keyboard nav, the `UIManager:GetControl/Shift/Alt` API migration that fixed
  the broken `UI:CtrlKeyDown` calls.
- ⚠️ **Partial**: Ctrl+R Affinity readout speaks raw level integers; affinity-
  perk descriptions not yet voiced. Ctrl+Shift+O orbital toggle does not
  enumerate satellite stack on plot.
- ❌ **Not yet implemented**: Diplomatic League / Covert Operations Overview
  keyboard nav, Floating City move-order keys.
- 🔲 **Uncharted**: Artifact Combiner 3-slot tab cycling; hybrid Unit Upgrade
  tier voiceover (ANGEL = Purity+Harmony, BATTLESUIT = Purity+Supremacy,
  EMPATH = Harmony+Supremacy) — the base UnitUpgrade popup is keyboard-navigable
  but tier-merge text not separately voiced.