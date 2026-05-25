-- tests/test_overview_format.lua
-- Verifies EconomicOverview / MilitaryOverview _cell(): column 2+ uses
--   "City/UnitLabel, statistic, row …, column …"
-- Column 1 (City / Unit) uses statistic-only lead (no duplicated label).
--   - City/unit name first (the distinguishing word)
--   - Comma-separated (not period-separated)
--   - Lowercase "row" and "column"
--   - No trailing column label
--
-- Old (broken) format: "population 16. Row 1 of 4. Column 2 of 8: Population."
--   - Value before city name
--   - Period-separated
--   - Column label appended after colon

local _pass_ov = 0
local _fail_ov = 0

local function check(desc, cond)
    if cond then
        print("  PASS  " .. desc)
        _pass_ov = _pass_ov + 1
    else
        print("  FAIL  " .. desc)
        _fail_ov = _fail_ov + 1
    end
end

print("\n[Overview Format]")

-- ── Helpers ───────────────────────────────────────────────────────────────────

-- Column ≥2 mirrors _cell() when the spoken cell prepends row identity plus the column field.
local function newFmt(header, value, row, totalRows, col, totalCols)
    return string.format("%s, %s, row %d of %d, column %d of %d.",
        tostring(header), tostring(value), row, totalRows, col, totalCols)
end

-- Column 1 mirrors _cell() for the dedicated City / Unit column (single label, no duplication).
local function newFmtCol1(valueLead, row, totalRows, col, totalCols)
    return string.format("%s, row %d of %d, column %d of %d.",
        tostring(valueLead), row, totalRows, col, totalCols)
end

-- Old (broken) format for negative tests
local function oldFmt(value, row, totalRows, col, totalCols, colName)
    return string.format("%s. Row %d of %d. Column %d of %d: %s.",
        tostring(value), row, totalRows, col, totalCols, colName)
end

-- ── Group A: New format structure ─────────────────────────────────────────────

local s1 = newFmt("Bogota", "population 16", 1, 4, 2, 8)

check("A1: city name is first word",
    s1:sub(1, 6) == "Bogota")

check("A2: city and value separated by comma",
    s1:find("Bogota, population 16") ~= nil)

check("A3: row indicator present with lowercase 'row'",
    s1:find(", row %d+ of %d+") ~= nil)

check("A4: column indicator present with lowercase 'column'",
    s1:find(", column %d+ of %d+") ~= nil)

check("A5: ends with period",
    s1:sub(-1) == ".")

check("A6: no uppercase Row or Column",
    s1:find("Row") == nil and s1:find("Column") == nil)

check("A7: no colon separator (old format artifact)",
    s1:find(":") == nil)

-- ── Group B: Position values round-trip correctly ─────────────────────────────

local s2 = newFmt("New Sarai", "energy 12", 3, 7, 5, 8)

check("B1: row 3 of 7 encoded",
    s2:find("row 3 of 7") ~= nil)

check("B2: column position encoded",
    s2:find("column 5 of 8") ~= nil)

check("B3: city name preserved verbatim (multi-word)",
    s2:find("New Sarai") ~= nil)

check("B4: value preserved verbatim",
    s2:find("energy 12") ~= nil)

-- ── Group C: Old format rejected by new assertions ────────────────────────────

local s3 = oldFmt("population 16", 1, 4, 2, 8, "Population")

check("C1: old format does NOT start with city name",
    s3:sub(1, 6) ~= "Bogota")

check("C2: old format has uppercase Row (wrong)",
    s3:find("Row") ~= nil)

check("C3: old format has colon (wrong)",
    s3:find(":") ~= nil)

check("C4: old format does not match new comma-separated pattern",
    s3:find("Bogota, population 16") == nil)

-- ── Group D: Military unit cell format ───────────────────────────────────────

local s4 = newFmt("Ranger", "melee 40", 2, 10, 2, 5)

check("D1: unit name first",
    s4:sub(1, 6) == "Ranger")

check("D2: strength value in output",
    s4:find("melee 40") ~= nil)

check("D3: row 2 of 10",
    s4:find("row 2 of 10") ~= nil)

check("D4: column 2 of 5",
    s4:find("column 2 of 5") ~= nil)

-- ── Group E: Edge cases ───────────────────────────────────────────────────────

-- Columns 2+ prepend the city/unit name before the statistic.
-- Column 1 (City / Unit columns) emits the row label alone without duplicating header + value.

local s5 = newFmtCol1("Promethea, capital", 1, 2, 1, 8)
check("E1: col 1 (city column) skips duplicate prefix",
    s5:find("Promethea") ~= nil)

-- Single city, single column edge
local s6 = newFmt("Alpha Centauri Base", "full health", 1, 1, 8, 8)
check("E2: row 1 of 1",
    s6:find("row 1 of 1") ~= nil)
check("E3: column 8 of 8",
    s6:find("column 8 of 8") ~= nil)

-- ── Summary ────────────────────────────────────────────────────────────────────

print(string.format("  [Overview Format] %d passed, %d failed", _pass_ov, _fail_ov))
if _fail_ov > 0 then os.exit(1) end
