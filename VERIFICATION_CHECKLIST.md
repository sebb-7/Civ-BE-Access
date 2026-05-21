# CivBE-Access Regression Fix — Verification Checklist

This document guides verification of all fixes in this session. Each issue below contains specific, reproducible test cases.

**Status**: Issues 1-5 complete; Issue 6 complete; Issue 7 deferred pending verification.

---

## Issue 1: Arrow Key Fix ✓ READY FOR TESTING

**What was fixed**: Removed arrow key consumption from world-map cursor handler. Up/Down/Left/Right now pass through to overlays (menus, popups, etc.) instead of moving the hex cursor.

**Critical Test**: Open Tech Web with F6 and press Down arrow. If tech list advances, the fix works. If cursor moves on map instead, the fix failed.

### Test Plan

1. **Start a game** (any difficulty/size)
2. **Open Tech Web** with F6 key
3. **Press Down arrow** once
   - ✓ PASS: Technology list advances one item down; voice announces next tech name
   - ✗ FAIL: Nothing happens OR world cursor moves on the map
4. **Press Up arrow** once
   - ✓ PASS: Technology list goes back up
   - ✗ FAIL: Arrow doesn't work or cursor moves
5. **Press Escape** to close Tech Web
6. **Try cursor movement** with Q/E/A/D keys to confirm they still work
   - ✓ PASS: Cursor moves with diagonal + cardinal keys as before

### Issue 1 Dependent Fixes

Issues 2-4 depend on Issue 1 working correctly. If arrows don't reach overlays, those issues can't be verified.

---

## Issue 2: Planet Selection Arrow Keys ✓ READY FOR TESTING

**What was fixed**: Arrow key routing from PreGameScreen to SelectPlanet.lua via LuaEvents.

**Location**: Game setup sequence (after clicking "Play Now")

### Test Plan

1. **Start new game**
2. **At Planet selection screen**, press Up arrow
   - ✓ PASS: Planet list changes; voice announces terrain/feature/resource for previous planet
   - ✗ FAIL: Nothing happens OR "Routing failed" message
3. **Press Down arrow**
   - ✓ PASS: Planet list advances
   - ✗ FAIL: No response
4. **Press Enter**
   - ✓ PASS: Selected planet confirms; game advances
   - ✗ FAIL: Nothing happens

### Diagnostic Notes

If planets don't respond:
- Check `CivBEAccess_debug/civbeaccess_keyboard_trace.log` for `PLANET_ROUTE` entries
- Look for `handled=false` or `PLANET_LUAEVENT_FIRED` (success) or `PLANET_ROUTE_SAME_VM` (fallback)

---

## Issue 3: Scanner Ctrl+PageDown ✓ READY FOR TESTING

**What was fixed**: Map Scanner module with proper VK constants and key detection.

**Location**: Anywhere on world map; press Ctrl+PageDown

### Test Plan

1. **On the world map**, press Ctrl+PageDown
   - ✓ PASS: Scanner category list advances (e.g., Resources → Terrain → Units)
   - ✗ FAIL: Nothing happens OR unknown error
2. **Press Page Down** (without Ctrl)
   - ✓ PASS: Items within category cycle
   - ✗ FAIL: No response
3. **Press Ctrl+PageUp**
   - ✓ PASS: Category cycles backwards
   - ✗ FAIL: No response
4. **Press Home** while focused on a scanner entry
   - ✓ PASS: Cursor jumps to that entry's location
   - ✗ FAIL: No jump

---

## Issue 4: Tech Web Arrow Navigation ✓ READY FOR TESTING

**What was fixed**: TechTreeAccess.lua with proper arrow key detection and InputHandler registration.

**Location**: Tech Web popup (F6)

### Test Plan

1. **Open Tech Web** (F6 key during game)
2. **Press Up arrow**
   - ✓ PASS: Previous researchable tech selected; voice announces name and turns-to-research
   - ✗ FAIL: Nothing happens
3. **Press Down arrow**
   - ✓ PASS: Next researchable tech selected
   - ✗ FAIL: No response
4. **Press Left/Right arrows**
   - ✓ PASS: Also cycle techs (Left = previous, Right = next)
   - ✗ FAIL: Arrows don't work
5. **Press Enter** on a selectable tech
   - ✓ PASS: Tech queued for research; voice confirms
   - ✗ FAIL: Nothing happens
6. **Hold Shift + press Enter**
   - ✓ PASS: Tech added to queue in different position (alternative queue)
   - ✗ FAIL: Regular Enter behavior instead

---

## Issue 5: Listener Discontinuation ✓ VERIFIED COMPLETE

**What was fixed**: Removed all listener startup code from scripts.

### Verification (Already Complete)

- ✓ `prep_game.ps1` no longer has `-StartListener` parameter
- ✓ `play_game.ps1` no longer tries to start listener
- ✓ `README.md` clarifies proxy is sole speech mechanism
- ✓ No warnings about "listener not started"

