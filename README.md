# CivBE-Access

A full keyboard and screen reader accessibility layer for **Sid Meier's Civilization: Beyond Earth** (base game and Rising Tide). Every screen — menus, world map, city view, research, production, diplomacy, and more — is navigable without a mouse, and every important game state is announced to your screen reader.

**Requires:** a SAPI-compatible screen reader (NVDA, JAWS, Windows Narrator, or any other Tolk-compatible reader). Works with or without Rising Tide; Rising Tide is tested daily.

---

## Installation

**The proxy DLL is required.** It is what provides speech. The mod does not function without it.

**One-time setup:**

1. Clone or unzip this repository into any folder.
2. Run `deploy_dlc.py proxy` from a PowerShell or Command Prompt window in that folder. This installs the HavokScript proxy DLL, which injects Tolk into the game and provides all speech.
3. Run `prep_game.ps1` to deploy the mod files and patch the base game.

**Daily play:**

```
.\play_game.ps1
```

This re-deploys any changed mod files and re-applies patches in case Steam reverted them. The proxy DLL is the only speech mechanism — no listener process is used.

> If Steam runs "Verify integrity of game files", run `prep_game.ps1` again before playing — Steam reverts patched game files.

---

## Controls

All controls listed here are built into the mod. The game's own keyboard shortcuts still work where they are not overridden.

### The cursor

The cursor is your position on the map, independent of any selected unit. Movement keys step it one hex at a time, and each move announces the new hex: terrain, ownership, units, improvements, resources, and so on.

| Keys | Action |
|------|--------|
| Q / Numpad 7 | Northwest |
| E / Numpad 9 | Northeast |
| A / Numpad 4 | West |
| D / Numpad 6 | East |
| Z / Numpad 1 | Southwest |
| C / Numpad 3 | Southeast |
| Up arrow | Northeast |
| Down arrow | Southwest |
| Left arrow | West |
| Right arrow | East |
| S / Numpad 5 | Read the units on the current tile |
| W / Numpad 8 | Read the tile's yield |
| X / Numpad 2 | Read the tile's movement and combat modifiers |
| 1 | City identity and combat stats (city tiles only) |
| 2 | City production and growth (city tiles only) |
| 3 | City health and status (city tiles only) |
| Enter | Activate the tile (open a city, attack with a selected unit, pick from multiple units) |
| Shift+S | Distance from your capital |
| Ctrl+S | Jump the cursor to your capital |

### The surveyor

The surveyor answers questions about a circle around the cursor. All keys use Shift plus a movement cluster key.

| Keys | Action |
|------|--------|
| Shift+W / Shift+X | Grow or shrink the scanned radius (1–5 tiles) |
| Shift+Q | Sum yields of all tiles in range |
| Shift+A | Count resources in range |
| Shift+Z | Count terrain types and features in range |
| Shift+E | List your own units in range |
| Shift+D | List alien and enemy units in range |
| Shift+C | List cities in range, closest first |

Numpad equivalents (Shift+7/9/4/6/1/3/8/2) work for all surveyor keys.

### The scanner

The scanner finds any named thing on the map — a resource type, a terrain feature, an alien nest. Entries are organised into categories, subcategories, items, and instances.

| Keys | Action |
|------|--------|
| Ctrl+Page Up / Ctrl+Page Down | Cycle categories |
| Shift+Page Up / Shift+Page Down | Cycle subcategories |
| Page Up / Page Down | Cycle items within a subcategory |
| Alt+Page Up / Alt+Page Down | Cycle instances of the same item |
| Home | Jump the cursor to the current entry |
| Backspace | Return the cursor to its position before the jump |
| End | Speak distance and direction to the current entry |
| Ctrl+F | Search all entries by name |

### Bookmarks

Ten saved cursor positions, numbered 1–0 (0 = slot 10). Bookmarks are session-only.

| Keys | Action |
|------|--------|
| Ctrl+1–0 | Save the cursor's current position to that slot |
| Shift+1–0 | Jump the cursor to the saved position |
| Alt+1–0 | Speak distance and direction from the cursor to the saved position |

### Empire status

Press these keys at any time on the world map to hear a snapshot of your empire.

| Key | Speaks |
|-----|--------|
| T | Turn number |
| R | Current research and turns remaining |
| G | Energy treasury, per-turn income, and active trade routes |
| H | Current health |
| P | Culture per turn and turns to next virtue |
| I | Affinity levels (Purity, Harmony, Supremacy) |

### Notifications and the message buffer

All speech from this mod is collected into a buffer you can review with bracket keys.

| Keys | Action |
|------|--------|
| `[` | Previous message in the buffer |
| `]` | Next message in the buffer |
| Ctrl+`[` | Oldest message |
| Ctrl+`]` | Newest message (returns to live) |

