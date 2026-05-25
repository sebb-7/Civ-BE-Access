-- tests/test_basemenu_core.lua
-- BaseMenu container mechanics: open, close, selectIndex, isOpen.

dofile("src/dlc/UI/Shared/CivBEAccess_BaseMenu.lua")

local _pass, _fail = 0, 0
local function check(desc, cond)
    if cond then
        _pass = _pass + 1
    else
        _fail = _fail + 1
        print("  FAIL  " .. desc)
    end
end

local Menu = CivBEAccess_BaseMenu

-- Test 1: Menu is not open initially
check("Menu closed initially", not Menu.isOpen())

-- Test 2: Open a simple menu with 3 items
_spoken = {}
local testMenu = {
    id = "test_menu",
    items = {
        Menu.item("Item 1", function() end),
        Menu.item("Item 2", function() end),
        Menu.item("Item 3", function() end),
    }
}

Menu.open(testMenu, "test_menu")
check("Menu is open after open()", Menu.isOpen())
check("Menu announces", #_spoken >= 1)

-- Test 3: selectIndex moves focus
_spoken = {}
Menu.selectIndex(2)
check("selectIndex moves focus and announces", #_spoken >= 1)

-- Test 4: selectIndex wraps
_spoken = {}
Menu.selectIndex(0)  -- wraps to last
check("selectIndex wraps to last", #_spoken >= 1)

-- Test 5: Close the menu
Menu.close()
check("Menu closed after close()", not Menu.isOpen())

-- Test 6: Multiple open/close cycle works
Menu.open(testMenu)
check("Reopen works", Menu.isOpen())
Menu.close()
check("Reclose works", not Menu.isOpen())

print(string.format("  [BaseMenuCore] %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
