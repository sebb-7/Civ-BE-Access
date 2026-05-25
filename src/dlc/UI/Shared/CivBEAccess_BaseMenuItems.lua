-- CivBEAccess_BaseMenuItems.lua
-- Polymorphic menu item factories: button, slider, group, checkbox, custom.
-- Each factory returns a plain Lua table with shape accepted by BaseMenu.
--
-- Dependencies: Speech module (for announcements)
-- Exports: Items.button, Items.slider, Items.group, Items.checkbox, Items.custom
-- Utilities: Items.isDisabled, Items.getValueText, Items.announce
--
-- Usage:
--   local btn = Items.button("Click me", on_click_fn)
--   local sld = Items.slider("Volume", on_change_fn, value_text_fn, opts)
--   local grp = Items.group("Settings", { btn, sld }, opts)

CivBEAccess_BaseMenuItems = CivBEAccess_BaseMenuItems or {}
local Items = CivBEAccess_BaseMenuItems

local function _copyOptions(target, opts)
    if not opts then return target end
    target.id = opts.id
    target.description = opts.description
    target.disabled = opts.disabled
    target.disabledReason = opts.disabledReason
    target.meta = opts.meta
    target.onFocus = opts.onFocus
    target.hotkey = opts.hotkey
    target.largeStep = opts.largeStep
    target.step = opts.step
    return target
end

-- Factory: button/item. Activates on Enter.
function Items.button(label, activate, opts)
    return _copyOptions({
        kind = "item",
        label = label,
        activate = activate,
    }, opts)
end

-- Factory: slider. Adjusts with Left/Right arrow keys.
function Items.slider(label, getValue, setValue, opts)
    return _copyOptions({
        kind = "slider",
        label = label,
        getValue = getValue,
        setValue = setValue,
    }, opts)
end

-- Factory: submenu. Opens a nested menu on Enter or Right arrow.
function Items.submenu(label, build, opts)
    return _copyOptions({
        kind = "submenu",
        label = label,
        build = build,
    }, opts)
end

-- Factory: tab container. Tabs are switched with Tab/Shift-Tab.
function Items.tabContainer(id, tabs, opts)
    local m = {
        id = id,
        label = (opts and opts.label) or id,
        description = opts and opts.description,
        tabs = tabs or {},
    }
    return m
end

-- Utility: is item disabled?
-- Checks both function and static disabled field; returns (disabled, reason).
function Items.isDisabled(item)
    if not item then return true, "No item." end
    if type(item.disabled) == "function" then
        local ok, disabled = pcall(item.disabled)
        if not ok then
            return true, "Unavailable."
        end
        if disabled then return true, item.disabledReason or "Unavailable." end
    elseif item.disabled then
        return true, item.disabledReason or "Unavailable."
    end
    return false, nil
end

-- Utility: get the current display value of a slider item.
-- Returns a string like ". 50%", ready for speech concatenation.
function Items.getValueText(item)
    if not item or item.kind ~= "slider" or not item.getValue then return "" end
    local ok, value = pcall(item.getValue)
    if not ok then
        return ""
    end
    return ". " .. tostring(value)
end

-- Utility: compose full announcement text for an item (label + value + disabled reason).
-- Typically used in speech output.
function Items.announce(item)
    if not item then return "No items." end
    local disabled, reason = Items.isDisabled(item)
    local label = item.label or "Item"
    if disabled then
        local r = reason or "Unavailable."
        return label .. ". " .. r .. Items.getValueText(item)
    end
    return label .. Items.getValueText(item)
end

print("CivBEAccess dev: BaseMenuItems loaded.")
