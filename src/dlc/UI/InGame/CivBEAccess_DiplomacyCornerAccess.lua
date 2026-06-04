-- CivBEAccess_DiplomacyCornerAccess.lua
-- Accessibility layer for the in-game Diplomacy Corner (sponsor relations banner).
-- Announces Fear and Respect stages when player navigates through sponsors.
--
-- The DiploCorner is a small HUD element showing the player's sponsor and their
-- diplomatic relationship. On sponsor change or explicit request, announces:
--   "[Sponsor name]. Fear: [stage]. Respect: [stage]."
-- Example: "Kozlov. Fear: Terrified. Respect: Esteemed."

if CivBEAccess_DiplomacyCornerAccess then return end
CivBEAccess_DiplomacyCornerAccess = true

include("CivBEAccess_Speech")
TRACE_LOAD("DiploCorner")

-- ── Stage type to human-readable label conversion ────────────────────────────
-- Maps STAGE_* type strings to readable labels for announcement.
local _stage_labels = {
    STAGE_TERROR      = "Terror",
    STAGE_FEAR        = "Fear",
    STAGE_NERVOUS     = "Nervous",
    STAGE_NEUTRAL     = "Neutral",
    STAGE_RESPECT     = "Respect",
    STAGE_ESTEEM      = "Esteem",
    STAGE_CONTEMPT    = "Contempt",
    STAGE_DISRESPECT  = "Disrespect",
}

-- Public API for testing: convert stage type string to label
function DiplomacyCornerAccess_stageTypeToLabel(stageType)
    return _stage_labels[stageType] or stageType
end

-- ── Fear and Respect lookup ────────────────────────────────────────────────
-- Returns a table with fear and respect labels for a given player.
-- fearLabel: readable fear stage label (or nil if no fear stage)
-- respectLabel: readable respect stage label (or nil if no respect stage)
local function _getFearAndRespectLabels(targetPlayerID, observerPlayerID)
    local result = { fear = nil, respect = nil }

    if not targetPlayerID or targetPlayerID < 0 then
        return result
    end

    local ok = pcall(function()
        -- Get Fear stage
        local fearStageID = Players[targetPlayerID]:GetFearStage(observerPlayerID)
        if fearStageID then
            local fearStage = GameInfo.Stages[fearStageID]
            if fearStage and fearStage.Type then
                result.fear = DiplomacyCornerAccess_stageTypeToLabel(fearStage.Type)
            end
        end

        -- Get Respect stage
        local respectStageID = Players[targetPlayerID]:GetRespectStage(observerPlayerID)
        if respectStageID then
            local respectStage = GameInfo.Stages[respectStageID]
            if respectStage and respectStage.Type then
                result.respect = DiplomacyCornerAccess_stageTypeToLabel(respectStage.Type)
            end
        end
    end)

    if not ok then
        TRACE("DiploCorner", "ERROR", "Fear/Respect lookup failed for player %d", targetPlayerID)
    end

    return result
end

-- Expose for testing
DiplomacyCornerAccess = {
    stageTypeToLabel = DiplomacyCornerAccess_stageTypeToLabel,
    getFearAndRespectLabels = _getFearAndRespectLabels,
}

-- ── Announcement composition ─────────────────────────────────────────────────
-- Composes the full announcement for a sponsor with Fear and Respect included.
local function _composeAnnouncementForSponsor(sponsorPlayerID)
    local announcement = ""

    local ok = pcall(function()
        -- Get sponsor name
        local sponsor = Players[sponsorPlayerID]
        if not sponsor then
            announcement = "Unknown sponsor."
            return
        end

        local name = sponsor:GetName() or "Unknown"
        announcement = name

        -- Get Fear and Respect labels
        local observerID = Game.GetActivePlayer()
        local fearRespect = _getFearAndRespectLabels(sponsorPlayerID, observerID)

        -- Append Fear
        if fearRespect.fear then
            announcement = announcement .. ". Fear: " .. fearRespect.fear
        end

        -- Append Respect
        if fearRespect.respect then
            announcement = announcement .. ". Respect: " .. fearRespect.respect
        end

        announcement = announcement .. "."
    end)

    if not ok then
        announcement = "Sponsor announcement failed."
        print("ACCESSIBILITY: ERROR DiploCorner composeAnnouncementForSponsor: " .. tostring(announcement))
    end

    return announcement
end

-- Expose for testing
DiplomacyCornerAccess.composeAnnouncementForSponsor = _composeAnnouncementForSponsor

-- ── Public API for DiploCorner speaker ──────────────────────────────────────
-- Called when player navigates or requests sponsor information.
function DiplomacyCornerAccess_AnnounceSponsor(sponsorPlayerID)
    local announcement = _composeAnnouncementForSponsor(sponsorPlayerID)
    Speech.announce("overlay_event", { overlayId = "diplomacy_corner_access", eventId = "dynamic", payload = { expr = announcement } })
    TRACE("DiploCorner", "SPONSOR", "player=%d msg=%s", sponsorPlayerID, announcement)
end

TRACE("DiploCorner", "LOADED", "ok")
