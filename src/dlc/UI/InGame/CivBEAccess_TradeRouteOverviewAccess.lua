-- CivBEAccess_TradeRouteOverviewAccess.lua
-- Accessibility layer for the Trade Route Overview (F10 / BUTTONPOPUP_TRADE_ROUTE_OVERVIEW).
--
-- Key map:
--   Tab         -- cycle through tabs (YourTR → Available → With You)
--   Up / Down   -- browse routes in current tab
--   Slash       -- re-read current route (base Slash handler)
--   Escape      -- close screen (base Escape handler)
--
-- On show: announces current tab and route count.

if CivBEAccess_TradeRouteOverviewAccess then return end
CivBEAccess_TradeRouteOverviewAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_PluralRules")
include("CivBEAccess_Shared")
include("CivBEAccess_OverlayRouting")
include("CivBEAccess_WorldMapAnnounce")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_ScreenBase")
TRACE_LOAD("TradeRouteOverview")


-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

-- ── _gameReady fallback (2026-06-03) ─────────────────────────────────────
-- CivBEAccess_GameReady fires from InGame.lua's ShowHideHandler via our boot
-- include. When InGame.lua / WorldView.lua fail to load (e.g. under the
-- QuickStart bypass path, engine InterfaceModeTypes nil at file-load time),
-- the event never fires and every gated popup stays dead. _isGameReady() flips
-- the flag once Game.GetGameTurn() returns a non-negative number — proof that
-- the game is actually running in InGame.
local function _isGameReady()
    if _gameReady then return true end
    local ok, turn = pcall(function()
        return Game and Game.GetGameTurn and Game.GetGameTurn()
    end)
    if ok and type(turn) == "number" and turn >= 0 then
        _gameReady = true
        return true
    end
    return false
end
local TAB_NAMES = { "Your Trade Routes", "Available Trade Routes", "Trade Routes With You" }
local TAB_FNS   = { RefreshYourTR, RefreshAvailableTR, RefreshTRWithYou }
local _tabIdx   = 1

local function _currentData()
    -- g_Data is a global in TradeRouteOverview.lua (defined after inject).
    if type(g_Data) == "table" then return g_Data end
    return {}
end

local function _formatRoute(v, idx, total)
    if not v then return "Route unavailable." end
    local ok, msg = pcall(function()
        local from = v.OriginSiteName or "unknown"
        local to   = v.DestSiteName or "unknown"
        local fromCiv = v.FromCiv or ""
        local toCiv   = v.ToCiv or ""
        local turns = v.TurnsLeft
        local parts = {}
        table.insert(parts, string.format("%s to %s", from, to))
        if fromCiv ~= "" then table.insert(parts, string.format("(%s to %s)", fromCiv, toCiv)) end
        if turns and turns >= 0 then
            local turnWord = PluralRules.select(turns) == "one" and "turn" or "turns"
            table.insert(parts, tostring(turns) .. " " .. turnWord .. " left")
        end
        return table.concat(parts, ". ") .. string.format(". Route %d of %d.", idx, total)
    end)
    return (ok and msg) or "Route unavailable."
end

-- ── Screen instance ───────────────────────────────────────────────────────────

local _screen = Screen.new({
    name         = "TradeRouteOverview",
    titleText    = "Trade routes",
    afterHideKey = "trade_route_overview",
    engineClose  = function()
        if type(OnClose) == "function" then pcall(OnClose) end
    end,

    buildItems = function(self)
        if CivBEAccess_OverlayRouting and CivBEAccess_OverlayRouting.closeOtherPopupsExcept then
            pcall(function()
                CivBEAccess_OverlayRouting.closeOtherPopupsExcept(
                    ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_TRADE_ROUTE_OVERVIEW)
            end)
        end
        _tabIdx = 1
        self._spec.titleText = TAB_NAMES[_tabIdx]
        local data = _currentData()
        TRACE("TradeRoute", "ROUTES", "count=%d tab=%d", #data, _tabIdx)
        return #data
    end,

    formatFocused = function(self)
        local data = _currentData()
        local idx  = self:focus()
        return _formatRoute(data[idx], idx, #data)
    end,

    -- Tab key: cycle through the three route tabs.
    onExtraKey = function(self, nk, ctrl, shift, alt)
        if nk ~= VK_TAB then return false end
        _tabIdx = _tabIdx < #TAB_NAMES and (_tabIdx + 1) or 1
        self._spec.titleText = TAB_NAMES[_tabIdx]
        -- Switch the actual tab in the UI so g_Data is refreshed.
        local fn = TAB_FNS[_tabIdx]
        if fn then pcall(fn) end
        -- Rebuild count and reset focus.
        local data = _currentData()
        local count = #data
        TRACE("TradeRoute", "TAB", "tab=%d count=%d", _tabIdx, count)
        self._count = count
        self._focus = 1
        -- Announce: tab name + count + first route (or empty).
        local tabName = TAB_NAMES[_tabIdx]
        if count > 0 then
            local ok, routeMsg = pcall(function()
                local v = data[1]
                local from = v.OriginSiteName or "unknown"
                local to   = v.DestSiteName   or "unknown"
                local parts = { string.format("%s to %s", from, to) }
                if v.FromCiv and v.FromCiv ~= "" then
                    table.insert(parts, string.format("(%s to %s)", v.FromCiv, v.ToCiv or ""))
                end
                if v.TurnsLeft and v.TurnsLeft >= 0 then
                    local w = PluralRules and PluralRules.select(v.TurnsLeft) == "one" and "turn" or "turns"
                    table.insert(parts, tostring(v.TurnsLeft) .. " " .. w .. " left")
                end
                return table.concat(parts, ". ") .. ". Route 1 of " .. tostring(count) .. "."
            end)
            local header = string.format("%s. %d route%s. ", tabName, count, count == 1 and "" or "s")
            Speech.announce("overlay_event", { overlayId = "trade_route_overview_access", eventId = "dynamic", payload = { expr = header .. ((ok and routeMsg) or "") } })
        else
            Speech.announce("overlay_event", { overlayId = "trade_route_overview_access", eventId = "dynamic", payload = { expr = tabName .. ". No routes." } })
        end
        return true
    end,

    onTeardown = function(self)
        _tabIdx = 1
        self._spec.titleText = "Trade routes"
        TRACE("TradeRouteOverview", "HIDE", "ok")
    end,
})

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _origSHH = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origSHH then pcall(_origSHH, bIsHide, bInitState) end
    if not bInitState then HandlerStack.install() end
    if bInitState or not _isGameReady() then return end
    if not bIsHide then _screen:open() else _screen:close() end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("TradeRouteOverview", "LOADED", "ok")
