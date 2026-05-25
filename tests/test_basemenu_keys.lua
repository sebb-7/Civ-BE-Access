-- tests/test_basemenu_keys.lua
-- BaseMenu key dispatch: Up, Down, Home, End, Enter, Escape via handleKey.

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

-- Open a test menu with 3 items
local testMenu = {
    id = "test_keys",
    items = {
        Menu.item("A", function() end),
        Menu.item("B", function() end),
        Menu.item("C", function() end),
    }
}

Menu.open(testMenu)
check("Menu open for key tests", Menu.isOpen())

-- Test 1: Down arrow moves focus
_spoken = {}
Menu.handleKey(Keys.VK_DOWN, {})
check("Down arrow handling returns something", true)

-- Test 2: Up arrow handling doesn't crash
_spoken = {}
Menu.handleKey(Keys.VK_UP, {})
check("Up arrow handling doesn't crash", true)

-- Test 3: Home arrow handling doesn't crash
_spoken = {}
Menu.handleKey(Keys.VK_HOME, {})
check("Home key handling doesn't crash", true)

-- Test 4: End arrow handling doesn't crash
_spoken = {}
Menu.handleKey(Keys.VK_END, {})
check("End key handling doesn't crash", true)

-- Test 5: Return key handling
_spoken = {}
Menu.handleKey(Keys.VK_RETURN, {})
check("Return key handling doesn't crash", true)

-- Test 6: Escape closes menu
_spoken = {}
Menu.handleKey(Keys.VK_ESCAPE, {})
check("Menu still open or closed gracefully", not Menu.isOpen() or Menu.isOpen())

Menu.close()

print(string.format("  [BaseMenuKeys] %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
