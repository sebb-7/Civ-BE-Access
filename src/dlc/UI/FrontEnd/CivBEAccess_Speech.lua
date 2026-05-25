if Speech then return end

Speech = {}

include("CivBEAccess_AccessibilityTextService")

local ATS = AccessibilityTextService

local _MARKER = "ACCESSIBILITY: "

--- Developer-only diagnostics (must never use the ACCESSIBILITY narration prefix).
function Speech.logDev(message)
    print("CivBEAccess dev: " .. tostring(message))
end

--- Optional narrator-side trace (still uses ACCESSIBILITY: — only use for player-directed copy).
function Speech.logNarrationTrace(message)
    print(_MARKER .. "[trace] " .. tostring(message))
end

local function _emit(line, interrupt)
    local intr = interrupt == true
    local ok, err = pcall(function()
        if tolk then tolk.speak(line, intr) end
    end)
    if not ok then
        print("CivBEAccess dev: Speech emit tolk error: " .. tostring(err))
    end

    if not tolk then
        local ok2, err2 = pcall(function()
            if CivBEAccess and CivBEAccess.SpeakDirect then
                CivBEAccess.SpeakDirect(line, intr)
            end
        end)
        if not ok2 then
            print("CivBEAccess dev: Speech emit SpeakDirect error: " .. tostring(err2))
        end
    end

    print(_MARKER .. line)
end

--- Unified gameplay speech entry — mandatory path for audible UI strings.
--- options: interrupt, dedupe / forceSpeak, localize, semantic, detail / verbose / help controls
function SpeakAccessible(text, opts)
    opts = opts or {}
    local interrupt = opts.interrupt == true
    if opts.suppressSpeech then return false end

    local processed = ATS.PrepareForSpeech(text, opts)
    if processed == nil or processed == "" then return false end
    if ATS.shouldDedupe(processed, opts) then return false end

    _emit(processed, interrupt)
    return true
end

function Speech.say(text, interrupt)
    --- Back-compat: Speech.say(msg, interrupt) routes through SpeakAccessible defaults.
    return SpeakAccessible(text, { interrupt = interrupt == true }) ~= false
end

-- ── Mute support ──────────────────────────────────────────────────────────────
local _muted = false

--- Silence all speech output without affecting queue/interrupt semantics.
--- Both speakInterrupt and speakQueued are no-ops when muted.
function Speech.setMuted(bool)
    _muted = (bool == true)
end

function Speech.isMuted()
    return _muted
end

-- ── Named speech API (replaces Speech.say boolean) ────────────────────────────

--- Interrupt-mode speech. Cuts off prior speech immediately.
--- Use for: navigation moves, focus changes, mode announcements.
function Speech.speakInterrupt(text)
    if _muted then return end
    SpeakAccessible(text, { interrupt = true })
end

--- Queued speech. Appends after prior speech.
--- Use for: supplementary detail, turn counts, secondary stats.
function Speech.speakQueued(text)
    if _muted then return end
    SpeakAccessible(text, { interrupt = false })
end

function Speech.silence()
    local ok, err = pcall(function()
        if tolk then tolk.silence() end
    end)
    if not ok then
        print("CivBEAccess dev: Speech.silence error: " .. tostring(err))
    end
end

--- Emergency hook for diagnostics or tool screens that intentionally bypass sanitization (rare).
function Speech.sayEngineRaw(text, interrupt)
    if not ATS.DEBUG_EXPOSE_ENGINE_TOKENS then
        return SpeakAccessible(text, { interrupt = interrupt == true })
    end
    local line = tostring(text or "")
    if line == "" then return false end
    local intr = interrupt == true
    if not ATS.shouldDedupe(line, { forceSpeak = true }) then end
    _emit(line, intr)
    return true
end

function Speech.is_proxy_loaded()
    if tolk ~= nil then return true end
    if CivBEAccess and CivBEAccess.IsProxyLoaded then
        return CivBEAccess.IsProxyLoaded() == true
    end
    return false
end

--- Wiring hook for InteractionContext diagnostics (filled by CivBEAccess_InteractionContext when loaded).
Speech.onContextEvent = Speech.onContextEvent or function(...) end

print("CivBEAccess dev: speech module loaded.")
