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
include("CivBEAccess_HandlerStack")
TRACE_LOAD("TradeRouteOverview")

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
    Speech.speakInterrupt(string.format("%s. %d route%s.", tabName, count, count == 1 and "" or "s"))
    _focus = 1
    if count > 0 then
        _speakRoute(data[1], 1, count)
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
    capturesAllInput = true,

    onActivate = function(self)
        _onShow()
    end,

    onDeactivate = function(self)
        _focus  = 1
        _tabIdx = 1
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
    if bInitState then return end
    if not bIsHide then
        if not _pushed then HandlerStack.push(_handler); _pushed = true end
    else
        if _pushed then HandlerStack.pop("TradeRouteOverview"); _pushed = false end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("TradeRouteOverview", "LOADED", "ok")
