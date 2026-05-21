-- test_cityview.lua
-- Offline tests for CityView panel cycling logic.
--
-- Does NOT load CivBEAccess_CityViewAccess (it requires live game APIs like
-- UI.GetHeadSelectedCity, Players, Game, etc.).  Instead this file tests:
--   - The panel-count / name table that the module mirrors
--   - Nav.next() behaviour on the 5-panel item array (forward, backward, wrap)
--   - The numkey-to-panel-index arithmetic (keyboard 1-5 and numpad 1-5)
--   - Invariants: all panels reachable; all panel names non-empty
--
-- Nav is already loaded by test_nav.lua (which runs earlier in the suite).

local _pass, _fail = 0, 0
local function check(desc, cond)
    if cond then
        _pass = _pass + 1
    else
        _fail = _fail + 1
        print("  FAIL  " .. desc)
    end
end

print("[CityView]")

-- ── Panel constants (mirrored from CivBEAccess_CityViewAccess.lua) ────────────
local PANEL_COUNT = 5
local PANEL_NAMES = {
    [1] = "Summary",
    [2] = "Production",
    [3] = "Yields",
    [4] = "Affinity",
    [5] = "Growth",
}

check("P1: PANEL_COUNT is 5",                PANEL_COUNT == 5)
check("P2: panel 1 name is 'Summary'",       PANEL_NAMES[1] == "Summary")
check("P3: panel 2 name is 'Production'",    PANEL_NAMES[2] == "Production")
check("P4: panel 3 name is 'Yields'",        PANEL_NAMES[3] == "Yields")
check("P5: panel 4 name is 'Affinity'",      PANEL_NAMES[4] == "Affinity")
check("P6: panel 5 name is 'Growth'",        PANEL_NAMES[5] == "Growth")

-- ── Nav.next() on panel item array ───────────────────────────────────────────
-- CivBEAccess_CityViewAccess uses:
--   local _panelItems = {1, 2, 3, 4, 5}
--   Nav.next(_panelItems, _panel, ±1, _alwaysNav)
-- Nav.next returns the NEW INDEX into _panelItems (1-based).
-- Since _panelItems[k] == k for all k, the returned index equals the panel number.

local _panelItems = { 1, 2, 3, 4, 5 }
local function alwaysNav(_) return true end

local ni

-- Forward navigation
ni = Nav.next(_panelItems, 1, 1, alwaysNav)
check("N1: forward from panel 1 → panel 2",   ni == 2)

ni = Nav.next(_panelItems, 2, 1, alwaysNav)
check("N2: forward from panel 2 → panel 3",   ni == 3)

ni = Nav.next(_panelItems, 4, 1, alwaysNav)
check("N3: forward from panel 4 → panel 5",   ni == 5)

ni = Nav.next(_panelItems, 5, 1, alwaysNav)
check("N4: forward from panel 5 wraps → panel 1",  ni == 1)

-- Backward navigation
ni = Nav.next(_panelItems, 5, -1, alwaysNav)
check("N5: backward from panel 5 → panel 4",  ni == 4)

ni = Nav.next(_panelItems, 3, -1, alwaysNav)
check("N6: backward from panel 3 → panel 2",  ni == 2)

ni = Nav.next(_panelItems, 2, -1, alwaysNav)
check("N7: backward from panel 2 → panel 1",  ni == 1)

ni = Nav.next(_panelItems, 1, -1, alwaysNav)
check("N8: backward from panel 1 wraps → panel 5",  ni == 5)

-- ── Number-key to panel mapping ───────────────────────────────────────────────
-- Exact logic from CivBEAccess_CityViewAccess.lua (lines after key handler):
--   if nk >= 49 and nk <= 53 then numKey = nk - 48 end   -- keyboard 1-5
--   if nk >= 97 and nk <= 101 then numKey = nk - 96 end  -- numpad 1-5
local function keyToPanel(nk)
    local numKey = nil
    if nk >= 49 and nk <= 53  then numKey = nk - 48 end   -- keyboard 1-5
    if nk >= 97 and nk <= 101 then numKey = nk - 96 end   -- numpad  1-5
    return numKey
end

-- Keyboard row
check("K1: keyboard '1' (nk=49) → panel 1",   keyToPanel(49) == 1)
check("K2: keyboard '2' (nk=50) → panel 2",   keyToPanel(50) == 2)
check("K3: keyboard '3' (nk=51) → panel 3",   keyToPanel(51) == 3)
check("K4: keyboard '4' (nk=52) → panel 4",   keyToPanel(52) == 4)
check("K5: keyboard '5' (nk=53) → panel 5",   keyToPanel(53) == 5)

-- Numpad row
check("K6: numpad  1  (nk=97)  → panel 1",    keyToPanel(97)  == 1)
check("K7: numpad  5  (nk=101) → panel 5",    keyToPanel(101) == 5)

-- Out-of-range keys return nil
check("K8: nk=48 (below keyboard range) → nil",   keyToPanel(48)  == nil)
check("K9: nk=54 (above keyboard range) → nil",   keyToPanel(54)  == nil)
check("K10: nk=96 (below numpad range)  → nil",   keyToPanel(96)  == nil)
check("K11: nk=102 (above numpad range) → nil",   keyToPanel(102) == nil)

-- ── Invariants ────────────────────────────────────────────────────────────────

-- 1. Nav.next always returns a value in 1..PANEL_COUNT for any starting panel.
local allValid = true
for startPanel = 1, PANEL_COUNT do
    for _, dir in ipairs({ 1, -1 }) do
        local result = Nav.next(_panelItems, startPanel, dir, alwaysNav)
        if not result or result < 1 or result > PANEL_COUNT then
            allValid = false
        end
    end
end
check("I1: Nav.next on panel items always returns index in 1..5", allValid)

-- 2. Every panel number is reachable from every other panel via forward steps.
local function isReachable(from, to)
    local visited = {}
    local cur = from
    for _ = 1, PANEL_COUNT + 1 do
        cur = Nav.next(_panelItems, cur, 1, alwaysNav)
        if cur == to then return true end
        if visited[cur] then break end
        visited[cur] = true
    end
    return false
end
local allReachable = true
for a = 1, PANEL_COUNT do
    for b = 1, PANEL_COUNT do
        if a ~= b and not isReachable(a, b) then
            allReachable = false
        end
    end
end
check("I2: every panel is reachable from every other panel (forward)", allReachable)

-- 3. All panel name entries are non-empty strings.
local noGaps = true
for i = 1, PANEL_COUNT do
    if type(PANEL_NAMES[i]) ~= "string" or PANEL_NAMES[i] == "" then
        noGaps = false
    end
end
check("I3: all PANEL_NAMES entries are non-empty strings", noGaps)

-- 4. keyToPanel(nk) returns a value in 1..PANEL_COUNT for all mapped keys.
local allMapped = true
for nk = 49, 53 do        -- keyboard 1-5
    local p = keyToPanel(nk)
    if not p or p < 1 or p > PANEL_COUNT then allMapped = false end
end
for nk = 97, 101 do       -- numpad 1-5
    local p = keyToPanel(nk)
    if not p or p < 1 or p > PANEL_COUNT then allMapped = false end
end
check("I4: all mapped numkeys produce panel in 1..5", allMapped)

-- ── Summary ───────────────────────────────────────────────────────────────────
print(string.format("  %d passed, %d failed", _pass, _fail))
if _fail > 0 then
    os.exit(1)
end
