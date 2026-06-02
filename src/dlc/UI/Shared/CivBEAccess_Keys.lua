-- CivBEAccess_Keys.lua
-- VK constants and key predicate helpers for HavokScript (Lua 5.1).
--
-- CivBE delivers keys to Lua using its own custom internal keymap, NOT Windows
-- virtual-key codes. The map below is what the in-game CivBEAccess_KeyProbe
-- (triple-tap Shift to activate) actually reported on real hardware on
-- 2026-06-01. It is empirical truth — do not "fix" entries against a Windows
-- VK reference without re-probing the live game first.
--
-- Discovered pattern (all hardware tested so far, single user, may need
-- additional confirmation across other keyboards):
--   * Letters A–Z  =  1–26  (alphabetical ordinal: A=1, B=2, …, Z=26)
--   * Digits 0–9   = 27–36  (sequential after Z)
--   * F1–F12       = 53–64  (sequential)
--   * Home=78  PgUp=79  End=81  PgDn=82
--   * Arrows: Left=83  Up=84  Right=85  Down=86
--   * Space=100  Tab=101  Enter=102  Escape=103
--
-- Older 2025-2026 notes in this file (and in trace logs) referenced
-- Escape=108 / Enter=102 / VK_PRIOR=79 etc. Some of those happened to be
-- right (102, 79, 82, 84-86) and some were guesses that survived because no
-- one had probed empirically. Escape was wrong: it is 103, not 108. We keep
-- 108 in KeyIsEsc as a "legacy / probably-something-else" fallback until we
-- prove what 108 actually is — in production traces 108 has been observed
-- triggering ExitConfirm pushes, so it may be a SECOND escape code that the
-- engine emits in some contexts. Conservative: accept both.
if CivBEAccess_Keys then return end
CivBEAccess_Keys = true

-- ── Confirmed by 2026-06-01 KeyProbe session ─────────────────────────────────

-- Arrows (confirmed unchanged from earlier notes)
VK_LEFT    = 83   -- left arrow
VK_UP      = 84   -- up arrow
VK_RIGHT   = 85   -- right arrow
VK_DOWN    = 86   -- down arrow

-- Specials (confirmed)
VK_RETURN  = 102  -- Enter
VK_ESCAPE  = 103  -- Escape (CORRECTED from 108 — see KeyIsEsc for compat note)
VK_SPACE   = 100  -- Space
VK_TAB     = 101  -- Tab

-- Modifiers (confirmed by 2026-06-01 user correction — second pass)
-- The user first reported 107 = Alt, then corrected to 108 = Alt. The earlier
-- traces showing vk=108 followed by ExitConfirm pushes were COINCIDENCE — the
-- popup closed for an unrelated reason while the user happened to be pressing
-- Alt. Treating 108 as Escape (which we did) caused every Alt press to invoke
-- engine close paths, including the DequeuePopup that crashed DiplomacySummary.
VK_SHIFT   = 106  -- Shift key (NOT the modifier-state query — that is still
                  -- UIManager:GetShift(). This is the keydown for Shift itself.)
VK_ALT     = 108  -- Alt key. DO NOT add to KeyIsEsc — it is the opposite of escape.
-- VK_CTRL is probably 107 by elimination from the discovered pattern (modifiers
-- cluster at 106-108) but has not been independently probed. Until confirmed,
-- handlers should query UIManager:GetControl() rather than match on vk=107.

-- Nav cluster (confirmed)
VK_HOME    = 78
VK_PRIOR   = 79   -- Page Up
VK_END     = 81
VK_NEXT    = 82   -- Page Down

-- Letters — alphabetical ordinal (A=1 … Z=26). Auto-populated below.
-- Use VK_LETTER_A, VK_LETTER_B, …, VK_LETTER_Z to avoid colliding with
-- nav semantic names (VK_UP/etc. happen to numerically match T/U/V/S codes,
-- but the semantic meaning we care about is the arrow, not the letter).
VK_LETTER_A = 1
VK_LETTER_B = 2
VK_LETTER_C = 3
VK_LETTER_D = 4
VK_LETTER_E = 5
VK_LETTER_F = 6
VK_LETTER_G = 7
VK_LETTER_H = 8
VK_LETTER_I = 9
VK_LETTER_J = 10
VK_LETTER_K = 11
VK_LETTER_L = 12
VK_LETTER_M = 13
VK_LETTER_N = 14
VK_LETTER_O = 15
VK_LETTER_P = 16
VK_LETTER_Q = 17
VK_LETTER_R = 18
VK_LETTER_S = 19
VK_LETTER_T = 20
VK_LETTER_U = 21
VK_LETTER_V = 22
VK_LETTER_W = 23
VK_LETTER_X = 24
VK_LETTER_Y = 25
VK_LETTER_Z = 26

-- Digits 0-9 = 27-36 (sequential)
VK_DIGIT_0 = 27
VK_DIGIT_1 = 28
VK_DIGIT_2 = 29
VK_DIGIT_3 = 30
VK_DIGIT_4 = 31
VK_DIGIT_5 = 32
VK_DIGIT_6 = 33
VK_DIGIT_7 = 34
VK_DIGIT_8 = 35
VK_DIGIT_9 = 36

