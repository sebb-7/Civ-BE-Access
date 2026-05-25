-- CivBEAccess_AccessibilitySemanticResolver.lua
-- Engine enum → human narration (step 1 in AccessibilityTextService.ResolveText).
if AccessibilitySemanticResolver then return end
AccessibilitySemanticResolver = {}

local R = AccessibilitySemanticResolver

--- Stable labels for Firaxis enums (missions, commands, interface modes).
R.EngineLabels = {
    INTERFACEMODE_ATTACK = "Attack",
    INTERFACEMODE_RANGE_ATTACK = "Ranged attack",
    INTERFACEMODE_AIRSTRIKE = "Airstrike",
    INTERFACEMODE_MOVE_TO = "Move mode",
    INTERFACEMODE_PLANETFALL = "Planetfall selection",
    MISSION_ALERT = "Alert",
    MISSION_FORTIFY = "Fortify",
    MISSION_SLEEP = "Sleep",
    MISSION_SKIP = "Skip turn",
    MISSION_MOVE_TO = "Move mode",
    MISSION_HEAL = "Heal until healed",
    MISSION_WAKE = "Wake",
    MISSION_PILLAGE = "Pillage",
    COMMAND_DELETE = "Delete unit",
    COMMAND_CANCEL = "Cancel",
    COMMAND_STOP_AUTOMATION = "Stop automation",
    COMMAND_WAKE = "Wake",
    COMMAND_UPGRADE = "Upgrade",
}

function AccessibilitySemanticResolver.resolveEngineToken(tok)
    if tok == nil or tok == "" then return nil end
    return R.EngineLabels[tok]
end

--- Optional intent hint for future glossary / verbosity (movement, combat, city, diplomacy, unknown).
function AccessibilitySemanticResolver.detectIntent(tok)
    if not tok then return "unknown" end
    local t = tostring(tok)
    if t:match("^TXT_KEY_MISSION_") or t:match("^MISSION_") then
        return "orders"
    end
    if t:match("^TXT_KEY_INTERFACEMODE_") or t:match("^INTERFACEMODE_") then
        return "combat_movement"
    end
    if t:match("^TXT_KEY_TECH_") or t:match("^TXT_KEY_CITY_") then
        return "city_research"
    end
    if t:match("^TXT_KEY_DIPLO_") then
        return "diplomacy"
    end
    return "unknown"
end

print("CivBEAccess dev: AccessibilitySemanticResolver loaded.")
