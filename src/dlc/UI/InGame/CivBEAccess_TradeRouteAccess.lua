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
        Speech.say("No trade routes available.", true)
        return
    end
    local r   = _routes[_cursor]
    local pos = tostring(_cursor) .. " of " .. tostring(#_routes)
    Speech.say(pos .. ". " .. _routeLabel(r), true)
end

-- ── Wrap ShowHideHandler ──────────────────────────────────────────────────────
-- The original ShowHideHandler fires SerialEventGameMessagePopupShown first,
-- then calls RefreshData() + SortData() + DisplayData().  We must call
-- _buildRoutes() AFTER all of that, so we wrap ShowHideHandler and run our
-- logic once the original returns.
local _origSHH = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    _origSHH(bIsHide, bInitState)
    if not bIsHide and not bInitState then
        local ok, err = pcall(function()
            _buildRoutes()
            local count = #_routes
            if count == 0 then
                Speech.say("Choose trade route. No routes available.", false)
                return
            end
            Speech.say(
                "Choose trade route. " .. tostring(count) .. " available.",
                false)
            _announceRoute()
        end)
        if not ok then
            print("ACCESSIBILITY: ERROR TradeRoute show: " .. tostring(err))
        end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

-- ── Replace InputHandler with navigation-aware version ────────────────────────
local _origInput = InputHandler
local function _onInput(uiMsg, wParam, lParam)
    if uiMsg ~= KeyEvents.KeyDown then
        if _origInput then return _origInput(uiMsg, wParam, lParam) end
        return false
    end

    local nk = tonumber(wParam) or -1

    -- If the confirm sub-panel is visible, Enter confirms, Escape hides it.
    if not Controls.ChooseConfirm:IsHidden() then
        if nk == 13 or nk == 102 or wParam == Keys.VK_RETURN then
            local ok, err = pcall(OnConfirmYes)
            if not ok then
                print("ACCESSIBILITY: ERROR TradeRoute OnConfirmYes: " .. tostring(err))
            end
            _pending = nil
            return true
        elseif wParam == Keys.VK_ESCAPE then
            _pending = nil
            pcall(OnConfirmNo)
            return true
        end
        return true   -- swallow other keys while confirm is up
    end

    -- Normal list navigation
    -- Up / Left: previous
    if wParam == Keys.VK_UP or wParam == Keys.VK_LEFT then
        if #_routes > 0 then
            _cursor = ((_cursor - 2) % #_routes) + 1
            _announceRoute()
        end
        return true
    end

    -- Down / Right: next
    if wParam == Keys.VK_DOWN or wParam == Keys.VK_RIGHT then
        if #_routes > 0 then
            _cursor = (_cursor % #_routes) + 1
            _announceRoute()
        end
        return true
    end

    -- Enter: select
    if nk == 13 or nk == 102 or wParam == Keys.VK_RETURN then
        if #_routes > 0 then
            local r = _routes[_cursor]
            _pending = r
            local ok, err = pcall(SelectTradeDestinationChoice,
                                  r.PlotX, r.PlotY, r.TradeConnectionType)
            if not ok then
                print("ACCESSIBILITY: ERROR TradeRoute SelectDest: " .. tostring(err))
            end
            Speech.say("Confirm " .. _routeLabel(r) .. ". Press Enter to confirm.", true)
        end
        return true
    end

    -- Escape: close
    if wParam == Keys.VK_ESCAPE then
        if _origInput then return _origInput(uiMsg, wParam, lParam) end
        return false
    end

    if _origInput then return _origInput(uiMsg, wParam, lParam) end
    return true
end

function InputHandler(uiMsg, wParam, lParam)
    return _onInput(uiMsg, wParam, lParam)
end
ContextPtr:SetInputHandler(InputHandler)

print("ACCESSIBILITY: TradeRouteAccess loaded.")
