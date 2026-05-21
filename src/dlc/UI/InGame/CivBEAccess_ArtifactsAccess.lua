-- CivBEAccess_ArtifactsAccess.lua
-- Accessibility layer for the Artifacts Combiner popup (3-slot artifact combiner).
--
-- Key map (active when Artifacts popup is visible):
--   Up / Down   — cycle through available artifacts in your collection
--   1 / 2 / 3  — place currently focused artifact into slot 1, 2, or 3
--   Ctrl+1/2/3 — clear slot 1, 2, or 3
--   Enter       — combine (when 3 slots filled)
--   Slash       — re-read slots and focused artifact
--   Escape      — handled by original handler (closes popup)
--
-- On show: announces artifact count and reads first artifact.

if CivBEAccess_ArtifactsAccess then return end
CivBEAccess_ArtifactsAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_Shared")
TRACE_LOAD("Artifacts")

-- ── State ─────────────────────────────────────────────────────────────────────
local _artifacts = {}   -- flat list from m_player:GetArtifactData()
local _focus     = 1    -- currently browsed artifact
local _slots     = { nil, nil, nil }   -- artifact index in each slot (nil = empty)
local _visible   = false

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
                    idx         = ad.Index,
                    name        = Locale.ConvertTextKey(info.Description),
                    category    = info.Category,
                    condition   = p:GetArtifactValueAtIndex(ad.Index),
                }
            end
        end
    end)
    if not ok then
        TRACE("Artifacts", "ERROR", "GetArtifactData failed")
    end
end

local function _speakArtifact(a, pos, total)
    if not a then
        Speech.say("No artifacts.", true)
        return
    end
    local msg = string.format("%s. %s condition. Artifact %d of %d.",
        a.name, _conditionLabel(a.condition), pos, total)
    Speech.say(msg, true)
end

local function _speakSlots()
    local parts = {}
    for i = 1, 3 do
        local slotIdx = _slots[i]
        if slotIdx then
            -- Find artifact name by index
            local name = "artifact"
            for _, a in ipairs(_artifacts) do
                if a.idx == slotIdx then name = a.name; break end
            end
            parts[#parts + 1] = "Slot " .. i .. ": " .. name
        else
            parts[#parts + 1] = "Slot " .. i .. ": empty"
        end
    end
    Speech.say(table.concat(parts, ". ") .. ".", true)
end

-- ── On-show ────────────────────────────────────────────────────────────────────

local function _onShow()
    _visible  = true
    _focus    = 1
    _slots    = { nil, nil, nil }
    _buildArtifactList()
    TRACE("Artifacts", "BUILD", "count=%d", #_artifacts)
    TRACE("Artifacts", "SLOTS", "slot1=%s slot2=%s slot3=%s",
        tostring(_slots[1]), tostring(_slots[2]), tostring(_slots[3]))
    local count = #_artifacts
    if count == 0 then
        Speech.say("Artifact Combiner. No artifacts available.", true)
        return
    end
    Speech.say(string.format("Artifact Combiner. %d artifact%s available.", count, count == 1 and "" or "s"), true)
    _speakArtifact(_artifacts[1], 1, count)
end

-- ── Wrap OnInput ───────────────────────────────────────────────────────────────
local _origOnInput = OnInput
local function _myOnInput(uiMsg, wParam, lParam)
    if uiMsg ~= KeyEvents.KeyDown then
        if _origOnInput then return _origOnInput(uiMsg, wParam, lParam) end
        return false
    end
    if not _visible then
        if _origOnInput then return _origOnInput(uiMsg, wParam, lParam) end
        return false
    end

    local ctrl = UIManager:GetControl()
    local nk   = KeyNorm(wParam)

    -- Slash: re-read slots and focused
    if KeyIsSlash(nk) then
        _speakSlots()
        if #_artifacts > 0 then
            _focus = math.max(1, math.min(_focus, #_artifacts))
            _speakArtifact(_artifacts[_focus], _focus, #_artifacts)
        end
        return true
    end

    -- Up: prev artifact
    if KeyIsUp(nk) then
        if #_artifacts > 0 then
            _focus = _focus > 1 and (_focus - 1) or #_artifacts
            _speakArtifact(_artifacts[_focus], _focus, #_artifacts)
        end
        return true
    end

    -- Down: next artifact
    if KeyIsDown(nk) then
        if #_artifacts > 0 then
            _focus = _focus < #_artifacts and (_focus + 1) or 1
            _speakArtifact(_artifacts[_focus], _focus, #_artifacts)
        end
        return true
    end

    -- 1/2/3: place artifact in slot (Ctrl+1/2/3 = clear slot)
    -- Digit keys use numeric comparison (no KeyIs predicate for digits)
    local slotNum = nil
    if nk == 49 or nk == 97  then slotNum = 1 end  -- 1 / numpad 1
    if nk == 50 or nk == 98  then slotNum = 2 end  -- 2 / numpad 2
    if nk == 51 or nk == 99  then slotNum = 3 end  -- 3 / numpad 3
    if slotNum then
        if ctrl then
            -- Clear slot
            _slots[slotNum] = nil
            Speech.say("Slot " .. slotNum .. " cleared.", true)
        else
            if #_artifacts == 0 then
                Speech.say("No artifacts to place.", true)
            else
                local a = _artifacts[_focus]
                _slots[slotNum] = a.idx
                Speech.say(a.name .. " placed in slot " .. slotNum .. ".", true)
            end
        end
        return true
    end

    -- Enter: combine if all 3 slots filled
    if KeyIsEnter(nk) then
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
                Speech.say("Combine failed: " .. tostring(err), true)
            else
                Speech.say("Combining artifacts.", true)
                _visible = false
            end
        else
            Speech.say("Fill all 3 slots before combining.", true)
            _speakSlots()
        end
        return true
    end

    -- Escape: pass through
    if KeyIsEsc(nk) then
        if _origOnInput then return _origOnInput(uiMsg, wParam, lParam) end
        return false
    end

    if _origOnInput then return _origOnInput(uiMsg, wParam, lParam) end
    return false
end

-- Re-register input handler (Initialize() has already registered OnInput)
ContextPtr:SetInputHandler(_myOnInput)

-- ── Wrap OnHide to track visibility ──────────────────────────────────────────
local _origOnHide = OnHide
function OnHide(...)
    _visible = false
    _artifacts = {}
    _slots = { nil, nil, nil }
    if _origOnHide then return _origOnHide(...) end
end

-- Hook Show event — ArtifactsPopup uses SetHideHandler, not SetShowHideHandler.
-- We subscribe to the popup event to detect "show".
Events.SerialEventGameMessagePopup.Add(function(popupInfo)
    if not popupInfo then return end
    -- BUTTONPOPUP_ARTIFACTS_LIBRARY or BUTTONPOPUP_ARTIFACT_ACQUIRED may trigger this
    local lib = ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_ARTIFACTS_LIBRARY
    if lib and popupInfo.Type == lib then
        -- Small delay for UI to settle
        local _w = 0
        ContextPtr:SetUpdate(function(dt)
            _w = _w + dt
            if _w >= 0.15 then
                ContextPtr:ClearUpdate()
                _onShow()
            end
        end)
    end
end)

TRACE("Artifacts", "LOADED", "ok")
