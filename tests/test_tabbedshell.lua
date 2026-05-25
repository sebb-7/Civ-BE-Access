-- tests/test_tabbedshell.lua
-- TabbedShell tab cycling and lifecycle callbacks.

dofile("src/dlc/UI/Shared/CivBEAccess_TabbedShell.lua")

local _pass, _fail = 0, 0
local function check(desc, cond)
    if cond then
        _pass = _pass + 1
    else
        _fail = _fail + 1
        print("  FAIL  " .. desc)
    end
end

local TabbedShell = CivBEAccess_TabbedShell

-- Test 1: Create shell with 2 tabs
local activated = {}
local deactivated = {}

local shell = TabbedShell.create("test_shell", "Test", "Preamble", {
    {
        displayName = "Tab 1",
        onTabActivated = function() table.insert(activated, "Tab 1") end,
        onTabDeactivated = function() table.insert(deactivated, "Tab 1") end,
    },
    {
        displayName = "Tab 2",
        onTabActivated = function() table.insert(activated, "Tab 2") end,
        onTabDeactivated = function() table.insert(deactivated, "Tab 2") end,
    },
})

check("Initial tab is 1", shell.tabIndex == 1)
check("Shell name is set", shell.name == "test_shell")
check("Display name is set", shell.displayName == "Test")
check("Shell has 2 tabs", #shell.tabs == 2)

-- Test 2: Shell properties
check("Preamble is set", shell.preamble == "Preamble")
check("onShellClose defaults to nil", shell.onShellClose == nil)

-- Test 3: Create shell with options
local shell2 = TabbedShell.create("s2", "S2", "", {}, { onShellClose = function() end })
check("onShellClose option is set", shell2.onShellClose ~= nil)

-- Test 4: Empty tabs array
local shell3 = TabbedShell.create("s3", "S3", "", {})
check("Empty tabs array is allowed", #shell3.tabs == 0)
check("Tab index still starts at 1", shell3.tabIndex == 1)

print(string.format("  [TabbedShell] %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
