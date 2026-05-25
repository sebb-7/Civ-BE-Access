# External Resources

Mirrors `docs/civ5/external-resources.md` but for CivBE Rising Tide, plus
accessibility-mod inspiration sources.

## A. CivBE Modding References

| Resource | URL | Notes |
|----------|-----|-------|
| CivFanatics CivBE Creation & Customization | `https://forums.civfanatics.com/forums/civbe-creation-customization.495/` | primary active venue 2014–2017, occasional posts through 2025 |
| BE Enhanced User Interface thread (bc1) | `https://forums.civfanatics.com/threads/be-enhanced-user-interface-early-beta.536794/` | RT-compatible UI mod; source of `LeaderHeadRoot.lua` `civBE_mode` references |
| Lua and the Tech Web | `https://forums.civfanatics.com/threads/lua-and-the-tech-web.559954/` | `PlayerCanResearch`, `Technologies.GridRadius` 0–4 gating examples |
| Updating Sponsor Mods for Rising Tide | `https://forums.civfanatics.com/threads/updating-sponsor-mods-for-rising-tide.553557/` | confirms `Expansion1\Gameplay\Lua\PersonalityTraits\` folder,  fear/respect entries in CivBEPersonalityTraits.xml  |
| **BE Lua Events thread (PRIMARY SOURCE for GameEvents)** | `https://forums.civfanatics.com/threads/be-lua-events-find-methods-of-an-instance.538820/` | whoward69 enumeration (post #5), bmaupin DLL string dump (post #7), JFD `OrbitalUnitLaunched` (post #4), Faerun `SerialEventUnitCreated` working code (post #1) |
| Whoward's Pick'N'Mix Mods (BE) | `https://forums.civfanatics.com/threads/whowards-pick-n-mix-mods-for-beyond-earth.538937/` | the closest thing to a curated CivBE mod reference |
| Covert Ops Analysis | `https://forums.civfanatics.com/threads/covert-ops-in-beyond-earth-flawed-execution-of-a-strong-system.543927/` | RT covert operations mechanics |
| Tidal Balance (RT) | `https://forums.civfanatics.com/threads/tidal-balance-rising-tide-balance-mod.556995/` | confirms `ArtifactUtilities.lua` is the artifact-combination Lua |
| Trying to figure out Covert Ops system | `https://forums.civfanatics.com/threads/trying-to-figure-out-covert-ops-system.537468/` | confirms `CovertOperationsSystem.lua` is the gameplay Lua |
| Civilization Wiki — Mods (CivBE) | `https://civilization.fandom.com/wiki/Mods_(CivBE)` | "the links in the Modding (Civ5) article are largely valid with Beyond Earth as well"  |
| Civilization Wiki — Diplomacy (RT) | `https://civilization.fandom.com/wiki/Diplomacy_(CivBE)` | Fear, Respect, Diplomatic Capital, War Score, Spoils of War  |
| Civilization Wiki — Tech Web (CivBE) | `https://civilization.fandom.com/wiki/Tech_Web_(CivBE)` | branch / leaf structure |
| Civilization Wiki — Covert Operations (CivBE) | `https://civilization.fandom.com/wiki/Covert_Operations_(CivBE)` | intrigue 0–5, building / wonder effects |
| Civilization Wiki — Control bindings (CivBE) | `https://civilization.fandom.com/wiki/Control_bindings_(CivBE)` | ⚠️ Cloudflare HTTP 403 on direct fetch May 2026; content recovered via Google snippet |
| Civilization Wiki — RT data tables | `https://civilization.fandom.com/wiki/Civilization_Wiki:Lua/Data/CivBE/RT`  | machine-extracted Rising Tide data  |
| Firaxis Civ:BE Quick Reference manual PDF | `http://cdn.akamai.steamstatic.com/steam/apps/65980/manuals/Civilizaton_Beyond_Earth_Extended_Manual.pdf` | authoritative hotkey listing |
| Modiki Civ5 Lua and UI Reference | `https://modiki.civfanatics.com/index.php/Lua_and_UI_Reference_(Civ5)` | per Ryika (`api-reference-anywhere.542079`): "the closest you get… the vast majority of it applies to BE still"  |
| LoneGazebo Community Patch DLL — LeaderHeadRoot | `https://github.com/LoneGazebo/Community-Patch-DLL/blob/master/43%20Civs%20CP/43%20Civs%20CP/EUI/LeaderHeadRoot.lua` | confirms `civBE_mode` paths inside LeaderHeadRoot.lua  |
| **Civ-BE Linux Fixes (file-path source-of-truth)** | `https://github.com/bmaupin/civ-be-linux-fixes`  | `patchcivbe.sh`  confirms `DiploCorner.lua`, `FrontEnd.lua` override pairs |

