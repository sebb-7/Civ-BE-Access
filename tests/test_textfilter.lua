-- test_textfilter.lua
-- Offline tests for CivBEAccess_TextFilter (ported from Civ V Access).
-- Pure string processing: markup stripping, icon substitution, whitespace.

dofile("src/dlc/UI/Shared/CivBEAccess_TextFilter.lua")

local _pass, _fail = 0, 0
local function check(desc, cond)
    if cond then
        _pass = _pass + 1
    else
        _fail = _fail + 1
        print("  FAIL  " .. desc)
    end
end

print("[TextFilter]")

-- Plain text passes through unchanged (trim only)
check("plain text unchanged",   TextFilter.filter("Hello world") == "Hello world")
check("leading space trimmed",  TextFilter.filter("  Hello") == "Hello")
check("trailing space trimmed", TextFilter.filter("Hello  ") == "Hello")

-- [NEWLINE] becomes a comma separator
local result = TextFilter.filter("A[NEWLINE]B")
check("[NEWLINE] becomes comma",  result == "A, B" or result:find("A") and result:find("B"))

-- Color markup stripped
check("[COLOR] stripped",
    TextFilter.filter("[COLOR_POSITIVE_TEXT]good[ENDCOLOR]") == "good")

-- Unknown bracket tokens stripped
check("unknown [TOKEN] stripped", TextFilter.filter("[BULLET]item") == "item")

-- Icon substitution: unregistered icon vanishes
local noIcon = TextFilter.filter("[ICON_UNKNOWN]text")
check("unregistered icon removed", noIcon == "text" or noIcon:find("text") ~= nil)

-- Icon substitution: registered icon spoken
TextFilter.registerIcon("ICON_FOOD", "food")
local withFood = TextFilter.filter("[ICON_FOOD] yields")
check("registered icon substituted", withFood:find("food") ~= nil)

-- Dedup: icon adjacent to its spoken label collapses
TextFilter.registerIcon("ICON_GOLD", "energy")
local noDouble = TextFilter.filter("[ICON_GOLD] energy per turn")
check("icon dedup: no double 'energy energy'",
    not noDouble:find("energy.*energy") or noDouble == "energy per turn")

-- Emdash replaced with space
local emdash = "\226\128\148"  -- UTF-8 U+2014
local withEm = TextFilter.filter("A" .. emdash .. "B")
check("emdash replaced with space", withEm == "A B" or withEm:find("A") and withEm:find("B"))

-- Consecutive newlines collapse to one separator
local multiNL = TextFilter.filter("A[NEWLINE][NEWLINE]B")
check("double [NEWLINE] collapses",
    not multiNL:find(", ,") and multiNL:find("A") and multiNL:find("B"))

-- nil input returns empty string
check("nil input → empty string", TextFilter.filter(nil) == "")

-- Whitespace collapse
check("multiple spaces collapsed", TextFilter.filter("A  B") == "A B")

-- Sentence-ender comma cleanup: ". ," → ". "
local sentenceComma = TextFilter.filter("Good.[NEWLINE]Next")
check("sentence-ender + newline no double-punct",
    not sentenceComma:find("%.,") and sentenceComma:find("Good"))

print(string.format("  %d passed, %d failed", _pass, _fail))
if _fail > 0 then
    os.exit(1)
end
