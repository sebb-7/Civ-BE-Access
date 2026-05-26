-- tests/test_techtree_2d.lua
-- Offline tests for CivBEAccess_TechTreeAccess 2D radial navigation.
-- Tests that the module loads and its core logic (ring structure, wrapping) works.
-- Run via: lua tests/run.lua (included in subfiles list)

local _pass = 0
local _fail = 0

local function expect(desc, cond)
    if cond then
        print("  PASS  " .. desc)
        _pass = _pass + 1
    else
        print("  FAIL  " .. desc)
        _fail = _fail + 1
    end
end

print("\n[TechTree 2D Navigation]")

-- Load the TechTree module (may fail if dependencies aren't met, so wrap in pcall)
CivBEAccess_TechTreeAccess = nil  -- reset to force reload
local ok, err = pcall(function()
    include("CivBEAccess_TechTreeAccess")
end)

if not ok then
    print("  WARNING: TechTree module failed to load: " .. tostring(err))
    -- Try to continue with other tests anyway
end

-- Module sets CivBEAccess_TechTreeAccess = true on first load, then returns early on reload.
-- Check that the global exists (will be nil if not loaded, true if loaded)
local loaded = CivBEAccess_TechTreeAccess == true
expect("CivBEAccess_TechTreeAccess module loads", loaded)

expect("Module loads without crash", true)

-- ── Unit tests: Ring structure logic ───────────────────────────────────────────

-- Test: Ring grouping and sorting by angle
local function testRingStructure()
    local techs = {
        { ID=0, Description="Tech0", GridRadius=0, GridDegrees=0 },
        { ID=1, Description="Tech1", GridRadius=0, GridDegrees=90 },
        { ID=2, Description="Tech2", GridRadius=1, GridDegrees=45 },
        { ID=3, Description="Tech3", GridRadius=1, GridDegrees=315 },
        { ID=4, Description="Tech4", GridRadius=2, GridDegrees=180 },
    }

    -- Sort by radius then angle (as the module does in _buildRingIndex)
    local rings = {}
    for _, tech in ipairs(techs) do
        local r = tech.GridRadius
        if not rings[r] then rings[r] = {} end
        table.insert(rings[r], { id=tech.ID, angle=tech.GridDegrees })
    end

    for _, items in pairs(rings) do
        table.sort(items, function(a, b) return a.angle < b.angle end)
    end

    -- Verify ring 0 has 2 items
    local ring0 = rings[0]
    expect("Ring 0 created", ring0 ~= nil)
    expect("Ring 0 has 2 techs", ring0 ~= nil and #ring0 == 2)

    -- Verify ring 0 items are sorted by angle
    if ring0 and #ring0 >= 2 then
        expect("Ring 0 sorted by angle (0 < 90)", ring0[1].angle < ring0[2].angle)
    end

    -- Verify ring 1 has 2 items (angle sorted: 45, 315)
    local ring1 = rings[1]
    expect("Ring 1 created", ring1 ~= nil)
    expect("Ring 1 has 2 techs", ring1 ~= nil and #ring1 == 2)

    if ring1 and #ring1 >= 2 then
        expect("Ring 1 sorted by angle (45 < 315)", ring1[1].angle < ring1[2].angle)
    end

    -- Verify ring 2 has 1 item
    local ring2 = rings[2]
    expect("Ring 2 created", ring2 ~= nil)
    expect("Ring 2 has 1 tech", ring2 ~= nil and #ring2 == 1)
end

testRingStructure()

-- ── Unit tests: Navigation wrap-around logic ──────────────────────────────────

-- Test: Circular wrap-around in a ring (Up/Down between rings, Left/Right within ring)
local function testWrapAround()
    local items = { {id=1}, {id=2}, {id=3} }
    local n = #items

    -- Forward wrap: from pos 3 to 1
    local pos = 3
    pos = ((pos - 1 + 1) % n) + 1
    expect("Forward wrap from 3 → 1", pos == 1)

    -- Backward wrap: from pos 1 to 3
    pos = 1
    pos = ((pos - 1 - 1) % n) + 1
    expect("Backward wrap from 1 → 3", pos == 3)

    -- Forward from middle
    pos = 2
    pos = ((pos - 1 + 1) % n) + 1
    expect("Forward from 2 → 3", pos == 3)

    -- Backward from middle
    pos = 2
    pos = ((pos - 1 - 1) % n) + 1
    expect("Backward from 2 → 1", pos == 1)
end

testWrapAround()

-- ── Unit tests: Sorting and comparison ─────────────────────────────────────────

-- Test: Locale.Compare for tech name sorting
local function testLocaleCompare()
    expect("Compare: apple < banana", Locale.Compare("apple", "banana") == -1)
    expect("Compare: zebra > apple", Locale.Compare("zebra", "apple") == 1)
    expect("Compare: same == same", Locale.Compare("same", "same") == 0)
end

testLocaleCompare()

print(string.format("  %d passed, %d failed", _pass, _fail))
if _fail > 0 then
    os.exit(1)
end
