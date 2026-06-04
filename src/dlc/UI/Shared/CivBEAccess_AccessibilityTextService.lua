-- CivBEAccess_AccessibilityTextService.lua
-- Accessibility presentation pipeline: localize → markup strip → semantics → leakage guard.
-- Intentionally TTS-agnostic — delivery lives in Speech.say / SpeakAccessible.
if AccessibilityTextService then return end
AccessibilityTextService = {}

local ATS = AccessibilityTextService

include("CivBEAccess_AccessibilitySemanticResolver")
pcall(function() include("CivBE_LocalizationIndex") end)

--- Backward compatibility: inline semantic replacements use resolver engine labels.
ATS.SemanticTerms = AccessibilitySemanticResolver.EngineLabels

ATS.DEDUP_MS = 720
ATS.DEBUG_EXPOSE_ENGINE_TOKENS = false
ATS.UNKNOWN_KEY_LOG = true

local _resolutionStats = { semantic = 0, index = 0, locale = 0, heuristic = 0, scrub = 0 }

local _verbosity = "concise"

local _resolveCache = {}
local _resolveCacheEntries = 0
local _cacheCap = 4000

local _dedupeLine, _dedupeTickMs = nil, nil

local function _diag(msg)
    print("CivBEAccess dev: A11YTXT " .. tostring(msg))
end

local function _bump(kind)
    if _resolutionStats[kind] ~= nil then
        _resolutionStats[kind] = (_resolutionStats[kind] or 0) + 1
    end
end

function ATS.getResolutionStats()
    return _resolutionStats
end

function ATS.resetResolutionStats()
    _resolutionStats = { semantic = 0, index = 0, locale = 0, heuristic = 0, scrub = 0 }
end

local function _tickMs()
    if CivBEAccess and CivBEAccess.GetTickCount then
        return CivBEAccess.GetTickCount()
    end
    return 0
end

function ATS.setVerbosityTier(tier)
    _verbosity = (tier == "verbose") and "verbose" or "concise"
end

function ATS.getVerbosityTier()
    return _verbosity
end

function ATS.isVerboseTier()
    return _verbosity == "verbose"
end

local function _cachePut(key, value)
    if _resolveCacheEntries >= _cacheCap then
        _resolveCache = {}
        _resolveCacheEntries = 0
        _diag("localization cache flushed (capacity)")
    end
    if _resolveCache[key] == nil then
        _resolveCacheEntries = _resolveCacheEntries + 1
    end
    _resolveCache[key] = value
end

local function _patEscape(k)
    return (k:gsub("([^%w_])", "%%%1"))
end

local function _localizationIndexText(key)
    if not CivBE_LocalizationIndex or key == nil or key == "" then return nil end
    local row = CivBE_LocalizationIndex[key]
    if type(row) ~= "table" then return nil end
    local t = row.text
    if type(t) ~= "string" or t == "" then return nil end
    return t
end

