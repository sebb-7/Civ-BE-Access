# Deployment Guide — CivBE-Access Regression Fixes

This guide explains how to deploy and test the regression fixes in this session.

---

## Quick Start (5 minutes)

### One-Time Setup (if not already done)

```powershell
# Navigate to repo
cd "path\to\beyond earth"

# Install the proxy DLL (REQUIRED for speech)
python deploy_dlc.py proxy

# Deploy mod files and apply patches
.\prep_game.ps1
```

### Daily Play

```powershell
# Deploy and patch, then launch game
.\play_game.ps1
```

### Alternative: Manual Steps

```powershell
# Deploy DLC files
python deploy_dlc.py

# Apply patches to base game
python be_injector.py

# Verify all patches are correct
python tools/verify_injector_anchors.py

# Then launch the game manually
```

---

## What Changed in This Session

### Code Changes

1. **Arrow Keys Fix** (`src/dlc/UI/InGame/CivBEAccess_WorldViewAccess.lua`)
   - Removed 4 lines (422-425)
   - Arrow keys no longer move world-map cursor
   - They now pass through to menu overlays (Tech Web, Quest Log, etc.)

2. **Script Updates** (removed listener startup)
   - `prep_game.ps1`: No longer accepts `-StartListener` parameter
   - `play_game.ps1`: No longer starts listener process

3. **New Documentation**
   - `CONTRIBUTING.md`: Comprehensive contributor guidelines
   - `VERIFICATION_CHECKLIST.md`: Test plans for all fixes
   - `SESSION_SUMMARY.md`: Complete record of changes
   - `DEPLOYMENT_GUIDE.md`: This document

4. **Updated Docs**
   - `CHANGELOG.md`: Added entries for all fixes
   - `README.md`: Clarified proxy-only speech model

### No Changes Required From You

The following are already complete:
- ✅ All injector anchors validated (49/49 OK)
- ✅ All code reviews complete
- ✅ All documentation prepared

---

## Verification Procedure

### Prerequisites

- CivBE game installed (base game or Rising Tide)
- Python 3.7+ with `pip` (for deploy scripts)
- Proper repo setup (done if you cloned/unzipped this repo)

### Step 1: Deploy Changes

```bash
cd "path\to\CivBE-Access repo"
.\prep_game.ps1
```

Expected output:
```
[prep] Deploying DLC...
[prep] Applying patches...
[prep] Verifying injector anchors...
[prep] Done. Proxy DLL is required for speech...
```

### Step 2: Verify Injector Patches

```bash
python tools/verify_injector_anchors.py
```

Expected output:
```
OK    assets\UI\FrontEnd\...
OK    assets\DLC\...
... (49 total)
All 49 injector entries satisfied.
```

If you see `MISSING`, patches failed — rollback (see below).

### Step 3: Launch Game

Start CivBE normally:
```bash
.\play_game.ps1
```

Or launch manually from Steam.

### Step 4: Test Each Issue

Follow the tests in **VERIFICATION_CHECKLIST.md**:

1. **Issue 1** — Open F6 (Tech Web), press Down arrow
   - ✓ Tech list advances = FIX WORKS
   - ✗ Nothing happens = FIX BROKEN

2. **Issue 2** — Planet selection screen, press Up arrow
   - ✓ Planet list changes = FIX WORKS
   - ✗ No response = FIX BROKEN

3. **Issue 3** — World map, press Ctrl+PageDown
   - ✓ Scanner category cycles = FIX WORKS
   - ✗ No response = FIX BROKEN

4. **Issue 4** — F6 (Tech Web), press Left arrow
   - ✓ Tech list changes = FIX WORKS
   - ✗ No response = FIX BROKEN

### Step 5: Report Results

If **all tests pass**: ✅ VERIFICATION COMPLETE

If **any test fails**:
1. Check `CivBEAccess_debug/civbeaccess_keyboard_trace.log`
2. Run `python tools/verify_injector_anchors.py` again
3. Re-run `.\prep_game.ps1` (Steam may have reverted patches)
4. See **Troubleshooting** section below

---

## Troubleshooting

### "No speech" or "Proxy not loaded"

**Solution**:
```bash
python deploy_dlc.py proxy
```

Check for `[proxy] Tolk ready` in `CivBEAccess_debug/proxy_console.log`.

### "Arrow keys don't work in any overlay"

**Cause**: Issue 1 fix may not have applied.

**Solution**:
```bash
python be_injector.py
python tools/verify_injector_anchors.py
```

Look for `OK` on WorldView.lua lines. If `MISSING`, patches failed.

### "Scanner/Tech Web/Planet Selection doesn't respond to arrows"

**Cause**: Overlay-specific InputHandler may not be installed.

**Solution**:
1. Check injector output for the specific file (e.g., TechTree.lua)
2. Verify both base and Expansion1 patches exist
3. Run `python tools/verify_injector_anchors.py` to validate

### Steam "Verify Integrity" overwrote patches

**Solution**:
```bash
.\prep_game.ps1
```

Steam may revert patched game files. Re-run `prep_game.ps1` to restore them.

### "Can't find game installation"

**Solution**: Set environment variable:
```bash
set CIVBE_GAME_ROOT=C:\path\to\game
python be_injector.py
```

---

