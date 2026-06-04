-- CivBEAccess_VirtuesPopupAccess.lua
-- Keyboard navigation for the Choose Virtue (policy) popup.
-- Injected into VirtuesPopup.lua after ContextPtr:SetInputHandler(InputHandler).
-- Up/Down browse available virtues; Enter selects; second Enter confirms.
-- Escape closes (or cancels confirmation).
if CivBEAccess_VirtuesPopupAccess then return end
CivBEAccess_VirtuesPopupAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Keys")

-- Lazily resolve popup type so we don't read nil if ButtonPopupTypes isn't
-- fully populated at DLC load time (same pattern as ProductionPopupAccess).
local function _getPopupType()
    return ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_CHOOSEPOLICY"]
end

local _virtues = {}   -- { id, name, isRegular }
local _cursor  = 1
local _pending = nil  -- virtue waiting for Enter-confirm

-- ── Build virtue list ─────────────────────────────────────────────────────────
-- Branch-root unlocks first, then individual virtues within unlocked branches.
local function _buildVirtues()
    _virtues = {}
    _cursor  = 1
    _pending = nil

    local player = Players[Game.GetActivePlayer()]
    if not player then return end

    -- Branch kickoffs: unlocking a new virtue tree
    for branch in GameInfo.PolicyBranchTypes() do
        local ok, err = pcall(function()
            if player:CanUnlockPolicyBranch(branch.ID)
               and not player:IsPolicyBranchUnlocked(branch.ID) then
                local policy = branch.FreePolicy and GameInfo.Policies[branch.FreePolicy]
                local name   = policy and Locale.ConvertTextKey(policy.Description)
                               or Locale.ConvertTextKey(branch.Description or branch.Type)
                table.insert(_virtues, { id = branch.ID, name = name, isRegular = false })
            end
        end)
        if not ok then
            print("ACCESSIBILITY: ERROR VirtuesPopup branch: " .. tostring(err))
        end
    end

    -- Individual virtues within branches the player has already opened
    for policy in GameInfo.Policies() do
        local ok, err = pcall(function()
            if player:CanAdoptPolicy(policy.ID) and not player:HasPolicy(policy.ID) then
                local name = Locale.ConvertTextKey(policy.Description)
                table.insert(_virtues, { id = policy.ID, name = name, isRegular = true })
            end
        end)
        if not ok then
            print("ACCESSIBILITY: ERROR VirtuesPopup policy: " .. tostring(err))
        end
    end
end

include("CivBEAccess_ScreenBase")

local function _isConfirmVisible()
    if not Controls or not Controls.ConfirmPopup then return false end
    local ok, hidden = pcall(function() return Controls.ConfirmPopup:IsHidden() end)
    if not ok then return false end
    return hidden == false
end

-- Engine close that respects the sub-dialog. When the Confirm sub-dialog is
-- visible, Escape should cancel only the sub-dialog. Otherwise close the popup.
local function _engineClose()
    if _isConfirmVisible() then
        _pending = nil
        pcall(HideConfirmInteraction)
        return
    end
    pcall(function() UIManager:DequeuePopup(ContextPtr) end)
end

local function _formatFocused(self)
    if #_virtues == 0 then return "" end
    local v = _virtues[self:focus()]
    if not v then return "" end
    return tostring(self:focus()) .. " of " .. tostring(#_virtues) .. ". " .. (v.name or "")
end

local _screen = Screen.new({
    name             = "VirtuesPopup",
    titleText        = "Choose virtue",
    capturesAllInput = true,
    engineClose      = _engineClose,
    buildItems       = function(self)
        _buildVirtues()   -- resets _virtues, _cursor, _pending
        return #_virtues
    end,
    formatFocused = _formatFocused,
    -- When the sub-dialog is visible, intercept Enter to confirm and swallow
    -- all other keys (Escape is handled by the base's wrapped engineClose).
    onExtraKey = function(self, nk, ctrl, shift, alt)
        if not _isConfirmVisible() then return false end
        if KeyIsEnter(nk) then
            if _pending then
                local ok, err = pcall(function()
                    Network.SendUpdatePolicies(_pending.id, _pending.isRegular, true)
                    Events.AudioPlay2DSound("AS2D_INTERFACE_POLICY_CONFIRM")
                end)
                if not ok then print("ACCESSIBILITY: ERROR VirtuesPopup confirm: " .. tostring(err)) end
                _pending = nil
            end
            pcall(HideConfirmInteraction)
            return true
        end
        -- Sub-dialog visible: swallow any other key (don't navigate in background)
        return true
    end,
    selectFocused = function(self)
        if #_virtues == 0 then return end
        local v = _virtues[self:focus()]
        _pending = v
        Speech.announce("overlay_event", { overlayId = "virtues_popup_access", eventId = "select_v_name_press_enter_to_confirm" })
        if v.isRegular then
            local ok, err = pcall(OnVirtueClicked, v.id)
            if not ok then print("ACCESSIBILITY: ERROR VirtuesPopup OnVirtueClicked: " .. tostring(err)) end
        else
            local ok, err = pcall(OnVirtueRootClicked, v.id)
            if not ok then print("ACCESSIBILITY: ERROR VirtuesPopup OnVirtueRootClicked: " .. tostring(err)) end
        end
    end,
})

-- ── Popup show / close ────────────────────────────────────────────────────────
local _pushed = false

local function _releaseVirtuesScreen()
    if _screen._pushed or _pushed then
        _screen:close()
    end
    _pushed = false
end

local function _onVirtuesPopup(popupInfo)
    local pt = _getPopupType()
    if pt == nil or popupInfo.Type ~= pt then return end
    if _pushed then return end
    _screen:open()
    _pushed = true
end
Events.SerialEventGameMessagePopup.Add(_onVirtuesPopup)

-- ProductionPopupAccess pattern: release HandlerStack + Foreground when the
-- engine closes the popup. Without this, Virtues stays on the stack as a ghost
-- handler and the next overlay / second open can fault during native teardown.
local _origOnClose = OnClose
function OnClose(...)
    _releaseVirtuesScreen()
    if _origOnClose then return _origOnClose(...) end
end

local _origShowHide = ShowHideHandler
function ShowHideHandler(isHide, isInit)
    if _origShowHide then
        pcall(_origShowHide, isHide, isInit)
    end
    if isHide and not isInit then
        _releaseVirtuesScreen()
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

-- Deferred install: avoid double-call during popup init.
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() HandlerStack.install() end)
end)

print("ACCESSIBILITY: VirtuesPopupAccess loaded (Screen base).")
