if Speech then return end

Speech = {}

include("CivBEAccess_AccessibilityTextService")

local ATS = AccessibilityTextService

local _MARKER = "ACCESSIBILITY: "

--- Global speech bus — only one screen may speak when _activeScreen is set.
Speech._activeScreen = nil
Speech._enabled = true

--- Developer-only diagnostics (must never use the ACCESSIBILITY narration prefix).
function Speech.logDev(message)
    print("CivBEAccess dev: " .. tostring(message))
end

--- Optional narrator-side trace (still uses ACCESSIBILITY: — only use for player-directed copy).
function Speech.logNarrationTrace(message)
    print(_MARKER .. "[trace] " .. tostring(message))
end

function Speech.setActiveScreen(screenId)
    Speech._activeScreen = screenId and tostring(screenId) or nil
    if TRACE then
        TRACE("Speech", "SET_SCREEN", tostring(Speech._activeScreen or "nil"))
    end
end

function Speech.clearActiveScreen(screenId)
    screenId = screenId and tostring(screenId) or nil
    if Speech._activeScreen == screenId then
        Speech._activeScreen = nil
        if TRACE then
            TRACE("Speech", "CLEAR_SCREEN", tostring(screenId or "nil"))
        end
    end
end

function Speech.activeScreen()
    return Speech._activeScreen
end

--- Phase 1 alias — `Speech.end` is invalid in Lua (`end` is reserved).
function Speech.releaseActiveScreen(screenId)
    Speech.clearActiveScreen(screenId)
end

function Speech.begin(owner)
    Speech.setActiveScreen(owner)
end

function Speech.activeOwner()
    return Speech._activeScreen
end

function Speech.silenceAll()
    Speech._activeScreen = nil
    local ok, err = pcall(function()
        if tolk then
            tolk.speak("", true)
            tolk.silence()
        end
    end)
    if not ok then
        print("CivBEAccess dev: Speech.silenceAll error: " .. tostring(err))
    end
    if TRACE then
        TRACE("Speech", "SILENCE_ALL", "ok")
    end
end

local function _screenAllows(screenId)
    if not Speech._enabled then
        return false
    end
    if Speech._activeScreen == nil then
        return true
    end
    -- Untagged calls (legacy Speech.say) are always allowed. The active-screen
    -- gate only suppresses *other tagged screens'* deferred callbacks so their
    -- stale announcements don't bleed through; it must not silence the large
    -- body of untagged announcements while a screen is active.
    if screenId == nil then
        return true
    end
    return tostring(screenId) == Speech._activeScreen
end

local function _emit(line, interrupt, screenId)
    if not _screenAllows(screenId) then
        if TRACE then
            TRACE("Speech", "BLOCKED", "screen=%s active=%s text=%s",
                tostring(screenId), tostring(Speech._activeScreen), tostring(line))
        end
        return
    end
    if TRACE then
        TRACE("Speech", "SPEAK", "screen=%s interrupt=%s text=%s",
            tostring(screenId or Speech._activeScreen or "none"),
            tostring(interrupt == true),
            tostring(line))
    end
    local intr = interrupt == true
    local ok, err = pcall(function()
        if tolk then tolk.speak(line, intr) end
    end)
    if not ok then
        print("CivBEAccess dev: Speech emit tolk error: " .. tostring(err))
    end

    if not tolk then
        local ok2, err2 = pcall(function()
            if CivBEAccess and CivBEAccess.SpeakDirect then
                CivBEAccess.SpeakDirect(line, intr)
            end
        end)
        if not ok2 then
            print("CivBEAccess dev: Speech emit SpeakDirect error: " .. tostring(err2))
        end
    end

    print(_MARKER .. line)
end

--- Unified gameplay speech entry — mandatory path for audible UI strings.
function SpeakAccessible(text, opts)
    opts = opts or {}
    local interrupt = opts.interrupt == true
    if opts.suppressSpeech then return false end
    local screenId = opts._speechScreen
    if not _screenAllows(screenId) then return false end

    local processed = ATS.PrepareForSpeech(text, opts)
    if processed == nil or processed == "" then return false end
    if ATS.shouldDedupe(processed, opts) then return false end

    _emit(processed, interrupt, screenId)
    return true
end

function Speech.say(text, interrupt)
    return SpeakAccessible(text, { interrupt = interrupt == true }) ~= false
end

local _muted = false

function Speech.setMuted(bool)
    _muted = (bool == true)
end

function Speech.isMuted()
    return _muted
end

-- NOTE: do NOT pass skipPipeline=true here. The fast path in
-- ATS.PrepareForSpeech bypasses SanitizeText, which is where [COLOR_*] /
-- [ENDCOLOR] / [ICON_*] markup gets stripped. BaseMenu and most overlay
-- announcements feed action labels containing those tags through this path.
-- speakNavigation (true arrow-spam) keeps the fast path; per-utterance speech
-- (menus, popups, state changes) goes through full sanitization.
local function _speakInterruptImpl(text, screenId)
    if _muted then return end
    if not _screenAllows(screenId) then return end
    SpeakAccessible(text, { interrupt = true, _speechScreen = screenId })
end

local function _speakQueuedImpl(text, screenId)
    if _muted then return end
    if not _screenAllows(screenId) then return end
    SpeakAccessible(text, { interrupt = false, _speechScreen = screenId })
end

--- Internal ingress only. External modules must use Speech.announce.
function Speech.speakInterrupt(text, screenId)
    _speakInterruptImpl(text, screenId)
end

function Speech.speakQueued(text, screenId)
    _speakQueuedImpl(text, screenId)
end

--- Rapid focus navigation: log-bridge only (does not call in-process tolk).
--- Proxy monitor / be_listener speak the ACCESSIBILITY line; routing via print
--- avoids Havok OOM on arrow spam. Navigation interrupts (each focus move
--- replaces the previous announcement), so the interrupt hint is true.
function Speech.speakNavigation(text, screenId)
    if _muted then return end
    if not _screenAllows(screenId) then return end
    local processed = ATS.PrepareForSpeech(text, { skipPipeline = true })
    if processed == nil or processed == "" then return end
    if ATS.shouldDedupe(processed, {}) then return end
    if TRACE then
        TRACE("Speech", "SPEAK", "screen=%s interrupt=true text=%s",
            tostring(screenId or Speech._activeScreen or "none"),
            tostring(processed))
    end
    print(_MARKER .. processed)
end

function Speech.silence()
    local ok, err = pcall(function()
        if tolk then tolk.silence() end
    end)
    if not ok then
        print("CivBEAccess dev: Speech.silence error: " .. tostring(err))
    end
    if TRACE then
        TRACE("Speech", "SILENCE", "screen=%s", tostring(Speech._activeScreen or "none"))
    end
end

function Speech.sayEngineRaw(text, interrupt)
    if not ATS.DEBUG_EXPOSE_ENGINE_TOKENS then
        return SpeakAccessible(text, { interrupt = interrupt == true })
    end
    local line = tostring(text or "")
    if line == "" then return false end
    local intr = interrupt == true
    if not ATS.shouldDedupe(line, { forceSpeak = true }) then end
    _emit(line, intr, nil)
    return true
end

function Speech.is_proxy_loaded()
    if tolk ~= nil then return true end
    if CivBEAccess and CivBEAccess.IsProxyLoaded then
        return CivBEAccess.IsProxyLoaded() == true
    end
    return false
end

Speech.onContextEvent = Speech.onContextEvent or function(...) end

local function _loc(key)
    if not key or key == "" then return "" end
    if Locale and Locale.Lookup then return Locale.Lookup(key) end
    if Locale and Locale.ConvertTextKey then return Locale.ConvertTextKey(key) end
    return tostring(key)
