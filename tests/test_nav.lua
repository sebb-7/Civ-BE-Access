-- test_nav.lua
-- Offline tests for CivBEAccess_Nav (list walk with skip and wrap).

dofile("src/dlc/UI/Shared/CivBEAccess_Nav.lua")

local _pass, _fail = 0, 0
local function check(desc, cond)
    if cond then
        _pass = _pass + 1
    else
        _fail = _fail + 1
        print("  FAIL  " .. desc)
    end
end

print("[Nav]")

local items = {
    { name="A", enabled=true  },
    { name="B", enabled=false },
    { name="C", enabled=true  },
    { name="D", enabled=true  },
}
local function navigable(item) return item.enabled end

-- Forward from index 0 finds first navigable (A at 1)
local i = Nav.next(items, 0, 1, navigable)
check("next forward from 0 → index 1 (A)", i == 1)

-- Forward from A skips B, lands on C
i = Nav.next(items, 1, 1, navigable)
check("next forward from 1 → index 3 (C)", i == 3)

-- Forward from C lands on D
i = Nav.next(items, 3, 1, navigable)
check("next forward from 3 → index 4 (D)", i == 4)

-- Forward from D wraps to A
i = Nav.next(items, 4, 1, navigable)
check("next forward from 4 wraps → index 1 (A)", i == 1)

-- Backward from end+1 finds last navigable (D at 4)
i = Nav.next(items, 5, -1, navigable)
check("next backward from 5 → index 4 (D)", i == 4)

-- Backward from D skips nothing, lands on C
i = Nav.next(items, 4, -1, navigable)
check("next backward from 4 → index 3 (C)", i == 3)

-- Backward from C skips B, lands on A
i = Nav.next(items, 3, -1, navigable)
check("next backward from 3 → index 1 (A)", i == 1)

-- Backward from A wraps to D
i = Nav.next(items, 1, -1, navigable)
check("next backward from 1 wraps → index 4 (D)", i == 4)

-- Empty list → nil
i = Nav.next({}, 0, 1, navigable)
check("empty list returns nil", i == nil)

-- All-disabled list → nil (terminates, no infinite loop)
local allOff = {
    { name="X", enabled=false },
    { name="Y", enabled=false },
}
i = Nav.next(allOff, 0, 1, navigable)
check("all-disabled list returns nil", i == nil)

-- Single enabled item cycles back to itself
local single = { { name="Z", enabled=true } }
i = Nav.next(single, 1, 1, navigable)
check("single item: next wraps to itself (index 1)", i == 1)

print(string.format("  %d passed, %d failed", _pass, _fail))
if _fail > 0 then
    os.exit(1)
end
