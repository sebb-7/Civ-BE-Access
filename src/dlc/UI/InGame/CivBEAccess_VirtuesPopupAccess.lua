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

local _pushed  = false   -- guard: event may fire more than once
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

local function _announceVirtue()
    if #_virtues == 0 then
        Speech.speakInterrupt("No virtues available.")
        return
    end
    local v   = _virtues[_cursor]
    local pos = tostring(_cursor) .. " of " .. tostring(#_virtues)
    Speech.speakInterrupt(pos .. ". " .. v.name)
end

-- ── Handler ───────────────────────────────────────────────────────────────────
local _handler = {
    name             = "VirtuesPopup",
    capturesAllInput = true,
    passthroughKeys  = { [27] = true },   -- VK_ESCAPE passes through when confirm not visible
    handleKey        = function(self, nk, ctrl, shift, alt)
        -- If the confirm popup is visible, Enter confirms, Escape cancels it.
        local hidden = true
        if Controls.ConfirmPopup then
            local ok, v = pcall(function() return Controls.ConfirmPopup:IsHidden() end)
            if ok then hidden = v end
        end
        local confirmVisible = not hidden
        if confirmVisible then
            if KeyIsEnter(nk) then
                if _pending then
                    local ok, err = pcall(function()
                        Network.SendUpdatePolicies(_pending.id, _pending.isRegular, true)
                        Events.AudioPlay2DSound("AS2D_INTERFACE_POLICY_CONFIRM")
                    end)
                    if not ok then
                        print("ACCESSIBILITY: ERROR VirtuesPopup confirm: " .. tostring(err))
                    end
                    _pending = nil
                end
                pcall(HideConfirmInteraction)
                return true
            elseif KeyIsEsc(nk) then
                _pending = nil
                pcall(HideConfirmInteraction)
                return true
            end
            return true   -- swallow other keys while confirm is up
        end

        -- Up / Left: previous
        if KeyIsUp(nk) or KeyIsLeft(nk) then
            if #_virtues > 0 then
                _cursor = ((_cursor - 2) % #_virtues) + 1
                _announceVirtue()
            end
            return true
        end

        -- Down / Right: next
        if KeyIsDown(nk) or KeyIsRight(nk) then
            if #_virtues > 0 then
                _cursor = (_cursor % #_virtues) + 1
                _announceVirtue()
            end
            return true
        end

        -- Enter: select (triggers confirm popup)
        if KeyIsEnter(nk) then
            if #_virtues > 0 then
                local v = _virtues[_cursor]
                _pending = v
                Speech.speakInterrupt("Select " .. v.name .. ". Press Enter to confirm.")
                if v.isRegular then
                    local ok, err = pcall(OnVirtueClicked, v.id)
                    if not ok then print("ACCESSIBILITY: ERROR VirtuesPopup OnVirtueClicked: " .. tostring(err)) end
                else
                    local ok, err = pcall(OnVirtueRootClicked, v.id)
                    if not ok then print("ACCESSIBILITY: ERROR VirtuesPopup OnVirtueRootClicked: " .. tostring(err)) end
                end
            end
            return true
        end

        -- Escape: pass through to engine close
        if KeyIsEsc(nk) then
            HandlerStack.pop("VirtuesPopup")
            _pushed = false
            return false
        end

        return false
    end,
}

-- ── Announce on popup show ────────────────────────────────────────────────────
local function _onVirtuesPopup(popupInfo)
    local pt = _getPopupType()
    if pt == nil or popupInfo.Type ~= pt then return end
    if _pushed then return end   -- guard: event fires once but double-check
    local ok, err = pcall(function()
        _buildVirtues()
        local count = #_virtues
        if count == 0 then
            Speech.speakQueued("Choose virtue. Nothing available.")
            return
        end
        Speech.speakQueued("Choose virtue. " .. tostring(count) .. " available.")
        _announceVirtue()
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR VirtuesPopup show: " .. tostring(err))
    end
    HandlerStack.push(_handler)
    _pushed = true
end
Events.SerialEventGameMessagePopup.Add(_onVirtuesPopup)
-- Deferred install: avoid double-call during popup init (base file calls SetInputHandler
-- before our include; second call at load time corrupts the preprocessor list → crash).
-- CivBEAccess_GameReady fires from LoadScreenClose after all InGame UI is initialised.
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function()
        HandlerStack.install()
    end)
end)

print("ACCESSIBILITY: VirtuesPopupAccess loaded.")