end

local function _gameTypeLabel(tableName, typeId)
    if not typeId or not GameInfo or not GameInfo[tableName] then return "" end
    local row = GameInfo[tableName][typeId]
    if row and row.Description then return _loc(row.Description) end
    return tostring(typeId)
end

local function _unitDisplayName(snap)
    if not snap then return "Unit" end
    if snap.nameKey then
        local nm = _loc(snap.nameKey)
        if nm ~= "" then return nm end
    end
    if snap.name and snap.name ~= "" then return snap.name end
    if snap.role and snap.role ~= "" then return snap.role end
    return "Unit"
end

local function _plotLabelParts(snap)
    local parts = {}
    if not snap then return parts end
    -- Fog-of-war classes from WorldVisibility.lua: a hidden plot has never been
    -- seen by the active player (no terrain/feature/improvement info available);
    -- a partial plot has been revealed but is not currently visible. Speak the
    -- Civ-V-Access-style vocabulary so the player knows WHY no detail follows.
    if snap.hidden == true or snap.visibility == "hidden" then
        parts[#parts + 1] = "Unexplored"
        return parts
    end
    if snap.labels then
        for _, n in ipairs(snap.labels) do parts[#parts + 1] = n end
        return parts
    end
    local t = _gameTypeLabel("Terrains", snap.terrainType)
    if t ~= "" then parts[#parts + 1] = t end
    t = _gameTypeLabel("Features", snap.featureType)
    if t ~= "" then parts[#parts + 1] = t end
    t = _gameTypeLabel("Improvements", snap.improvementType)
    if t ~= "" then parts[#parts + 1] = t end
    t = _gameTypeLabel("Resources", snap.resourceType)
    if t ~= "" then parts[#parts + 1] = t end
    if snap.cityNameKey then
        local cn = _loc(snap.cityNameKey)
        if cn ~= "" then parts[#parts + 1] = cn end
    end
    if snap.territoryOwnerId ~= nil and snap.territoryOwnerId >= 0 then
        local activeID = Game and Game.GetActivePlayer and Game.GetActivePlayer() or nil
        if activeID ~= nil and snap.territoryOwnerId ~= activeID and Players and Players[snap.territoryOwnerId] then
            local desc = safe(function()
                return _loc(Players[snap.territoryOwnerId]:GetCivilizationDescription())
            end, "")
            if desc ~= "" then parts[#parts + 1] = desc .. " territory" end
        end
    end
    for _, ent in ipairs(snap.entities or {}) do
        local nm = ent.nameKey and _loc(ent.nameKey) or ""
        if nm == "" and ent.role then nm = ent.role end
        if nm ~= "" then parts[#parts + 1] = nm end
    end
    if snap.unitNames then
        for _, n in ipairs(snap.unitNames) do parts[#parts + 1] = n end
    end
    return parts
end

local function safe(fn, fallback)
    local ok, v = pcall(fn)
    if ok then return v end
    return fallback
end

--- Structured data → spoken text (no gameplay logic; phrasing only).
function Speech.render(kind, data)
    data = data or {}
    if kind == "no_cursor_tile" then return "No tile under cursor."
    elseif kind == "edge_of_map" then return "Edge of map."
    elseif kind == "action_label" then
        if data.rawLabelKey then return _loc(data.rawLabelKey) end
        if data.label then return data.label end
        return data.actionType or "Action"
    elseif kind == "plot_label" then
        local parts = _plotLabelParts(data)
        if #parts > 0 then return table.concat(parts, ", ") end
        -- Defensive fallbacks below the explicit "Unexplored" path in _plotLabelParts:
        if data.visibility == "partial" then return "Fogged" end
        return "Tile"
    elseif kind == "plot_glance" then
        local text = Speech.render("plot_label", data.snap or data)
        if data.announceCoords and data.snap then
            text = text .. ". " .. tostring(data.snap.x) .. ", " .. tostring(data.snap.y)
        end
        return text .. "."
    elseif kind == "tile_units" then
        local total = data.totalOnTile or 0
        if total < 1 then return "No units on this tile." end
        local parts = { tostring(total) .. (total == 1 and " unit" or " units") .. " on tile" }
        if data.ownedCount and data.ownedCount > 0 then
            parts[#parts + 1] = tostring(data.ownedCount) .. " yours"
        end
        if data.foreignVisibleCount and data.foreignVisibleCount > 0 then
            parts[#parts + 1] = tostring(data.foreignVisibleCount) .. " foreign visible"
        elseif data.foreignCount and data.foreignCount > 0 then
            parts[#parts + 1] = tostring(data.foreignCount) .. " foreign"
        end
        for _, u in ipairs(data.units or {}) do
            local line = _unitDisplayName(u)
            if u.stackIndex and u.stackSize and u.stackSize > 1 then
                line = line .. " (" .. tostring(u.stackIndex) .. " of " .. tostring(u.stackSize) .. " owned)"
            end
            if u.maxHp and u.maxHp > 0 then line = line .. ", " .. tostring(u.hp) .. " HP" end
            if u.moves ~= nil then line = line .. ", " .. tostring(u.moves) .. " moves" end
            parts[#parts + 1] = line
        end
        for _, u in ipairs(data.foreignUnits or {}) do
            local line = _unitDisplayName(u)
            if u.role then line = line .. " (" .. tostring(u.role) .. ")" end
            if u.maxHp and u.maxHp > 0 then line = line .. ", " .. tostring(u.hp) .. " HP" end
            parts[#parts + 1] = "Foreign: " .. line
        end
        return table.concat(parts, ". ") .. "."
    elseif kind == "unit_brief" then
        local d = data
        local parts = { _unitDisplayName(d) }
        if d.moves ~= nil and d.maxMoves ~= nil then
            if d.moves == 0 then parts[#parts + 1] = "No moves"
            elseif d.moves < d.maxMoves then
                parts[#parts + 1] = tostring(d.moves) .. " of " .. tostring(d.maxMoves) .. " moves"
            end
        end
        if d.maxHp and d.maxHp > 0 and d.hp and d.hp < d.maxHp then
            parts[#parts + 1] = tostring(d.hp) .. " of " .. tostring(d.maxHp) .. " HP"
        end
        if d.orbital and d.orbital.active then
            if d.orbital.turnsUntil and d.orbital.turnsUntil > 0 then
                parts[#parts + 1] = "Orbital unit. Ready in " .. tostring(d.orbital.turnsUntil) .. " turns"
            else
                parts[#parts + 1] = "Orbital unit"
            end
        end
        local st = d.statusFlags or {}
        if st.automated then parts[#parts + 1] = "Automated" end
        if st.embarked then parts[#parts + 1] = "Embarked" end
        if st.fortified then parts[#parts + 1] = "Fortified" end
        if st.sleeping then parts[#parts + 1] = "Sleeping" end
        if d.canPromote then parts[#parts + 1] = "Can be promoted." end
        return table.concat(parts, ". ") .. "."
    elseif kind == "player_turn" then
        return "Turn " .. tostring(data.turn or 0) .. "."
    elseif kind == "player_turn_end" then
        return "Turn ended."
    elseif kind == "research_complete" then
        local nm = _gameTypeLabel("Technologies", data.techTypeId)
        if nm == "" and data.techKey then nm = _loc(data.techKey) end
        if nm == "" then nm = "Technology" end
        return nm .. " researched."
    elseif kind == "promotion_ready" then
        return _unitDisplayName(data) .. ". Can be promoted."
    elseif kind == "unit_dossier" then
        local d = data
        local parts = { _unitDisplayName(d) }
        if d.maxHp and d.maxHp > 0 then
            parts[#parts + 1] = tostring(d.hp) .. " of " .. tostring(d.maxHp) .. " HP"
        end
        if d.moves and d.maxMoves then
            parts[#parts + 1] = tostring(d.moves) .. " of " .. tostring(d.maxMoves) .. " moves"
        end
        if d.combat and d.combat > 0 then
            local line = "Strength " .. tostring(d.combat)
            if d.ranged and d.ranged > 0 then line = line .. ", ranged " .. tostring(d.ranged) end
            parts[#parts + 1] = line
        elseif d.ranged and d.ranged > 0 then
            parts[#parts + 1] = "Ranged strength " .. tostring(d.ranged)
        end
        if d.orbital and d.orbital.active then
            if d.orbital.turnsUntil and d.orbital.turnsUntil > 0 then
                parts[#parts + 1] = "Orbital unit. Ready in " .. tostring(d.orbital.turnsUntil) .. " turns"
            else
                parts[#parts + 1] = "Orbital unit"
            end
        end
        local st = d.statusFlags or d.status or {}
        local flags = {}
        if st.automated then flags[#flags + 1] = "automated" end
        if st.embarked then flags[#flags + 1] = "embarked" end
        if st.fortified then flags[#flags + 1] = "fortified" end
        if st.sleeping then flags[#flags + 1] = "sleeping" end
        if st.trade then flags[#flags + 1] = "trade unit" end
        if #flags > 0 then parts[#parts + 1] = table.concat(flags, ", ") end
        if d.canPromote then parts[#parts + 1] = "Can be promoted." end
        if d.promotionNameKeys and #d.promotionNameKeys > 0 then
            local promoNames = {}
            for _, key in ipairs(d.promotionNameKeys) do
                local nm = _loc(key)
                if nm ~= "" then promoNames[#promoNames + 1] = nm end
            end
            if #promoNames > 0 then
                parts[#parts + 1] = "Promotions: " .. table.concat(promoNames, ", ")
            end
        elseif d.promotionIds and #d.promotionIds > 0 and GameInfo and GameInfo.UnitPromotions then
            local promoNames = {}
            for _, pid in ipairs(d.promotionIds) do
                local row = GameInfo.UnitPromotions[pid]
                if row and row.Description then promoNames[#promoNames + 1] = _loc(row.Description) end
            end
            if #promoNames > 0 then
                parts[#parts + 1] = "Promotions: " .. table.concat(promoNames, ", ")
            end
        elseif d.promotions and #d.promotions > 0 then
            parts[#parts + 1] = "Promotions: " .. table.concat(d.promotions, ", ")
        end
        if d.plot then
            parts[#parts + 1] = Speech.render("plot_label", d.plot)
        end
        parts[#parts + 1] = tostring(d.actionsAvailable or 0) .. " actions available"
        return table.concat(parts, ". ") .. "."
    elseif kind == "unit_selected" then
        local d = data.snap or data
        local ctx = data.context or {}
        local parts = { _unitDisplayName(d) .. " selected" }
        if ctx.stackIndex and ctx.stackSize and ctx.stackSize > 1 then
            parts[#parts + 1] = "Unit " .. tostring(ctx.stackIndex) .. " of " .. tostring(ctx.stackSize) .. " owned on tile"
        elseif ctx.ownedOnTile and ctx.ownedOnTile > 1 then
            parts[#parts + 1] = tostring(ctx.ownedOnTile) .. " of your units on this tile"
        end
        if ctx.foreignVisibleOnTile and ctx.foreignVisibleOnTile > 0 then
            parts[#parts + 1] = tostring(ctx.foreignVisibleOnTile) .. " foreign visible"
        end
        return table.concat(parts, ". ") .. "."
    elseif kind == "unit_picker_open" then
        return tostring(data.count or 0) .. " units on tile. Unit picker."
    elseif kind == "plot_yields" then
        local parts = {}
        for _, y in ipairs(data.yields or {}) do
            parts[#parts + 1] = tostring(y.amount) .. " " .. y.kind
        end
        if data.health and data.health > 0 then
            parts[#parts + 1] = tostring(data.health) .. " health"
        end
        return (#parts > 0) and table.concat(parts, ", ") or "No yields"
    elseif kind == "plot_combat" then
        local parts = {}
        if data.hills then parts[#parts + 1] = "Hills" end
        if data.defenseModifier and data.defenseModifier ~= 0 then
            parts[#parts + 1] = "Defense modifier " .. tostring(data.defenseModifier) .. "%"
        end
        if data.moveCost then parts[#parts + 1] = "Move cost " .. tostring(data.moveCost) end
        if data.impassable then parts[#parts + 1] = "Impassable" end
        return (#parts > 0) and table.concat(parts, ". ") or "No combat detail"
    elseif kind == "city_tier" then
        local c = data
        if not c then return "City." end
        local line = (c.nameKey and _loc(c.nameKey) ~= "" and _loc(c.nameKey)) or c.name or "City"
        if c.population then line = line .. ", population " .. tostring(c.population) end
        if c.capital then line = line .. ", capital" end
        if c.tier >= 2 and c.productionKey then
            line = line .. ". Building " .. _loc(c.productionKey)
        elseif c.tier >= 2 and c.production then
            line = line .. ". Building " .. c.production
        end
        if c.tier >= 2 and c.foodDelta then
            if c.foodDelta > 0 then line = line .. ". +" .. tostring(c.foodDelta) .. " food per turn"
            elseif c.foodDelta < 0 then line = line .. ". " .. tostring(c.foodDelta) .. " food per turn" end
        end
        if c.tier >= 3 and c.energy then line = line .. ". " .. tostring(c.energy) .. " energy" end
        if c.tier >= 3 and c.science then line = line .. ". " .. tostring(c.science) .. " science" end
        if c.tier >= 4 and c.culture then line = line .. ". " .. tostring(c.culture) .. " culture" end
        if c.tier >= 4 and c.hp and c.maxHp then
            line = line .. ". " .. tostring(c.hp) .. " of " .. tostring(c.maxHp) .. " HP"
        end
        return line .. "."
    elseif kind == "player_turn" then
        return data.turn and ("Turn " .. tostring(data.turn) .. ".") or "Turn unknown."
    elseif kind == "player_research" then
        if not data.active then return "No active research." end
        local nm = (data.techKey and _loc(data.techKey) ~= "" and _loc(data.techKey))
            or data.name or data.techType or "technology"
        if data.turnsLeft and data.turnsLeft > 0 then
            return "Researching " .. nm .. ". " .. tostring(data.turnsLeft) .. " turns."
        end
        return "Researching " .. nm .. "."
    elseif kind == "player_energy" then
        return data.known and ("Energy per turn: " .. tostring(data.perTurn) .. ".") or "Energy unknown."
    elseif kind == "player_health" then
        return data.known and ("Empire health: " .. tostring(data.total) .. " total.") or "Health unknown."
    elseif kind == "player_culture" then
        return data.known and ("Culture per turn: " .. tostring(data.perTurn) .. ".") or "Culture unknown."
    elseif kind == "player_affinities" then
        if not data.entries or #data.entries == 0 then return "No affinity progress yet." end
        local parts = {}
        for _, e in ipairs(data.entries) do
            local nm = e.id:gsub("AFFINITY_", ""):lower()
            nm = nm:sub(1, 1):upper() .. nm:sub(2)
            local progress = (e.value and (" (" .. tostring(math.floor(e.value)) .. ")")) or ""
            parts[#parts + 1] = nm .. " " .. tostring(e.level) .. progress
        end
        return "Affinities: " .. table.concat(parts, ". ") .. "."
    elseif kind == "no_player" then return "No player."
    elseif kind == "no_capital" then return "No capital."
    elseif kind == "no_capital_city" then return "No capital city."
    elseif kind == "capital" then return "Capital."
    elseif kind == "capital_distance" then
        return data.known and (tostring(data.tiles) .. " tiles from capital.") or "Distance unavailable."
    elseif kind == "surveyor_radius" then return "Radius " .. tostring(data.radius) .. "."
    elseif kind == "surveyor_yields" then
        local yieldNames = { "food", "production", "energy", "science", "culture" }
        local parts = {}
        for _, y in ipairs(data.yields or {}) do
            local nm = yieldNames[(y.yieldIndex or 0) + 1] or "yield"
            parts[#parts + 1] = tostring(y.total) .. " " .. nm
        end
        for _, y in ipairs(data.parts or {}) do parts[#parts + 1] = y end
        return "Radius " .. tostring(data.radius) .. ": "
            .. ((#parts > 0) and table.concat(parts, ", ") or "no yields")
    elseif kind == "surveyor_resources" then
        local parts = {}
        for _, e in ipairs(data.resources or {}) do
            local nm = _gameTypeLabel("Resources", e.resourceType)
            parts[#parts + 1] = tostring(e.count) .. " " .. nm
        end
        for _, p in ipairs(data.parts or {}) do parts[#parts + 1] = p end
        return "Radius " .. tostring(data.radius) .. " resources: "
            .. ((#parts > 0) and table.concat(parts, ", ") or "none")
    elseif kind == "surveyor_terrain" then
        local parts = {}
        for _, e in ipairs(data.terrain or {}) do
            local nm = _gameTypeLabel("Terrains", e.terrainType)
            if nm == "" then nm = _gameTypeLabel("Features", e.terrainType) end
            parts[#parts + 1] = tostring(e.count) .. " " .. nm
        end
        for _, p in ipairs(data.parts or {}) do parts[#parts + 1] = p end
        return "Radius " .. tostring(data.radius) .. ": "
            .. ((#parts > 0) and table.concat(parts, ", ") or "only open terrain")
    elseif kind == "surveyor_units" then
        local parts = {}
        for _, e in ipairs(data.units or {}) do
            parts[#parts + 1] = tostring(e.count) .. " " .. _loc(e.nameKey)
        end
        for _, p in ipairs(data.parts or {}) do parts[#parts + 1] = p end
        local who = data.ownOnly and "own units" or (data.label or "units")
        return "Radius " .. tostring(data.radius) .. " " .. who .. ": "
            .. ((#parts > 0) and table.concat(parts, ", ") or "none")
    elseif kind == "surveyor_cities" then
        local parts = {}
        for _, c in ipairs(data.cities or {}) do
            if c.nameKey or c.name then
                local nm = c.nameKey and _loc(c.nameKey) or c.name
                parts[#parts + 1] = nm .. " (" .. tostring(c.distance or c.dist or "?") .. ")"
            end
        end
        if #parts == 0 and type((data.cities or {})[1]) == "string" then
            return "Radius " .. tostring(data.radius) .. " cities: " .. table.concat(data.cities, "; ")
        end
        if #parts == 0 then
            return "No cities in radius " .. tostring(data.radius) .. "."
        end
        return "Radius " .. tostring(data.radius) .. " cities: " .. table.concat(parts, "; ")
    elseif kind == "bookmark_saved" then
        return "Bookmark " .. tostring(data.slot) .. " saved."
    elseif kind == "bookmark_missing" then
        return "Bookmark " .. tostring(data.slot) .. " not set."
    elseif kind == "bookmark_vector" then
        return "Bookmark " .. tostring(data.slot) .. ": " .. tostring(data.tiles or "?") .. " tiles."
    elseif kind == "target_enter" then
        local labels = {
            move_target = "Move target",
            attack_target = "Attack target",
            targeting = "Targeting",
        }
        return (labels[data.labelKind] or data.label or "Targeting") .. "."
    elseif kind == "target_plot" then
        local line = Speech.render("plot_label", data.plot or data)
        if data.coords and data.plot then
            line = line .. ". " .. tostring(data.plot.x) .. ", " .. tostring(data.plot.y)
        end
        return line .. "."
    elseif kind == "target_preview" then
        if data.line and data.line ~= "" then
            local line = data.line
            if line:sub(-1) ~= "." then line = line .. "." end
            return line
        end
        return Speech.render("target_plot", data)
    elseif kind == "target_cancel_move" then return "Move cancelled."
    elseif kind == "target_cancel_ranged" then return "Attack cancelled."
    elseif kind == "target_cancel" then return "Targeting cancelled."
    elseif kind == "target_unavailable" then return "Target unavailable."
    elseif kind == "target_source_unavailable" then return "Source unit unavailable."
    elseif kind == "target_commit_fail" then return "Could not commit target."
    elseif kind == "target_commit" then
        local lines = {
            move_ordered = "Move ordered",
            attack_ordered = "Attack ordered",
        }
        return (lines[data.commitKind] or data.line or "Ordered") .. "."
    elseif kind == "target_preview_fail" then return "Preview unavailable."
    elseif kind == "action_denied" then
        return Speech.render("action_label", data) .. ". Not available."
    elseif kind == "action_ok" then return Speech.render("action_label", data) .. "."
    elseif kind == "action_fail" then return Speech.render("action_label", data) .. ". Failed."
    elseif kind == "no_actions" then return "No actions available."
    elseif kind == "no_unit" then return "No unit selected."
    elseif kind == "no_matching_action" then return "No matching action."
    elseif kind == "rename_unavailable" then return "Rename unavailable."
    elseif kind == "rename_unit" then return "Rename unit."
    elseif kind == "city_unavailable" then return "City unavailable."
    elseif kind == "city_production" then return data.ok and "Production." or "Production unavailable."
    elseif kind == "city_screen" then return data.opened and "City screen." or "City screen unavailable."
    elseif kind == "city_citizen_hint" then return "Citizen management opens from the city screen."
    elseif kind == "unit_location_unavailable" then return "Unit location unavailable."
    elseif kind == "unit_recenter" then
        return _unitDisplayName(data) .. ". " .. Speech.render("plot_label", data.plot or {})
    elseif kind == "move_blocked" then
        local reasons = {
            impassable = "Impassable.",
            cannot_enter = "Cannot enter tile.",
        }
        return reasons[data.reasonCode] or data.reason or "Cannot move."
    elseif kind == "move_enemy_confirm" then
        return "Enemy tile. " .. Speech.render("plot_label", data.plot or {}) .. ". Press the same direction again to attack."
    elseif kind == "move_failed" then return "Move failed."
    elseif kind == "move_ok" then
        local lbl = data.plot and Speech.render("plot_label", data.plot) or data.plotLabel or "Tile"
        local suffix = (data.movesRemaining ~= nil and Speech.render("move_ok_suffix", data))
            or (data.suffix or "")
        return lbl .. "." .. suffix
    elseif kind == "air_units_targeting" then return "Air units use targeting actions."
    elseif kind == "out_of_movement" then return "Out of movement."
    elseif kind == "no_owned_units" then return "No owned units found."
    elseif kind == "unit_cycling_unavailable" then return "Unit cycling unavailable."
    elseif kind == "picker_label" then
        return tostring(data.index) .. " of " .. tostring(data.total) .. ". " .. _unitDisplayName(data)
    elseif kind == "scanner_category" then
        local labels = {
            my_units = "My Units", my_cities = "My Cities", resources = "Resources",
            stations = "Stations", enemy_units = "Enemy Units", improvements = "Improvements",
            expedition_sites = "Expedition sites", orbital_coverage = "Orbital coverage",
            orbital_influence = "Orbital influence", neutral_units = "Neutral units",
            intent = "AI recommendations",
        }
        return labels[data.categoryId] or data.categoryId or "Category"
    elseif kind == "scanner_subcategory" then
        local labels = {
            military = "Military", civilian = "Civilian", orbital = "Orbital", automated = "Automated",
            strategic = "Strategic", bonus = "Bonus", alien = "Alien", all = "All",
            by_population = "By Population", by_production = "By Production", none = "None",
            settler_sites = "Settler sites", worker_actions = "Worker actions",
        }
        local base = labels[data.subcategoryId] or data.subcategoryId or "Listing"
        if data.count ~= nil then return base .. " (" .. tostring(data.count) .. ")" end
        return base
    elseif kind == "scanner_placeholder" then
        local reasons = {
            no_player = "No active player.", no_units = "No units.", no_enemies = "No visible enemy units.",
            no_stations = "No stations visible.", no_improvements = "No improvements.",
            no_expeditions = "No expedition sites found.", no_coverage = "No orbital coverage plots.",
            no_influence = "No orbital influence visible.", no_neutral = "No visible neutral units.",
            no_settler_sites = "No settler recommendations.", no_worker_actions = "No worker recommendations.",
            none = "None.", build_failed = "Scanner build failed.",
        }
        return reasons[data.reasonId] or "Unavailable."
    elseif kind == "scanner_plot" then
        return Speech.render("plot_label", data.plot or data) .. "."
    elseif kind == "scanner_node" then
        local n = data
        if not n or not n.nodeId then return "Unknown." end
        local p = n.payload or {}
        if n.nodeId == "placeholder" then
            return Speech.render("scanner_placeholder", p) .. "."
        end
        if n.nodeId == "unit" or n.nodeId == "enemy_unit" or n.nodeId == "neutral_unit" then
            local parts = { _unitDisplayName({ nameKey = p.nameKey }) }
            if p.combat and p.combat > 0 then parts[#parts + 1] = "Strength " .. tostring(p.combat) end
            if p.maxHp and p.maxHp > 0 then
                parts[#parts + 1] = tostring(p.hp or 0) .. " of " .. tostring(p.maxHp) .. " HP"
            end
            parts[#parts + 1] = "Plot " .. tostring(n.x) .. ", " .. tostring(n.y)
            return table.concat(parts, ". ") .. "."
        end
        if n.nodeId == "city" then
            local line = (p.nameKey and _loc(p.nameKey) ~= "" and _loc(p.nameKey)) or "City"
            if p.population then line = line .. ". Population " .. tostring(math.floor(p.population)) end
            if p.productionKey then line = line .. ". Producing " .. _loc(p.productionKey) end
            return line .. ". Plot " .. tostring(n.x) .. ", " .. tostring(n.y) .. "."
        end
        if n.nodeId == "resource" then
            local nm = _gameTypeLabel("Resources", p.resourceType)
            return nm .. " at " .. tostring(n.x) .. ", " .. tostring(n.y)
                .. ". Quantity " .. tostring(p.resourceQuantity or 1) .. "."
        end
        if n.nodeId == "station" then
            local nm = (p.nameKey and _loc(p.nameKey) ~= "" and _loc(p.nameKey)) or "Station"
            return nm .. " at " .. tostring(n.x) .. ", " .. tostring(n.y) .. "."
        end
        if n.nodeId == "improvement" then
            local nm = _gameTypeLabel("Improvements", p.improvementType)
            local extra = p.hasMiasma and " Miasma present." or ""
            return nm .. " at " .. tostring(n.x) .. ", " .. tostring(n.y) .. "." .. extra
        end
        if n.nodeId == "expedition_site" then
            if p.recommended then
                return "Recommended expedition at " .. tostring(n.x) .. ", " .. tostring(n.y) .. "."
            end
            local nm = _gameTypeLabel("Improvements", p.improvementType)
            return (nm ~= "" and nm or "Site") .. " at " .. tostring(n.x) .. ", " .. tostring(n.y) .. "."
        end
        if n.nodeId == "orbital_coverage" then
            return "Orbital coverage at " .. tostring(n.x) .. ", " .. tostring(n.y) .. "."
        end
        if n.nodeId == "orbital_influence" then
            return "Orbital influence at " .. tostring(n.x) .. ", " .. tostring(n.y) .. "."
        end
        if n.nodeId:find("^recommendation:", 1) then
            if p.kind == "settler" then
                return "Recommended city site at " .. tostring(n.x) .. ", " .. tostring(n.y) .. "."
            end
            if p.kind == "worker" then
                local imp = _gameTypeLabel("Improvements", p.buildType)
                if imp == "" then imp = "improvement " .. tostring(p.buildType or "") end
                return "Recommended improvement: " .. imp .. " at " .. tostring(n.x) .. ", " .. tostring(n.y) .. "."
            end
        end
        return n.nodeId .. " at " .. tostring(n.x) .. ", " .. tostring(n.y) .. "."
    elseif kind == "scanner_item" then
        local sel = data.selection or data
        if (sel.itemCount or 0) < 1 then return "No items." end
        local bucket = Speech.render("scanner_subcategory", { subcategoryId = sel.subcategoryId })
        if (sel.instanceCount or 0) <= 1 then
            return bucket .. " " .. tostring(sel.itemIndex) .. " of " .. tostring(sel.itemCount) .. "."
        end
        return bucket .. " " .. tostring(sel.itemIndex) .. " of " .. tostring(sel.itemCount)
            .. ". " .. tostring(sel.instanceIndex) .. " of " .. tostring(sel.instanceCount) .. "."
    elseif kind == "scanner_instance" then
        if data.currentNode then
            return Speech.render("scanner_node", data.currentNode)
        end
        return "No entry here."
    elseif kind == "scanner_nav" then
        local sel = data.selection
        local action = data.action
        if action and sel then
            if action == "cycle_category" then
                if (sel.subcategoryCount or 0) == 0 then
                    return Speech.render("scanner_category", { categoryId = sel.categoryId })
                        .. " No subcategories."
                end
                local catLine = Speech.render("scanner_category", { categoryId = sel.categoryId })
                local subLine = Speech.render("scanner_subcategory", {
                    subcategoryId = sel.subcategoryId,
                    count = sel.subcategoryCountItems,
                })
                local itemLine = Speech.render("scanner_item", { selection = sel })
                return "Category " .. tostring(sel.categoryIndex) .. " of " .. tostring(sel.categoryCount)
                    .. ": " .. catLine .. ". Subcategory " .. tostring(sel.subcategoryIndex)
                    .. " of " .. tostring(sel.subcategoryCount) .. ": " .. subLine .. ". " .. itemLine
            elseif action == "cycle_subcategory" or action == "announce_position" then
                if (sel.subcategoryCount or 0) == 0 then return "No subcategories." end
                local subLine = Speech.render("scanner_subcategory", {
                    subcategoryId = sel.subcategoryId,
                    count = sel.subcategoryCountItems,
                })
                local itemLine = Speech.render("scanner_item", { selection = sel })
                return "Subcategory " .. tostring(sel.subcategoryIndex) .. " of " .. tostring(sel.subcategoryCount)
                    .. ": " .. subLine .. ". " .. itemLine
            elseif action == "cycle_item" then
                if data.empty or (sel.itemCount or 0) < 1 then return "No items." end
                local itemLine = Speech.render("scanner_item", { selection = sel })
                if sel.currentNode then
                    return itemLine .. " " .. Speech.render("scanner_instance", { currentNode = sel.currentNode })
                end
                return itemLine
            elseif action == "cycle_instance" then
                if data.empty or not sel.currentNode then return "No entry here." end
                return Speech.render("scanner_instance", { currentNode = sel.currentNode })
            end
        end
        if data.level == "no_items" then return "No items."
        elseif data.level == "no_entry" then return "No entry here."
        elseif data.level == "no_subcategories" then return "No subcategories."
        elseif data.level == "category" then
            local nm = Speech.render("scanner_category", { categoryId = data.categoryId })
            return "Category " .. tostring(data.categoryIndex) .. " of " .. tostring(data.categoryCount)
                .. ": " .. nm .. "."
        elseif data.level == "subcategory" then
            local nm = Speech.render("scanner_subcategory", {
                subcategoryId = data.subcategoryId,
                count = data.subcategoryCountItems,
            })
            return "Subcategory " .. tostring(data.subcategoryIndex) .. " of " .. tostring(data.subcategoryCount)
                .. ": " .. nm .. "."
        elseif data.level == "item" then
            return Speech.render("scanner_item", { selection = data })
        end
        return "Scanner."
    elseif kind == "scanner_search" then
        if data.level == "start" then
            return "Search: type to filter, Enter to apply, Escape to cancel."
        elseif data.level == "buffer" then
            if data.empty or not data.buffer or data.buffer == "" then return "empty" end
            return data.buffer
        elseif data.level == "applied" then
            local n = data.resultCount or 0
            return "Filter '" .. tostring(data.buffer or "") .. "': " .. tostring(n)
                .. (n == 1 and " result." or " results.")
        elseif data.level == "cancelled" then return "Search cancelled."
        end
        return "Search."
    elseif kind == "scanner_jump" then
        if data.level == "nothing" then return "Nothing to jump to." end
        if data.level == "ok" then
            return "Jumped to " .. Speech.render("scanner_node", data.node):gsub("%.$", "") .. "."
        elseif data.level == "at" then
            return "At " .. tostring(data.node.x) .. ", " .. tostring(data.node.y) .. ". "
                .. Speech.render("scanner_node", data.node):gsub("%.$", "") .. "."
        end
        return "Jump."
    elseif kind == "scanner_distance" then
        if data.level == "nothing" then return "Nothing selected." end
        local dirs = {
            here = "here", east = "east", northeast = "northeast", north = "north",
            northwest = "northwest", west = "west", southwest = "southwest",
            south = "south", southeast = "southeast",
        }
        local dist = data.tiles or 0
        local dir = dirs[data.directionId] or data.directionId or ""
        local label = Speech.render("scanner_node", data.node):gsub("%.$", "")
        return label .. ". " .. tostring(dist) .. (dist == 1 and " tile " or " tiles ") .. dir .. "."
    elseif kind == "scanner_return" then
        if data.level == "none" then return "No previous position." end
        return "Returned to " .. tostring(data.x) .. ", " .. tostring(data.y) .. "."
    elseif kind == "menu_item" then
        if not data or data.kind == "empty" then return "No items." end
        local label = data.label
        if (not label or label == "") and data.labelKey then label = _loc(data.labelKey) end
        label = label or "Item"
        local suffix = ""
        if data.sliderValue ~= nil then suffix = ". " .. tostring(data.sliderValue) end
        if data.disabled then
            local reason = (data.disabledReasonKey and _loc(data.disabledReasonKey))
                or data.disabledReason or "Unavailable."
            return label .. ". " .. reason .. suffix
        end
        return label .. suffix
    elseif kind == "menu_description" then
        if data.descriptionKey then return _loc(data.descriptionKey) end
        return data.description or ""
    elseif kind == "menu_help" then return data.helpText or ""
    elseif kind == "menu_tab" then
        local label = data.label
        if (not label or label == "") and data.labelKey then label = _loc(data.labelKey) end
        return (label or "Tab") .. "."
    elseif kind == "menu_repeat" then return data.line or ""
    elseif kind == "menu_no_items" then return "No items."
    elseif kind == "menu_closed" then
        if data.label and data.label ~= "" then return data.label .. "." end
        return "Menu closed."
    elseif kind == "city_menu_title" then
        return (data.nameKey and _loc(data.nameKey) ~= "" and _loc(data.nameKey)) or "City"
    elseif kind == "city_menu_action" then
        local actions = {
            production = "Choose production",
            screen = "City screen",
            info = "City info",
            citizens = "Citizen management",
            exit = "Exit",
        }
        return actions[data.actionId] or "City action"
    elseif kind == "city_menu_help" then return "City menu on Enter. F1 repeats this help."
    elseif kind == "menu_no_item" then return "No item."
    elseif kind == "menu_no_submenu" then return "No submenu."
    elseif kind == "unit_actions_menu_help" then
        return "Flat action list opened with Tab. Up and Down browse. Enter activates. Escape steps back."
    elseif kind == "move_ok_suffix" then
        if data.movesRemaining == nil then return "" end
        return " " .. tostring(data.movesRemaining) .. " moves remaining."
    elseif kind == "build_finished" then
        local built = _loc(data.buildingKey) ~= "" and _loc(data.buildingKey) or "Building"
        local msg = built .. " complete"
        if data.cityNameKey and _loc(data.cityNameKey) ~= "" then
            msg = msg .. " in " .. _loc(data.cityNameKey)
        elseif data.cityName and data.cityName ~= "" then
            msg = msg .. " in " .. data.cityName
        end
        return msg .. "."
    elseif kind == "city_captured" then
        local nm = (data.cityNameKey and _loc(data.cityNameKey)) or data.cityName or "city"
        return "Captured " .. nm .. "."
    elseif kind == "city_founded" then
        local nm = (data.cityNameKey and _loc(data.cityNameKey)) or data.cityName or "City"
        local pop = data.population and (" Population " .. tostring(math.floor(data.population)) .. ".") or ""
        return nm .. " founded." .. pop
    elseif kind == "city_lost" then
        return "City lost."
    elseif kind == "unit_created" then
        return _unitDisplayName(data) .. " ready."
    elseif kind == "unit_destroyed" then
        return _unitDisplayName(data) .. " lost."
    elseif kind == "virtue_adopted" then
        local nm = (data.policyKey and _loc(data.policyKey) ~= "") and _loc(data.policyKey) or "Virtue"
        return nm .. " adopted."
    elseif kind == "virtue_branch" then
        local nm = (data.branchKey and _loc(data.branchKey) ~= "") and _loc(data.branchKey) or "Virtue tier"
        return nm .. " unlocked."
    elseif kind == "diplomacy_met" then
        return "Met another civilization."
    elseif kind == "outpost_founded" then
        return "Outpost founded."
    elseif kind == "victory_progress" then
        return "Victory condition update."
    elseif kind == "gameplay_alert" then
        local text = data.messageKey and _loc(data.messageKey) or data.message or ""
        if text == "" then text = tostring(data.messageKey or "") end
        return text .. (text:sub(-1) == "." and "" or ".")
    elseif kind == "interface_mode_move_city" then
        return "Move aquatic city project. Hover or move the mouse to an adjacent valid coast hex, "
            .. "click to confirm, or use the game plot controls shown on screen. Escape cancels."
    elseif kind == "interface_mode_launch_orbital" then
        return "Launch orbital unit. Move the target cursor and press Enter to confirm, or Escape to cancel."
    elseif kind == "interface_mode_orbital_attack" then
        return "Orbital strike targeting. Move the target cursor and press Enter to confirm, or Escape to cancel."
    elseif kind == "overlay_event" then
        return Speech._renderOverlayEvent(data.overlayId, data.eventId, data.payload)
    elseif kind == "screen_output" then
        local line = data.output or data.line or ""
        if line ~= "" and line:sub(-1) ~= "." then line = line .. "." end
        return line
    elseif kind == "world_map" then
        if data.eventId == "main_map" then return "Main map." end
        if data.eventId == "menu_closed" then return "Menu closed. Main map." end
        return "Main map."
    elseif kind == "search_no_match" then
        return Text and Text.format and Text.format("TXT_KEY_CivBEAccess_SEARCH_NO_MATCH", data.buffer or "", true)
            or ("No match for " .. tostring(data.buffer or ""))
    elseif kind == "search_cleared" then
        return Locale and Locale.ConvertTextKey and Locale.ConvertTextKey("TXT_KEY_CivBEAccess_SEARCH_CLEARED", true)
            or "Search cleared."
    elseif kind == "search_result" then
        return tostring(data.name or data.label or "")
    elseif kind == "popup_notification" then
        if data.eventId == "error" then return "Notification log. Error reading notifications." end
        if data.eventId == "unavailable" then return "Notification log. Text not available via game API." end
        if data.eventId == "empty" then return "Notification log. No logged notifications." end
        return "Notification."
    elseif kind == "popup_opened" then return "A popup opened."
    elseif kind == "popup_label" then return tostring(data.label or "")
    elseif kind == "notification_line" then return tostring(data.text or data.line or "")
    end
    return tostring(kind)
end

Speech._overlayStatic = {
    ["advanced_setup_access.advanced_setup_summary_enter_to_start_escape_to_go_back_up_a"] = "Advanced setup summary enter to start escape to go back up a.",
    ["advanced_setup_access.dynamic"] = "Dynamic.",
    ["advisor_info_access.dynamic"] = "Dynamic.",
    ["advisors_access.dynamic"] = "Dynamic.",
    ["artifacts_access.combine_failed"] = "Combine failed.",
    ["artifacts_access.combining_artifacts"] = "Combining artifacts.",
    ["artifacts_access.dynamic"] = "Dynamic.",
    ["artifacts_access.no_artifacts_to_place"] = "No artifacts to place.",
    ["artifacts_access.slot_slotnum_cleared"] = "Slot slotnum cleared.",
    ["city_view_access.dynamic"] = "Dynamic.",
    ["city_view_access.exited_specialist_mode"] = "Exited specialist mode.",
    ["city_view_access.no_specialist_slots_in_this_building"] = "No specialist slots in this building.",
    ["city_view_access.specialist_assignment_mode"] = "Specialist assignment mode.",
    ["covert_ops_access.agent_assigned"] = "Agent assigned.",
    ["covert_ops_access.assignment_failed"] = "Assignment failed.",
    ["covert_ops_access.black_market_mode_buy_no_resources_available"] = "Black market mode buy no resources available.",
    ["covert_ops_access.black_market_mode_sell_no_resources_available"] = "Black market mode sell no resources available.",
    ["covert_ops_access.city_assignment_arrow_keys_to_navigate_enter_to_confirm"] = "City assignment arrow keys to navigate enter to confirm.",
    ["covert_ops_access.dynamic"] = "Dynamic.",
    ["covert_ops_access.no_cities_available"] = "No cities available.",
    ["covert_ops_access.no_projects_available"] = "No projects available.",
    ["covert_ops_access.no_resources_available"] = "No resources available.",
    ["covert_ops_access.project_selected"] = "Project selected.",
    ["covert_ops_access.project_selection_failed"] = "Project selection failed.",
    ["diplomacy_corner_access.dynamic"] = "Dynamic.",
    ["diplomacy_state_access.diplomacy"] = "Diplomacy.",
    ["diplomacy_state_access.dynamic"] = "Dynamic.",
    ["diplomacy_state_access.no_actions_available"] = "No actions available.",
    ["dlcaccess.dlc_no_packages_found_escape_to_cancel"] = "Dlc no packages found escape to cancel.",
    ["dlcaccess.dlc_table_concat_parts"] = "Dlc table concat parts.",
    ["dlcaccess.dynamic"] = "Dynamic.",
    ["dlcaccess.no_dlc_found"] = "No dlc found.",
    ["event_popup_service.dynamic"] = "Dynamic.",
    ["exit_confirm_access.quit_game_enter_to_confirm_escape_to_cancel"] = "Quit game? Enter to confirm. Escape to cancel.",
    ["game_menu_access.dynamic"] = "Dynamic.",
    ["game_menu_access.game_menu_no_selectable_items"] = "Game menu no selectable items.",
    ["game_menu_access.nothing_to_activate"] = "Nothing to activate.",
    ["game_setup_access.setup_game_options_difficulty_diff_speed_speed_map_size_size"] = "Setup game options difficulty diff speed speed map size size.",
    ["in_game_boot.game_loaded_world_view_active"] = "Game loaded. World view active.",
    ["in_game_boot.game_menu_navigate_with_arrow_keys_or_the_mouse_enter_activa"] = "Game menu. Arrow keys to move, Enter to activate, Escape to close.",
    ["in_game_boot.turn"] = "Turn.",
    ["key_probe.dynamic"] = "Dynamic.",
    ["key_probe.key_probe_off"] = "Key probe off.",
    ["key_probe.key_probe_on_press_any_key_to_hear_its_code_triple_tap_shift"] = "Key probe on press any key to hear its code triple tap shift.",
    ["leader_head_root_access.dynamic"] = "Dynamic.",
    ["leader_head_root_access.item_unavailable"] = "Item unavailable.",
    ["leader_head_root_access.no_items_in_this_state"] = "No items in this state.",
    ["leader_head_root_access.selected"] = "Selected.",
    ["legal_screen_access.starting_game"] = "Starting game.",
    ["load_menu_access.dynamic"] = "Dynamic.",
    ["load_menu_access.load_game"] = "Load game.",
    ["load_menu_access.load_game_no_saves_found"] = "Load game no saves found.",
    ["load_menu_access.no_save_selected"] = "No save selected.",
    ["load_menu_access.no_save_selected_press_down_arrow_to_browse_saves"] = "No save selected press down arrow to browse saves.",
    ["load_menu_access.no_saves"] = "No saves.",
    ["load_screen_access.dynamic"] = "Dynamic.",
    ["main_menu.civilization_beyond_earth_accessibility_ready"] = "Civilization: Beyond Earth. Accessibility ready.",
    ["main_menu.dynamic"] = "Dynamic.",
    ["main_menu.quick_start_unavailable_use_single_player"] = "Quick start unavailable use single player.",
    ["military_overview_access.jumped_to_u_name"] = "Jumped to u name.",
    ["options_access.dynamic"] = "Dynamic.",
    ["planetfall_nav.cannot_land_here"] = "Cannot land here.",
    ["planetfall_nav.dynamic"] = "Dynamic.",
    ["planetfall_nav.landing_failed"] = "Landing failed.",
    ["planetfall_nav.landing_site_confirmed"] = "Landing site confirmed.",
    ["planetfall_nav.no_valid_landing_sites"] = "No valid landing sites.",
    ["planetfall_nav.no_valid_landing_sites_available"] = "No valid landing sites available.",
    ["planetfall_nav.select_landing_site"] = "Select a landing site.",
    ["planetfall_nav.select_landing_site_no_valid_plots_found"] = "Select landing site no valid plots found.",
    ["popup_accessibility_service.notification_log_error_reading_notifications"] = "Notification log error reading notifications.",
    ["popup_accessibility_service.notification_log_no_logged_notifications"] = "Notification log no logged notifications.",
    ["popup_accessibility_service.notification_log_text_not_available_via_game_api"] = "Notification log text not available via game api.",
    ["pre_game_access.dynamic"] = "Dynamic.",
    ["production_popup_access.could_not_queue_that_production_item"] = "Could not queue that production item.",
    ["production_popup_access.queued_item_name_cname_and_in"] = "Queued item name cname and in.",
    ["prologue_access.dynamic"] = "Dynamic.",
    ["quest_log_access.dynamic"] = "Dynamic.",
    ["quest_log_access.no_quests"] = "No quests.",
    ["quick_start.loading_game"] = "Loading game.",
    ["quick_start.quick_start_canceled"] = "Quick start canceled.",
    ["screen_base.dynamic"] = "Dynamic.",
    ["select_planet_access.dynamic"] = "Dynamic.",
    ["select_sponsor_access.choose_sponsor"] = "Choose sponsor.",
    ["select_sponsor_access.dynamic"] = "Dynamic.",
    ["select_sponsor_access.random_civilization"] = "Random civilization.",
    ["select_sponsor_access.unknown"] = "Unknown.",
    ["single_player_access.dynamic"] = "Dynamic.",
    ["single_player_access.single_player"] = "Single player.",
    ["tabbed_shell.dynamic"] = "Dynamic.",
    ["tech_popup_access.steal_technology_mode"] = "Steal technology mode.",
    ["tech_tree_access.dynamic"] = "Dynamic.",
    ["tech_tree_access.empty_ring"] = "Empty ring.",
    ["tech_tree_access.filter_mode_off"] = "Filter mode off.",
    ["tech_tree_access.filter_mode_on_type_to_search_techs"] = "Filter mode on type to search techs.",
    ["tech_tree_access.no_research_options"] = "No research options.",
    ["tech_tree_access.no_researchable_techs"] = "No researchable techs.",
    ["tech_tree_access.nothing_to_select"] = "Nothing to select.",
    ["tech_tree_access.ring_unavailable"] = "Ring unavailable.",
    ["trade_route_access.confirm"] = "Confirm.",
    ["trade_route_overview_access.dynamic"] = "Dynamic.",
    ["tutorial_wrap.dynamic"] = "Dynamic.",
    ["type_ahead_search.dynamic"] = "Dynamic.",
    ["unit_upgrade_access.applying_entry_name"] = "Applying entry name.",
    ["unit_upgrade_access.unit_upgrade_no_units_available"] = "Unit upgrade no units available.",
    ["unit_upgrade_access.upgrade_skipped"] = "Upgrade skipped.",
    ["unit_upgrade_access.upgrading_uname"] = "Upgrading uname.",
    ["unit_upgrade_access.upgrading_uname_no_perks_available"] = "Upgrading uname no perks available.",
    ["virtues_popup_access.select_v_name_press_enter_to_confirm"] = "Select v name press enter to confirm.",
    ["world_map_announce.main_map"] = "Main map.",
    ["world_map_announce.menu_closed_main_map"] = "Menu closed. Main map.",
    ["world_view_access.cannot_end_turn_yet_resolve_the_pending_decision_first"] = "Cannot end turn yet. Resolve the pending decision first.",
    ["world_view_access.choose_affinity_bonus"] = "Choose affinity bonus.",
    ["world_view_access.choose_production"] = "Choose production.",
    ["world_view_access.choose_research"] = "Choose research.",
    ["world_view_access.choose_virtue"] = "Choose virtue.",
    ["world_view_access.could_not_open_diplomacy_overview"] = "Could not open diplomacy overview.",
    ["world_view_access.could_not_open_trade_route_overview"] = "Could not open trade route overview.",
    ["world_view_access.diplomacy_info_unavailable"] = "Diplomacy info unavailable.",
    ["world_view_access.dynamic"] = "Dynamic.",
    ["world_view_access.ending_turn"] = "Ending turn.",
    ["world_view_access.fear_and_respect_table_concat_parts"] = "Fear and respect table concat parts.",
    ["world_view_access.force_end_turn"] = "Force end turn.",
    ["world_view_access.no_met_civilizations_yet"] = "No met civilizations yet.",
    ["world_view_access.no_tile_under_cursor"] = "No tile under cursor.",
    ["world_view_access.quest_decision_pending"] = "Quest decision pending.",
    ["world_view_access.select_a_landing_site"] = "Select a landing site.",
    ["world_view_access.tile"] = "Tile.",
    ["world_view_access.unit_can_be_promoted"] = "Unit can be promoted.",
    ["world_view_access.unit_needs_orders"] = "Unit needs orders.",
    ["world_view_access.unit_upgrade_pending"] = "Unit upgrade pending.",
}

local function _finalizeUtterance(text)
    local t = tostring(text or "")
    t = t:match("^%s*(.-)%s*$") or ""
    if t == "" then return "" end
    local last = t:sub(-1)
    if last == "." or last == "?" or last == "!" then return t end
    return t .. "."
end

function Speech._renderOverlayEvent(overlayId, eventId, payload)
    payload = payload or {}
    if eventId == "speech_line" and payload.text then
        return _finalizeUtterance(payload.text)
    end
    if eventId == "speech_lines" and payload.parts then
        return _finalizeUtterance(table.concat(payload.parts, ". "))
    end
    if eventId == "label" and payload.label then
        return _finalizeUtterance(payload.label)
    end
    if eventId == "name_key" and payload.nameKey then
        return _loc(payload.nameKey)
    end
    if eventId == "dynamic" and payload.message then
        return tostring(payload.message)
    end
    if payload.expr ~= nil then
        return _finalizeUtterance(payload.expr)
    end
    if eventId == "fear_and_respect" and payload.parts then
        if #payload.parts == 0 then return "No met civilizations yet." end
        return "Fear and respect. " .. table.concat(payload.parts, ". ") .. "."
    end
    if eventId == "tile_coords" and payload.x ~= nil and payload.y ~= nil then
        return "Tile " .. tostring(payload.x) .. ", " .. tostring(payload.y) .. "."
    end
    local key = (overlayId or "global") .. "." .. (eventId or "unknown")
    local msg = Speech._overlayStatic[key]
    if msg then return _finalizeUtterance(msg) end
    return _finalizeUtterance(key)
end

function Speech.announce(kind, data, opts)
    opts = opts or {}
    local line = _finalizeUtterance(Speech.render(kind, data))
    if opts.queued then
        _speakQueuedImpl(line, opts.screenId)
    elseif opts.navigation then
        Speech.speakNavigation(line, opts.screenId)
    elseif opts.localize or opts.dedupe == false or opts.detail == false then
        SpeakAccessible(line, {
            interrupt = opts.interrupt == true,
            dedupe = opts.dedupe ~= false,
            localize = opts.localize,
            detail = opts.detail,
            _speechScreen = opts.screenId,
        })
    else
        _speakInterruptImpl(line, opts.screenId)
    end
end

pcall(function()
    if Events and Events.InterfaceModeChanged and Events.InterfaceModeChanged.Add then
        Events.InterfaceModeChanged.Add(function(_oldMode, newMode)
            if not InterfaceModeTypes or newMode == nil then return end
            if newMode == InterfaceModeTypes.INTERFACEMODE_MOVE_CITY then
                Speech.announce("interface_mode_move_city", nil, { queued = true })
            elseif newMode == InterfaceModeTypes.INTERFACEMODE_LAUNCH_ORBITAL_UNIT then
                Speech.announce("interface_mode_launch_orbital", nil, { queued = true })
            elseif newMode == InterfaceModeTypes.INTERFACEMODE_ORBITAL_ATTACK
                    or newMode == InterfaceModeTypes.INTERFACEMODE_CITY_ORBITAL_ATTACK then
                Speech.announce("interface_mode_orbital_attack", nil, { queued = true })
            end
        end)
    end
end)

print("CivBEAccess dev: speech module loaded (global bus v3, TRACE interrupt hints).")
