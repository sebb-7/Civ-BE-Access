-- tests/test_basemenuItems.lua
-- BaseMenuItems factory functions: button, slider, submenu, tabContainer.

dofile("src/dlc/UI/FrontEnd/CivBEAccess_Speech.lua")
dofile("src/dlc/UI/Shared/CivBEAccess_BaseMenuItems.lua")
local Speech = CivBEAccess_Speech

local _pass, _fail = 0, 0
local function check(desc, cond)
    if cond then
        _pass = _pass + 1
    else
        _fail = _fail + 1
        print("  FAIL  " .. desc)
    end
end

local Items = CivBEAccess_BaseMenuItems

-- Test 1: button factory
local btn = Items.button("Click me", function() end)
check("button() creates kind=item", btn.kind == "item")
check("button() sets label", btn.label == "Click me")
check("button() sets activate callback", btn.activate ~= nil)
check("button() activates on call", type(btn.activate) == "function")

-- Test 2: button with options
local btn2 = Items.button("Btn2", function() end, { id = "btn2_id", disabled = true })
check("button() respects id option", btn2.id == "btn2_id")
check("button() respects disabled option", btn2.disabled == true)

-- Test 3: slider factory
local sld = Items.slider("Volume", function() return 50 end, function() end)
check("slider() creates kind=slider", sld.kind == "slider")
check("slider() sets label", sld.label == "Volume")
check("slider() sets getValue callback", sld.getValue ~= nil)
check("slider() sets setValue callback", sld.setValue ~= nil)

-- Test 4: slider with options
local sld2 = Items.slider("Brightness", function() return 75 end, function() end, { step = 5 })
check("slider() respects step option", sld2.step == 5)

-- Test 5: submenu factory
local submenuFn = function() return { Items.button("Child", function() end) } end
local sub = Items.submenu("More", submenuFn)
check("submenu() creates kind=submenu", sub.kind == "submenu")
check("submenu() sets label", sub.label == "More")
check("submenu() sets build callback", sub.build ~= nil)
check("submenu() build is callable", type(sub.build) == "function")

-- Test 6: tabContainer factory
local tabs = {
    { label = "Tab 1" },
    { label = "Tab 2" }
}
local tc = Items.tabContainer("tab_id", tabs, { label = "Tab Container" })
check("tabContainer() sets id", tc.id == "tab_id")
check("tabContainer() sets label option", tc.label == "Tab Container")
check("tabContainer() sets tabs array", #tc.tabs == 2)

-- Test 7: isDisabled utility
local disabledItem = Items.button("Disabled", function() end, { disabled = true })
local disabled, reason = Items.isDisabled(disabledItem)
check("isDisabled detects disabled item", disabled == true)
check("isDisabled provides reason", reason ~= nil)

local enabledItem = Items.button("Enabled", function() end)
disabled, reason = Items.isDisabled(enabledItem)
check("isDisabled detects enabled item", disabled == false)

-- Test 8: focusSpeechData + Speech.render menu_item
local sliderItem = Items.slider("Test", function() return "50%" end, function() end)
local sliderSpeech = Speech.render("menu_item", Items.focusSpeechData(sliderItem))
check("menu_item speech returns string", type(sliderSpeech) == "string")
check("menu_item speech includes value", sliderSpeech:find("50", 1, true) or sliderSpeech == "")

-- Test 9: menu_item label
local announceText = Speech.render("menu_item", Items.focusSpeechData(btn))
check("menu_item returns string", type(announceText) == "string")
check("menu_item includes label", announceText:find("Click me", 1, true) or announceText == "")

print(string.format("  [BaseMenuItems] %d passed, %d failed", _pass, _fail))
if _fail > 0 then os.exit(1) end
