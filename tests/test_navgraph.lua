-- test_navgraph.lua
-- Offline tests for CivBEAccess_NavigableGraph (ported from Civ V Access).
-- Exercises the sibling-context rule, root-swap on navigateUp, cycle wrap,
-- and the lambda-on-demand contract.

-- ── Search path so include() finds Shared modules ────────────────────────────
local _orig_include = include
function include(name)
    local dirs = {
        "src/dlc/UI/Shared",
        "src/dlc/UI/InGame",
        "src/dlc/UI/FrontEnd",
    }
    for _, dir in ipairs(dirs) do
        local path = dir .. "/" .. name .. ".lua"
        local f = io.open(path, "r")
        if f then f:close(); dofile(path); return end
    end
    -- Silently skip missing modules (some have complex deps)
end

dofile("src/dlc/UI/Shared/CivBEAccess_NavigableGraph.lua")

-- ── Minimal test helpers ─────────────────────────────────────────────────────
local _pass, _fail = 0, 0
local function check(desc, cond)
    if cond then
        _pass = _pass + 1
        -- print("  PASS  " .. desc)   -- uncomment for verbose output
    else
        _fail = _fail + 1
        print("  FAIL  " .. desc)
    end
end

-- Build a NavigableGraph cursor over an adjacency map.
-- adj = { nodeName = { parents={...}, children={...} }, ... }
local function buildCursor(adj, rootsOrder)
    local roots = rootsOrder or {}
    if #roots == 0 then
        for name, rec in pairs(adj) do
            if #rec.parents == 0 then roots[#roots+1] = name end
        end
        table.sort(roots)
    end
    return NavigableGraph.new({
        getParents  = function(n) return adj[n].parents   end,
        getChildren = function(n) return adj[n].children  end,
        getRoots    = function()  return roots             end,
    })
end

-- Diamond + second root graph used by most tests:
--   A   E
--   |   |
--   B   F
--  / \   \
-- C   D   (shared children G, H with D and F)
--  \ / \ /
--   G   H
local function diamond()
    return {
        A = { parents={},      children={"B"} },
        E = { parents={},      children={"F"} },
        B = { parents={"A"},   children={"C","D"} },
        F = { parents={"E"},   children={"H"} },
        C = { parents={"B"},   children={"G"} },
        D = { parents={"B"},   children={"G","H"} },
        G = { parents={"C","D"}, children={} },
        H = { parents={"D","F"}, children={} },
    }, {"A","E"}
end

-- ── Tests ────────────────────────────────────────────────────────────────────

print("[NavigableGraph]")

-- Constructor rejects missing lambda
local ok = pcall(NavigableGraph.new, {
    getParents  = function() return {} end,
    getChildren = function() return {} end,
    -- getRoots intentionally omitted
})
check("constructor rejects missing getRoots",  not ok)

-- navigateDown lands on first child and seeds siblings
local adj, rootsOrder = diamond()
local c = buildCursor(adj, rootsOrder)
c.moveTo("B")
local n = c.navigateDown()
check("navigateDown lands on first child C",   n == "C")
check("navigateDown seeds siblings",           c.hasSiblings())
local r, wrapped = c.cycleSibling(1)
check("cycleSibling moves to D",               r == "D")
check("no wrap on D→D cycle",                  not wrapped)
local r2, wrapped2 = c.cycleSibling(1)
check("cycle wraps from last back to C",       r2 == "C")
check("wrap flag set on rollover",             wrapped2)

-- navigateUp from leaf seeds parents as siblings
c = buildCursor(adj, rootsOrder)
c.moveTo("G")
n = c.navigateUp()
check("navigateUp from G lands on C",          n == "C")
check("parents of G are siblings",             c.hasSiblings())
r = c.cycleSibling(1)
check("Right among parents of G hits D",       r == "D")

-- navigateDown returns nil at leaf
c = buildCursor(adj, rootsOrder)
c.moveTo("G")
check("navigateDown at leaf returns nil",      c.navigateDown() == nil)
check("cursor unchanged at leaf",              c.current() == "G")

-- navigateUp returns nil at root
c = buildCursor(adj, rootsOrder)
c.moveTo("A")
check("navigateUp at root returns nil",        c.navigateUp() == nil)
check("cursor unchanged at root",              c.current() == "A")

-- Root-swap: up from B to A should yield root set as siblings
c = buildCursor(adj, rootsOrder)
c.moveTo("B")
n = c.navigateUp()
check("navigateUp B→A lands on root A",        n == "A")
check("root-swap: siblings = full root set",   c.hasSiblings())
r = c.cycleSibling(1)
check("Right from root A goes to root E",      r == "E")

-- moveTo drops sibling context
c = buildCursor(adj, rootsOrder)
c.moveTo("B")
c.navigateDown()   -- seeds siblings {C,D}
check("siblings seeded after navigateDown",    c.hasSiblings())
c.moveTo("D")
check("moveTo clears sibling context",         not c.hasSiblings())
local r3, w3 = c.cycleSibling(1)
check("cycleSibling no-op without siblings",   r3 == nil and not w3)

-- moveToWithSiblings seeds context
c = buildCursor(adj, rootsOrder)
c.moveToWithSiblings("A", {"A","E"})
check("moveToWithSiblings seeds siblings",     c.hasSiblings())
r = c.cycleSibling(1)
check("cycle on seeded roots hits E",          r == "E")

-- moveToWithSiblings finds position correctly
c = buildCursor(adj, rootsOrder)
c.moveToWithSiblings("E", {"A","E"})
r, wrapped = c.cycleSibling(1)
check("cycle from E (last) wraps to A",        r == "A")
check("wrap flag set when cycling from last",  wrapped)

-- Lambda-on-demand: mutation visible to next move
local adj2 = {
    A = { parents={},    children={"B"} },
    B = { parents={"A"}, children={"C"} },
    C = { parents={"B"}, children={} },
    D = { parents={"B"}, children={} },
}
c = buildCursor(adj2, {"A"})
c.moveTo("B")
check("first descent lands on C",              c.navigateDown() == "C")
adj2.B.children = {"D","C"}   -- mutate
c.moveTo("B")
check("second descent sees mutated list D",    c.navigateDown() == "D")

-- Introspection
c = buildCursor(adj, rootsOrder)
c.moveTo("B")
check("hasParents: B has parent A",            c.hasParents())
check("hasChildren: B has children",           c.hasChildren())
check("hasSiblings: false after moveTo",       not c.hasSiblings())
c.moveTo("A")
check("hasParents: A has none",                not c.hasParents())
c.moveTo("G")
check("hasChildren: G has none",               not c.hasChildren())

print(string.format("  %d passed, %d failed", _pass, _fail))
if _fail > 0 then
    os.exit(1)
end
