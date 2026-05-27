-- tests/screen_contract_detector.lua
-- ScreenContractDetector: infers a ScreenContract from observed behavior.
-- Advisory only — never authoritative. Returns UNKNOWN when uncertain.
-- Does NOT rewrite registry entries; results are advisory overlays only.
--
-- Detection heuristics (in priority order):
--   1. ContextPtr name matches a known registry entry → use registry (high confidence)
--   2. ContextPtr name contains "Menu" → FRONTEND/STACKED/STRICT (medium confidence)
--   3. ContextPtr name contains "Popup" or "Overlay" → POPUP/STACKED/SOFT (medium)
--   4. Observed stack depth stays at 1 for many steps → INGAME/PARALLEL (low confidence)
--   5. Speech variance is high (mix of sync/deferred) → MIXED speech model
--   6. None of the above → UNKNOWN (confidence=0)
--
-- Depends on: screen_contract.lua, screen_contract_registry.lua, reality_anchor.lua

ScreenContractDetector = ScreenContractDetector or {}

-- ── Detection state ───────────────────────────────────────────────────────────

local _observations = {
    stackSizes      = {},    -- ring of observed HandlerStack sizes (last 20)
    speechTimings   = {},    -- ring of (tick, frame) pairs for speech events (last 20)
    logPatterns     = {},    -- ring of log line snippets that hinted at context (last 10)
    contextPtrName  = nil,   -- last seen ContextPtr name (if any)
}

function ScreenContractDetector.reset()
    _observations.stackSizes    = {}
    _observations.speechTimings = {}
    _observations.logPatterns   = {}
    _observations.contextPtrName = nil
end