## B. Accessibility Mod Inspirations

### 1. Factorio Access

| Item | URL |
|------|-----|
| GitHub (active, Factorio-Access org) | `https://github.com/Factorio-Access/FactorioAccess` |
| GitHub (deprecated original, Crimso777) | `https://github.com/Crimso777/Factorio-Access` |
| Wiki | `https://github.com/Factorio-Access/FactorioAccess/wiki` |
| Factorio mod portal | `https://mods.factorio.com/mod/FactorioAccess` |
| Discord | `https://discord.gg/gV6TjwHZQa` |

**Patterns to borrow for CivBE:**

- **Cursor-reading model** — announce what is under the cursor when it moves.
  The CivBE analogue is the Shift+Q/A/Z/E/D/C surveyor cluster.
- **Scanner** that lists nearby entities by category. The CivBE analogue is the
  Page Up / Page Down radius scan (already implemented).
- **Three movement modes**: Telestep, Step-By-Walk, Smooth-Walking.  CivBE's hex
  grid is fixed-step, so Telestep semantics come free; consider adding a Smooth
  variant that announces only on hex-content change.
- **Vanilla Mode** toggle (`Ctrl+Alt+V`) that mutes the narrator  without
  unloading the mod. Recommend porting to CivBE-Access.
- **JAWS settings file** shipped with the mod. The Crimso777 README states:
  "If you are a jaws user, you may want to copy Factorio.jkm from the .zip into
  your JAWS settings folder, found in your user's AppData folder. An example
  file path is `C:\Users\Crimso\AppData\Roaming\Freedom Scientific\JAWS\2022\
  Settings\enu\`"  — recommend shipping `CivBE.jkm` with the same convention.
- **Hex-grid divergence**: Factorio is square 4-direction; CivBE is hex
  6-direction. The Q/E/A/D/Z/C cluster covers all 6 directions on one hand
  without requiring numpad.

### 2. Civilization VI Screen Reader Access (Craig Brett)

| Item | URL |
|------|-----|
| GitHub | `https://github.com/craigbrett17/civilization-vi-screenreader-access` |

