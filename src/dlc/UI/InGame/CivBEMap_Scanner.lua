-- CivBEMap_Scanner.lua
-- Hierarchical map-object snapshot browser for CivBE-Access (separate from surveyor).
-- Filename uses CivBEMap_ prefix so Havok/VFS indexing does not alias CivBEAccess_* stems.

if CivBEMap_Scanner_Module then return end
CivBEMap_Scanner_Module = true

include("CivBEAccess_Shared")
include("CivBEAccess_Speech")
include("CivBEAccess_TypeAheadSearch")
TRACE_LOAD("Scanner")

-- ── helpers ──────────────────────────────────────────────────────────────────

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

local function accSpeak(msg)
    Speech.speakInterrupt(msg)
end

local function hexDirection(x1, y1, x2, y2)
    local dx = x2 - x1
    local dy = y2 - y1
    if dx == 0 and dy == 0 then return "here" end
    local angle_fn = math.atan2 or function(dy_, dx_)
        return math.atan(dy_, dx_)
    end
    local angle = angle_fn(dy, dx) * 180 / math.pi
    angle = (angle + 360) % 360
    local dirs = {"east", "northeast", "north", "northwest", "west", "southwest", "south", "southeast"}
    local idx = math.floor((angle + 22.5) / 45) % 8 + 1
    return dirs[idx]
end

local function hexDist(x1, y1, x2, y2)
    return safe(function() return Map.PlotDistance(x1, y1, x2, y2) end, 0)
end

local function cursorXY()
    if not MapCursor or not MapCursor.softCursorXY then return 0, 0 end
    local ox, oy = MapCursor.softCursorXY()
    if ox == nil or oy == nil then return 0, 0 end
    return ox, oy
end

-- CivBE key remapping: arrows are QWERTY codes, PgUp/PgDn are O/R
local VK_PRIOR = 79   -- O key; Page Up (Windows was 33)
local VK_NEXT  = 82   -- R key; Page Down (Windows was 34)
local VK_HOME  = 36   -- unchanged
local VK_END   = 35   -- unchanged
local VK_BACK  = 8    -- unchanged
local VK_RET   = 13   -- unchanged
local VK_ESC   = 27   -- unchanged
local VK_SPACE = 32   -- unchanged
local VK_F     = (Keys and Keys.F) or 70

local function vkEq(a, b)
    local ta = tonumber(a) or a
    local tb = tonumber(b) or b
    return ta == tb
end

-- Navigation keys may arrive as Keys.* userdata or bare VK integers; accept both (CivBE UIManager modifiers stay on WorldView side).
local function priorLike(key)
    -- Check local constant (79/O in CivBE), legacy Windows code (33), and Keys object
    return vkEq(key, VK_PRIOR)
        or vkEq(key, 79)  -- O key (CivBE PgUp)
        or (Keys and Keys.VK_PRIOR and vkEq(key, Keys.VK_PRIOR))
        or (Keys and Keys.PRIOR and vkEq(key, Keys.PRIOR))
end

local function nextLike(key)
    -- Check local constant (82/R in CivBE), legacy Windows code (34), and Keys object
    return vkEq(key, VK_NEXT)
        or vkEq(key, 82)  -- R key (CivBE PgDn)
        or (Keys and Keys.VK_NEXT and vkEq(key, Keys.VK_NEXT))
        or (Keys and Keys.NEXT and vkEq(key, Keys.NEXT))
end

local function homeLike(key)
    return vkEq(key, VK_HOME)
        or vkEq(key, 36)
        or (Keys and Keys.VK_HOME and vkEq(key, Keys.VK_HOME))
        or (Keys and Keys.HOME and vkEq(key, Keys.HOME))
end

local function endLike(key)
    return vkEq(key, VK_END)
        or vkEq(key, 35)
        or (Keys and Keys.VK_END and vkEq(key, Keys.VK_END))
        or (Keys and Keys.END and vkEq(key, Keys.END))
end

local function localizeRowDescription(row)
    if not row then return "" end
    if row.Description then
        return safe(function() return Locale.Lookup(row.Description) end, "")
            or safe(function() return Locale.ConvertTextKey(row.Description) end, "")
            or tostring(row.Description)
    end
    return ""
end