## Rollback (If Tests Fail)

If deployment breaks things, restore originals:

### Option 1: Use Backup Files

```bash
# Game files were backed up to be_mod_backups/
# They will be restored when you run:
.\prep_game.ps1
```

### Option 2: Manual Restore

```bash
# 1. Remove the DLC folder
rmdir /s "assets\DLC\DLC_CivBEAccess"

# 2. Restore game files from backups
xcopy be_mod_backups\* "C:\path\to\game\" /Y

# 3. Restore original HavokScript DLL (if proxy was installed)
python deploy_dlc.py uninstall-proxy
```

### Option 3: Complete Reinstall

```bash
# 1. Uninstall proxy
python deploy_dlc.py uninstall-proxy

# 2. Delete all DLC
rmdir /s assets\DLC\DLC_CivBEAccess

# 3. Delete patches
del be_mod_backups\*

# 4. Verify game files (via Steam)
# Right-click game in Steam → Properties → Local Files → Verify integrity

# 5. Start fresh:
.\prep_game.ps1
```

---

## File Structure After Deployment

After running `.\prep_game.ps1`, your game folder will have:

```
Sid Meier's Civilization Beyond Earth/
├── assets/
│   ├── DLC/
│   │   └── DLC_CivBEAccess/        ← NEW DLC folder
│   │       └── UI/
│   │           ├── FrontEnd/       ← Menu/setup screens
│   │           ├── Shared/         ← Shared modules
│   │           └── InGame/         ← Game world
│   └── UI/                          ← PATCHED base files
│       ├── FrontEnd/
│       │   ├── LegalScreen.lua      ← PATCHED
│       │   └── MainMenu.lua         ← PATCHED
│       └── InGame/
│           ├── WorldView/
│           │   ├── WorldView.lua    ← PATCHED
│           │   └── ... (others)
│           └── TechTree/
│               └── TechTree.lua     ← PATCHED
│
└── HavokScript2013.2.0_Win32_FinalRelease.dll    ← PROXY (if installed)
    └── (backed up as *_real.dll)
```

---

## What NOT to Do

❌ **Don't manually edit base game files**
- Use `.\prep_game.ps1` to manage patches

❌ **Don't skip `deploy_dlc.py proxy`**
- Proxy DLL is required for speech; mod won't work without it

❌ **Don't run `be_injector.py` without `deploy_dlc.py`**
- DLC files must be deployed before patches are applied

❌ **Don't delete `be_mod_backups/` folder**
- Backups are needed if Steam reverts patches

---

## Verification Files to Check

If tests fail, inspect these logs:

### `CivBEAccess_debug/civbeaccess_keyboard_trace.log`
- Contains all keyboard traces for this session
- Look for `KEY_HANDLED` (success) or `KEY_PASSTHROUGH_TO_ORIG` (failure)

### `CivBEAccess_debug/proxy_console.log`
- Proxy DLL diagnostics
- Should show `[proxy] Tolk ready` at startup

### `CivBEAccess_debug/proxy_debug.log`
- Alternative proxy log in %TEMP%
- Truncates each DLL attach

### `Logs/Lua.log`
- Game engine Lua output
- May contain error details

---

## Expected Output From Successful Deployment

```
[prep] Repo: C:\path\to\CivBE-Access
[prep] Using: C:\path\to\CivBE-Access\.venv\Scripts\python.exe

[prep] Deploying DLC...
Deploy complete. DLC folder: C:\path\to\game\assets\DLC\DLC_CivBEAccess
  47 file(s) copied:
    UI/FrontEnd/CivBEAccess_MainMenu.lua
    UI/FrontEnd/CivBEAccess_SelectPlanetAccess.lua
    ... (45 more files)

[prep] Applying patches...
Injector rule 1/49 ... OK
Injector rule 2/49 ... OK
... (47 more rules)
All 49 rules satisfied.

[prep] Verifying injector anchors...
OK    assets\UI\FrontEnd\FrontEnd.lua
OK    assets\DLC\Expansion1\UI\FrontEnd\MainMenu.lua
... (47 more files)
All 49 injector entries satisfied.

[prep] Done. Proxy DLL is required for speech...
[prep] You can now start the game.
```

---

## Still Have Questions?

1. **Read the docs**:
   - `VERIFICATION_CHECKLIST.md` — Test procedures
   - `CONTRIBUTING.md` — Technical details
   - `SESSION_SUMMARY.md` — What changed

2. **Check logs**:
   - `CivBEAccess_debug/civbeaccess_keyboard_trace.log`
   - `Logs/Lua.log`
   - `be_injector.log` (in repo root after deploy)

3. **Run diagnostic**:
   - `python tools/verify_injector_anchors.py` — Validates all patches
   - Check for `OK` status on all 49 entries

---

## Next Steps After Verification

Once all tests pass:

1. ✅ Mark Issues 1-4 as verified
2. ✅ Proceed with Issue 7 (Planetfall S-key enhancement)
3. ✅ Run final audits
4. ✅ Prepare release

**Estimated time**: 30-60 minutes for all in-game tests

---

**Deployment prepared**: 2026-05-17  
**For version**: CivBE-Access 1.0.0+  
**Game supported**: Civilization: Beyond Earth (base game & Rising Tide)