**Architecture pattern directly applicable to CivBE:** Civ VI's database is
write-only from Lua, so the mod prints to `lua.log` with a marker prefix; a
separate watcher process tails the file and speaks each marker line via the
**AccessibleOutput NuGet package**  (`https://github.com/saqibS/accessibleOutput`).
The package is dormant ("The project has been dormant for 7 years now, but is
still actively used by other mods such as for Stardew Access, and unlike some
of its rivals, actually works on my machine")  but maintained-by-use. This is
the pattern used by legacy log-tail bridges (CivBE-Access no longer ships one).
Useful when an in-process tolk proxy can't be injected (Aspyr Mac / Linux ports).

### 3. Oxygen Not Included Accessibility

**No dedicated ONI accessibility mod was surfaced in research** (extensive
search across GitHub, Nexus, and community lists returned no result).
Recommendation: do not cite a non-existent project. The Stardew Access pattern
(referenced in the Civ VI Access README) is the closest layered-colony-builder
analogue.

### 4. Civ5-Access (parent project)

**No public GitHub repo surfaced** for "Civ5-Access" / "CivVAccess" /
"Civilization V Screen Reader Access" in research. Presumed to be an internal
maintainer codebase. **Patterns already translated** (per CHANGELOG): input
handler stack, baseline capture, surveyor, bookmarks, scanner, message buffer,
tolk proxy. **Not yet ported**: scenario list keyboard nav, IGE integration,
EUI overlay compatibility (EUI is Civ5-only).

### 5. GitUp

`https://github.com/git-up/GitUp` is **a macOS-native Git GUI**, not an
accessibility project. It is developer tooling that the maintainer may use to
manage the mod's git history. **Do not list it under accessibility
inspirations** in future regenerations.

### 6. Community List of Blind-Accessible Video Games

| Item | URL |
|------|-----|
| Current (GitHub repo, since 26 Feb 2026) | `https://github.com/Molitvan/blind-accessible-games-list/` |
| Original gist (now redirects) | `https://gist.github.com/Molitvan/50e3b5060ab9465b1da895155d5c0480` |

Per the gist itself: "As of February 26th, 2026, the list has been moved to
this GitHub repo." The gist URL remains live for historical purposes but is no
longer updated. Useful for surveying accessibility patterns across genres
(Hades II Access, Stardew Access, Minecraft Access, Hearthstone Access, Pokemon
Access, FA11y for Fortnite, Crusader Kings III with OCR).

## C. Technical Documentation

| Topic | URL / Path | Notes |
|-------|------------|-------|
| HavokScript public documentation | (none publicly available) | Treat as Lua 5.1 minus `_G` minus `module()`. |
| CivBE `Lua.log` (Windows) | `Documents\My Games\Sid Meier's Civilization Beyond Earth\Logs\Lua.log` | source: Steam Community "Playing with Mods" guide (`https://steamcommunity.com/sharedfiles/filedetails/?id=569681601`) |
| CivBE `Lua.log` (Linux, Aspyr) | `~/.local/share/aspyr-media/Sid Meier's Civilization Beyond Earth/Logs/` | same guide |
| `Database.log` | same Logs folder | the line `[NNNNNN.NNN] no such table: ContentPackage.LocalizedText` is always emitted on mod activation and is harmless (Steam guide) |
| FireTuner | `Steam\steamapps\common\Sid Meier's Civilization Beyond Earth SDK\FireTuner2\` | enable with `EnableTuner = 1` in `config.ini` |
| Debug library | `config.ini` → `EnableLuaDebugLibrary = 1` | exposes the stripped `debug.*` standard library |
| CivBE `.modinfo` schema | identical to Civ V `<Mod>` block — no separately published schema | — |
| CivBE Mods folder (workshop / manual) | `Documents\My Games\Sid Meier's Civilization Beyond Earth\MODS\` | per-mod folders |
| Mod activation cache | `Documents\My Games\Sid Meier's Civilization Beyond Earth\Cache\CivBEModsDatabase.db` | delete to force re-scan |

## D. Gap Analysis

- ✅ Confirmed sources for: hotkeys (Firaxis PDF + Wiki + gameserrors.com),
  GameEvents (whoward69 + bmaupin enumerations), override pairs (patchcivbe.sh),
  Factorio Access architecture (GitHub README), Civ VI Access architecture
  (GitHub README + saqibS/accessibleOutput).
- ⚠️ Partial: Civ VI Access README does not specify whether AccessibleOutput
  uses Tolk, SAPI, or UIA underneath; the package itself is
  `saqibS/accessibleOutput`.
- ❌ Not yet researched: HavokScript bytecode format, FireTuner panel scripting
  API (likely undocumented publicly).
- 🔲 Uncharted: there is **no publicly available authoritative listing** of
  CivBE's complete `assets/UI/InGame/` directory tree. **Recommendation:**
  generate `docs/file-tree.txt` from the maintainer's installation, commit it,
  and reference it from this document as the local source-of-truth.

## E. Cloudflare / Access Blocks Encountered

- `civilization.fandom.com/wiki/Control_bindings_(CivBE)` returned HTTP 403 on
  direct fetch in May 2026; content was recovered via Google search-result
  snippet only. Suggest archive.org for stable citation.
- `forums.civfanatics.com` and `modiki.civfanatics.com` were accessible.