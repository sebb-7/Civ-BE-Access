# CivBE Key Remapping Discovery

**Date:** 2026-05-18  
**Session:** Diagnostic-first fix session  
**Status:** RESOLVED

## Discovery

CivBE's HavokScript engine **remaps arrow keys to QWERTY letter codes** rather than using Windows VK codes.

### Confirmed Key Mappings

Runtime diagnostic output (`[231168.656] WorldView: CIVBEACCESS_TRACE: [InGameKeys]...`):

| Function | CivBE Value | Meaning | Windows VK | ASCII Char |
|----------|-------------|---------|-----------|-----------|
| VK_UP | 84 | T key | 38 | T |
| VK_DOWN | 86 | V key | 40 | V |
| VK_LEFT | 83 | S key | 37 | S |
| VK_RIGHT | 85 | U key | 39 | U |
| VK_PRIOR (PgUp) | 79 | O key | 33 | O |
| VK_NEXT (PgDn) | 82 | R key | 34 | R |
| VK_RETURN (Enter) | 13 | Enter | 13 | ✓ (matches) |
| VK_ESCAPE | 27 | Escape | 27 | ✓ (matches) |

**Pattern:** Arrow keys are mapped to consecutive QWERTY letters: S-T-U-V (Left-Up-Right-Down)

## Impact

1. **Handlers using Windows VK codes would fail:** Code checking `wParam == 40` for Down would never match `86`.
2. **Keys.VK_* comparisons now work correctly:** Code checking `wParam == Keys.VK_DOWN` would match `86`.
3. **Fallback checking is essential:** Defensive code paths checking both the Keys object AND hardcoded values ensure functionality regardless of wParam format.

## Implementation

### Fixed Files

- **CivBEAccess_Keys.lua** — Updated all VK constants to CivBE's values (S/T/U/V pattern)
- **CivBEAccess_TechTreeAccess.lua** — Added `include("CivBEAccess_Keys")`, removed duplicate local constants, updated predicate functions to use correct values

### Key Changes Pattern

**Before:**
```lua
local VK_UP = 38  -- Windows value; wrong for CivBE
local VK_DOWN = 40
...
return n == VK_DOWN or n == 83  -- S key as fallback
```

**After:**
```lua
include("CivBEAccess_Keys")  -- VK_DOWN now = 86 from the module
...
if Keys and Keys.VK_DOWN ~= nil and n == Keys.VK_DOWN then return true end
return n == 83  -- S key as fallback (for user input)
```

## Verification Method

Added diagnostic prints to WorldViewAccess.lua that dumped `Keys.VK_*` values at load time:

```lua
print(string.format("CIVBEACCESS_TRACE: [InGameKeys] UP=%s DOWN=%s LEFT=%s RIGHT=%s PRIOR=%s NEXT=%s",
  tostring(Keys.VK_UP), tostring(Keys.VK_DOWN), ...))
```

Output confirmed the S-T-U-V pattern in the live game log.

## Remaining Work

- [ ] Apply the same CivBEAccess_Keys include + fix to EconomicOverviewAccess.lua
- [ ] Apply to MilitaryOverviewAccess.lua  
- [ ] Apply to CivBEMap_Scanner.lua (for Ctrl+PgUp/Ctrl+PgDn navigation)
- [ ] Test all overlays end-to-end with arrow key navigation
- [ ] Update CHANGELOG.md

## Notes

- Window/Alt+PgUp/PgDn use `Keys.VK_PRIOR (79/O)` and `Keys.VK_NEXT (82/R)` for navigation.
- Numpad aliases (98/2, 100/4, 102/6, 104/8) remain available as alternates.
- VK_NUMPAD6 (102) has C++ engine-level close binding in some contexts.
- Enter (13) and Escape (27) are unchanged from Windows codes.
