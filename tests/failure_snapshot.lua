-- tests/failure_snapshot.lua
-- SnapshotEngine: aggregates InputTracker, SpeechTracker, LogTracker buffers
-- into a single diagnostic report on failure.
-- Also holds a transition history ring buffer (100 entries) for screen state changes.
--
-- Depends on: ring_buffer.lua, input_tracker.lua, speech_tracker.lua, log_tracker.lua

SnapshotEngine = SnapshotEngine or {}

local _transitions = RingBuffer.new(100)

-- recordTransition(fromName, toName, stepIdx) — call when a screen or handler changes
function SnapshotEngine.recordTransition(fromName, toName, stepIdx)
    _transitions:push({
        from = fromName,
        to   = toName,
        step = stepIdx or 0,
        tick = os.clock(),
    })
end

-- reset() — clears the transition history only (trackers reset themselves)
function SnapshotEngine.reset()
    _transitions:clear()
end

-- ── Report generation ─────────────────────────────────────────────────────────

local function _formatEntry(e)
    if type(e) ~= "table" then return tostring(e) end
    local parts = {}
    for k, v in pairs(e) do
        parts[#parts + 1] = k .. "=" .. tostring(v)
    end
    return "{ " .. table.concat(parts, ", ") .. " }"
end

local function _section(title, lines)
    local out = { "\n=== " .. title .. " ===" }
    if #lines == 0 then
        out[#out + 1] = "  (none)"
    else
        for i, line in ipairs(lines) do
            if type(line) == "string" then
                out[#out + 1] = "  " .. line
            else
                out[#out + 1] = "  [" .. i .. "] " .. _formatEntry(line)
            end
        end
    end
    return table.concat(out, "\n")
end

-- report(failedStep, failReason) → multiline string
function SnapshotEngine.report(failedStep, failReason)
    local lines = {}

    local frameIdx     = ScenarioRunner and ScenarioRunner.getFrameIndex() or 0
    local lastCommit   = ScenarioRunner and ScenarioRunner._lastFrameCommitted or false

    lines[#lines + 1] = string.format(
        "\n╔══ FAILURE SNAPSHOT ─────────────────────────────────╗")
    lines[#lines + 1] = string.format(
        "  Step: %d   Frame: %d   FrameCommitted: %s",
        tostring(failedStep), frameIdx, tostring(lastCommit))
    lines[#lines + 1] = string.format(
        "  Reason: %s", tostring(failReason))
    lines[#lines + 1] = "╚═════════════════════════════════════════════════════╝"

    -- ── Input stack at failure ─────────────────────────────────────────────
    local stackNow = HandlerStack.snapshot()
    lines[#lines + 1] = _section(
        "Input stack at failure (bottom→top)",
        #stackNow == 0 and {"(empty)"} or stackNow)

    -- ── Orphan handlers ────────────────────────────────────────────────────
    local orphans = InputTracker.getOrphanHandlers()
    lines[#lines + 1] = _section("Orphan handlers", orphans)

    -- ── Last 20 key events ─────────────────────────────────────────────────
    local keySnap = InputTracker.getKeySnapshot()
    local recentKeys = {}
    local start = math.max(1, #keySnap - 19)
    for i = start, #keySnap do
        local e = keySnap[i]
        recentKeys[#recentKeys + 1] = string.format(
            "step=%d vk=%s consumed=%s owner=%s stack=[%s]",
            e.step, tostring(e.vk), tostring(e.consumed),
            tostring(e.owner), table.concat(e.snapshot or {}, ","))
    end
    lines[#lines + 1] = _section("Last 20 key events", recentKeys)

    -- ── Last 20 speech events ──────────────────────────────────────────────
    local speechSnap = SpeechTracker.getSnapshot()
    local recentSpeech = {}
    local ss = math.max(1, #speechSnap - 19)
    for i = ss, #speechSnap do
        local e = speechSnap[i]
        recentSpeech[#recentSpeech + 1] = string.format(
            "step=%d kind=%s interrupt=%s text=%q",
            e.step, tostring(e.kind), tostring(e.interrupt), tostring(e.text))
    end
    lines[#lines + 1] = _section("Last 20 speech events", recentSpeech)

    -- ── Last 20 push events ────────────────────────────────────────────────
    local pushSnap = InputTracker.getPushSnapshot()
    local recentPush = {}
    local ps = math.max(1, #pushSnap - 19)
    for i = ps, #pushSnap do
        local e = pushSnap[i]
        recentPush[#recentPush + 1] = string.format(
            "step=%d PUSH name=%s stack_before=%d",
            e.step, tostring(e.name), e.stack_before)
    end
    lines[#lines + 1] = _section("Last 20 push/pop events", recentPush)

    local popSnap = InputTracker.getPopSnapshot()
    local ps2 = math.max(1, #popSnap - 19)
    for i = ps2, #popSnap do
        local e = popSnap[i]
        recentPush[#recentPush + 1] = string.format(
            "step=%d POP  name=%s stack_before=%d",
            e.step, tostring(e.name), e.stack_before)
    end

    -- ── Transition history ─────────────────────────────────────────────────
    local transSnap = _transitions:snapshot()
    local transLines = {}
    for _, e in ipairs(transSnap) do
        transLines[#transLines + 1] = string.format(
            "step=%d %s → %s", e.step, tostring(e.from), tostring(e.to))
    end
    lines[#lines + 1] = _section("Transition history", transLines)

    -- ── Timing divergences ────────────────────────────────────────────────────
    local divs = ScenarioRunner and ScenarioRunner.getDivergences() or {}
    local divLines = {}
    for _, d in ipairs(divs) do
        divLines[#divLines + 1] = string.format(
            "frame=%d step=%d: %s", d.frameIndex, d.step, d.message)
    end
    lines[#lines + 1] = _section("Timing divergences (assertions before frame boundary)", divLines)

    -- ── Log errors (offline-safe) ──────────────────────────────────────────
    if not LogTracker.isOffline() then
        local errors = LogTracker.getErrors()
        local errLines = {}
        for _, e in ipairs(errors) do
            errLines[#errLines + 1] = string.format(
                "[%s step=%d] %s", e.source, e.step, e.text)
        end
        lines[#lines + 1] = _section("Log errors", errLines)

        -- Correlate to the failed step
        local corrLines = LogTracker.correlate(failedStep)
        local corrFormatted = {}
        for _, e in ipairs(corrLines) do
            corrFormatted[#corrFormatted + 1] = string.format(
                "[%s] %s", e.source, e.text)
        end
        lines[#lines + 1] = _section(
            "Log lines for failed step " .. tostring(failedStep), corrFormatted)
    else
        lines[#lines + 1] = "\n=== Log files ===\n  (offline mode — no log files loaded)"
    end

    return table.concat(lines, "\n")
end

print("failure_snapshot loaded.")
