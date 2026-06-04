-- CivBEAccess_MessageBuffer.lua
-- Reviewable ring buffer of all CivBEAccess speech output.
-- Hooks Speech.announce (primary) and Speech.say (legacy shim) for buffer capture.
--
-- Navigation (wired in WorldViewAccess):
--   [          — step backward through buffer (older)
--   ]          — step forward through buffer (newer)
--   Ctrl+[     — jump to oldest message
--   Ctrl+]     — jump to newest message (re-speaks most recent)
--
-- API:
--   MessageBuffer.push(text)        — add to buffer (called from Speech hooks)
--   MessageBuffer.prev()            — step backward, speak
--   MessageBuffer.next()            — step forward, speak
--   MessageBuffer.oldest()          — jump to start, speak
--   MessageBuffer.newest()          — jump to end, speak
--   MessageBuffer.current()         — returns current text (no speech)

if CivBEAccess_MessageBuffer then return end
CivBEAccess_MessageBuffer = true

include("CivBEAccess_Shared")
include("CivBEAccess_Speech")
TRACE_LOAD("MessageBuffer")

-- ── Buffer state ──────────────────────────────────────────────────────────────

local MAX_BUFFER = 200   -- keep up to 200 messages
local _buf   = {}        -- ring: _buf[1] = oldest
local _pos   = 0         -- current review position (0 = no explicit position)

-- ── Capture the real Speech.say before hooking it ────────────────────────────
-- _speakAt must call _origSay directly.  If it called Speech.say (the wrapper
-- installed below), every navigation keystroke would push a positional label
-- ("1 of 5: hello") into the buffer and reset _pos — corrupting navigation.
local _origSay = Speech.say
local _origAnnounce = Speech.announce

-- ── Internal helpers ──────────────────────────────────────────────────────────

local function _speakAt(idx)
    if #_buf == 0 then
        _origSay("Message buffer empty.", true)
        return
    end
    idx = math.max(1, math.min(#_buf, idx))
    _pos = idx
    local msg = _buf[idx]
    -- Prefix position so user knows where they are
    local label = string.format("%d of %d: %s", idx, #_buf, msg)
    _origSay(label, true)
    TRACE("MessageBuffer", "SPEAK", "pos=%d/%d", idx, #_buf)
end

-- ── Public API ────────────────────────────────────────────────────────────────

MessageBuffer = {}

function MessageBuffer.push(text)
    if not text or text == "" then return end
    _buf[#_buf + 1] = text
    -- Trim oldest if over capacity
    if #_buf > MAX_BUFFER then
        table.remove(_buf, 1)
        if _pos > 1 then _pos = _pos - 1 end
    end
    -- After a new message, reset review position to end so next [/] starts from newest
    _pos = #_buf
end

function MessageBuffer.prev()
    if #_buf == 0 then
        _origSay("Message buffer empty.", true)
        return
    end
    local idx = (_pos > 1) and (_pos - 1) or 1
    _speakAt(idx)
end

function MessageBuffer.next()
    if #_buf == 0 then
        _origSay("Message buffer empty.", true)
        return
    end
    local idx = (_pos < #_buf) and (_pos + 1) or #_buf
    _speakAt(idx)
end

function MessageBuffer.oldest()
    _speakAt(1)
end

function MessageBuffer.newest()
    _speakAt(#_buf)
end

function MessageBuffer.current()
    if #_buf == 0 or _pos < 1 then return nil end
    return _buf[_pos]
end

-- ── Hook Speech.announce + Speech.say for buffer capture ─────────────────────
-- _speakAt uses _origSay directly to avoid pushing navigation labels back in.

function Speech.announce(kind, data, opts)
    if kind and Speech.render then
        local ok, line = pcall(function()
            return Speech.render(kind, data or {})
        end)
        if ok and line and line ~= "" then
            MessageBuffer.push(line)
        end
    end
    if _origAnnounce then
        return _origAnnounce(kind, data, opts)
    end
end

function Speech.say(text, interrupt)
    -- Capture before speaking so buffer is always up to date
    if text and text ~= "" then
        MessageBuffer.push(text)
    end
    if _origSay then
        return _origSay(text, interrupt)
    end
end

TRACE("MessageBuffer", "HOOKED", "Speech.announce and Speech.say wrapped")

-- ── Key VK constants used by WorldViewAccess wiring ──────────────────────────
-- VK_OEM_4 = 219 = [ (left square bracket)
-- VK_OEM_6 = 221 = ] (right square bracket)
-- Exposed so WorldViewAccess doesn't need to know the magic numbers.
MessageBuffer.VK_PREV    = 219   -- [
MessageBuffer.VK_NEXT    = 221   -- ]