--- Deterministic title-style words from FIRAXIS-style identifiers (underscore segments).
local function _deterministicFriendlyFromReservedKey(tok)
    local suf =
        tok:match("^TXT_KEY_(.+)$")
        or tok:match("^MISSION_(.+)$")
        or tok:match("^COMMAND_(.+)$")
        or tok:match("^INTERFACEMODE_(.+)$")
    if not suf then return nil end
    local pieces = {}
    for chunk in suf:gmatch("[^_]+") do
        chunk = chunk:lower()
        if chunk ~= "" then
            pieces[#pieces + 1] = chunk:sub(1, 1):upper() .. chunk:sub(2)
        end
    end
    if #pieces == 0 then return nil end
    return table.concat(pieces, " ")
end

local function _isResolvableWholeKey(s)
    if s == nil then return false end
    return s:match("^TXT_KEY_[%w_]+$") ~= nil
        or s:match("^MISSION_[%w_]+$") ~= nil
        or s:match("^COMMAND_[%w_]+$") ~= nil
        or s:match("^INTERFACEMODE_[%w_]+$") ~= nil
end

--- Replace embedded FIRAXIS keys / enums anywhere in a sentence via ResolveText.
function ATS.normalizeLocalizationTokens(seg)
    if seg == nil or seg == "" then return seg end
    local out = tostring(seg)
    local pats = {
        "(TXT_KEY_[%w][%w_]*)",
        "(INTERFACEMODE_[%u][%u%d_]*)",
        "(MISSION_[%u][%u%d_]*)",
        "(COMMAND_[%u][%u%d_]*)",
    }
    for _, pat in ipairs(pats) do
        out = out:gsub(pat, function(tok)
            if _isResolvableWholeKey(tok) then
                return ATS.ResolveText(tok)
            end
            return tok
        end)
    end
    return out
end

--- Patterns that must never reach the player (sanitized narration checks).
function ATS.IsLeakSuspect(text)
    if not text or text == "" then return false end
    local s = tostring(text)
    if s:find("TXT_KEY_", 1, true) then return true end
    if s:find("INTERFACEMODE_", 1, true) then return true end
    if s:find("MISSION_", 1, true) then return true end
    if s:find("COMMAND_", 1, true) then return true end
    if s:match("^%u[%u%d_]+$") and s:find("_", 1, true) and #s >= 6 then
        return true
    end
    if s:find("ButtonPopup", 1, true) and s:find("Data", 1, true) then return true end
    if s:match("type%s*=%s*%d+") and s:lower():find("popup", 1, true) then return true end
    return false
end

function ATS.ResolveText(value)
    if value == nil then return "" end
    local raw = tostring(value)
    if raw == "" then return "" end
    raw = raw:match("^%s*(.-)%s*$") or raw

    local cached = _resolveCache[raw]
    if cached ~= nil then
        return cached
    end

    if not _isResolvableWholeKey(raw) then
        _cachePut(raw, raw)
        return raw
    end

    local isEngine =
        raw:match("^MISSION_[%w]+$") ~= nil or raw:match("^COMMAND_[%w]+$") ~= nil
            or raw:match("^INTERFACEMODE_[%w]+$") ~= nil

    --- 1 — Semantic resolver (engine enums).
    local resolved
    local sem = AccessibilitySemanticResolver and AccessibilitySemanticResolver.resolveEngineToken(raw) or nil
    if sem and sem ~= "" then
        resolved = sem
        _bump("semantic")
    end

    --- 2 — Offline localization index (TXT_KEY first; engine enums via TXT_KEY_ prefix).
    if resolved == nil then
        if raw:match("^TXT_KEY_") then
            local ix = _localizationIndexText(raw)
            if ix then
                resolved = ix
                _bump("index")
            end
        elseif isEngine then
            local ix2 = _localizationIndexText("TXT_KEY_" .. raw)
            if ix2 then
                resolved = ix2
                _bump("index")
            end
        end
    end

    --- 3 — Runtime Locale.ConvertTextKey fallback.
    if resolved == nil or resolved == raw then
        local locale = Locale
        if locale and locale.ConvertTextKey then
            local tryKeys = {}
            local n = 0
            if raw:match("^TXT_KEY_") then
                n = n + 1
                tryKeys[n] = raw
            else
                n = n + 1
                tryKeys[n] = "TXT_KEY_" .. raw
                n = n + 1
                tryKeys[n] = raw
            end
            for i = 1, n do
                local kk = tryKeys[i]
                local ok, maybe = pcall(function() return locale.ConvertTextKey(kk) end)
                if ok and maybe and maybe ~= "" and maybe ~= kk and maybe ~= raw then
                    resolved = maybe
                    _bump("locale")
                    break
                end
            end
        end
    end

    --- 4 — Deterministic humanization (never return raw FIRAXIS identifiers to speech consumers).
    if resolved == nil or resolved == raw then
        local hint = _deterministicFriendlyFromReservedKey(raw)
        if hint then
            resolved = hint
            _bump("heuristic")
        elseif ATS.UNKNOWN_KEY_LOG then
            _diag("localization miss token=" .. raw .. " fallback=unknown_action")
        end
        if resolved == nil or resolved == raw then
            resolved = "Unknown action"
        end
    end

    if not ATS.DEBUG_EXPOSE_ENGINE_TOKENS and ATS.IsLeakSuspect(resolved) then
        local salvage = _deterministicFriendlyFromReservedKey(raw) or _deterministicFriendlyFromReservedKey(resolved)
            or "Unknown action"
        resolved = salvage
        _bump("scrub")
        _diag("LEAK_SCRUB token=" .. tostring(raw) .. " salvaged=" .. tostring(salvage))
    end

    _cachePut(raw, resolved)
    return resolved
end

--- Structural cleanup only — preserves capitalization for SemanticTerms passes.
function ATS.SanitizeText(text)
    if text == nil then return "" end
    local s = tostring(text)
    if s == "" then return "" end

    s = s:gsub("%[%[NEWLINE%]%]", " ")
    s = s:gsub("%[NEWLINE%]", " ")
    s = s:gsub("%[%[ICON_[^%]]+%]%]", " ")
    s = s:gsub("%[ICON_[^%]]+%]%s*", " ")

    s = s:gsub("</?%w+[^>]*>", " ")

    local safety = 0
    repeat
        safety = safety + 1
        local before = s
        s = s:gsub("%[COLOR_[^%]]*%]", "")
        s = s:gsub("%[ENDCOLOR%]", "")
        s = s:gsub("%[COLOR:%d+:%d+:%d+:%d+%]", "")
        -- Do NOT blanket-remove [FOO] placeholders (can fuse adjoining words).
        -- Remaining markup is flattened to spaces via control-char / whitespace normalization only.
        s = s:gsub("[%c]+", " ")
        s = s:gsub("%s+", " ")
        if s == before or safety > 32 then break end
    until false

    --- Collapse orphaned "+ +" from icon stripping
    s = s:gsub("^%+%s*", "")
    s = ATS.EnsureReadableSpacing(s)
    return s
end

--- Preserve word boundaries; only trim and collapse redundant whitespace/control chars.
--- No global punctuation stripping, no camel-splitting guesses (risky), no removal of [. , ] between words.
function ATS.EnsureReadableSpacing(s)
    if s == nil or s == "" then return "" end
    local t = tostring(s)
    t = t:gsub("[%c]+", " ")
    t = t:gsub("%s+", " ")
    -- Collapse stutter sentence boundaries (e.g. "Desert.. Flood Plains." from ". " joins).
    local safety = 0
    repeat
        safety = safety + 1
        local before = t
        t = t:gsub("%.%.+", ".")
        t = t:gsub("%.%s+%.", ". ")
        t = t:gsub(",%s*,", ", ")
        if t == before then break end
    until safety > 8
    return t:match("^%s*(.-)%s*$") or t
end

function ATS.ApplySemanticNormalization(text)
    if not text or text == "" then return text end
    local keys = {}
    for k, _ in pairs(ATS.SemanticTerms) do
        keys[#keys + 1] = k
    end
    table.sort(keys, function(a, b) return #a > #b end)

    local t = text
    for _, k in ipairs(keys) do
        local v = ATS.SemanticTerms[k]
        local pk = _patEscape(k)

        --- Head / interior / tail word-bound replacements (identifiers only).
        t = t:gsub("^" .. pk .. "([^%w_]|$)", v .. "%1")
        t = t:gsub("([^%w_])" .. pk .. "$", "%1" .. v)
        t = t:gsub("([^%w_])" .. pk .. "([^%w_])", "%1" .. v .. "%2")
    end

    return t
end

local function _stripLeakSuffixes(s)
    local patterns = {
        " INTERFACEMODE_[A-Z0-9_]+",
        " MISSION_[A-Z0-9_]+",
        " COMMAND_[A-Z0-9_]+",
        "^INTERFACEMODE_[A-Z0-9_]+$",
        "^MISSION_[A-Z0-9_]+$",
        "^COMMAND_[A-Z0-9_]+$",
        " ActionSubTypes%.[A-Z0-9_]+",
        " TXT_KEY_[A-Z0-9_]+",
    }
    local r = s
    for _, p in ipairs(patterns) do
        r = r:gsub(p, "")
    end
    return ATS.EnsureReadableSpacing(r)
end

function ATS.PrepareForSpeech(raw, opts)
    opts = opts or {}
    local s = tostring(raw or "")
    if s == "" then return "" end

    if opts.skipPipeline == true then
        local trimmed = (s:match("^%s*(.-)%s*$") or s)
        if opts.localize ~= false then
            if _isResolvableWholeKey(trimmed) then
                s = ATS.ResolveText(trimmed)
            else
                s = ATS.normalizeLocalizationTokens(trimmed)
            end
        end
        -- Defense-in-depth: strip color/icon markup even on the fast path so a
        -- future caller passing raw game text through speakNavigation does not
        -- leak "[COLOR_WARNING_TEXT]" into the screen reader. The full pipeline
        -- (SanitizeText) does more — newline/HTML/tooltip handling — but at
        -- minimum no color/icon tag survives any path now.
        s = s:gsub("%[COLOR_[^%]]*%]", "")
        s = s:gsub("%[ENDCOLOR%]", "")
        s = s:gsub("%[COLOR:%d+:%d+:%d+:%d+%]", "")
        s = s:gsub("%[ICON_[^%]]+%]%s*", " ")
        return ATS.EnsureReadableSpacing(s)
    end

    if opts.localize ~= false then
        local trimmedLine = (s:match("^%s*(.-)%s*$") or s)
        if _isResolvableWholeKey(trimmedLine) then
            s = ATS.ResolveText(trimmedLine)
        else
            s = ATS.normalizeLocalizationTokens(trimmedLine)
        end
    end

    if opts.structural ~= false then
        s = ATS.SanitizeText(s)
    end

    if opts.semantic ~= false then
        s = ATS.ApplySemanticNormalization(s)
    end

    s = _stripLeakSuffixes(s)

    if s == "" and tostring(raw) ~= "" then
        s = ATS.SanitizeText(raw)
        s = ATS.ApplySemanticNormalization(s)
        s = _stripLeakSuffixes(s)
    end

    if s == "" and ATS.DEBUG_EXPOSE_ENGINE_TOKENS then
        s = "[debug] " .. tostring(raw)
        return s
    end

    --- Safe formatting ONLY (no leading/trailing punctuation stripping — that welded sentences).
    s = ATS.EnsureReadableSpacing(s)

    local wantDetail = ATS.isVerboseTier() or opts.verbose == true or opts.detail == true
    if wantDetail then
        local help = opts.help or opts.helpText or opts.controls
        if help and help ~= "" then
            local extra = ATS.PrepareForSpeech(help, {
                localize = true,
                semantic = true,
                verbose = false,
                detail = false,
                helpText = nil,
                help = nil,
                controls = nil,
            })
            if extra and extra ~= "" then
                s = (s ~= "" and (s .. ". ") or "") .. extra
            end
        end
    end

    if ATS.IsLeakSuspect(s) then
        _diag("LEAK_SUSPECT post-pipeline: " .. tostring(s))
    end

    return ATS.EnsureReadableSpacing(s)
end

--- Future glossary substitutions (quests, quests help, etc.).
function ATS.applyGlossary(s)
    return s
end

function ATS.shouldDedupe(line, opts)
    if opts and opts.forceSpeak then return false end
    if opts and opts.dedupe == false then return false end
    if line == nil or line == "" then return true end

    local now = _tickMs()
    if now <= 0 then return false end
    if _dedupeLine == line and _dedupeTickMs ~= nil then
        if (now - _dedupeTickMs) < ATS.DEDUP_MS then
            _diag('dedupe skip "' .. line .. '"')
            return true
        end
    end
    _dedupeLine = line
    _dedupeTickMs = now
    return false
end

function ATS.resetDedupeHistory()
    _dedupeLine, _dedupeTickMs = nil, nil
end

function ATS.leakSmokeTest(sample)
    if not sample then return false end
    if ATS.IsLeakSuspect(sample) then return true end
    if sample:find("[ICON_", 1, true) then return true end
    if sample:find("[COLOR", 1, true) then return true end
    local n = sample:match("MISSION_[A-Z0-9_]+")
    local c = sample:match("COMMAND_[A-Z0-9_]+")
    if n and ATS.SemanticTerms[n] == nil then return true end
    if c and ATS.SemanticTerms[c] == nil then return true end
    return false
end

print("CivBEAccess dev: AccessibilityTextService loaded.")
