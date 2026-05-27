-- tests/screen_contract.lua
-- ScreenContract: behavioral classification schema for CivBE UI contexts.
-- DATA-ONLY — no logic, no assertions, no side effects.
-- Used by: screen_contract_registry, screen_contract_detector, ScenarioRunner
--
-- category:
--   FRONTEND     — pre-game Lua state (MainMenu, SetupGame, LegalScreen)
--   INGAME       — in-game Lua state (WorldView, TechWeb, CityView)
--   POPUP        — modal popup spawned in InGame state
--   MODAL        — blocking modal that captures all input
--   UNKNOWN      — cannot classify; detector deferred
--
-- input_model:
--   STACKED      — LIFO HandlerStack; each screen pushes/pops cleanly
--   PARALLEL     — multiple handlers active simultaneously (e.g. WorldView + Minimap)
--   HYBRID       — base WorldView stays live; overlay pushes on top
--
-- frame_model:
--   STRICT       — assertion must follow explicit frame(); no soft divergence allowed
--   SOFT         — frame boundary advisory; divergence is a warning, not an error
--   EVENT_DRIVEN — state commits on LuaEvent/Events, not on frame tick
--   UNKNOWN      — not enough data to classify
--
-- speech_model:
--   SYNC   — speech fires synchronously in the same Lua call that changes state
--   ASYNC  — speech deferred via Events or timer
--   MIXED  — some calls sync, some async

ScreenContract = ScreenContract or {}

-- Contract constructor: validates required fields and fills defaults.
-- Required: name, category
-- Optional: input_model, frame_model, speech_model, lifecycle, risks, notes
function ScreenContract.new(fields)
    local c = {
        name         = fields.name         or "(unnamed)",
        category     = fields.category     or "UNKNOWN",
        input_model  = fields.input_model  or "UNKNOWN",
        frame_model  = fields.frame_model  or "UNKNOWN",
        speech_model = fields.speech_model or "UNKNOWN",
        -- lifecycle: list of expected HandlerStack push/pop event names in order
        lifecycle    = fields.lifecycle    or {},
        -- risks: list of known fragile behaviors for this context
        risks        = fields.risks        or {},
        -- notes: free-form diagnostic text
        notes        = fields.notes        or "",
        -- confidence: 0.0–1.0; 1.0 = confirmed from source, 0.0 = guessed
        confidence   = fields.confidence   or 1.0,
    }
    return c
end

-- Validate a contract object — returns (ok, errmsg)
function ScreenContract.validate(c)
    if type(c) ~= "table" then
        return false, "contract is not a table"
    end
    local validCategories = { FRONTEND=true, INGAME=true, POPUP=true, MODAL=true, UNKNOWN=true }
    if not validCategories[c.category] then
        return false, "invalid category: " .. tostring(c.category)
    end
    local validInputModels = { STACKED=true, PARALLEL=true, HYBRID=true, UNKNOWN=true }
    if c.input_model ~= "UNKNOWN" and not validInputModels[c.input_model] then
        return false, "invalid input_model: " .. tostring(c.input_model)
    end
    local validFrameModels = { STRICT=true, SOFT=true, EVENT_DRIVEN=true, UNKNOWN=true }
    if not validFrameModels[c.frame_model] then
        return false, "invalid frame_model: " .. tostring(c.frame_model)
    end
    local validSpeechModels = { SYNC=true, ASYNC=true, MIXED=true, UNKNOWN=true }
    if not validSpeechModels[c.speech_model] then
        return false, "invalid speech_model: " .. tostring(c.speech_model)
    end
    return true, nil
end

-- Summary string for use in failure reports
function ScreenContract.summary(c)
    if not c then return "(no contract)" end
    return string.format(
        "%s [cat=%s input=%s frame=%s speech=%s conf=%.2f]",
        c.name, c.category, c.input_model, c.frame_model, c.speech_model, c.confidence or 0)
end

print("screen_contract loaded.")