local function activePlayerAndTeam()
    local iActive = safe(function() return Game.GetActivePlayer() end, -1)
    if iActive == nil or iActive < 0 then return nil, nil end
    local pActive = Players[iActive]
    if not pActive then return nil, nil end
    local team = safe(function() return pActive:GetTeam() end, -1)
    return pActive, team, iActive
end

-- ── unit / city utterances (game calls inside pcall) ─────────────────────────

local function unitSpeak(unit)
    return safe(function()
        local ux, uy = unit:GetX(), unit:GetY()
        local row = GameInfo.Units[unit:GetUnitType()]
        local lbl = localizeRowDescription(row)
        if lbl == "" then lbl = safe(function() return unit:GetName() end, "unit") end
        local maxHp = safe(function() return unit:GetMaxHitPoints() end, 1)
        local dmg = safe(function() return unit:GetDamage() end, 0)
        local curHp = maxHp - dmg
        return string.format(
            "%s. Strength %s. HP %s of %s. Plot %d, %d.",
            lbl,
            tostring(safe(function() return unit:GetBaseCombatStrength() end, 0)),
            tostring(curHp),
            tostring(maxHp),
            ux, uy
        )
    end, "unknown unit")
end

local function citySpeak(city)
    return safe(function()
        local nm = safe(function()
            return city.GetNameKey and Locale.Lookup(city:GetNameKey()) or city:GetName()
        end, "city")
        local prodTxt = safe(function()
            local uRow = GameInfo.Units[city:GetProductionUnit()]
            local bRow = GameInfo.Buildings[city:GetProductionBuilding()]
            return localizeRowDescription(uRow) ~= "" and localizeRowDescription(uRow)
                or localizeRowDescription(bRow) ~= "" and localizeRowDescription(bRow)
                or "nothing"
        end, "unknown")
        return string.format("%s. Population %d. Producing %s.",
            nm,
            safe(function() return city:GetPopulation() end, 0),
            prodTxt
        )
    end, "unknown city")
end

-- ── builders (only invoked from _rebuild; every game touch in pcall) ───────

