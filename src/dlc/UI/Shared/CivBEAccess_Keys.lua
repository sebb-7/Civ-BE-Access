-- CivBEAccess_Keys.lua
-- VK constants and key predicate helpers for HavokScript (Lua 5.1).
-- NOTE: CivBE remaps arrow keys to QWERTY codes, not Windows VK codes.
-- Confirmed by runtime diagnostic: Keys.VK_UP=84(T), DOWN=86(V), LEFT=83(S), RIGHT=85(U)
if CivBEAccess_Keys then return end
CivBEAccess_Keys = true

-- Virtual key constants — CivBE's engine-defined values (NOT Windows VK codes)
-- CivBE maps: Left→S(83), Up→T(84), Right→U(85), Down→V(86), PgUp→O(79), PgDn→R(82)
VK_LEFT    = 83   -- S key (Windows VK_LEFT was 37)
VK_UP      = 84   -- T key (Windows VK_UP was 38)
VK_RIGHT   = 85   -- U key (Windows VK_RIGHT was 39)
VK_DOWN    = 86   -- V key (Windows VK_DOWN was 40)
VK_RETURN  = 13   -- Enter (unchanged from Windows)
VK_ESCAPE  = 27   -- Escape (unchanged from Windows)
VK_PRIOR   = 79   -- O key; Page Up (Windows VK_PRIOR was 33)
VK_NEXT    = 82   -- R key; Page Down (Windows VK_NEXT was 34)
VK_HOME    = 36   -- Home (unchanged from Windows)
VK_END     = 35   -- End (unchanged from Windows)
VK_BACK    = 8    -- Backspace (unchanged from Windows)
VK_SLASH   = 191  -- OEM /? key (may differ in CivBE)
VK_TAB     = 9    -- Tab (unchanged from Windows)

-- Numpad keys (functionally available; some have C++ engine bindings)
VK_NUM2    = 98   -- Numpad 2 (Down alternate)
VK_NUM4    = 100  -- Numpad 4 (Left alternate)
VK_NUM5    = 101  -- Numpad 5 (Center/Confirm alternate)
VK_NUM6    = 102  -- Numpad 6 (Right alternate) — WARNING: C++ has close binding on this
VK_NUM8    = 104  -- Numpad 8 (Up alternate)

-- Normalize wParam to a number; returns -1 on failure.
function KeyNorm(wParam)
    return tonumber(wParam) or -1
end

-- Modifier state from UIManager (pcall-guarded for safety).
function KeyModifiers()
    local ctrl, shift, alt = false, false, false
    pcall(function() ctrl  = UIManager:GetControl() end)
    pcall(function() shift = UIManager:GetShift()   end)
    pcall(function() alt   = UIManager:GetAlt()     end)
    return ctrl, shift, alt
end

-- Key predicate helpers — now use CivBE's actual remapped values
function KeyIsUp(nk)    return nk == VK_UP    or nk == VK_NUM8 end
function KeyIsDown(nk)  return nk == VK_DOWN  or nk == VK_NUM2 end
function KeyIsLeft(nk)  return nk == VK_LEFT  or nk == VK_NUM4 end
function KeyIsRight(nk) return nk == VK_RIGHT or nk == VK_NUM6 end
function KeyIsEnter(nk) return nk == VK_RETURN or nk == VK_NUM5 end
function KeyIsEsc(nk)   return nk == VK_ESCAPE end
function KeyIsSlash(nk) return nk == VK_SLASH  end
function KeyIsPgUp(nk)  return nk == VK_PRIOR  end
function KeyIsPgDn(nk)  return nk == VK_NEXT   end
function KeyIsHome(nk)  return nk == VK_HOME   end
function KeyIsEnd(nk)   return nk == VK_END    end
function KeyIsBack(nk)  return nk == VK_BACK   end
