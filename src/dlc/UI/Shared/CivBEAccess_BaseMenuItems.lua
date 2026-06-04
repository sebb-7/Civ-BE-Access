-- CivBEAccess_BaseMenuItems.lua
-- Polymorphic menu item factories: button, slider, group, checkbox, custom.
-- Each factory returns a plain Lua table with shape accepted by BaseMenu.
--
-- Dependencies: Speech module (for announcements)
-- Exports: Items.button, Items.slider, Items.group, Items.checkbox, Items.custom
-- Utilities: Items.isDisabled, Items.getValueText, Items.focusSpeechData

CivBEAccess_BaseMenuItems = CivBEAccess_BaseMenuItems or {}
local Items = CivBEAccess_BaseMenuItems

local function _copyOptions(target, opts)
    if not opts then return target end
    target.id = opts.id
    target.description = opts.description
    target.descriptionKey = opts.descriptionKey
    target.disabled = opts.disabled
    target.disabledReason = opts.disabledReason
    target.disabledReasonKey = opts.disabledReasonKey
    target.meta = opts.meta
    target.onFocus = opts.onFocus
    target.hotkey = opts.hotkey
    target.largeStep = opts.largeStep
    target.step = opts.step
    target.labelKey = opts.labelKey
    return target
end

function Items.button(label, activate, opts)
    return _copyOptions({
        kind = "item",
        label = label,
        activate = activate,
    }, opts)
end

function Items.slider(label, getValue, setValue, opts)
    return _copyOptions({
        kind = "slider",
        label = label,
        getValue = getValue,
        setValue = setValue,
    }, opts)
end

function Items.submenu(label, build, opts)
    return _copyOptions({
        kind = "submenu",
        label = label,
        build = build,
    }, opts)
end

function Items.tabContainer(id, tabs, opts)
    local m = {
        id = id,
        label = (opts and opts.label) or id,
        labelKey = opts and opts.labelKey,
        description = opts and opts.description,
        descriptionKey = opts and opts.descriptionKey,
        tabs = tabs or {},
    }
    return m
end

function Items.isDisabled(item)
    if not item then return true, "unavailable" end
    if type(item.disabled) == "function" then
        local ok, disabled = pcall(item.disabled)
        if not ok then
            return true, "unavailable"
        end
        if disabled then return true, item.disabledReason or item.disabledReasonKey or "unavailable" end
    elseif item.disabled then
        return true, item.disabledReason or item.disabledReasonKey or "unavailable"
    end
    return false, nil
end

function Items.focusSpeechData(item)
    if not item then return { kind = "empty" } end
    local disabled, reason = Items.isDisabled(item)
    local data = {
        kind = item.kind,
        label = item.label,
        labelKey = item.labelKey,
        disabled = disabled,
        disabledReason = type(reason) == "string" and reason or nil,
        disabledReasonKey = item.disabledReasonKey,
    }
    if item.kind == "slider" and item.getValue then
        local ok, value = pcall(item.getValue)
        if ok then data.sliderValue = value end
    end
    return data
end

print("CivBEAccess dev: BaseMenuItems loaded.")
