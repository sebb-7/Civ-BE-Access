-- CivBEAccess_ArtifactsAccess.lua
-- Accessibility layer for the Artifacts Combiner popup (3-slot artifact combiner).
--
-- NOTE: This popup is event-driven (Events.SerialEventGameMessagePopup + OnHide),
-- NOT ShowHideHandler-based. Screen.new is used but wired to the event callbacks
-- rather than a ShowHideHandler shell. This is a Phase-C-style popup hosted in a
-- Phase-B migration slot; the event wiring is preserved from the original.
--
-- Key map (active when Artifacts popup is visible):
--   Up / Down   -- cycle through available artifacts in your collection
--   1 / 2 / 3  -- place currently focused artifact into slot 1, 2, or 3
--   Ctrl+1/2/3 -- clear slot 1, 2, or 3
--   Enter       -- combine (when 3 slots filled) or read slot state
--   Slash       -- re-read slots and focused artifact (base Slash handler)
--   Escape      -- close screen (base Escape handler)
--
-- On show: announces artifact count and reads first artifact.

if CivBEAccess_ArtifactsAccess then return end
CivBEAccess_ArtifactsAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_Shared")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_ScreenBase")
TRACE_LOAD("Artifacts")

-- ── State ─────────────────────────────────────────────────────────────────────
local _artifacts = {}              -- flat list from player:GetArtifactData()
local _slots     = { nil, nil, nil }  -- artifact .idx placed in each slot

-- ── Helpers ───────────────────────────────────────────────────────────────────

local function _player()
    if m_player then return m_player end
    local ok, p = pcall(function() return Players[Game.GetActivePlayer()] end)
    return ok and p or nil
end

local function _conditionLabel(cond)
    local labels = { [0] = "poor", [1] = "average", [2] = "good" }
    return labels[cond] or tostring(cond)
end

local function _buildArtifactList()
    _artifacts = {}
    local p = _player()
    if not p then return end
    local ok = pcall(function()
        local raw = p:GetArtifactData()
        for _, ad in ipairs(raw) do
            local info = GameInfo.Artifacts[ad.Type]
            if info then
                _artifacts[#_artifacts + 1] = {
                    idx       = ad.Index,
                    name      = Locale.ConvertTextKey(info.Description),
                    category  = info.Category,
                    condition = p:GetArtifactValueAtIndex(ad.Index),
                }
            end
        end
    end)
    if not ok then
        TRACE("Artifacts", "ERROR", "GetArtifactData failed")
    end
end

local function _speakSlots()
    local parts = {}
    for i = 1, 3 do
        local slotIdx = _slots[i]
        if slotIdx then
            local name = "artifact"
            for _, a in ipairs(_artifacts) do
                if a.idx == slotIdx then name = a.name; break end
            end
            parts[#parts + 1] = "Slot " .. i .. ": " .. name
        else
            parts[#parts + 1] = "Slot " .. i .. ": empty"
        end
    end
    Speech.announce("overlay_event", { overlayId = "artifacts_access", eventId = "dynamic", payload = { expr = table.concat(parts, ". ") .. "." } })
end

-- ── Screen instance ───────────────────────────────────────────────────────────

local _screen = Screen.new({
    name         = "Artifacts",
    titleText    = "Artifacts",
    afterHideKey = "artifacts",
    engineClose  = function()
        -- Artifacts popup uses UIManager:DequeuePopup; OnClose may not exist.
        -- Fall back to the HandlerStack pop path (OnHide handles it).
    end,

    buildItems = function(self)
        _slots = { nil, nil, nil }
        _buildArtifactList()
        TRACE("Artifacts", "BUILD", "count=%d", #_artifacts)
        return #_artifacts
    end,

    formatFocused = function(self)
        local idx = self:focus()
        local a   = _artifacts[idx]
        if not a then return "No artifacts." end
        return string.format("%s. %s condition. Artifact %d of %d.",
            a.name, _conditionLabel(a.condition), idx, #_artifacts)
    end,

    -- Enter: combine if 3 slots filled; otherwise read slot state.
    selectFocused = function(self)
        local allFilled = _slots[1] and _slots[2] and _slots[3]
        if allFilled then
            local ok, err = pcall(function()
                for slotNum = 1, 3 do
                    local targetIdx = _slots[slotNum]
                    for _, a in ipairs(_artifacts) do
                        if a.idx == targetIdx then
                            OnClickDropArea(slotNum)
                            break
                        end
                    end
                end
                OnClickCombine()
            end)
            if not ok then
                print("ACCESSIBILITY: ERROR Artifacts combine: " .. tostring(err))
                Speech.announce("overlay_event", { overlayId = "artifacts_access", eventId = "combine_failed" })
            else
                Speech.announce("overlay_event", { overlayId = "artifacts_access", eventId = "combining_artifacts" })
            end
        else
            _speakSlots()
        end
    end,

    -- Slash re-reads slots then focused artifact.
    -- Override to also call _speakSlots (base Slash only calls speakFocused).
    onExtraKey = function(self, nk, ctrl, shift, alt)
        -- Digit keys: place or clear slots.
        local slotNum = nil
        if nk == 49 or nk == 97  then slotNum = 1 end  -- 1 / numpad 1
        if nk == 50 or nk == 98  then slotNum = 2 end  -- 2 / numpad 2
        if nk == 51 or nk == 99  then slotNum = 3 end  -- 3 / numpad 3
        if slotNum then
            if ctrl then
                _slots[slotNum] = nil
                Speech.announce("overlay_event", { overlayId = "artifacts_access", eventId = "slot_slotnum_cleared" })
            else
                if #_artifacts == 0 then
                    Speech.announce("overlay_event", { overlayId = "artifacts_access", eventId = "no_artifacts_to_place" })
                else
                    local a = _artifacts[self:focus()]
                    _slots[slotNum] = a.idx
                    Speech.announce("overlay_event", { overlayId = "artifacts_access", eventId = "dynamic", payload = { expr = a.name .. " placed in slot " .. slotNum .. "." } })
                end
            end
            return true
        end

        return false
    end,

    onTeardown = function(self)
        _artifacts = {}
        _slots = { nil, nil, nil }
        TRACE("Artifacts", "HIDE", "ok")
    end,
})

-- ── Wrap OnHide to close screen ───────────────────────────────────────────────
local _origOnHide = OnHide
function OnHide(...)
    _screen:close()
    if _origOnHide then return _origOnHide(...) end
end

-- Hook show event — ArtifactsPopup uses SetHideHandler, not SetShowHideHandler.
-- Subscribe to the popup event to detect "show".
Events.SerialEventGameMessagePopup.Add(function(popupInfo)
    if not popupInfo then return end
    local lib = ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_ARTIFACTS_LIBRARY
    if lib and popupInfo.Type == lib then
        -- Small delay for UI to settle before announcing.
        local _w = 0
        ContextPtr:SetUpdate(function(dt)
            _w = _w + dt
            if _w >= 0.15 then
                ContextPtr:ClearUpdate()
                _screen:open()
            end
        end)
    end
end)

TRACE("Artifacts", "LOADED", "ok")
