-- tests/test_screen_intro.lua
-- Pure-function tests for the intro string builder.
local _pass, _fail = 0, 0
local function expect(desc, cond)
    if cond then print("  PASS  " .. desc); _pass = _pass + 1
    else            print("  FAIL  " .. desc); _fail = _fail + 1 end
end
print("\n[ScreenIntro]")

CivBEAccess_ScreenIntro = nil
include("CivBEAccess_ScreenIntro")
local I = CivBEAccess_ScreenIntro

expect("non-empty: title + count + first",
    I.build({title="Economic overview", count=3, firstItem="Deepcastle, row 1 of 3, column 1 of 8."})
        == "Economic overview. 3 items. Deepcastle, row 1 of 3, column 1 of 8.")

expect("singular: 1 item not 1 items",
    I.build({title="Quest log", count=1, firstItem="Find the relic."})
        == "Quest log. 1 item. Find the relic.")

expect("empty list: appends Escape hint",
    I.build({title="Choose virtue", count=0, emptyText="Nothing available"})
        == "Choose virtue. Nothing available. Press Escape to close.")

expect("empty list: default emptyText when omitted",
    I.build({title="Trade routes", count=0})
        == "Trade routes. Nothing available. Press Escape to close.")

expect("missing title is an error",
    pcall(I.build, {count=1, firstItem="x"}) == false)

print(string.format("\n[ScreenIntro] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