-- recordObservation(obs) — feed a single observation point.
-- obs: { stackSize=n, speechTick=t, speechFrame=f, logLine=s, contextName=s }
function ScreenContractDetector.recordObservation(obs)
    if obs.stackSize ~= nil then
        local s = _observations.stackSizes
        s[#s + 1] = obs.stackSize
        if #s > 20 then table.remove(s, 1) end
    end
    if obs.speechTick ~= nil then
        local t = _observations.speechTimings
        t[#t + 1] = { tick = obs.speechTick, frame = obs.speechFrame or 0 }
        if #t > 20 then table.remove(t, 1) end
    end
    if obs.logLine ~= nil then
        local l = _observations.logPatterns
        l[#l + 1] = obs.logLine
        if #l > 10 then table.remove(l, 1) end
    end
    if obs.contextName ~= nil then
        _observations.contextPtrName = obs.contextName
    end
end

-- ── Heuristic helpers ─────────────────────────────────────────────────────────

local function _nameContains(name, substr)
    if not name then return false end
    return name:lower():find(substr:lower(), 1, true) ~= nil
end

-- Compute stack depth variance from observations.
-- High variance → HYBRID or STACKED (pushes/pops happening)
-- Near-zero variance → PARALLEL (base context always at same depth)
local function _stackVariance()
    local sizes = _observations.stackSizes
    if #sizes < 3 then return nil end
    local sum = 0
    for _, v in ipairs(sizes) do sum = sum + v end
    local mean = sum / #sizes
    local varSum = 0
    for _, v in ipairs(sizes) do varSum = varSum + (v - mean)^2 end
    return varSum / #sizes
end

-- Estimate speech model from timing observations.
-- If speech always fires within same frame as action → SYNC
-- If speech fires 1+ frames after action → ASYNC
-- If mix → MIXED
local function _inferSpeechModel()
    local timings = _observations.speechTimings
    if #timings < 3 then return "UNKNOWN" end
    local sameTick = 0
    local diffTick = 0
    for i = 2, #timings do
        local dt = math.abs(timings[i].tick - timings[i-1].tick)
        if dt < 0.016 then  -- within ~1 frame at 60fps
            sameTick = sameTick + 1
        else
            diffTick = diffTick + 1
        end
    end
    if diffTick == 0 then return "SYNC" end
    if sameTick == 0 then return "ASYNC" end
    return "MIXED"
end

-- ── Primary detect function ───────────────────────────────────────────────────
-- detect(contextName) → ScreenContract
-- contextName: the name to look up / infer; may be nil.
-- Never returns nil — always returns a contract (UNKNOWN at minimum).
function ScreenContractDetector.detect(contextName)
    local name = contextName or _observations.contextPtrName or "(unnamed)"

    -- Heuristic 1: exact registry match (highest confidence)
    local registered = ScreenContractRegistry.get(name)
    if registered and registered.category ~= "UNKNOWN" then
        -- Return a copy with confidence flag indicating it was detector-found
        return ScreenContract.new({
            name         = registered.name,
            category     = registered.category,
            input_model  = registered.input_model,
            frame_model  = registered.frame_model,
            speech_model = registered.speech_model,
            lifecycle    = registered.lifecycle,
            risks        = registered.risks,
            notes        = registered.notes .. " [from registry]",
            confidence   = registered.confidence,
        })
    end

    -- Heuristic 2: name pattern matching
    local inferredCategory    = "UNKNOWN"
    local inferredInputModel  = "UNKNOWN"
    local inferredFrameModel  = "UNKNOWN"
    local inferredSpeechModel = _inferSpeechModel()
    local confidence          = 0.0
    local notes               = "Inferred by detector"

    if _nameContains(name, "MainMenu") or _nameContains(name, "LegalScreen") or
       _nameContains(name, "SetupGame") or _nameContains(name, "FrontEnd") then
        inferredCategory   = "FRONTEND"
        inferredInputModel = "STACKED"
        inferredFrameModel = "STRICT"
        confidence         = 0.7
        notes              = "Name pattern suggests FrontEnd screen"

    elseif _nameContains(name, "Popup") or _nameContains(name, "Alert") or
           _nameContains(name, "Confirm") or _nameContains(name, "Choose") then
        inferredCategory   = "POPUP"
        inferredInputModel = "STACKED"
        inferredFrameModel = "SOFT"
        confidence         = 0.65
        notes              = "Name pattern suggests popup/overlay"

    elseif _nameContains(name, "WorldView") or _nameContains(name, "InGame") then
        inferredCategory   = "INGAME"
        inferredInputModel = "PARALLEL"
        inferredFrameModel = "EVENT_DRIVEN"
        confidence         = 0.6
        notes              = "Name pattern suggests InGame base context"

    elseif _nameContains(name, "Web") or _nameContains(name, "Overview") or
           _nameContains(name, "Panel") or _nameContains(name, "View") then
        inferredCategory   = "INGAME"
        inferredInputModel = "HYBRID"
        inferredFrameModel = "SOFT"
        confidence         = 0.5
        notes              = "Name pattern suggests InGame overlay"
    end

    -- Heuristic 3: stack depth variance refinement
    local variance = _stackVariance()
    if variance ~= nil and inferredInputModel == "UNKNOWN" then
        if variance < 0.1 then
            inferredInputModel = "PARALLEL"   -- depth never changes
        elseif variance > 1.0 then
            inferredInputModel = "STACKED"    -- lots of push/pop activity
        else
            inferredInputModel = "HYBRID"
        end
        confidence = math.max(confidence, 0.4)
        notes = notes .. "; stack variance=" .. string.format("%.2f", variance)
    end

    -- Heuristic 4: log pattern hints
    for _, line in ipairs(_observations.logPatterns) do
        if line:find("FRONTEND", 1, true) or line:find("FrontEnd", 1, true) then
            if inferredCategory == "UNKNOWN" then
                inferredCategory = "FRONTEND"
                confidence = math.max(confidence, 0.5)
            end
        elseif line:find("InGame", 1, true) or line:find("WorldView", 1, true) then
            if inferredCategory == "UNKNOWN" then
                inferredCategory = "INGAME"
                confidence = math.max(confidence, 0.4)
            end
        end
    end

    -- If we still have nothing, return UNKNOWN
    if inferredCategory == "UNKNOWN" and confidence == 0.0 then
        return ScreenContract.new({
            name        = name,
            category    = "UNKNOWN",
            input_model = "UNKNOWN",
            frame_model = "UNKNOWN",
            speech_model = "UNKNOWN",
            confidence  = 0.0,
            notes       = "Insufficient observations to classify",
        })
    end

    return ScreenContract.new({
        name         = name,
        category     = inferredCategory,
        input_model  = inferredInputModel,
        frame_model  = inferredFrameModel  ~= "UNKNOWN" and inferredFrameModel or "SOFT",
        speech_model = inferredSpeechModel ~= "UNKNOWN" and inferredSpeechModel or "MIXED",
        confidence   = confidence,
        notes        = notes,
    })
end

-- detectAndRegisterIfMissing(name) → ScreenContract
-- Detects and also registers a temporary entry if the name is not in registry.
-- Temporary entries have confidence < 0.5; they are NOT persisted.
function ScreenContractDetector.detectAndRegisterIfMissing(name)
    if ScreenContractRegistry.get(name) then
        return ScreenContractRegistry.get(name)
    end
    return ScreenContractDetector.detect(name)
end

print("screen_contract_detector loaded.")
