-- CivBEAccess_TradeRouteOverviewAccess.lua
-- Accessibility layer for the Trade Route Overview (F10 / BUTTONPOPUP_TRADE_ROUTE_OVERVIEW).
--
-- Key map:
--   Tab         — cycle through tabs (YourTR → Available → With You)
--   Up / Down   — browse routes in current tab
--   Slash       — re-read current route
--   Escape      — pass through (closes popup)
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
TRACE_LOAD("TradeRouteOverview")

-- Install input dispatch for this panel's own ContextPtr.
HandlerStack.install()

-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

local _focus   = 1

local TAB_NAMES = { "Your Trade Routes", "Available Trade Routes", "Trade Routes With You" }
local TAB_KEYS  = { "YourTR", "AvailableTR", "TRWithYou" }
local TAB_FNS   = { RefreshYourTR, RefreshAvailableTR, RefreshTRWithYou }
local _tabIdx   = 1

local function _currentData()
    -- g_Data is a global in TradeRouteOverview.lua (defined after inject)
    if type(g_Data) == "table" then return g_Data end
    return {}
end

local function _speakRoute(v, idx, total)
    if not v then
        Speech.speakInterrupt("No routes.")
        return
    end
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
    Speech.speakInterrupt((ok and msg) or "Route unavailable.")
end

local function _announceTab()
    local data = _currentData()
    local count = #data
    TRACE("TradeRoute", "ROUTES", "count=%d tab=%d", count, _tabIdx)
    local tabName = TAB_NAMES[_tabIdx] or "Routes"
    _focus = 1
    if count > 0 then
        -- One speakInterrupt: tab name + first route combined so neither is cancelled.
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
        Speech.speakInterrupt(header .. ((ok and routeMsg) or ""))
    else
        Speech.speakInterrupt(string.format("%s. No routes.", tabName))
    end
end

local function _onShow()
    if CivBEAccess_OverlayRouting and CivBEAccess_OverlayRouting.closeOtherPopupsExcept then
        pcall(function()
            CivBEAccess_OverlayRouting.closeOtherPopupsExcept(
                ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_TRADE_ROUTE_OVERVIEW)
        end)
    end
    _focus   = 1
    _tabIdx  = 1
    -- Small settle time
    local _w = 0
    ContextPtr:SetUpdate(function(dt)
        _w = _w + dt
        if _w >= 0.1 then
            ContextPtr:ClearUpdate()
            _announceTab()
        end
    end)
end

-- ── Handler table ─────────────────────────────────────────────────────────────
local _handler = {
    name             = "TradeRouteOverview",
    -- capturesAllInput = false: Escape passes through to C++ to close the panel.
    capturesAllInput = false,

    onActivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(true) end)
        _onShow()
    end,

    onDeactivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(false) end)
        _focus  = 1
        _tabIdx = 1
        pcall(function() CivBEAccess_WorldMapAnnounce.afterOverlayHide("trade_route_overview") end)
        TRACE("TradeRouteOverview", "HIDE", "ok")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        -- Tab: cycle tabs
        if nk == VK_TAB then
            _tabIdx = _tabIdx < #TAB_NAMES and (_tabIdx + 1) or 1
            -- Switch the actual tab
            local fn = TAB_FNS[_tabIdx]
            if fn then pcall(fn) end
            _announceTab()
            return true
        end

        -- Slash: re-read
        if KeyIsSlash(nk) then
            local data = _currentData()
            if #data > 0 then
                _focus = math.max(1, math.min(_focus, #data))
                _speakRoute(data[_focus], _focus, #data)
            else
                Speech.speakInterrupt("No routes.")
            end
            return true
        end

        -- Up
        if KeyIsUp(nk) then
            local data = _currentData()
            if #data > 0 then
                _focus = _focus > 1 and (_focus - 1) or #data
                _speakRoute(data[_focus], _focus, #data)
            end
            return true
        end

        -- Down
        if KeyIsDown(nk) then
            local data = _currentData()
            if #data > 0 then
                _focus = _focus < #data and (_focus + 1) or 1
                _speakRoute(data[_focus], _focus, #data)
            end
            return true
        end

        return false
    end,
}

-- ── Wrap ShowHideHandler ──────────────────────────────────────────────────────
local _pushed  = false   -- guard: ShowHideHandler fires multiple times on show
local _origSHH = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origSHH then pcall(_origSHH, bIsHide, bInitState) end
    -- Re-install _dispatch after calling original SHH (defensive; prevents overwrite).
    if not bInitState then HandlerStack.install() end
    if bInitState then return end
    -- Ignore fires during game initialization (before GameReady signal).
    if not _gameReady then return end
    if not bIsHide then
        if not _pushed then HandlerStack.push(_handler); _pushed = true end
    else
        if _pushed then HandlerStack.pop("TradeRouteOverview"); _pushed = false end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("TradeRouteOverview", "LOADED", "ok")
