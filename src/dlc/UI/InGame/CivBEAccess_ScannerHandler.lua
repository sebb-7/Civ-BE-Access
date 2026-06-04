-- CivBEAccess_ScannerHandler.lua
-- Pure input router for map scanner; no speech, strings, or localization.
if CivBEAccess_ScannerHandler then return end
-- Module table (NOT a boolean: `local Handler = CivBEAccess_ScannerHandler`
-- below requires this to be indexable, e.g. Handler.HELP_ENTRIES, Handler.handleKey).
CivBEAccess_ScannerHandler = {}

include("CivBEAccess_Shared")
include("CivBEAccess_Keys")
include("CivBEAccess_ScannerNav")

local Handler = CivBEAccess_ScannerHandler

-- Route every key check through the empirically-probed predicates in
-- CivBEAccess_Keys.lua. CivBE delivers letters as alphabetical ordinal (A=1..Z=26)
-- and digits as 27-36, so Windows VK ints like 8/13/27/32 collide with H/M/0/5.
-- Hard-coding Windows VKs here is how this file silently mis-routed input.

-- Ctrl+F search: F = VK_LETTER_F = 6 on the probed keymap. Keep a 70 fallback
-- (Windows VK_F) for keyboards/builds that haven't been probed yet.
local function isSearchHotkey(key)
    return key == VK_LETTER_F or key == 70
end

-- ASCII helper for search-mode character entry. CivBE delivers letters as 1-26
-- (A=1..Z=26) and digits as 27-36 (0=27..9=36) — the alphabetical-ordinal map
-- from CivBEAccess_Keys.lua. Space = VK_SPACE (100). Hyphen has not been probed
-- yet; keep the Windows VK_OEM_MINUS=189 fallback alongside.
local function _wParamToAscii(wParam, shift)
    local wp = tonumber(wParam) or -1
    if wp >= VK_LETTER_A and wp <= VK_LETTER_Z then
        local ch = string.char(string.byte("a") + (wp - VK_LETTER_A))
        if shift then return string.upper(ch) end
        return ch
    end
    if wp >= VK_DIGIT_0 and wp <= VK_DIGIT_9 then
        return string.char(string.byte("0") + (wp - VK_DIGIT_0))
    end
    -- Legacy Windows VK fallbacks for unprobed keyboards.
    if wp >= 65 and wp <= 90 then
        if shift then return string.char(wp) end
        return string.char(wp + 32)
    end
    if wp >= 48 and wp <= 57 then return string.char(wp) end
    if wp == VK_SPACE then return " " end
    if wp == 189 then return shift and "_" or "-" end
    return nil
end

--- Help metadata only (no speech hooks).
Handler.HELP_ENTRIES = {
    { id = "category", keys = "Ctrl+Page Up / Ctrl+Page Down", role = "category" },
    { id = "subcategory", keys = "Shift+Page Up / Shift+Page Down", role = "subcategory" },
    { id = "item", keys = "Page Up / Page Down", role = "item" },
    { id = "instance", keys = "Alt+Page Up / Alt+Page Down", role = "instance" },
    { id = "jump", keys = "Home", role = "jump" },
    { id = "distance", keys = "End", role = "distance" },
    { id = "return", keys = "Backspace after jump", role = "return" },
    { id = "search", keys = "Ctrl+F", role = "search" },
}

local _handler = {
    name             = "Scanner",
    capturesAllInput = false,

    onActivate = function(self)
        if ScannerNav and ScannerNav.onActivate then
            ScannerNav.onActivate()
        end
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        return Handler.handleKey(ctrl, shift, alt, nk)
    end,
}

function Handler.getHandler()
    return _handler
end

function Handler.handleKey(ctrl, shift, alt, wParam)
    if not ScannerNav then return false end
    local key = tonumber(wParam) or -1

    if ctrl and not shift and not alt and isSearchHotkey(key) then
        if not ScannerNav.isSearchMode() then ScannerNav.searchStart() end
        return true
    end

    if ScannerNav.isSearchMode() then
        if KeyIsEnter(key) then
            ScannerNav.searchApply()
            return true
        end
        if KeyIsEsc(key) then
            ScannerNav.searchCancel()
            return true
        end
        if KeyIsBack(key) then
            ScannerNav.searchBackspace()
            return true
        end
        local ch = _wParamToAscii(key, shift == true)
        if ch then
            ScannerNav.searchChar(ch)
            return true
        end
        return true
    end

    if ctrl and not shift and not alt then
        if KeyIsPgUp(key) then ScannerNav.cycleCategory(-1); return true end
        if KeyIsPgDn(key) then ScannerNav.cycleCategory(1);  return true end
    end

    if shift and not ctrl and not alt then
        if KeyIsPgUp(key) then ScannerNav.cycleSubcategory(-1); return true end
        if KeyIsPgDn(key) then ScannerNav.cycleSubcategory(1);  return true end
    end

    if not ctrl and not shift and not alt then
        if KeyIsPgUp(key) then ScannerNav.cycleItem(-1); return true end
        if KeyIsPgDn(key) then ScannerNav.cycleItem(1);  return true end
        if KeyIsHome(key) then ScannerNav.jump();        return true end
        if KeyIsEnd(key)  then ScannerNav.distance();    return true end
        if KeyIsBack(key) then
            if ScannerNav.tryConsumeBackspace() then return true end
        end
    end

    if alt and not ctrl and not shift then
        if KeyIsPgUp(key) then ScannerNav.cycleInstance(-1); return true end
        if KeyIsPgDn(key) then ScannerNav.cycleInstance(1);  return true end
    end

    return false
end

print("CivBEAccess dev: ScannerHandler loaded.")