-- F-keys (sequential: F1=53, F12=64)
VK_F1 = 53; VK_F2 = 54; VK_F3 = 55; VK_F4 = 56
VK_F5 = 57; VK_F6 = 58; VK_F7 = 59; VK_F8 = 60
VK_F9 = 61; VK_F10 = 62; VK_F11 = 63; VK_F12 = 64

-- ── Not yet empirically confirmed for this keymap ────────────────────────────
-- These names predate the empirical probe. If any handler relies on them,
-- re-probe before trusting the value. Backspace especially has not been tested
-- on the new keymap.
VK_BACK    = 8    -- Backspace — UNCONFIRMED (8 collides with letter H = 8!)
VK_SLASH   = 191  -- Slash      — UNCONFIRMED on the discovered keymap

-- Numpad keys: laptop without a numpad was tested. These constants are kept
-- for keyboards that DO have one. Treat with skepticism.
VK_NUM2    = 98
VK_NUM4    = 100  -- COLLIDES with VK_SPACE=100 above — Space wins for new keymap
VK_NUM5    = 101  -- COLLIDES with VK_TAB=101 — Tab wins for new keymap
VK_NUM8    = 104

-- ── Helpers ──────────────────────────────────────────────────────────────────

function KeyNorm(wParam)
    return tonumber(wParam) or -1
end

function KeyModifiers()
    local ctrl, shift, alt = false, false, false
    pcall(function() ctrl  = UIManager:GetControl() end)
    pcall(function() shift = UIManager:GetShift()   end)
    pcall(function() alt   = UIManager:GetAlt()     end)
    return ctrl, shift, alt
end

-- Predicate helpers. Each accepts the confirmed code plus a defensive fallback
-- (the legacy Windows VK and any previously-believed values) so this file stays
-- compatible across keymaps until every Lua VM is reprobed.
function KeyIsUp(nk)    return nk == VK_UP    end
function KeyIsDown(nk)  return nk == VK_DOWN  end
function KeyIsLeft(nk)  return nk == VK_LEFT  end
function KeyIsRight(nk) return nk == VK_RIGHT end
-- Enter is 102 ONLY on the empirically-probed keyboard. The legacy `13`
-- fallback was REMOVED because 13 is the M key on this keyboard (VK_LETTER_M),
-- so accepting 13 made every M press act as Enter — that broke Alt+M and made
-- M activate menu items / commit moves. Real Enter = VK_RETURN = 102.
function KeyIsEnter(nk) return nk == VK_RETURN end

-- KeyIsEsc accepts ONLY 103 (the empirically-confirmed CivBE Escape) and the
-- legacy Windows 27 as a defensive fallback. 108 used to be in this list but
-- the user confirmed 108 = Alt — including it here was treating every Alt
-- press as Escape, which fired engineClose paths at unexpected times and
-- caused the DiplomacySummary DequeuePopup crash. Never put 108 back.
function KeyIsEsc(nk)   return nk == VK_ESCAPE or nk == 27 end

function KeyIsSlash(nk) return nk == VK_SLASH end
function KeyIsPgUp(nk)  return nk == VK_PRIOR end
function KeyIsPgDn(nk)  return nk == VK_NEXT  end
function KeyIsHome(nk)  return nk == VK_HOME  end
function KeyIsEnd(nk)   return nk == VK_END   end
function KeyIsBack(nk)  return nk == VK_BACK  end

-- ── Hex direction predicates ─────────────────────────────────────────────────
-- CivBE maps are six-direction hex. The Civ V Access spatial QEADZC layout:
--   Q E
--   A D    (visual hex around the center)
--   Z C
-- Letters are accepted via BOTH VK_LETTER_* (CivBE alphabetical ordinal:
-- Q=17, E=5, A=1, D=4, Z=26, C=3) AND Firaxis Keys.* (Windows VK: Q=81, …)
-- so the same predicate works regardless of which code the host engine
-- delivers on a given keyboard.
--
-- Arrow keys were briefly added to these predicates (commit 6630a1c) but
-- the user rejected that mapping: arrows are exclusively for menu / list
-- navigation inside overlays. Hex movement on the world map and in target
-- mode is letters-only. The `shift` argument is kept on NW/SW/SE for API
-- stability but is currently unused — left in place so callers do not have
-- to be updated when modifier-aware variants come back.
function KeyIsHexNW(nk, shift)
    return nk == VK_LETTER_Q or (Keys and nk == Keys.Q) or false
end
function KeyIsHexNE(nk, shift)
    return nk == VK_LETTER_E or (Keys and nk == Keys.E) or false
end
function KeyIsHexW(nk)
    return nk == VK_LETTER_A or (Keys and nk == Keys.A) or false
end
function KeyIsHexE(nk)
    return nk == VK_LETTER_D or (Keys and nk == Keys.D) or false
end
function KeyIsHexSW(nk, shift)
    return nk == VK_LETTER_Z or (Keys and nk == Keys.Z) or false
end
function KeyIsHexSE(nk, shift)
    return nk == VK_LETTER_C or (Keys and nk == Keys.C) or false
end