**Result**: Users must install proxy DLL; listener is discontinued. PASSING.

---

## Issue 6: CONTRIBUTING.md ✓ VERIFIED COMPLETE

**What was added**: Comprehensive contributor guidelines.

### Verification (Already Complete)

- ✓ File created at `CONTRIBUTING.md`
- ✓ Covers HavokScript constraints (_G is nil, VFS stems, Context isolation)
- ✓ Covers input handling (modifier keys, arrow reservation, return values)
- ✓ Covers common patterns (virtual cursors, LuaEvents, game state access)
- ✓ Covers Expansion1 patching requirements
- ✓ Includes common mistakes table

**Result**: Ready for distribution. PASSING.

---

## Issue 7: Planetfall S-key Zone Survey ⏸️ DEFERRED

**Status**: Awaiting Issues 1-4 verification in-game.

**Current Planetfall Implementation**: 
- Arrow keys browse landing sites ✓
- Enter confirms landing ✓
- Up/Down/Left/Right all work ✓
- Page Up/Page Down and numpad keys ✓

**Possible enhancement**: S key for zone survey around landing site (similar to Surveyor on world map).

**Will be addressed after**: Issues 1-4 confirmed working in-game.

---

## Documentation ✓ VERIFIED COMPLETE

### CHANGELOG.md ✓
- Added entries for all fixes under `[Unreleased]`
- Arrow key fix documented
- Listener discontinuation documented
- CONTRIBUTING.md creation documented

### README.md ✓
- Updated to clarify proxy-only model
- Removed listener references

---

## Final Verification Checklist

Before claiming "all fixes verified":

- [ ] Issue 1: Test arrows in Tech Web (F6) — must navigate tech list without moving world cursor
- [ ] Issue 2: Test arrows on planet selection screen — must browse planets
- [ ] Issue 3: Test Ctrl+PageDown to cycle scanner categories — must work
- [ ] Issue 4: Test arrows in Tech Web (F6) — must cycle techs (redundant with Issue 1 but confirms Tech Web input handler)
- [ ] Issue 5: Verify no listener startup in scripts — ALREADY VERIFIED ✓
- [ ] Issue 6: Verify CONTRIBUTING.md exists and is comprehensive — ALREADY VERIFIED ✓
- [ ] Issue 7: Defer until Issues 1-4 passing

---

## If Tests Fail

### Arrow keys don't work anywhere (Issues 1-4)

1. Check `CivBEAccess_debug/civbeaccess_keyboard_trace.log`
2. Look for KEY_* traces (should show key being handled)
3. Verify proxy DLL is installed: check `CivBEAccess_debug/proxy_console.log` for `[proxy] Tolk ready`
4. Re-run `prep_game.ps1` (Steam may have reverted patches)
5. Check that `deploy_dlc.py proxy` was run (proxy installation)

### Scanner doesn't work (Issue 3)

1. Verify `CivBEMap_Scanner.lua` is in correct location (`src/dlc/UI/InGame/`)
2. Check injector rules for WorldView patching
3. Look in keyboard trace for Scanner-related messages
4. Verify Page Up/Page Down are being passed through (not consumed elsewhere)

### Tech Web doesn't navigate (Issue 4)

1. Verify TechTree.lua has been patched (both base + Expansion1)
2. Check for injection marker `pcall(include, "CivBEAccess_TechTreeAccess")`
3. Verify `ContextPtr:SetInputHandler` is called
4. Check that no other overlay is stealing focus

---

## Success Criteria

All fixes are VERIFIED when:
1. ✓ Issue 1: Arrows navigate Tech Web without moving world cursor
2. ✓ Issue 2: Arrows navigate planet selection list
3. ✓ Issue 3: Ctrl+PageDown cycles scanner categories
4. ✓ Issue 4: Arrows navigate tech list in web (confirms InputHandler works)
5. ✓ Issue 5: Scripts no longer reference listener (already verified)
6. ✓ Issue 6: CONTRIBUTING.md exists and is comprehensive (already verified)

---

## Rollback Plan

If any issue fails catastrophically:

1. Restore from `be_mod_backups/` folder (backup of original files)
2. Run `prep_game.ps1` to reapply patches from scratch
3. Delete `assets/DLC/DLC_CivBEAccess/` folder
4. Re-run `deploy_dlc.py` to start fresh
5. Run `verify_injector_anchors.py` to check all patches

---

## Next Steps After Verification

Once Issues 1-4 pass:

1. **Investigate Issue 7** (Planetfall S-key enhancement)
2. **Update hotkey-reference.md** (document all keyboard controls)
3. **Run final audit** (`tools/verify_injector_anchors.py`)
4. **Prepare release** for v1.0.1 or v1.1.0

