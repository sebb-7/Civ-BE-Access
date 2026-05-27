-- tests/screen_contract_registry.lua
-- Maps known CivBE context names → ScreenContract entries.
-- At least 1 UNKNOWN must remain — do not overfit.
-- Depends on: screen_contract.lua

ScreenContractRegistry = ScreenContractRegistry or {}

-- ── Registry table ────────────────────────────────────────────────────────────
-- Keyed by context name (as it appears in HandlerStack push names / ContextPtr).
-- Values are ScreenContract objects created via ScreenContract.new().

local _registry = {}

local function _reg(fields)
    local c = ScreenContract.new(fields)
    local ok, err = ScreenContract.validate(c)
    if not ok then
        print("  WARN  [registry] Invalid contract for " .. tostring(fields.name) .. ": " .. tostring(err))
    end
    _registry[c.name] = c
end

-- ── FrontEnd contexts ─────────────────────────────────────────────────────────

_reg({
    name         = "MainMenu",
    category     = "FRONTEND",
    input_model  = "STACKED",
    frame_model  = "STRICT",
    speech_model = "SYNC",
    lifecycle    = { "push:MainMenu", "pop:MainMenu" },
    risks        = {
        "Enter key must call Firaxis click handler — not just consume keydown",
        "DLC include via pcall — missing file silently skips registration",
    },
    notes        = "Virtual cursor; arrow keys move index; Enter activates real Firaxis handler.",
    confidence   = 1.0,
})

_reg({
    name         = "SetupGame",
    category     = "FRONTEND",
    input_model  = "STACKED",
    frame_model  = "STRICT",
    speech_model = "SYNC",
    lifecycle    = { "push:SetupGame", "pop:SetupGame" },
    risks        = {
        "Refresh() must be called before speech on first show",
        "VK queue drains after View() call — timing-sensitive",
    },
    notes        = "Leader/map/sponsor selection; keyboard navigation via arrow keys.",
    confidence   = 1.0,
})

_reg({
    name         = "LegalScreen",
    category     = "FRONTEND",
    input_model  = "STACKED",
    frame_model  = "STRICT",
    speech_model = "SYNC",
    lifecycle    = { "push:LegalScreen", "pop:LegalScreen" },
    risks        = {
        "Auto-continues via SetUpdate; ContextPtr:ClearUpdate() required (not SetUpdate(nil))",
        "DLC not guaranteed mounted when LegalScreen fires — patched directly",
    },
    notes        = "Auto-dismiss timer; 0.5s delay before continue.",
    confidence   = 1.0,
})

-- ── InGame contexts ───────────────────────────────────────────────────────────

_reg({
    name         = "WorldView",
    category     = "INGAME",
    input_model  = "PARALLEL",
    frame_model  = "EVENT_DRIVEN",
    speech_model = "MIXED",
    lifecycle    = { "push:WorldView" },
    risks        = {
        "WorldView handler stays active beneath overlays — PARALLEL, not STACKED",
        "Escape from overlay must propagate to WorldView original handler",
        "Unit selection fires synchronously; camera pan fires async via Events",
    },
    notes        = "Base InGame context; always present during gameplay.",
    confidence   = 1.0,
})

_reg({
    name         = "TechWeb",
    category     = "INGAME",
    input_model  = "HYBRID",
    frame_model  = "SOFT",
    speech_model = "MIXED",
    lifecycle    = { "push:TechWeb", "pop:TechWeb" },
    risks        = {
        "Arrow key navigation diverges between base and Rising Tide",
        "Frame commit timing varies — sometimes EVENT_DRIVEN, sometimes SOFT",
        "Filter box captures keys before tree navigation",
    },
    notes        = "Tech tree overlay; F6 opens; 2D grid navigation.",
    confidence   = 0.85,
})

_reg({
    name         = "ProductionPopup",
    category     = "POPUP",
    input_model  = "STACKED",
    frame_model  = "SOFT",
    speech_model = "SYNC",
    lifecycle    = { "push:ProductionPopup", "pop:ProductionPopup" },
    risks        = {
        "BUTTONPOPUP_CHOOSEPRODUCTION fires via EventPopupService — timing gap before handler active",
        "Disabled items in list must be skipped by cursor",
    },
    notes        = "Production queue popup; keyboard browse + Enter to queue.",
    confidence   = 1.0,
})

_reg({
    name         = "DiploCorner",
    category     = "INGAME",
    input_model  = "HYBRID",
    frame_model  = "SOFT",
    speech_model = "SYNC",
    lifecycle    = { "push:DiploCorner", "pop:DiploCorner" },
    risks        = {
        "Fear/Respect API: GetFearStage/GetRespectStage called on target player, not active player",
        "Contact check via Teams required before diplomacy queries",
    },
    notes        = "Diplomacy corner readout; Fear/Respect/Relationship levels.",
    confidence   = 0.9,
})

-- ── Intentionally UNKNOWN ─────────────────────────────────────────────────────
-- CovertOpsPopup: behavior varies by agent count and mission state.
-- Leaving as UNKNOWN because observed input model shifts between runs.

_reg({
    name         = "CovertOpsPopup",
    category     = "UNKNOWN",
    input_model  = "UNKNOWN",
    frame_model  = "UNKNOWN",
    speech_model = "UNKNOWN",
    lifecycle    = {},
    risks        = {
        "Agent list length varies; may be 0 agents on first turn",
        "Mission state machine not fully observable from Lua",
    },
    notes        = "Intentionally UNKNOWN — do not classify until stable observation gathered.",
    confidence   = 0.0,
})

-- ── Registry API ─────────────────────────────────────────────────────────────

-- get(name) → ScreenContract or nil
function ScreenContractRegistry.get(name)
    return _registry[name]
end

-- getOrUnknown(name) → ScreenContract (always returns something)
function ScreenContractRegistry.getOrUnknown(name)
    return _registry[name] or ScreenContract.new({
        name        = name,
        category    = "UNKNOWN",
        input_model = "UNKNOWN",
        frame_model = "UNKNOWN",
        speech_model = "UNKNOWN",
        confidence  = 0.0,
        notes       = "Not in registry",
    })
end

-- all() → table of { name → ScreenContract }
function ScreenContractRegistry.all()
    local out = {}
    for k, v in pairs(_registry) do
        out[k] = v
    end
    return out
end

-- count() → number of registered contracts
function ScreenContractRegistry.count()
    local n = 0
    for _ in pairs(_registry) do n = n + 1 end
    return n
end

-- countUnknown() → number of contracts with category == "UNKNOWN"
function ScreenContractRegistry.countUnknown()
    local n = 0
    for _, c in pairs(_registry) do
        if c.category == "UNKNOWN" then n = n + 1 end
    end
    return n
end

print("screen_contract_registry loaded.")