### Units

| Keys | Action |
|------|--------|
| Period (.) | Next unit that still needs orders |
| Comma (,) | Previous unit that still needs orders |
| Ctrl+Period / Ctrl+Comma | Cycle through every unit, including those done for the turn |
| Slash | Read the selected unit's type, hit points, moves remaining, and promotions |
| Ctrl+Slash | Snap the cursor to the selected unit |

### Action menu and quick actions

**Tab** opens the action menu — a list of every action the selected unit can take right now.

Quick action shortcuts (Alt plus a key) skip the menu:

| Keys | Action |
|------|--------|
| Alt+S / Alt+Numpad 5 | Fortify a military unit; sleep a civilian |
| Alt+F | Sentry (sleep until an enemy comes into sight) |
| Alt+W / Alt+Numpad 8 | Wake a sleeping unit, or cancel a queued move or automation |
| Alt+X / Alt+Numpad 2 | Skip the unit's turn |
| Alt+H | Heal until full |
| Alt+P | Pillage the current tile |
| Alt+U | Upgrade |
| Alt+N | Rename |
| Alt+M | Move to a target (enters targeting mode) |
| Alt+R | Ranged attack (enters targeting mode) |

### Unit movement

**Alt** plus a movement key moves the selected unit one hex in that direction. The mod announces where you ended up and how many moves remain, or why the move was refused.

If the target hex has an alien or enemy unit, the first press speaks a combat preview. The second press commits the attack.

### Ending your turn

| Keys | Action |
|------|--------|
| Ctrl+Space | End the current turn. If something still wants attention, announces what and opens the matching screen. |
| Ctrl+Shift+Space | End the turn even if you have unmoved units. |

---

## Game screens

### Main menu and setup

The legal screen dismisses itself. The main menu, Single Player screen, and all game setup steps (sponsor, colonists, spacecraft, cargo, planet) are navigable with arrow keys and Enter. The options screen and DLC list are also fully accessible.

### City view

Arrow keys cycle between your cities. Slash re-reads the current city's summary (name, population, production, yields, HP if damaged).

### Research

The technology web is navigable with arrow keys. Enter queues the focused technology. Shift+Enter adds it to the research queue.

### Production

When the choose-production popup appears, arrow keys browse the list (item name and estimated turns spoken). Enter queues the selection.

### Pause / game menu

Arrow keys browse the menu items (Return to Game, Save, Load, Options, Quit, and so on). Enter activates the focused item.

### Economic overview (F2)

Full table navigation with arrow keys. Enter on a column header cycles the sort.

### Military overview (F3)

Full table navigation with arrow keys.

### Quest log

Arrow keys browse quests. Tab cycles through the Exploration, Domestic, and Victory tabs. Enter reads the full objectives for the focused quest.

### Trade routes

Arrow keys browse available routes (route name and destination spoken). Enter selects a route; Enter again confirms.

### Unit upgrades

Arrow keys browse available promotions. Enter applies the selected upgrade.

### Virtues / social policies

Arrow keys browse virtue choices. Enter selects.

### Planetfall

When it is time to choose a landing site, arrow keys browse valid plots (terrain, feature, and resource spoken for each). Enter confirms the landing.

### Tutorials and advisor popups

Arrow keys step through tutorial cards and advisor messages. Enter reads the focused line or triggers Continue. Escape closes.

---

## Speech modes

**Shift+F1** toggles between detailed and concise narration. Detailed mode includes descriptions and tooltips; concise mode gives names only.

---

## Speech output

Speech is delivered by the **HavokScript proxy DLL**, which injects Tolk directly into the game process. All screen reader output goes through Tolk — no log file, no separate listener process, no round-trip latency. The proxy bundles Tolk and its dependencies; nothing else needs to be installed on the PC side.

---

## Troubleshooting

**No speech at all:** Make sure the proxy is installed (`deploy_dlc.py proxy`). Check `Documents\My Games\Sid Meier's Civilization Beyond Earth\CivBEAccess_debug\proxy_console.log` — it should show `[proxy] Tolk ready` near the top. If the file is empty or missing, the proxy DLL did not load; verify it was installed with `deploy_dlc.py proxy` and that the game is not currently running.

**Speech stopped after a game update:** Steam's "Verify integrity" reverts the base game patches. Run `prep_game.ps1` to reapply them before playing.

**Cursor does not move:** Make sure the world map is focused (no popup open). If a city screen, tech web, or other overlay is visible, arrow keys go to that screen instead.

**Bug reports:** Zip `Documents\My Games\Sid Meier's Civilization Beyond Earth\CivBEAccess_debug\` and `\Logs\Lua.log` and include a brief description of what happened.
