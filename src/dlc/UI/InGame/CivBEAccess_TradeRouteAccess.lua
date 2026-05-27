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
if CivBEAccess_TradeRouteAccess then return end
CivBEAccess_TradeRouteAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_HandlerStack")

-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

local _routes  = {}   -- flat list of g_Model entries (populated on show)
local _cursor  = 1
local _pending = nil  -- route selected but awaiting Enter-confirm

-- ── Build route list ──────────────────────────────────────────────────────────
-- g_Model is the global flat list built by RefreshData() + SortData().
-- Called from our ShowHideHandler wrapper, after _origSHH() returns.
local function _buildRoutes()
    _routes  = {}
    _cursor  = 1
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

local function _announceRoute()
    if #_routes == 0 then
        Speech.speakInterrupt("No trade routes available.")
        return
    end
    local r   = _routes[_cursor]
    local pos = tostring(_cursor) .. " of " .. tostring(#_routes)
    Speech.speakInterrupt(pos .. ". " .. _routeLabel(r))
end

-- ── Handler ───────────────────────────────────────────────────────────────────
local _handler = {
    name             = "TradeRoute",
    capturesAllInput = true,
    handleKey        = function(self, nk, ctrl, shift, alt)
        -- If the confirm sub-panel is visible, Enter confirms, Escape hides it.
        local hidden = true
        if Controls.ChooseConfirm then
            local ok, v = pcall(function() return Controls.ChooseConfirm:IsHidden() end)
            if ok then hidden = v end
        end
        if not hidden then
            if KeyIsEnter(nk) then
                local ok, err = pcall(OnConfirmYes)
                if not ok then
                    print("ACCESSIBILITY: ERROR TradeRoute OnConfirmYes: " .. tostring(err))
                end
                _pending = nil
                return true
            elseif KeyIsEsc(nk) then
                _pending = nil
                pcall(OnConfirmNo)
                return true
            end
            return true   -- swallow other keys while confirm is up
        end

        -- Up / Left: previous
        if KeyIsUp(nk) or KeyIsLeft(nk) then
            if #_routes > 0 then
                _cursor = ((_cursor - 2) % #_routes) + 1
                _announceRoute()
            end
            return true
        end

        -- Down / Right: next
        if KeyIsDown(nk) or KeyIsRight(nk) then
            if #_routes > 0 then
                _cursor = (_cursor % #_routes) + 1
                _announceRoute()
            end
            return true
        end

        -- Enter: select
        if KeyIsEnter(nk) then
            if #_routes > 0 then
                local r = _routes[_cursor]
                _pending = r
                local ok, err = pcall(SelectTradeDestinationChoice,
                                      r.PlotX, r.PlotY, r.TradeConnectionType)
                if not ok then
                    print("ACCESSIBILITY: ERROR TradeRoute SelectDest: " .. tostring(err))
                end
                Speech.speakInterrupt("Confirm " .. _routeLabel(r) .. ". Press Enter to confirm.")
            end
            return true
        end

        -- Escape: let through (passthroughKeys handles closing)
        if KeyIsEsc(nk) then
            return false
        end

        return false
    end,
    passthroughKeys  = { [27] = true },   -- VK_ESCAPE passes through to engine close
}

-- ── Wrap ShowHideHandler ──────────────────────────────────────────────────────
-- The original ShowHideHandler fires SerialEventGameMessagePopupShown first,
-- then calls RefreshData() + SortData() + DisplayData().  We must call
-- _buildRoutes() AFTER all of that, so we wrap ShowHideHandler and run our
-- logic once the original returns.
local _pushed  = false   -- guard: ShowHideHandler fires multiple times on show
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
    if not _gameReady then return end
    if bIsHide then
        if _pushed then HandlerStack.pop("TradeRoute"); _pushed = false end
    elseif not _pushed then
        local ok, err = pcall(function()
            _buildRoutes()
            local count = #_routes
            if count == 0 then
                Speech.speakQueued("Choose trade route. No routes available.")
                return
            end
            Speech.speakQueued(
                "Choose trade route. " .. tostring(count) .. " available.")
            _announceRoute()
        end)
        if not ok then
            print("ACCESSIBILITY: ERROR TradeRoute show: " .. tostring(err))
        end
        HandlerStack.push(_handler)
        _pushed = true
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
HandlerStack.install()

print("ACCESSIBILITY: TradeRouteAccess loaded.")
