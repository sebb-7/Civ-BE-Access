if Speech then return end

Speech = {}

include("CivBEAccess_AccessibilityTextService")

local ATS = AccessibilityTextService

local _MARKER = "ACCESSIBILITY: "

--- Global speech bus — only one screen may speak when _activeScreen is set.
Speech._activeScreen = nil
Speech._enabled = true

--- Developer-only diagnostics (must never use the ACCESSIBILITY narration prefix).
function Speech.logDev(message)
    print("CivBEAccess dev: " .. tostring(message))
end

--- Optional narrator-side trace (still uses ACCESSIBILITY: — only use for player-directed copy).
function Speech.logNarrationTrace(message)
    print(_MARKER .. "[trace] " .. tostring(message))
end

function Speech.setActiveScreen(screenId)
    Speech._activeScreen = screenId and tostring(screenId) or nil
    if TRACE then
        TRACE("Speech", "SET_SCREEN", tostring(Speech._activeScreen or "nil"))
    end
end

function Speech.clearActiveScreen(screenId)
    screenId = screenId and tostring(screenId) or nil
    if Speech._activeScreen == screenId then
        Speech._activeScreen = nil
        if TRACE then
            TRACE("Speech", "CLEAR_SCREEN", tostring(screenId or "nil"))
        end
    end
end

function Speech.activeScreen()
    return Speech._activeScreen
end

--- Phase 1 alias — `Speech.end` is invalid in Lua (`end` is reserved).
function Speech.releaseActiveScreen(screenId)
    Speech.clearActiveScreen(screenId)
end

function Speech.begin(owner)
    Speech.setActiveScreen(owner)
end

function Speech.activeOwner()
    return Speech._activeScreen
end

function Speech.silenceAll()
    Speech._activeScreen = nil
    local ok, err = pcall(function()
        if tolk then
            tolk.speak("", true)
            tolk.silence()
        end
    end)
    if not ok then
        print("CivBEAccess dev: Speech.silenceAll error: " .. tostring(err))
    end
    if TRACE then
        TRACE("Speech", "SILENCE_ALL", "ok")
    end
end

local function _screenAllows(screenId)
    if not Speech._enabled then
        return false
    end
    if Speech._activeScreen == nil then
        return true
    end
    -- Untagged calls (legacy Speech.say) are always allowed. The active-screen
    -- gate only suppresses *other tagged screens'* deferred callbacks so their
    -- stale announcements don't bleed through; it must not silence the large
    -- body of untagged announcements while a screen is active.
    if screenId == nil then
        return true
    end
    return tostring(screenId) == Speech._activeScreen
end

local function _emit(line, interrupt, screenId)
    if not _screenAllows(screenId) then
        if TRACE then
            TRACE("Speech", "BLOCKED", "screen=%s active=%s text=%s",
                tostring(screenId), tostring(Speech._activeScreen), tostring(line))
        end
        return
    end
    if TRACE then
        TRACE("Speech", "SPEAK", "screen=%s interrupt=%s text=%s",
            tostring(screenId or Speech._activeScreen or "none"),
            tostring(interrupt == true),
            tostring(line))
    end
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
function SpeakAccessible(text, opts)
    opts = opts or {}
    local interrupt = opts.interrupt == true
    if opts.suppressSpeech then return false end
    local screenId = opts._speechScreen
    if not _screenAllows(screenId) then return false end

    local processed = ATS.PrepareForSpeech(text, opts)
    if processed == nil or processed == "" then return false end
    if ATS.shouldDedupe(processed, opts) then return false end

    _emit(processed, interrupt, screenId)
    return true
end

function Speech.say(text, interrupt)
    return SpeakAccessible(text, { interrupt = interrupt == true }) ~= false
end

local _muted = false

function Speech.setMuted(bool)
    _muted = (bool == true)
end

function Speech.isMuted()
    return _muted
end

function Speech.speakInterrupt(text, screenId)
    if _muted then return end
    if not _screenAllows(screenId) then return end
    SpeakAccessible(text, { interrupt = true, _speechScreen = screenId })
end

function Speech.speakQueued(text, screenId)
    if _muted then return end
    if not _screenAllows(screenId) then return end
    SpeakAccessible(text, { interrupt = false, _speechScreen = screenId })
end

--- Rapid focus navigation: log-bridge only (does not call in-process tolk).
--- Proxy monitor / be_listener speak the ACCESSIBILITY line; routing via print
--- avoids Havok OOM on arrow spam. Navigation interrupts (each focus move
--- replaces the previous announcement), so the interrupt hint is true.
function Speech.speakNavigation(text, screenId)
    if _muted then return end
    if not _screenAllows(screenId) then return end
    local processed = ATS.PrepareForSpeech(text, {})
    if processed == nil or processed == "" then return end
    if ATS.shouldDedupe(processed, {}) then return end
    if TRACE then
        TRACE("Speech", "SPEAK", "screen=%s interrupt=true text=%s",
            tostring(screenId or Speech._activeScreen or "none"),
            tostring(processed))
    end
    print(_MARKER .. processed)
end

function Speech.silence()
    local ok, err = pcall(function()
        if tolk then tolk.silence() end
    end)
    if not ok then
        print("CivBEAccess dev: Speech.silence error: " .. tostring(err))
    end
    if TRACE then
        TRACE("Speech", "SILENCE", "screen=%s", tostring(Speech._activeScreen or "none"))
    end
end

function Speech.sayEngineRaw(text, interrupt)
    if not ATS.DEBUG_EXPOSE_ENGINE_TOKENS then
        return SpeakAccessible(text, { interrupt = interrupt == true })
    end
    local line = tostring(text or "")
    if line == "" then return false end
    local intr = interrupt == true
    if not ATS.shouldDedupe(line, { forceSpeak = true }) then end
    _emit(line, intr, nil)
    return true
end

function Speech.is_proxy_loaded()
    if tolk ~= nil then return true end
    if CivBEAccess and CivBEAccess.IsProxyLoaded then
        return CivBEAccess.IsProxyLoaded() == true
    end
    return false
end

Speech.onContextEvent = Speech.onContextEvent or function(...) end

print("CivBEAccess dev: speech module loaded (global bus v3, TRACE interrupt hints).")
