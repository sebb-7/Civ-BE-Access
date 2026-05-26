-- CivBEAccess_AccessibilityTextService.lua
-- Deduplication, text sanitization, and speech options management.
-- Used by Speech.lua to prevent duplicate announcements and control output detail level.

if AccessibilityTextService then return end

AccessibilityTextService = {}
local ATS = AccessibilityTextService

-- Debug flag: if true, expose raw engine tokens (e.g., "TXT_KEY_*") in speech
ATS.DEBUG_EXPOSE_ENGINE_TOKENS = false

-- ── Deduplication state ────────────────────────────────────────────────────────
local _lastSpokenText = ""
local _lastSpokenTime = 0
local _dedupeThresholdMs = 150  -- texts within 150ms are considered duplicates

-- ── Text preparation ──────────────────────────────────────────────────────────

--- Prepare text for speech: trim whitespace, handle empty strings, resolve keys if needed.
function ATS.PrepareForSpeech(text, opts)
    opts = opts or {}

    if not text or text == "" then
        return nil
    end

    -- Convert to string
    text = tostring(text)

    -- Trim whitespace
    text = text:match("^%s*(.-)%s*$") or ""

    if text == "" then
        return nil
    end

    return text
end

--- Check if this text should be spoken or deduped.
--- Returns true if this text was just spoken and should be skipped.
function ATS.shouldDedupe(text, opts)
    opts = opts or {}

    -- If forceSpeak is set, never dedupe
    if opts.forceSpeak == true then
        return false
    end

    -- Prepare the text
    local prepared = ATS.PrepareForSpeech(text, opts)
    if not prepared then
        return true  -- empty or nil, skip
    end

    -- Simple dedupe: if the exact same text was spoken within the threshold, skip it
    local now = (os.clock and os.clock() or 0) * 1000  -- convert to ms
    if prepared == _lastSpokenText then
        local timeSinceLastSpeak = now - _lastSpokenTime
        if timeSinceLastSpeak < _dedupeThresholdMs then
            return true  -- duplicate, skip
        end
    end

    -- Not a duplicate; update state
    _lastSpokenText = prepared
    _lastSpokenTime = now

    return false  -- should speak
end

--- Reset deduplication state (call when entering a new context/screen).
function ATS.resetDedupe()
    _lastSpokenText = ""
    _lastSpokenTime = 0
end

--- Set the deduplication threshold in milliseconds.
function ATS.setDedupeThreshold(ms)
    _dedupeThresholdMs = math.max(50, math.min(500, tonumber(ms) or 150))
end

print("CivBEAccess dev: AccessibilityTextService loaded.")
