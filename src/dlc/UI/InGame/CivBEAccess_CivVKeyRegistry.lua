-- CivBEAccess_CivVKeyRegistry.lua
-- Authoritative list of Civ V Access keyboard assignments (README.md user guide +
-- src/dlc/UI/InGame/CivVAccess_UnitControlMovement.lua bind table +
-- CivVAccess_BaselineHandler.lua cursor / empire cluster).
-- Each row: chord, action, doc source, and where parity is implemented in CivBE.
--
-- README uses "Q A Z E D C" prose; shipped Civ V Access code uses Q/E/A/D/Z/C for
-- the six hex dirs (W is yields, X is combat — see BaselineHandler). Numpad
-- mirrors the full QWE/ASD/ZXC block per in-game strings (5 = centre S).
if CivBEAccess_CivVKeyRegistry then return end
CivBEAccess_CivVKeyRegistry = true

CivVKeyRegistry = CivVKeyRegistry or {}

CivVKeyRegistry.SOURCE_README      = "README.md"
CivVKeyRegistry.SOURCE_UNIT_MV     = "CivVAccess_UnitControlMovement.lua"
CivVKeyRegistry.SOURCE_BASELINE    = "CivVAccess_BaselineHandler.lua"
CivVKeyRegistry.SOURCE_HOTKEY_DOC  = "docs/hotkey-reference.md"

