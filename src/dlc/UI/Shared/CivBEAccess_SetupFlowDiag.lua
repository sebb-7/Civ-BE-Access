-- CivBEAccess_SetupFlowDiag.lua
-- Setup-flow transition recorder + stale-speech / dead-Enter / handler-stack diagnostics.
-- Observability only — no gameplay changes. Enable via CivBEAccess_Shared "setup_flow_diag".
if SetupFlowDiag then return end
SetupFlowDiag = {}

include("CivBEAccess_Shared")

local RING_CAP = 128
local _ring = {}

local _frameIndex = 0
local _lastCategory = nil
local _lastSpeechText = nil
local _lastSpeechCategory = nil
local _lastInputOwner = nil
local _speechThisFrame = {}
local _classifications = {}
local _deadEnters = {}
local _handlerSnapshots = {}
local _stagesReached = {}
local _blockingPoint = nil

local CATEGORY_NAMES = {
    [1] = "Sponsor",
    [2] = "Colonists",
    [3] = "Spacecraft",
    [4] = "Cargo",
    [5] = "Planet",
}

local function _enabled()
    return CivBEAccess_Shared.get("setup_flow_diag") == true
end

local function _ringPush(entry)
    _ring[#_ring + 1] = entry
    if #_ring > RING_CAP then
        table.remove(_ring, 1)
    end
end

local function _ringSnapshot()
    local out = {}
    for i = 1, #_ring do out[i] = _ring[i] end
    return out
end

local function _trace(msg)
    print("CIVBEACCESS_TRACE: [SetupFlow] " .. tostring(msg))
end

local function _emitNdjson(eventType, detail)
    if not CivBEAccess_DbgNdjsonWrite then return end
    local parts = {}
    for k, v in pairs(eventType) do
        parts[#parts + 1] = k .. "=" .. tostring(v)
    end
    CivBEAccess_DbgNdjsonWrite(
        "H_SETUP_FLOW",
        eventType.location or "SetupFlowDiag",
        eventType.message or "transition",
        table.concat(parts, " ") .. " " .. tostring(detail or ""))
end

local function _inputOwner()
    if Input and Input.active_name then
        local ok, n = pcall(Input.active_name)
        if ok then return n end
    end
    if HandlerStack and HandlerStack.active_name then
        local ok, n = pcall(HandlerStack.active_name)
        if ok then return n end
    end
    return nil
end

local function _handlerStackNames()
    if HandlerStack and HandlerStack.snapshot then
        local ok, snap = pcall(HandlerStack.snapshot)
        if ok and type(snap) == "table" then return snap end
    end
    return {}
end

local function _addClassification(kind, detail)
    _classifications[#_classifications + 1] = {
        kind = kind,
        detail = detail,
        frame = _frameIndex,
        tick = os.clock and os.clock() or 0,
    }
    print("ACCESSIBILITY: ERROR: SetupFlow " .. kind .. ": " .. tostring(detail))
end

function SetupFlowDiag.isEnabled()
    return _enabled()
end

function SetupFlowDiag.enable()
    CivBEAccess_Shared.set("setup_flow_diag", true)
end

function SetupFlowDiag.disable()
    CivBEAccess_Shared.clear("setup_flow_diag")
end

function SetupFlowDiag.reset()
    _ring = {}
    _frameIndex = 0
    _lastCategory = nil
    _lastSpeechText = nil
    _lastSpeechCategory = nil
    _lastInputOwner = nil
    _speechThisFrame = {}
    _classifications = {}
    _deadEnters = {}
    _handlerSnapshots = {}
    _stagesReached = {}
    _blockingPoint = nil
end

function SetupFlowDiag.frameBoundary(screen, reason)
    if not _enabled() then return end
    _frameIndex = _frameIndex + 1
    _speechThisFrame = {}
    _trace(string.format(
        "FRAME %d screen=%s reason=%s owner=%s",
        _frameIndex,
        tostring(screen),
        tostring(reason),
        tostring(_inputOwner())))
end

function SetupFlowDiag.stageReached(stage)
    if not _enabled() then return end
    _stagesReached[stage] = _frameIndex
    _trace("STAGE " .. tostring(stage) .. " frame=" .. tostring(_frameIndex))
end

function SetupFlowDiag.setBlockingPoint(stage, detail)
    if not _enabled() then return end
    _blockingPoint = { stage = stage, detail = detail, frame = _frameIndex }
end

local function _categoryName(cat)
    if type(cat) == "number" then
        return CATEGORY_NAMES[cat] or ("section_" .. tostring(cat))
    end
    return tostring(cat)
end

function SetupFlowDiag.snapshotHandlerStack(label)
    if not _enabled() then return end
    local snap = {
        label = label,
        frame = _frameIndex,
        owner = _inputOwner(),
        stack = _handlerStackNames(),
    }
    _handlerSnapshots[#_handlerSnapshots + 1] = snap
    return snap
end

function SetupFlowDiag.detectHandlerLeak(beforeSnap, afterSnap, screen)
    if not _enabled() or not beforeSnap or not afterSnap then return end
    local bStack = beforeSnap.stack or {}
    local aStack = afterSnap.stack or {}
    local bSet, aSet = {}, {}
    for _, n in ipairs(bStack) do bSet[n] = true end
    for _, n in ipairs(aStack) do aSet[n] = true end
    for name, _ in pairs(aSet) do
        if not bSet[name] and name ~= screen then
            _addClassification("OWNER_MISMATCH",
                string.format("orphan handler %q appeared after transition to %s",
                    name, tostring(screen)))
        end
    end
    local counts = {}
    for _, n in ipairs(aStack) do
        counts[n] = (counts[n] or 0) + 1
    end
    for name, c in pairs(counts) do
        if c > 1 then
            _addClassification("OWNER_MISMATCH",
                string.format("duplicate owner %q x%d on stack", name, c))
        end
    end
end

function SetupFlowDiag.recordSpeech(screen, text, interrupt, meta)
    if not _enabled() then return end
    meta = meta or {}
    local cat = meta.category
    local norm = tostring(text or "")
    local dupInFrame = false
    for _, t in ipairs(_speechThisFrame) do
        if t == norm then dupInFrame = true break end
    end
    _speechThisFrame[#_speechThisFrame + 1] = norm

    if dupInFrame then
        _addClassification("DUPLICATE_SPEECH",
            string.format("%s duplicate in frame %d: %q",
                tostring(screen), _frameIndex, norm:sub(1, 80)))
    end

    if _lastSpeechText and norm == _lastSpeechText and cat and _lastSpeechCategory
        and cat ~= _lastSpeechCategory then
        _addClassification("STALE_SPEECH",
            string.format("same speech across categories %s→%s: %q",
                _categoryName(_lastSpeechCategory),
                _categoryName(cat),
                norm:sub(1, 80)))
    end

    if meta.ownershipChanged and norm == _lastSpeechText then
        _addClassification("STALE_SPEECH",
            string.format("speech unchanged after ownership change at %s: %q",
                tostring(screen), norm:sub(1, 80)))
    end

    _lastSpeechText = norm
    _lastSpeechCategory = cat
end

function SetupFlowDiag.recordTransition(opts)
    if not _enabled() then return end
    opts = opts or {}
    local prevCat = opts.previousCategory or _lastCategory
    local curCat = opts.currentCategory
    local curName = _categoryName(curCat)
    local prevName = prevCat and _categoryName(prevCat) or nil
    local owner = opts.inputOwner or _inputOwner()
    local speech = opts.speechEmitted
    local speechChanged = opts.speechChanged
    if speechChanged == nil and speech and _lastSpeechText then
        speechChanged = (tostring(speech) ~= _lastSpeechText)
    end
    local stackChanged = opts.handlerStackChanged == true
    local completed = opts.transitionCompleted == true

    local evt = {
        frame = _frameIndex,
        screen = opts.screen,
        previousCategory = prevName,
        currentCategory = curName,
        inputOwner = owner,
        speechEmitted = speech,
        speechChanged = speechChanged,
        handlerStackChanged = stackChanged,
        transitionCompleted = completed,
        selectionIndex = opts.selectionIndex,
        enterConsumed = opts.enterConsumed,
    }
    _ringPush(evt)

    if prevName and curName and prevName == curName and completed then
        _addClassification("SILENT_TRANSITION",
            string.format("category re-entered without change: %s", curName))
    end

    if opts.expectedOwner and owner ~= opts.expectedOwner then
        _addClassification("OWNER_MISMATCH",
            string.format("expected owner %q got %q at %s",
                opts.expectedOwner, tostring(owner), tostring(opts.screen)))
    end

    if completed and (speech == nil or speech == "") and not speechChanged then
        _addClassification("SILENT_TRANSITION",
            string.format("transition %s→%s without speech",
                tostring(prevName), tostring(curName)))
    end

    _lastCategory = curCat
    _lastInputOwner = owner

    local ndjsonDetail = string.format(
        "prev=%s cur=%s owner=%s speechChanged=%s stackChanged=%s completed=%s speech=%s",
        tostring(prevName), tostring(curName), tostring(owner),
        tostring(speechChanged), tostring(stackChanged), tostring(completed),
        tostring(speech):sub(1, 120))
    _emitNdjson({
        location = (opts.screen or "Setup") .. ".transition",
        message = "setup_transition",
    }, ndjsonDetail)
    _trace("TRANSITION " .. ndjsonDetail)
end

function SetupFlowDiag.recordEnter(opts)
    if not _enabled() then return end
    opts = opts or {}
    local before = {
        category = opts.category,
        selectionIndex = opts.selectionIndex,
        owner = _inputOwner(),
        stack = table.concat(_handlerStackNames(), ","),
    }
    local entry = {
        frame = _frameIndex,
        screen = opts.screen,
        consumed = opts.consumed,
        before = before,
        after = nil,
        dead = false,
    }
    _deadEnters[#_deadEnters + 1] = entry

    if opts.consumed and opts.selectionChanged == false and opts.handlerChanged == false
        and opts.speechAck == false then
        entry.dead = true
        _addClassification("DEAD_INPUT_EVENT",
            string.format("%s Enter consumed frame=%d cat=%s idx=%s no state change",
                tostring(opts.screen), _frameIndex,
                tostring(opts.category), tostring(opts.selectionIndex)))
        SetupFlowDiag.setBlockingPoint(opts.screen or "Enter",
            "DEAD_INPUT_EVENT cat=" .. tostring(opts.category))
    end

    _emitNdjson({
        location = (opts.screen or "Setup") .. ".enter",
        message = "enter_key",
    }, string.format(
        "consumed=%s selChg=%s hChg=%s speechAck=%s",
        tostring(opts.consumed), tostring(opts.selectionChanged),
        tostring(opts.handlerChanged), tostring(opts.speechAck)))
end

function SetupFlowDiag.finishEnter(opts)
    if not _enabled() then return end
    local last = _deadEnters[#_deadEnters]
    if not last then return end
    last.after = {
        category = opts.category,
        selectionIndex = opts.selectionIndex,
        owner = _inputOwner(),
        stack = table.concat(_handlerStackNames(), ","),
    }
    if last.dead and opts.recovered then
        last.dead = false
    end
end

function SetupFlowDiag.getTransitions()
    return _ringSnapshot()
end

function SetupFlowDiag.getClassifications()
    return _classifications
end

function SetupFlowDiag.getDeadEnters()
    return _deadEnters
end

function SetupFlowDiag.getStagesReached()
    return _stagesReached
end

function SetupFlowDiag.getBlockingPoint()
    return _blockingPoint
end

function SetupFlowDiag.formatSummary()
    local lines = {}
    lines[#lines + 1] = "=== Setup flow diagnostic summary ==="
    lines[#lines + 1] = string.format("Frames: %d  Transitions: %d  Classifications: %d",
        _frameIndex, #_ring, #_classifications)

    lines[#lines + 1] = "\n-- Stages reached --"
    for stage, frame in pairs(_stagesReached) do
        lines[#lines + 1] = string.format("  %s @ frame %d", tostring(stage), frame)
    end

    if _blockingPoint then
        lines[#lines + 1] = string.format("\n-- Blocking point --\n  %s @ frame %d: %s",
            tostring(_blockingPoint.stage), _blockingPoint.frame or 0,
            tostring(_blockingPoint.detail))
    end

    lines[#lines + 1] = "\n-- Transition graph (last 20) --"
    local trans = _ringSnapshot()
    local start = math.max(1, #trans - 19)
    for i = start, #trans do
        local e = trans[i]
        lines[#lines + 1] = string.format(
            "  f%d %s→%s owner=%s speechChg=%s done=%s",
            e.frame or 0,
            tostring(e.previousCategory), tostring(e.currentCategory),
            tostring(e.inputOwner), tostring(e.speechChanged),
            tostring(e.transitionCompleted))
    end

    local kindCounts = {}
    for _, c in ipairs(_classifications) do
        kindCounts[c.kind] = (kindCounts[c.kind] or 0) + 1
    end
    lines[#lines + 1] = "\n-- Classifications --"
    for kind, n in pairs(kindCounts) do
        lines[#lines + 1] = string.format("  %s: %d", kind, n)
    end
    for _, c in ipairs(_classifications) do
        lines[#lines + 1] = string.format("    f%d %s %s",
            c.frame or 0, c.kind, tostring(c.detail):sub(1, 100))
    end

    local deadN = 0
    for _, e in ipairs(_deadEnters) do
        if e.dead then deadN = deadN + 1 end
    end
    lines[#lines + 1] = string.format("\n-- Dead Enter events: %d --", deadN)

    lines[#lines + 1] = "\n-- Handler snapshots (last 10) --"
    local hs = math.max(1, #_handlerSnapshots - 9)
    for i = hs, #_handlerSnapshots do
        local s = _handlerSnapshots[i]
        lines[#lines + 1] = string.format("  f%d %s owner=%s [%s]",
            s.frame or 0, tostring(s.label), tostring(s.owner),
            table.concat(s.stack or {}, ","))
    end

    return table.concat(lines, "\n")
end

function SetupFlowDiag.printSummary()
    if not _enabled() then return end
    local report = SetupFlowDiag.formatSummary()
    print(report)
    _trace("SUMMARY_BEGIN")
    for line in report:gmatch("[^\n]+") do
        _trace("SUMMARY " .. line)
    end
    _emitNdjson({ location = "SetupFlowDiag.printSummary", message = "summary" },
        report:sub(1, 400))
end

function SetupFlowDiag.integrateFailureSnapshot(reportLines)
    if not _enabled() then return reportLines end
    reportLines = reportLines or {}
    reportLines[#reportLines + 1] = "\n=== SetupFlowDiag (live) ==="
    reportLines[#reportLines + 1] = SetupFlowDiag.formatSummary()
    return reportLines
end