local function buildMyUnits()
    local pActive, _, iActive = activePlayerAndTeam()
    local buckets = { Military = {}, Civilian = {}, Orbital = {}, Automated = {} }
    if not pActive then
        buckets.Civilian[#buckets.Civilian + 1] = {
            name = "No player",
            x = 0, y = 0,
            speak = function() return "No active player." end,
        }
    else
        for unit in pActive:Units() do
            safe(function()
                local okName, baseName = pcall(function()
                    local row = GameInfo.Units[unit:GetUnitType()]
                    local lbl = localizeRowDescription(row)
                    if lbl ~= "" then return lbl end
                    return unit:GetName()
                end)
                if not okName then baseName = "Unit" end
                local ux, uy = unit:GetX(), unit:GetY()
                local entry = {
                    baseName = baseName,
                    name = string.format("%s (%d,%d)", baseName, ux, uy),
                    x = ux, y = uy,
                    speak = function() return unitSpeak(unit) end,
                }
                if safe(function() return unit:IsOrbitalUnit() end, false) then
                    buckets.Orbital[#buckets.Orbital + 1] = entry
                elseif safe(function() return unit:IsAutomated() end, false) then
                    buckets.Automated[#buckets.Automated + 1] = entry
                elseif safe(function() return unit:IsCombatUnit() end, false) then
                    buckets.Military[#buckets.Military + 1] = entry
                else
                    buckets.Civilian[#buckets.Civilian + 1] = entry
                end
            end)
        end
    end

    local function groupByType(list)
        local byType = {}
        local order = {}
        for _, e in ipairs(list) do
            local typeName = e.baseName or (e.name:match("^(.-)%s%(") or e.name)
            if not byType[typeName] then
                byType[typeName] = {}
                order[#order + 1] = typeName
            end
            byType[typeName][#byType[typeName] + 1] = e
        end
        local items = {}
        for _, t in ipairs(order) do
            items[#items + 1] = { name = t, instances = byType[t] }
        end
        return items
    end

    local subcats = {}
    local function addSubcat(name, list)
        if #list > 0 then
            subcats[#subcats + 1] = { name = name, items = groupByType(list) }
        end
    end
    addSubcat("Military", buckets.Military)
    addSubcat("Civilian", buckets.Civilian)
    addSubcat("Orbital", buckets.Orbital)
    addSubcat("Automated", buckets.Automated)
    if #subcats == 0 then
        subcats[1] = {
            name = "None",
            items = {
                {
                    name = "No units",
                    instances = { { name = "No units", x = 0, y = 0, speak = function() return "No units." end } },
                },
            },
        }
    end
    return subcats
end

local function buildMyCities()
    local pActive, _, iActive = activePlayerAndTeam()
    local all, byPop, byProd = {}, {}, {}
    if not pActive then
        all[1] = {
            name = "No player", x = 0, y = 0,
            speak = function() return "No active player." end,
            pop = 0,
            turnsLeft = 9999,
        }
    else
        for city in pActive:Cities() do
            safe(function()
                local cid = safe(function() return city:GetID() end, -1)
                local e = {
                    name = safe(function()
                        return city.GetNameKey and Locale.Lookup(city:GetNameKey()) or city:GetName()
                    end, "city"),
                    x = safe(function() return city:GetX() end, 0),
                    y = safe(function() return city:GetY() end, 0),
                    speak = function() return citySpeak(city) end,
                    pop = safe(function() return city:GetPopulation() end, 0),
                    cityID = cid,
                    turnsLeft = safe(function() return city:GetProductionTurnsLeft() end, 9999),
                }
                all[#all + 1] = e
                byPop[#byPop + 1] = e
                local e2 = {
                    name = e.name,
                    x = e.x, y = e.y,
                    speak = e.speak,
                    pop = e.pop,
                    cityID = cid,
                    turnsLeft = e.turnsLeft,
                }
                byProd[#byProd + 1] = e2
            end)
        end
    end

    table.sort(byPop, function(a, b) return a.pop > b.pop end)
    table.sort(byProd, function(a, b)
        return (a.turnsLeft or 9999) < (b.turnsLeft or 9999)
    end)

    local function citiesToItems(list)
        local items = {}
        for _, e in ipairs(list) do
            items[#items + 1] = { name = e.name, instances = { e } }
        end
        return items
    end

    return {
        { name = "All", items = citiesToItems(all) },
        { name = "By Population", items = citiesToItems(byPop) },
        { name = "By Production", items = citiesToItems(byProd) },
    }
end

local function buildResources()
    local buckets = { Strategic = {}, Bonus = {}, Alien = {} }
    local nPlots = safe(function() return Map.GetNumPlots() end, 0) or 0
    for i = 0, nPlots - 1 do
        safe(function()
            local plot = Map.GetPlotByIndex(i)
            if not plot then return end
            local rType = plot:GetResourceType(Game.GetActiveTeam())
            if rType ~= nil and ResourceTypes and rType ~= ResourceTypes.NO_RESOURCE then
                local res = GameInfo.Resources[rType]
                local cls = res and res.ResourceClassType or ""
                local rn = localizeRowDescription(res)
                if rn == "" then rn = "Resource" end
                local e = {
                    name = string.format("%s (%d,%d)", rn, plot:GetX(), plot:GetY()),
                    x = plot:GetX(), y = plot:GetY(),
                    speak = function()
                        return string.format("%s at %d, %d. Quantity %d.",
                            rn, plot:GetX(), plot:GetY(),
                            safe(function() return plot:GetNumResource() end, 1)
                        )
                    end,
                }
                if cls == "RESOURCECLASS_STRATEGIC" or cls == "RESOURCECLASS_LUXURY" then
                    buckets.Strategic[#buckets.Strategic + 1] = e
                elseif cls == "RESOURCECLASS_BONUS" then
                    buckets.Bonus[#buckets.Bonus + 1] = e
                else
                    buckets.Alien[#buckets.Alien + 1] = e
                end
            end
        end)
    end

    local function groupRes(list)
        local byName, order = {}, {}
        for _, ent in ipairs(list) do
            local n = ent.name:match("^(.-)%s%(") or ent.name
            if not byName[n] then
                byName[n] = {}
                order[#order + 1] = n
            end
            byName[n][#byName[n] + 1] = ent
        end
        local items = {}
        for _, n in ipairs(order) do
            items[#items + 1] = { name = n, instances = byName[n] }
        end
        return items
    end

    local subcats = {}
    local function addR(name, list)
        subcats[#subcats + 1] = {
            name = name .. " (" .. #list .. ")",
            items = #list > 0 and groupRes(list) or {
                {
                    name = "None",
                    instances = { { name = "None", x = 0, y = 0, speak = function() return "None." end } },
                },
            },
        }
    end
    addR("Strategic", buckets.Strategic)
    addR("Bonus", buckets.Bonus)
    addR("Alien", buckets.Alien)
    return subcats
end

local function buildStations()
    local all = {}
    local nPlots = safe(function() return Map.GetNumPlots() end, 0) or 0
    for i = 0, nPlots - 1 do
        safe(function()
            local plot = Map.GetPlotByIndex(i)
            if not plot then return end
            if not safe(function() return plot:IsStation() end, false) then return end
            local st = safe(function() return Game.GetStationByID(plot:GetPlotIndex()) end, nil)
            local name = "Station"
            if st then
                name = safe(function()
                    if st.GetNameKey then return Locale.Lookup(st:GetNameKey()) end
                    if st.GetName then return st:GetName() end
                    return "Station"
                end, "Station")
            end
            local sx, sy = plot:GetX(), plot:GetY()
            all[#all + 1] = {
                name = string.format("%s (%d,%d)", name, sx, sy),
                x = sx, y = sy,
                speak = function()
                    return string.format("%s at %d, %d.", name, sx, sy)
                end,
            }
        end)
    end

    if #all == 0 then
        return {
            {
                name = "All (0)",
                items = {
                    {
                        name = "None",
                        instances = {
                            { name = "None", x = 0, y = 0, speak = function() return "No stations visible." end },
                        },
                    },
                },
            },
        }
    end
    local items = {}
    for _, e in ipairs(all) do
        items[#items + 1] = { name = e.name, instances = { e } }
    end
    return { { name = "All (" .. #all .. ")", items = items } }
end

local function buildEnemyUnits()
    local pActive, teamActive, iActive = activePlayerAndTeam()
    local byPlayer = {}
    local order = {}
    local maxMaj = safe(function() return GameDefines.MAX_MAJOR_CIVS end, 64) or 64
    if not pActive or teamActive == nil then
        return {
            {
                name = "None",
                items = {
                    {
                        name = "No visible enemies",
                        instances = {
                            {
                                name = "None",
                                x = 0, y = 0,
                                speak = function() return "No active player." end,
                            },
                        },
                    },
                },
            },
        }
    end
    for iPlayer = 0, maxMaj - 1 do
        safe(function()
            local p = Players[iPlayer]
            if not p or not p:IsAlive() or iPlayer == iActive then return end
            local atWar = safe(function()
                return Teams[teamActive]:IsAtWar(p:GetTeam())
            end, false)
            if not atWar then return end
            local pName = safe(function() return p:GetName() end, "Unknown")
            for unit in p:Units() do
                safe(function()
                    local plot = Map.GetPlot(unit:GetX(), unit:GetY())
                    if not plot then return end
                    local vis = safe(function() return plot:IsVisible(teamActive, false) end, false)
                    if not vis then return end
                    if not byPlayer[pName] then
                        byPlayer[pName] = {}
                        order[#order + 1] = pName
                    end
                    local okName, baseName = pcall(function()
                        local row = GameInfo.Units[unit:GetUnitType()]
                        local lbl = localizeRowDescription(row)
                        if lbl ~= "" then return lbl end
                        return unit:GetName()
                    end)
                    if not okName then baseName = "Unit" end
                    local ux, uy = unit:GetX(), unit:GetY()
                    byPlayer[pName][#byPlayer[pName] + 1] = {
                        baseName = baseName,
                        name = string.format("%s (%d,%d)", baseName, ux, uy),
                        x = ux, y = uy,
                        speak = function() return unitSpeak(unit) end,
                    }
                end)
            end
        end)
    end

    local subcats = {}
    for _, pName in ipairs(order) do
        local list = byPlayer[pName]
        local byType, typeOrder = {}, {}
        for _, e in ipairs(list) do
            local t = e.baseName or (e.name:match("^(.-)%s%(") or e.name)
            if not byType[t] then
                byType[t] = {}
                typeOrder[#typeOrder + 1] = t
            end
            byType[t][#byType[t] + 1] = e
        end
        local items = {}
        for _, t in ipairs(typeOrder) do
            items[#items + 1] = { name = t, instances = byType[t] }
        end
        subcats[#subcats + 1] = { name = pName, items = items }
    end

    if #subcats == 0 then
        subcats[1] = {
            name = "None",
            items = {
                {
                    name = "No visible enemies",
                    instances = {
                        {
                            name = "None",
                            x = 0, y = 0,
                            speak = function() return "No visible enemy units." end,
                        },
                    },
                },
            },
        }
    end
    return subcats
end

local function buildImprovements()
    local byType, order = {}, {}
    local nPlots = safe(function() return Map.GetNumPlots() end, 0) or 0
    for i = 0, nPlots - 1 do
        safe(function()
            local plot = Map.GetPlotByIndex(i)
            if not plot then return end
            local impID = plot:GetImprovementType()
            if impID and impID >= 0 and GameInfo.Improvements and GameInfo.Improvements[impID] then
                local imp = GameInfo.Improvements[impID]
                local name = localizeRowDescription(imp)
                if name == "" then name = "Improvement" end
                if not byType[name] then
                    byType[name] = {}
                    order[#order + 1] = name
                end
                byType[name][#byType[name] + 1] = {
                    name = string.format("%s (%d,%d)", name, plot:GetX(), plot:GetY()),
                    x = plot:GetX(),
                    y = plot:GetY(),
                    speak = function()
                        return string.format("%s at %d, %d.%s",
                            name, plot:GetX(), plot:GetY(),
                            safe(function()
                                return plot.HasMiasma and plot:HasMiasma() and " Miasma present." or ""
                            end, "")
                        )
                    end,
                }
            end
        end)
    end

    local subcats = {}
    for _, name in ipairs(order) do
        local instances = byType[name]
        subcats[#subcats + 1] = {
            name = name .. " (" .. #instances .. ")",
            items = { { name = name, instances = instances } },
        }
    end
    if #subcats == 0 then
        subcats[1] = {
            name = "None",
            items = {
                {
                    name = "None",
                    instances = {
                        { name = "None", x = 0, y = 0, speak = function() return "No improvements." end },
                    },
                },
            },
        }
    end
    return subcats
end

-- ── scanner state ────────────────────────────────────────────────────────────

local _scan = {
    cats = {
        { name = "My Units", build = buildMyUnits },
        { name = "My Cities", build = buildMyCities },
        { name = "Resources", build = buildResources },
        { name = "Stations", build = buildStations },
        { name = "Enemy Units", build = buildEnemyUnits },
        { name = "Improvements", build = buildImprovements },
    },
    catIdx = 1,
    subIdx = 1,
    itemIdx = 1,
    instIdx = 1,
    filter = "",
    _preJumpX = nil,
    _preJumpY = nil,
}

local function _clampIndex(idx, n)
    if n <= 0 then return 1 end
    if idx < 1 then return 1 end
    if idx > n then return n end
    return idx
end

local function _rebuild()
    local cat = _scan.cats[_scan.catIdx]
    if not cat then return end
    cat.subcats = safe(function()
        return cat.build()
    end, {
        {
            name = "Error",
            items = {
                {
                    name = "Build failed",
                    instances = {
                        {
                            name = "Error",
                            x = 0,
                            y = 0,
                            speak = function() return "Scanner error in category " .. tostring(cat.name) end,
                        },
                    },
                },
            },
        },
    })
    _scan.subIdx = 1
    _scan.itemIdx = 1
    _scan.instIdx = 1
    _scan.filter = ""
end

local function _cat() return _scan.cats[_scan.catIdx] end

local function _sub()
    local c = _cat()
    if not c or not c.subcats then return nil end
    return c.subcats[_scan.subIdx]
end

local function _items()
    local s = _sub()
    if not s or not s.items then return {} end
    if _scan.filter == "" then return s.items end
    local f = _scan.filter:lower()
    local out = {}
    for _, item in ipairs(s.items) do
        safe(function()
            if item.name:lower():find(f, 1, true) then
                out[#out + 1] = item
            end
        end)
    end
    return out
end

local function _syncItemInstBounds()
    local items = _items()
    local nIt = #items
    _scan.itemIdx = _clampIndex(_scan.itemIdx, nIt)
    local item = items[_scan.itemIdx]
    local nInst = item and item.instances and #item.instances or 0
    _scan.instIdx = _clampIndex(_scan.instIdx, math.max(nInst, 1))
end

local function _item()
    _syncItemInstBounds()
    local items = _items()
    return items[_scan.itemIdx]
end

local function _inst()
    local item = _item()
    if not item or not item.instances then return nil end
    return item.instances[_scan.instIdx]
end

local function speakItemInstOnly()
    local items = _items()
    local item = items[_scan.itemIdx]
    if not item then
        accSpeak("No items.")
        return
    end
    local sub = _sub()
    local bucket = (sub and sub.name) or "Listing"
    local nInst = item.instances and #item.instances or 0
    if nInst <= 1 then
        accSpeak(string.format("%s %d of %d.", bucket, _scan.itemIdx, #items))
    else
        accSpeak(string.format(
            "%s %d of %d. %d of %d.",
            bucket,
            _scan.itemIdx,
            #items,
            _scan.instIdx,
            nInst))
    end
    local inst = item.instances[_scan.instIdx]
    if inst then
        accSpeak(safe(function()
            return inst.speak()
        end, inst.name))
    else
        accSpeak("No entry here.")
    end
end

local function speakFullHierarchy()
    local c = _cat()
    accSpeak(string.format("Category %d of %d: %s.",
        _scan.catIdx, #_scan.cats, c and c.name or "?"))
    if not c or not c.subcats or #c.subcats == 0 then
        accSpeak("No subcategories.")
        return
    end
    local sub = _sub()
    accSpeak(string.format("Subcategory %d of %d: %s.",
        _scan.subIdx, #c.subcats, sub and sub.name or "none"))
    speakItemInstOnly()
end

-- Search mini-mode ────────────────────────────────────────────────────────────

local _searchMode = false
local _searchBuf = ""
-- TypeAheadSearch instance (lazy-initialized per search session via Scanner_SearchStart).
local _taSearch = nil

local function _wParamToAscii(wParam, shift)
    local wp = tonumber(wParam) or wParam
    if wp >= 65 and wp <= 90 then
        if shift then
            return string.char(wp)
        end
        return string.char(wp + 32)
    end
    if wp >= 48 and wp <= 57 then
        return string.char(wp)
    end
    if wp == VK_SPACE then return " " end
    if wp == 189 then return shift and "_" or "-" end
    return nil
end

function Scanner_IsSearchMode() return _searchMode end

function Scanner_SearchStart()
    _searchMode = true
    _searchBuf = ""
    -- Fresh TypeAheadSearch instance for ranked 6-tier matching on Enter.
    _taSearch = TypeAheadSearch and TypeAheadSearch.new() or nil
    accSpeak("Search: type to filter, Enter to apply, Escape to cancel.")
end

function Scanner_SearchChar(ch)
    if not ch or ch == "" then return end
    _searchBuf = _searchBuf .. ch
    if _taSearch then _taSearch:addChar(ch) end
    accSpeak(_searchBuf)
end

function Scanner_SearchBackspace()
    if #_searchBuf > 0 then
        _searchBuf = _searchBuf:sub(1, -2)
        if _taSearch then _taSearch:removeChar() end
        accSpeak((_searchBuf == "") and "empty" or _searchBuf)
    end
end

function Scanner_SearchApply()
    _searchMode = false
    _scan.filter = _searchBuf
    _scan.itemIdx = 1
    _scan.instIdx = 1

    -- Use TypeAheadSearch (6-tier ranked matching) when available and buffer non-empty.
    -- The search navigates to the best-ranked result in the current subcategory.
    if _taSearch and _searchBuf ~= "" then
        local sub = _sub()
        local allItems = (sub and sub.items) or {}
        local firstMatch = nil
        safe(function()
            _taSearch:search(
                #allItems,
                function(i)
                    local item = allItems[i]
                    return item and item.name or nil
                end,
                function(i)
                    if firstMatch == nil then firstMatch = i end
                    _scan.itemIdx = i
                end
            )
        end)
        local total = _taSearch and _taSearch:resultCount() or 0
        if total > 0 and firstMatch then
            _scan.instIdx = 1
            accSpeak(string.format("Filter '%s': %d result%s.",
                _searchBuf, total, total == 1 and "" or "s"))
            speakItemInstOnly()
            _taSearch = nil
            return
        end
        _taSearch = nil
    end

    -- Fallback: simple substring filter via existing _items() logic
    local items = _items()
    accSpeak(string.format("Filter '%s': %d result%s.",
        _scan.filter,
        #items,
        #items == 1 and "" or "s"))
    if #items > 0 then speakItemInstOnly() end
end

function Scanner_SearchCancel()
    _searchMode = false
    _searchBuf = ""
    _taSearch = nil
    accSpeak("Search cancelled.")
end

-- Public navigation API ──────────────────────────────────────────────────────

function Scanner_CatNext()
    local c = _cat()
    if not c or not c.subcats then
        _rebuild()
        speakFullHierarchy()
        return
    end
    local n = #_scan.cats
    _scan.catIdx = _scan.catIdx + 1
    if _scan.catIdx > n then _scan.catIdx = 1 end
    _rebuild()
    speakFullHierarchy()
end

function Scanner_CatPrev()
    local c = _cat()
    if not c or not c.subcats then
        _rebuild()
        speakFullHierarchy()
        return
    end
    local n = #_scan.cats
    _scan.catIdx = _scan.catIdx - 1
    if _scan.catIdx < 1 then _scan.catIdx = n end
    _rebuild()
    speakFullHierarchy()
end

function Scanner_SubNext()
    local c = _cat()
    if not c or not c.subcats then
        _rebuild()
        c = _cat()
        if not c or not c.subcats or #c.subcats == 0 then return end
        speakFullHierarchy()
        return
    end
    local n = #c.subcats
    _scan.subIdx = _scan.subIdx + 1
    if _scan.subIdx > n then _scan.subIdx = 1 end
    _scan.itemIdx = 1
    _scan.instIdx = 1
    speakFullHierarchy()
end

function Scanner_SubPrev()
    local c = _cat()
    if not c or not c.subcats then
        _rebuild()
        c = _cat()
        if not c or not c.subcats or #c.subcats == 0 then return end
        speakFullHierarchy()
        return
    end
    local n = #c.subcats
    _scan.subIdx = _scan.subIdx - 1
    if _scan.subIdx < 1 then _scan.subIdx = n end
    _scan.itemIdx = 1
    _scan.instIdx = 1
    speakFullHierarchy()
end

function Scanner_ItemNext()
    local items = _items()
    if #items == 0 then return end
    _scan.itemIdx = _scan.itemIdx + 1
    if _scan.itemIdx > #items then _scan.itemIdx = 1 end
    _scan.instIdx = 1
    speakItemInstOnly()
end

function Scanner_ItemPrev()
    local items = _items()
    if #items == 0 then return end
    _scan.itemIdx = _scan.itemIdx - 1
    if _scan.itemIdx < 1 then _scan.itemIdx = #items end
    _scan.instIdx = 1
    speakItemInstOnly()
end

function Scanner_InstNext()
    local item = _item()
    if not item or not item.instances or #item.instances == 0 then return end
    local n = #item.instances
    _scan.instIdx = _scan.instIdx + 1
    if _scan.instIdx > n then _scan.instIdx = 1 end
    local inst = item.instances[_scan.instIdx]
    accSpeak(safe(function()
        return inst.speak()
    end, inst.name))
end

function Scanner_InstPrev()
    local item = _item()
    if not item or not item.instances or #item.instances == 0 then return end
    local n = #item.instances
    _scan.instIdx = _scan.instIdx - 1
    if _scan.instIdx < 1 then _scan.instIdx = n end
    local inst = item.instances[_scan.instIdx]
    accSpeak(safe(function()
        return inst.speak()
    end, inst.name))
end

function Scanner_Jump()
    local inst = _inst()
    if not inst then
        accSpeak("Nothing to jump to.")
        return
    end
    local cx, cy = cursorXY()
    _scan._preJumpX = cx
    _scan._preJumpY = cy
    if MapCursor and MapCursor.softCursorJumpTo then
        local moved = safe(function()
            return MapCursor.softCursorJumpTo(inst.x, inst.y)
        end, false)
        if moved then
            accSpeak(string.format("Jumped to %s.", inst.name))
            return
        end
    end
    safe(function()
        UI.LookAt(Map.GetPlot(inst.x, inst.y), 0)
    end)
    accSpeak(string.format("At %d, %d. %s.", inst.x, inst.y, inst.name))
end

function Scanner_Distance()
    local inst = _inst()
    if not inst then
        accSpeak("Nothing selected.")
        return
    end
    local cx, cy = cursorXY()
    local dist = hexDist(cx, cy, inst.x, inst.y)
    local dir = hexDirection(cx, cy, inst.x, inst.y)
    accSpeak(string.format("%s. %d tile%s %s.",
        inst.name, dist, dist == 1 and "" or "s", dir))
end

function Scanner_Return()
    if _scan._preJumpX == nil or _scan._preJumpY == nil then
        accSpeak("No previous position.")
        return
    end
    local px, py = _scan._preJumpX, _scan._preJumpY
    safe(function()
        if MapCursor and MapCursor.softCursorJumpTo then
            MapCursor.softCursorJumpTo(px, py)
        end
    end)
    accSpeak(string.format("Returned to %d, %d.", px, py))
    _scan._preJumpX = nil
    _scan._preJumpY = nil
end

function Scanner_TryConsumeBackspace(key)
    local k = tonumber(key) or key
    if not vkEq(k, VK_BACK) and not (Keys and vkEq(k, Keys.VK_BACK)) then
        return false
    end
    if _scan._preJumpX == nil then return false end
    Scanner_Return()
    return true
end

function Scanner_AnnouncePosition()
    speakFullHierarchy()
end

function Scanner_Init()
    if not _cat() or not _cat().subcats then _rebuild() end
    Scanner_AnnouncePosition()
end

-- ── Bridge for WorldViewAccess (returns true when key absorbed) ───────────────

function CivBEMap_ScannerHandleKey(ctrl, shift, alt, wParam)
    local key = tonumber(wParam) or wParam

    -- Ctrl+F: search begin
    if ctrl and not shift and not alt and vkEq(key, VK_F) then
        if not Scanner_IsSearchMode() then Scanner_SearchStart() end
        return true
    end

    if Scanner_IsSearchMode() then
        if vkEq(key, VK_RET) or (Keys and vkEq(key, Keys.VK_RETURN)) then
            Scanner_SearchApply()
            return true
        end
        if vkEq(key, VK_ESC) or (Keys and vkEq(key, Keys.VK_ESCAPE)) then
            Scanner_SearchCancel()
            return true
        end
        if vkEq(key, VK_BACK) or (Keys and vkEq(key, Keys.VK_BACK)) then
            Scanner_SearchBackspace()
            return true
        end
        local ch = _wParamToAscii(key, shift == true)
        if ch then
            Scanner_SearchChar(ch)
            return true
        end
        return true
    end

    -- Category: Ctrl + PgUp/Dn → rebuild snapshot
    if ctrl and not shift and not alt then
        if priorLike(key) then
            Scanner_CatPrev()
            return true
        end
        if nextLike(key) then
            Scanner_CatNext()
            return true
        end
    end

    -- Subcategory
    if shift and not ctrl and not alt then
        if priorLike(key) then
            Scanner_SubPrev()
            return true
        end
        if nextLike(key) then
            Scanner_SubNext()
            return true
        end
    end

    -- Item
    if not ctrl and not shift and not alt then
        if priorLike(key) then
            Scanner_ItemPrev()
            return true
        end
        if nextLike(key) then
            Scanner_ItemNext()
            return true
        end
        if homeLike(key) then
            Scanner_Jump()
            return true
        end
        if endLike(key) then
            Scanner_Distance()
            return true
        end
        if Scanner_TryConsumeBackspace(key) then
            return true
        end
    end

    -- Instance
    if alt and not ctrl and not shift then
        if priorLike(key) then
            Scanner_InstPrev()
            return true
        end
        if nextLike(key) then
            Scanner_InstNext()
            return true
        end
    end

    return false
end

print("CivBEAccess dev: CivBEMap_Scanner loaded.")
