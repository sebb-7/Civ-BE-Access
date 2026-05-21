-- CivBEAccess_VirtuesPopupAccess.lua
-- Keyboard navigation for the Choose Virtue (policy) popup.
-- Injected into VirtuesPopup.lua after ContextPtr:SetInputHandler(InputHandler).
-- Up/Down browse available virtues; Enter selects; second Enter confirms.
-- Escape closes (or cancels confirmation).
if CivBEAccess_VirtuesPopupAccess then return end
CivBEAccess_VirtuesPopupAccess = true

include("CivBEAccess_Speech")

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
        Speech.say("No virtues available.", true)
        return
    end
    local v   = _virtues[_cursor]
    local pos = tostring(_cursor) .. " of " .. tostring(#_virtues)
    Speech.say(pos .. ". " .. v.name, true)
end

-- ── Replace InputHandler with navigation-aware version ───────────────────────
local _origInput = InputHandler
local function _onInput(uiMsg, wParam, lParam)
    if uiMsg ~= KeyEvents.KeyDown then
        if _origInput then return _origInput(uiMsg, wParam, lParam) end
        return false
    end

    local nk = tonumber(wParam) or -1

    -- If the confirm popup is visible, Enter confirms, Escape cancels it.
    local confirmVisible = not Controls.ConfirmPopup:IsHidden()
    if confirmVisible then
        if nk == 13 or nk == 102 or wParam == Keys.VK_RETURN then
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
        elseif wParam == Keys.VK_ESCAPE then
            _pending = nil
            pcall(HideConfirmInteraction)
            return true
        end
        return true
    end

    -- Normal navigation
    -- Up / Left: previous
    if wParam == Keys.VK_UP or wParam == Keys.VK_LEFT then
        if #_virtues > 0 then
            _cursor = ((_cursor - 2) % #_virtues) + 1
            _announceVirtue()
        end
        return true
    end

    -- Down / Right: next
    if wParam == Keys.VK_DOWN or wParam == Keys.VK_RIGHT then
        if #_virtues > 0 then
            _cursor = (_cursor % #_virtues) + 1
            _announceVirtue()
        end
        return true
    end

    -- Enter: select
    if nk == 13 or nk == 102 or wParam == Keys.VK_RETURN then
        if #_virtues > 0 then
            local v = _virtues[_cursor]
            _pending = v
            Speech.say("Select " .. v.name .. ". Press Enter to confirm.", true)
            if v.isRegular then
                pcall(OnVirtueClicked, v.id)
            else
                pcall(OnVirtueRootClicked, v.id)
            end
        end
        return true
    end

    -- Escape: close
    if wParam == Keys.VK_ESCAPE then
        if _origInput then return _origInput(uiMsg, wParam, lParam) end
        return false
    end

    if _origInput then return _origInput(uiMsg, wParam, lParam) end
    return true
end

function InputHandler(uiMsg, wParam, lParam)
    return _onInput(uiMsg, wParam, lParam)
end
ContextPtr:SetInputHandler(InputHandler)

-- ── Announce on popup show ────────────────────────────────────────────────────
local function _onVirtuesPopup(popupInfo)
    if popupInfo.Type ~= ButtonPopupTypes.BUTTONPOPUP_CHOOSEPOLICY then return end
    local ok, err = pcall(function()
        _buildVirtues()
        local count = #_virtues
        if count == 0 then
            Speech.say("Choose virtue. Nothing available.", false)
            return
        end
        Speech.say("Choose virtue. " .. tostring(count) .. " available.", false)
        _announceVirtue()
    end)
    if not ok then
        print("ACCESSIBILITY: ERROR VirtuesPopup show: " .. tostring(err))
    end
end
Events.SerialEventGameMessagePopup.Add(_onVirtuesPopup)

print("ACCESSIBILITY: VirtuesPopupAccess loaded.")