--- @type table[]  Flat list for tools / help systems.
CivVKeyRegistry.entries = {
    -- Menus (README — Menus)
    { chord = "Shift+?",        action = "Context help (every key in context)",        source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Ctrl+I",         action = "Civilopedia for focused item / tile",       source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Up/Down",        action = "Menu: previous/next item",                  source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Home/End",       action = "Menu: first/last item",                    source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Enter",          action = "Menu: activate (non-map contexts)",        source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Right/Left",     action = "Menu: drill into submenu / back",          source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Tab / Shift+Tab", action = "Menu: next/prev tab",                     source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "F1",             action = "Re-read menu description / dialogue",       source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "F12",            action = "Mod settings",                           source = CivVKeyRegistry.SOURCE_README,     impl = false },

    -- Map cursor cluster (BaselineHandler — movement + tile readout)
    { chord = "Q",              action = "Move screen-reader cursor NW",             source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "E",              action = "Move cursor NE",                           source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "A",              action = "Move cursor W",                            source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "D",              action = "Move cursor E",                            source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "Z",              action = "Move cursor SW",                           source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "C",              action = "Move cursor SE",                           source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "W",              action = "Read tile yields (cursor)",              source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "X",              action = "Read tile combat modifiers (cursor)",    source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "S",              action = "Read units on cursor tile",              source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "Shift+S",        action = "Coordinates relative to capital",         source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "Ctrl+S",         action = "Jump cursor to capital",                  source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "1–4",            action = "City tiers on cursor tile",                source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "Enter",          action = "Activate cursor tile",                     source = CivVKeyRegistry.SOURCE_BASELINE,    impl = false },
    { chord = "Numpad 7,8,9,4,5,6,1,2,3", action = "Mirror QWE/ASD/ZXC (+modifiers)", source = CivVKeyRegistry.SOURCE_BASELINE, impl = false },

    -- Surveyor (README)
    { chord = "Shift+W / Shift+X", action = "Surveyor: grow/shrink radius",       source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Shift+Q",        action = "Surveyor: sum yields in range",          source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Shift+A",        action = "Surveyor: count resources",              source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Shift+Z",        action = "Surveyor: terrain/features",            source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Shift+E",        action = "Surveyor: own units in range",           source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Shift+D",        action = "Surveyor: enemy units in range",         source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Shift+C",        action = "Surveyor: cities in range",              source = CivVKeyRegistry.SOURCE_README,     impl = false },

    -- Scanner (README)
    { chord = "Ctrl+PgUp/PgDn", action = "Scanner: categories",                   source = CivVKeyRegistry.SOURCE_README,     impl = true },
    { chord = "Shift+PgUp/PgDn", action = "Scanner: subcategories",               source = CivVKeyRegistry.SOURCE_README,     impl = true },
    { chord = "PgUp/PgDn",      action = "Scanner: items",                         source = CivVKeyRegistry.SOURCE_README,     impl = true },
    { chord = "Alt+PgUp/PgDn",  action = "Scanner: instances",                     source = CivVKeyRegistry.SOURCE_README,     impl = true },
    { chord = "Home/Backspace/End/Ctrl+F", action = "Scanner jumps/search",     source = CivVKeyRegistry.SOURCE_README,     impl = true },

    -- Bookmarks / beacons (README)
    { chord = "Ctrl+1–0",       action = "Save bookmark slot",                     source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Shift+1–0",      action = "Jump to bookmark",                       source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Alt+1–0",        action = "Speak vector to bookmark",             source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Ctrl+Shift+1–0", action = "Toggle beacon",                         source = CivVKeyRegistry.SOURCE_README,     impl = false },

    -- Units — selection (README)
    { chord = ". / ,",          action = "Next/prev unit needing orders",          source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Ctrl+. / Ctrl+,", action = "Cycle all own units",                  source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Ctrl+/",         action = "Recenter cursor on selected unit",       source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "/",              action = "Read selected unit info",                source = CivVKeyRegistry.SOURCE_README,     impl = false },

    -- Units — action menu + Alt quick actions (UnitControlMovement.getBindings)
    { chord = "Tab",            action = "Open unit action menu (list + browse)",   source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Up/Down",        action = "Action menu: prev/next available action", source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Enter",          action = "Action menu: commit highlighted action",  source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "1–9",            action = "Action menu: direct slot (while menu open)", source = CivVKeyRegistry.SOURCE_README,  impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+Q/E/A/D/Z/C", action = "Move unit one hex (NW/NE/W/E/SW/SE)",   source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+M",          action = "Move to target (interface mode)",        source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+F",          action = "Sentry / alert until enemy seen",         source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+S",         action = "Fortify military / sleep civilian",    source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+Numpad 5",   action = "Same as Alt+S (README alias)",            source = CivVKeyRegistry.SOURCE_README,     impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+W",          action = "Wake / cancel / stop automation",         source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+Numpad 8",   action = "Same as Alt+W (README alias)",           source = CivVKeyRegistry.SOURCE_README,     impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+X",          action = "Skip turn",                              source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+Numpad 2",   action = "Same as Alt+X (README alias)",           source = CivVKeyRegistry.SOURCE_README,     impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+H",          action = "Heal until full",                       source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+R",          action = "Ranged attack / airstrike mode",       source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+P",          action = "Pillage",                               source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+U",          action = "Upgrade",                               source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Alt+N",          action = "Rename unit",                           source = CivVKeyRegistry.SOURCE_UNIT_MV,    impl = "CivBEAccess_WorldViewAccess" },

    -- Target mode (README — after Move-To or Alt+R)
    { chord = "Space",          action = "Target mode: preview path or combat",    source = CivVKeyRegistry.SOURCE_README,     impl = "pass_through_engine" },
    { chord = "Enter",          action = "Target mode: commit",                    source = CivVKeyRegistry.SOURCE_README,     impl = "pass_through_engine" },
    { chord = "Shift+Enter",    action = "Target mode: queue move",               source = CivVKeyRegistry.SOURCE_README,     impl = "pass_through_engine" },

    -- Empire status (Baseline / README)
    { chord = "T",              action = "Turn + date (+ supply in Civ V fork)",   source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "R",              action = "Research status",                        source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "G",              action = "Gold / trade routes",                    source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "H",              action = "Happiness / golden age",                 source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "F",              action = "Faith (Civ V); mod uses plain F",        source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "P",              action = "Culture / policy timing",               source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "I",              action = "Tourism / influence",                   source = CivVKeyRegistry.SOURCE_README,     impl = false },

    -- Message buffer, end turn, screens: enumerating lightly — full list in README §§193–230
    { chord = "[ / ]",          action = "Message buffer step",                    source = CivVKeyRegistry.SOURCE_README,     impl = false },
    { chord = "Ctrl+Space",     action = "End turn (with blocker handling)",       source = CivVKeyRegistry.SOURCE_README,     impl = "CivBEAccess_WorldViewAccess" },
    { chord = "Ctrl+Shift+Space", action = "Force end past units-need-orders",    source = CivVKeyRegistry.SOURCE_README,     impl = "CivBEAccess_WorldViewAccess" },
    { chord = "F1–F10, Ctrl+C/T/R/L/E, …", action = "Various overview screens", source = CivVKeyRegistry.SOURCE_README, impl = false },

    -- Hotseat (README)
    { chord = "Ctrl+Shift+F12", action = "Hotseat mute toggle (Civ V)",           source = CivVKeyRegistry.SOURCE_README,     impl = false },
}

function CivVKeyRegistry.countImplemented()
    local n = 0
    for _, e in ipairs(CivVKeyRegistry.entries) do
        if type(e.impl) == "string" and e.impl ~= "" and e.impl ~= "pass_through_engine" then
            n = n + 1
        end
    end
    return n
end

function CivVKeyRegistry.printSummary()
    print("CivBEAccess dev: CivVKeyRegistry loaded — "
        .. tostring(#CivVKeyRegistry.entries)
        .. " documented chords, "
        .. tostring(CivVKeyRegistry.countImplemented())
        .. " with BE parity hooks.")
end

CivVKeyRegistry.printSummary()
