-- CivBEAccess_TradeRouteAccess.lua
-- Keyboard navigation for the Choose International Trade Route popup.
-- Injected into ChooseInternationalTradeRoutePopup.lua after
-- ContextPtr:SetShowHideHandler( ShowHideHandler ).
--
-- ShowHideHandler fires SerialEventGameMessagePopupShown BEFORE RefreshData()
-- and SortData(), so we wrap ShowHideHandler directly and build our route list
-- after _origSHH() returns (by which time g_Model is fully populated).
--
-- Up/Down browse available routes; Enter picks; second Enter confirms.
-- Escape closes (or cancels the confirm sub-panel).
--
-- NOTE: This popup is ShowHideHandler-based, not event-driven.
if CivBEAccess_TradeRouteAccess then return end
CivBEAccess_TradeRouteAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_ScreenBase")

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
local _routes  = {}   -- flat list of g_Model entries (populated on show)
local _pending = nil  -- route selected but awaiting Enter-confirm

-- ── Build route list ──────────────────────────────────────────────────────────
-- g_Model is the global flat list built by RefreshData() + SortData().
-- Called from our ShowHideHandler wrapper, after _origSHH() returns.
local function _buildRoutes()
    _routes  = {}
    _pending = nil
    if type(g_Model) ~= "table" then return end
    for _, route in ipairs(g_Model) do
        table.insert(_routes, route)
    end
end

local function _routeLabel(route)
    -- RouteName is the destination site name (city / outpost / station).
    -- CivName is the owning player's civilization description.
    local name = route.RouteName or "Unknown destination"
    local civ  = route.CivName
    if civ and civ ~= "" then
        return name .. ", " .. civ
    end
    return name
end

-- ── Confirm sub-dialog helper ─────────────────────────────────────────────────
local function _isConfirmVisible()
    if not Controls.ChooseConfirm then return false end
    local ok, hidden = pcall(function() return Controls.ChooseConfirm:IsHidden() end)
    if not ok then return false end
    return hidden == false
end

-- ── Engine close ──────────────────────────────────────────────────────────────
-- When the confirm sub-dialog is visible, Escape cancels it; otherwise close the popup.
local function _engineClose()
    if _isConfirmVisible() then
        _pending = nil
        pcall(OnConfirmNo)
        return
    end
    -- No global OnClose for this popup — let the engine dismiss it via Escape passthrough.
    -- The base will return true (consuming Escape) after calling engineClose, but the
    -- engine's own Escape handler in the injected base file will not fire. Instead we
    -- directly hide the popup window. If there is a global OnClose/OnHide, call it.
    pcall(function()
        if type(OnHide) == "function" then OnHide() end
    end)
end

-- ── Format focused route ──────────────────────────────────────────────────────
local function _formatFocused(self)
    if #_routes == 0 then return "" end
    local r   = _routes[self:focus()]
    if not r then return "" end
    local pos = tostring(self:focus()) .. " of " .. tostring(#_routes)
    return pos .. ". " .. _routeLabel(r)
end

-- ── Screen instance ───────────────────────────────────────────────────────────
local _screen = Screen.new({
    name             = "TradeRoutePopup",
    titleText        = "Choose trade route",
    capturesAllInput = true,
    engineClose      = _engineClose,
    buildItems       = function(self)
        return #_routes
    end,
    formatFocused = _formatFocused,
    selectFocused = function(self)
        if #_routes == 0 then return end
        local r = _routes[self:focus()]
        _pending = r
        local ok, err = pcall(SelectTradeDestinationChoice,
                              r.PlotX, r.PlotY, r.TradeConnectionType)
        if not ok then
            print("ACCESSIBILITY: ERROR TradeRoute SelectDest: " .. tostring(err))
        end
        Speech.announce("overlay_event", {
            overlayId = "trade_route_access",
            eventId = "speech_line",
            payload = { text = "Confirm " .. _routeLabel(r) .. ". Press Enter to confirm." },
        })
    end,
    -- Confirm sub-dialog: Enter confirms, other keys are swallowed while visible.
    onExtraKey = function(self, nk, ctrl, shift, alt)
        if not _isConfirmVisible() then return false end
        if KeyIsEnter(nk) then
            local ok, err = pcall(OnConfirmYes)
            if not ok then
                print("ACCESSIBILITY: ERROR TradeRoute OnConfirmYes: " .. tostring(err))
            end
            _pending = nil
            return true
        end
        -- Swallow all other keys while confirm is up (Escape is handled by engineClose above).
        return true
    end,
})

-- ── Wrap ShowHideHandler ──────────────────────────────────────────────────────
-- The original ShowHideHandler fires SerialEventGameMessagePopupShown first,
-- then calls RefreshData() + SortData() + DisplayData().  We must call
-- _buildRoutes() AFTER all of that, so we wrap ShowHideHandler and run our
-- logic once the original returns.
local _origSHH = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origSHH then
        local ok, err = pcall(_origSHH, bIsHide, bInitState)
        if not ok then
            print("ACCESSIBILITY: ERROR TradeRoute _origSHH: " .. tostring(err))
        end
    end
    if not bInitState then HandlerStack.install() end
    if bInitState then return end
    if not _isGameReady() then return end
    if bIsHide then
        _screen:close()
    elseif not _screen._pushed then
        local ok, err = pcall(function()
            _buildRoutes()
        end)
        if not ok then
            print("ACCESSIBILITY: ERROR TradeRoute show: " .. tostring(err))
        end
        _screen:open()
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
print("ACCESSIBILITY: TradeRouteAccess loaded (Screen base).")
