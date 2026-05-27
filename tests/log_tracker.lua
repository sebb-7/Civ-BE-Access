-- tests/log_tracker.lua
-- LogTracker: reads Lua.log, proxy_console.log, and keyboard_trace.log.
-- Falls back gracefully to offline mode when files are absent (unit test runs).
-- Stores the last N lines of each log in bounded ring buffers.
-- Correlates log lines with scenario steps for failure diagnosis.
--
-- Depends on: ring_buffer.lua
-- Reset: LogTracker.reset() clears buffer contents only (NOT the file handles).

LogTracker = LogTracker or {}

-- ── Log file paths ────────────────────────────────────────────────────────────
-- Default paths for the live game environment (Windows).
local _DEFAULT_PATHS = {
    lua_log      = os.getenv("USERPROFILE") and
        (os.getenv("USERPROFILE") ..
         "\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth\\Logs\\Lua.log"),
    proxy_log    = os.getenv("USERPROFILE") and
        (os.getenv("USERPROFILE") ..
         "\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth" ..
         "\\CivBEAccess_debug\\proxy_console.log"),
    keyboard_trace = os.getenv("USERPROFILE") and
        (os.getenv("USERPROFILE") ..
         "\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth" ..
         "\\CivBEAccess_debug\\civbeaccess_keyboard_trace.log"),
}

-- Ring buffers: 500 lines for Lua.log, 200 for proxy, 200 for keyboard trace
local _luaLines      = RingBuffer.new(500)
local _proxyLines    = RingBuffer.new(200)
local _kbLines       = RingBuffer.new(200)

-- Correlated events: (stepIdx, source, line) for every line tagged with step
local _correlated    = RingBuffer.new(500)

local _stepIdx       = 0
local _offline       = false  -- true when no live log files found

-- reset() — clears buffers; does NOT close file handles
function LogTracker.reset()
    _luaLines:clear()
    _proxyLines:clear()
    _kbLines:clear()
    _correlated:clear()
    _stepIdx = 0
end

-- setStepIdx(n) — annotate subsequent lines with step n
function LogTracker.setStepIdx(n)
    _stepIdx = n
end

-- isOffline() → true when running without live log files
function LogTracker.isOffline()
    return _offline
end

-- ── File reading ──────────────────────────────────────────────────────────────

local function _tryReadFile(path, buf, source)
    if not path then return false end
    local f = io.open(path, "r")
    if not f then return false end
    local count = 0
    for line in f:lines() do
        buf:push({ step = _stepIdx, source = source, text = line })
        count = count + 1
    end
    f:close()
    return count > 0
end

-- loadFromFiles() — read all three log files (offline safe: ignores missing files)
function LogTracker.loadFromFiles(paths)
    paths = paths or _DEFAULT_PATHS
    local anyFound = false
    if _tryReadFile(paths.lua_log,      _luaLines,   "lua_log")   then anyFound = true end
    if _tryReadFile(paths.proxy_log,    _proxyLines, "proxy_log") then anyFound = true end
    if _tryReadFile(paths.keyboard_trace, _kbLines,  "kb_trace")  then anyFound = true end
    _offline = not anyFound
    return anyFound
end

-- injectLine(source, text) — for offline/test use: manually inject a log line
function LogTracker.injectLine(source, text)
    local entry = { step = _stepIdx, source = source, text = text }
    if source == "lua_log"   then _luaLines:push(entry)
    elseif source == "proxy_log" then _proxyLines:push(entry)
    elseif source == "kb_trace"  then _kbLines:push(entry)
    end
    _correlated:push(entry)
end

-- ── Error detection ───────────────────────────────────────────────────────────

local _ERROR_PATTERNS = {
    "attempt to ", "stack traceback", "[error]", "ACCESSIBILITY: ERROR",
    " error", "nil value", "bad argument", "table expected", "string expected",
}

-- getErrors() → list of {step, source, text} entries matching error heuristics
function LogTracker.getErrors()
    local found = {}
    local sources = {
        { _luaLines:snapshot(),   "lua_log"   },
        { _proxyLines:snapshot(), "proxy_log" },
        { _kbLines:snapshot(),    "kb_trace"  },
    }
    for _, src in ipairs(sources) do
        local lines, name = src[1], src[2]
        for _, entry in ipairs(lines) do
            local text = entry.text or ""
            for _, pat in ipairs(_ERROR_PATTERNS) do
                if text:find(pat, 1, true) then
                    found[#found + 1] = { step = entry.step, source = name, text = text }
                    break
                end
            end
        end
    end
    return found
end

-- hasAccessibilityErrors() → true if any ACCESSIBILITY: ERROR line found
function LogTracker.hasAccessibilityErrors()
    local all = _luaLines:snapshot()
    for _, entry in ipairs(all) do
        if entry.text and entry.text:find("ACCESSIBILITY: ERROR", 1, true) then
            return true
        end
    end
    return false
end

-- correlate(stepIdx) → lines from all sources tagged with stepIdx
function LogTracker.correlate(stepIdx)
    local out = {}
    local sources = {
        _luaLines:snapshot(),
        _proxyLines:snapshot(),
        _kbLines:snapshot(),
    }
    for _, lines in ipairs(sources) do
        for _, entry in ipairs(lines) do
            if entry.step == stepIdx then
                out[#out + 1] = entry
            end
        end
    end
    return out
end

-- ── Frame boundary windowing ──────────────────────────────────────────────────

local _logFrameIndex       = 0
local _frameWindowStart    = 0
local _frameWindowEnd      = 0

-- frame(frameIdx) — advance log frame; update window markers.
-- "Window" = total injected/read line count before and after this frame call.
-- Lines within [_frameWindowStart, _frameWindowEnd) belong to the previous frame.
function LogTracker.frame(frameIdx)
    _logFrameIndex    = frameIdx or (_logFrameIndex + 1)
    _frameWindowStart = _frameWindowEnd
    _frameWindowEnd   = _luaLines:size() + _proxyLines:size() + _kbLines:size()
end

function LogTracker.getFrameIndex()
    return _logFrameIndex
end

-- getFrameWindow() → (start, end) line count markers for current frame
function LogTracker.getFrameWindow()
    return _frameWindowStart, _frameWindowEnd
end

-- ── Snapshot accessors for failure_snapshot.lua ──────────────────────────────
function LogTracker.getLuaSnapshot()     return _luaLines:snapshot() end
function LogTracker.getProxySnapshot()   return _proxyLines:snapshot() end
function LogTracker.getKbSnapshot()      return _kbLines:snapshot() end

print("log_tracker loaded.")
