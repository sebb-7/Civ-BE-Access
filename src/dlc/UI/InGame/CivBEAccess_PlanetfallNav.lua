-- CivBEAccess_PlanetfallNav.lua
-- Planetfall landing-site keyboard nav. Uses HandlerStack to push/pop
-- keyboard handler when entering/exiting INTERFACEMODE_PLANETFALL.
if CivBEAccess_PlanetfallNav then return end
CivBEAccess_PlanetfallNav = true

include("CivBEAccess_Speech")
include("CivBEAccess_DbgNdjson")
include("CivBEAccess_Keys")
include("CivBEAccess_HandlerStack")

local function _pfTrace(msg)
    print("CIVBEACCESS_TRACE: [Planetfall] " .. tostring(msg))
end

local g_plots  = {}
local g_cursor = 1

-- VK constants — CivBE REMAPS arrow keys from Windows codes to QWERTY codes!
-- Confirmed: Up→84(T), Down→86(V), Left→83(S), Right→85(U)
-- CivBEAccess_Keys.lua is included above and defines VK_UP/DOWN/LEFT/RIGHT correctly.
local _VK_RETURN = 13
local _VK_UP    = VK_UP    or 84   -- CivBE: T (NOT Windows 38)
local _VK_DOWN  = VK_DOWN  or 86   -- CivBE: V (NOT Windows 40)
local _VK_LEFT  = VK_LEFT  or 83   -- CivBE: S (NOT Windows 37)
local _VK_RIGHT = VK_RIGHT or 85   -- CivBE: U (NOT Windows 39)
local _VK_NUMPAD8 = VK_NUM8 or 104
local _VK_NUMPAD4 = VK_NUM4 or 100
local _VK_NUMPAD6 = VK_NUM6 or 102
local _VK_NUMPAD2 = VK_NUM2 or 98
local _VK_NUMPAD7 = 103
local _VK_NUMPAD9 = 105
local _VK_PRIOR = VK_PRIOR or 79   -- CivBE: O (NOT Windows 33)
local _VK_NEXT  = VK_NEXT  or 82   -- CivBE: R (NOT Windows 34)
local _VK_SEPARATOR = 108
local _VK_DECIMAL = 110

local function _vkEq(wp, keyConst, fallbackNum)
    -- Compare engine key refs first — Havok may pass non-numbers where tonumber(wp) is nil.
    if keyConst ~= nil and wp == keyConst then return true end
    local w = tonumber(wp) or wp
    if keyConst ~= nil then
        local c = tonumber(keyConst) or keyConst
        if w == c then return true end
    end
    return fallbackNum ~= nil and w == fallbackNum
end

local function _enterLike(wParam)
    local n = tonumber(wParam)
    if n == nil then return false end
    return KeyIsEnter(n)
end

local function _buildPlots()
    g_plots  = {}
    g_cursor = 1

    -- Validate prerequisites with explicit error handling
    local pPlayer = Players[Game.GetActivePlayer()]
    if not pPlayer then
        _pfTrace("_buildPlots: no active player")
        return
    end

    local pStart = pPlayer:GetStartingPlot()
    if not pStart then
        _pfTrace("_buildPlots: player has no starting plot")
        return
    end

    local startX = pStart:GetX()
    local startY = pStart:GetY()

    -- Get sight range with fallback for missing GameDefines
    local sRange = 4  -- conservative default
    if GameDefines and GameDefines.PLANETFALL_DEFAULT_SIGHT_RANGE then
        sRange = GameDefines.PLANETFALL_DEFAULT_SIGHT_RANGE
    else
        _pfTrace("_buildPlots: GameDefines.PLANETFALL_DEFAULT_SIGHT_RANGE not found, using default=4")
    end

    -- Add player-specific sight modifier
    local sightMod = 0
    if pPlayer.GetPlanetfallSightChange then
        local okMod, errMod = pcall(function()
            sightMod = pPlayer:GetPlanetfallSightChange()
        end)
        if not okMod then
            _pfTrace("_buildPlots: GetPlanetfallSightChange failed: " .. tostring(errMod))
            sightMod = 0
        end
    end
    sRange = sRange + sightMod

    _pfTrace(string.format("_buildPlots: startX=%s startY=%s range=%s", startX, startY, sRange))

    -- Build list of valid landing plots
    local plotCount = 0
    for dX = -sRange, sRange do
        for dY = -sRange, sRange do
            local okPlot, plot = pcall(function()
                return Map.PlotXYWithRangeCheck(startX, startY, dX, dY, sRange)
            end)

            if okPlot and plot then
                local okGxy, px, py
                okGxy, px, py = pcall(function()
                    return plot:GetX(), plot:GetY()
                end)

                if okGxy then
                    local okCanLand, canLand = pcall(function()
                        return pPlayer:CanPlanetfallFound(px, py)
                    end)

                    if okCanLand and canLand then
                        table.insert(g_plots, { x = px, y = py })
                        plotCount = plotCount + 1
                    end
                end
            end
        end
    end

    _pfTrace(string.format("_buildPlots: found %d valid plots", #g_plots))
end

local function _announcePlot()
    if #g_plots == 0 then
        Speech.announce("overlay_event", { overlayId = "planetfall_nav", eventId = "no_valid_landing_sites" }, { queued = true })
        return
    end
    local p    = g_plots[g_cursor]
    local plot = Map.GetPlot(p.x, p.y)
    if not plot then
        if Speech and Speech.logDev then
            Speech.logDev("ERROR Planetfall Nav Map.GetPlot nil for "
                .. tostring(p.x) .. "," .. tostring(p.y))
        end
        return
    end
    local ok, result = pcall(function()
        local terrain = "Unknown"
        local tInfo   = GameInfo.Terrains[plot:GetTerrainType()]
        if tInfo then terrain = Locale.Lookup(tInfo.Description) end
        local extra = ""
        local fType    = plot:GetFeatureType()
        local noFeature = FeatureTypes and FeatureTypes.NO_FEATURE
        if fType ~= noFeature then
            local fi = GameInfo.Features[fType]
            if fi then extra = extra .. ", " .. Locale.Lookup(fi.Description) end
        end
        local rType = plot:GetResourceType(Game.GetActiveTeam())
        local noResource = ResourceTypes and ResourceTypes.NO_RESOURCE
        if rType ~= noResource then
            local ri = GameInfo.Resources[rType]
            if ri then extra = extra .. ", " .. Locale.Lookup(ri.Description) end
        end
        return terrain .. extra
    end)
    local position = tostring(g_cursor) .. " of " .. tostring(#g_plots)
    if ok then
        Speech.announce("overlay_event", { overlayId = "planetfall_nav", eventId = "dynamic", payload = { expr = position .. ". " .. result .. "." } })
    else
        if Speech and Speech.logDev then
            Speech.logDev("ERROR PlanetfallNav terrain lookup: " .. tostring(result))
        end
        Speech.announce("overlay_event", { overlayId = "planetfall_nav", eventId = "dynamic", payload = { expr = position .. "." } })
    end
    pcall(function() UI.LookAt(plot, 0) end)
end

--- Rebuild plots while still in PLANETFALL (e.g. after tutorial overlays).
function AccPlanetfallRefreshPlots(reason)
    if not InterfaceModeTypes or not UI or not UI.GetInterfaceMode then return end
    if UI.GetInterfaceMode() ~= InterfaceModeTypes.INTERFACEMODE_PLANETFALL then return end
    pcall(_buildPlots)
    if Speech and Speech.logDev then
        Speech.logDev("PLANETFALL refresh " .. tostring(reason) .. " count=" .. tostring(#g_plots))
    end
    if #g_plots > 0 then
        if g_cursor > #g_plots then g_cursor = #g_plots end
        if g_cursor < 1 then g_cursor = 1 end
        _announcePlot()
    end
end

local function _land()
    -- #region agent log
    if CivBEAccess_DbgNdjsonWrite then
        local nPlots = #(g_plots or {})
        local nx, ny, nf = "", "", ""
        if g_plots and g_cursor >= 1 and g_cursor <= nPlots then
            local gp = g_plots[g_cursor]
            if gp then nx, ny = tostring(gp.x), tostring(gp.y) end
            local px = Players and Game and Players[Game.GetActivePlayer()]
            if px and gp then
                local okC, canF = pcall(function()
                    return px:CanPlanetfallFound(gp.x, gp.y)
                end)
                nf = okC and tostring(canF) or "err"
            end
        end
        CivBEAccess_DbgNdjsonWrite(
            "H_PFLAND",
            "PlanetfallNav._land",
            "enter_land",
            string.format(
                "cursor=%s nPlots=%s x=%s y=%s canFound=%s",
                tostring(g_cursor or 0),
                tostring(nPlots),
                nx,
                ny,
                nf))
    end
    -- #endregion agent log

    local nPlots = #(g_plots or {})
    _pfTrace(string.format(
        "LAND_ATTEMPT cursor=%s nPlots=%s",
        tostring(g_cursor or 0),
        tostring(nPlots)))

    if #g_plots == 0 then
        _pfTrace("LAND_BLOCKED reason=no_cached_plots")
        return
    end
    local pPlayer = Players[Game.GetActivePlayer()]
    if not pPlayer then
        _pfTrace("LAND_BLOCKED reason=no_ActivePlayer")
        return
    end
    local p = g_plots[g_cursor]
    if not p then
        _pfTrace("LAND_BLOCKED reason=no_focus_plot_cursor")
        return
    end
    if pPlayer:CanPlanetfallFound(p.x, p.y) then
        local okOps, errOps = pcall(function()
            Events.RequestYieldDisplay(YieldDisplayTypes.AREA, 0, 0, 0)
            Network.SendPlanetfall(Game.GetActivePlayer(), p.x, p.y, false)
            UI.SetInterfaceMode(InterfaceModeTypes.INTERFACEMODE_SELECTION)
        end)
        if okOps then
            _pfTrace(string.format(
                "LAND_DISPATCH_OK x=%s y=%s",
                tostring(p.x),
                tostring(p.y)))
            Speech.announce("overlay_event", { overlayId = "planetfall_nav", eventId = "landing_site_confirmed" }, { queued = true })
        else
            _pfTrace(string.format(
                "LAND_BLOCKED SendPlanetfall_or_mode_failed err=%s x=%s y=%s",
                tostring(errOps),
                tostring(p.x),
                tostring(p.y)))
            Speech.announce("overlay_event", { overlayId = "planetfall_nav", eventId = "landing_failed" })
        end
    else
        _pfTrace(string.format(
            "LAND_BLOCKED CanPlanetfallFound_false x=%s y=%s",
            tostring(p.x),
            tostring(p.y)))
        Speech.announce("overlay_event", { overlayId = "planetfall_nav", eventId = "cannot_land_here" })
    end
end

local _pfHandler = {
    name = "Planetfall",
    capturesAllInput = true,
    handleKey = function(self, nk, ctrl, shift, alt)
        if not InterfaceModeTypes or not UI or not UI.GetInterfaceMode then return false end
        if UI.GetInterfaceMode() ~= InterfaceModeTypes.INTERFACEMODE_PLANETFALL then
            HandlerStack.pop("Planetfall")
            return false
        end

        local wParam = nk  -- nk is already numeric key code
        local upLike = (nk == _VK_UP or nk == _VK_LEFT or nk == _VK_PRIOR or
                        nk == _VK_NUMPAD8 or nk == _VK_NUMPAD4 or nk == _VK_NUMPAD7)
        local downLike = (nk == _VK_DOWN or nk == _VK_RIGHT or nk == _VK_NEXT or
                          nk == _VK_NUMPAD2 or nk == _VK_NUMPAD9 or nk == _VK_SEPARATOR or nk == _VK_DECIMAL)
        local entLike = _enterLike(wParam)

        if upLike then
            _pfTrace("NAV_UP pressed, nPlots=" .. tostring(#g_plots))
            if #g_plots == 0 then
                local okBuild, errBuild = pcall(_buildPlots)
                if not okBuild then
                    _pfTrace("NAV_UP _buildPlots FAILED: " .. tostring(errBuild))
                end
            end
            if #g_plots == 0 then
                _pfTrace("NAV_UP BLOCKED: no valid plots after rebuild attempt")
                Speech.announce("overlay_event", { overlayId = "planetfall_nav", eventId = "no_valid_landing_sites_available" })
                return true
            end
            g_cursor = ((g_cursor - 2) % #g_plots) + 1
            _announcePlot()
            return true
        elseif downLike then
            _pfTrace("NAV_DOWN pressed, nPlots=" .. tostring(#g_plots))
            if #g_plots == 0 then
                local okBuild, errBuild = pcall(_buildPlots)
                if not okBuild then
                    _pfTrace("NAV_DOWN _buildPlots FAILED: " .. tostring(errBuild))
                end
            end
            if #g_plots == 0 then
                _pfTrace("NAV_DOWN BLOCKED: no valid plots after rebuild attempt")
                Speech.announce("overlay_event", { overlayId = "planetfall_nav", eventId = "no_valid_landing_sites_available" })
                return true
            end
            g_cursor = (g_cursor % #g_plots) + 1
            _announcePlot()
            return true
        elseif entLike then
            _pfTrace(string.format("KEY_ENTER pressed nPlots=%s", tostring(#g_plots)))
            _land()
            return true
        end

        return false
    end,
}

local function _onModeChanged(oldMode, newMode)
    if newMode == InterfaceModeTypes.INTERFACEMODE_PLANETFALL then
        -- ENTERING planetfall mode: build plots and push handler
        local ok, err = pcall(_buildPlots)
        if not ok then
            if Speech and Speech.logDev then
                Speech.logDev("ERROR PlanetfallNav _buildPlots: " .. tostring(err))
            end
        end
        if #g_plots == 0 then
            Speech.announce("overlay_event", { overlayId = "planetfall_nav", eventId = "select_landing_site_no_valid_plots_found" }, { queued = true })
            return
        end
        Speech.announce("overlay_event", {
            overlayId = "planetfall_nav",
            eventId = "speech_line",
            payload = {
                text = "Select landing site. "
                    .. tostring(#g_plots)
                    .. " valid locations. Arrow keys to browse. Press Enter or numpad 5 to confirm landing.",
            },
        }, { queued = true })
        _announcePlot()

        -- PUSH handler onto HandlerStack so keys reach it
        if HandlerStack then
            HandlerStack.push(_pfHandler)
            _pfTrace("HANDLER_PUSH ok")
        end
    else
        -- EXITING planetfall mode: pop handler
        if HandlerStack then
            HandlerStack.pop("Planetfall")
            _pfTrace("HANDLER_POP ok")
        end
    end
end
Events.InterfaceModeChanged.Add(_onModeChanged)

-- Cross-context LuaEvent: TutorialPopup can't call AccPlanetfallRefreshPlots directly
-- because it lives in a different Lua context. TutorialWrap fires this LuaEvent instead.
pcall(function()
    if LuaEvents then
        LuaEvents.AccPlanetfallRefresh.Add(function(reason)
            AccPlanetfallRefreshPlots(reason or "luaevent")
        end)
        _pfTrace("LUAEVENT AccPlanetfallRefresh listener registered")
    end
end)

--- WorldViewAccess still delegates planetfall keys here; route to the HandlerStack handler.
function AccPlanetfallKeyDown(wParam, lParam)
    -- WorldView calls this from a different Lua context than PlanetfallNav;
    -- HandlerStack.peek() there never sees our "Planetfall" handler. Use the
    -- inline nav body (g_plots lives in this module's state).
    if AccPlanetfallKeyDown_DEPRECATED then
        return AccPlanetfallKeyDown_DEPRECATED(wParam, lParam)
    end
    return false
end

--- DEPRECATED body kept for reference.
function AccPlanetfallKeyDown_DEPRECATED(wParam, lParam)

    if InterfaceModeTypes and UI and UI.GetInterfaceMode
        and UI.GetInterfaceMode() == InterfaceModeTypes.INTERFACEMODE_PLANETFALL
        and #g_plots == 0 then
        pcall(_buildPlots)
        if Speech and Speech.logDev then
            Speech.logDev("PLANETFALL key rebuilt plots=" .. tostring(#g_plots))
        end
    end

    local nk = KeyNorm(wParam)
    local upLike = KeyIsUp(nk)
        or nk == _VK_UP
        or _vkEq(wParam, Keys and Keys.VK_LEFT, _VK_LEFT)
        or _vkEq(wParam, Keys and Keys.VK_PRIOR, _VK_PRIOR)
        or _vkEq(wParam, Keys and Keys.VK_NUMPAD8, _VK_NUMPAD8)
        or _vkEq(wParam, Keys and Keys.VK_NUMPAD4, _VK_NUMPAD4)
        or _vkEq(wParam, Keys and Keys.VK_NUMPAD7, _VK_NUMPAD7)
    local downLike = KeyIsDown(nk)
        or nk == _VK_DOWN
        or _vkEq(wParam, Keys and Keys.VK_RIGHT, _VK_RIGHT)
        or _vkEq(wParam, Keys and Keys.VK_NEXT, _VK_NEXT)
        or _vkEq(wParam, Keys and Keys.VK_SEPARATOR, _VK_SEPARATOR)
        or _vkEq(wParam, Keys and Keys.VK_DECIMAL, _VK_DECIMAL)
        or _vkEq(wParam, Keys and Keys.VK_NUMPAD2, _VK_NUMPAD2)
        -- Never tonumber-fallback vk 102: Havok alternate Enter uses the same vk as VK_NUMPAD6.
        or _vkEq(wParam, Keys and Keys.VK_NUMPAD6, nil)
        or _vkEq(wParam, Keys and Keys.VK_NUMPAD9, _VK_NUMPAD9)
    local entLike = _enterLike(wParam)

    -- #region agent log
    local modePf = InterfaceModeTypes and UI and UI.GetInterfaceMode
        and UI.GetInterfaceMode() == InterfaceModeTypes.INTERFACEMODE_PLANETFALL
    if CivBEAccess_DbgNdjsonWrite then
        CivBEAccess_DbgNdjsonWrite(
            "H_PFKEY",
            "PlanetfallNav.AccPlanetfallKeyDown",
            "keydown",
            string.format(
                "wpType=%s wpTonum=%s upLike=%s downLike=%s enterLike=%s nPlots=%d modeEqPF=%s",
                type(wParam),
                tostring(tonumber(wParam)),
                tostring(upLike),
                tostring(downLike),
                tostring(entLike),
                #g_plots,
                tostring(modePf)))
    end
    -- #endregion agent log

    if upLike then
        _pfTrace("NAV_UP pressed, nPlots=" .. tostring(#g_plots))
        if #g_plots == 0 then
            local okBuild, errBuild = pcall(_buildPlots)
            if not okBuild then
                _pfTrace("NAV_UP _buildPlots FAILED: " .. tostring(errBuild))
            end
        end
        if #g_plots == 0 then
            _pfTrace("NAV_UP BLOCKED: no valid plots after rebuild attempt")
            Speech.announce("overlay_event", { overlayId = "planetfall_nav", eventId = "no_valid_landing_sites_available" })
            return true  -- CONSUME key even if we can't navigate
        end
        g_cursor = ((g_cursor - 2) % #g_plots) + 1
        _announcePlot()
        return true
    elseif downLike then
        _pfTrace("NAV_DOWN pressed, nPlots=" .. tostring(#g_plots))
        if #g_plots == 0 then
            local okBuild, errBuild = pcall(_buildPlots)
            if not okBuild then
                _pfTrace("NAV_DOWN _buildPlots FAILED: " .. tostring(errBuild))
            end
        end
        if #g_plots == 0 then
            _pfTrace("NAV_DOWN BLOCKED: no valid plots after rebuild attempt")
            Speech.announce("overlay_event", { overlayId = "planetfall_nav", eventId = "no_valid_landing_sites_available" })
            return true  -- CONSUME key even if we can't navigate
        end
        g_cursor = (g_cursor % #g_plots) + 1
        _announcePlot()
        return true
    elseif entLike then
        _pfTrace(string.format(
            "KEY_ENTER pressed nPlots=%s modePlanetfall=%s",
            tostring(#g_plots),
            tostring(InterfaceModeTypes and UI and UI.GetInterfaceMode
                and UI.GetInterfaceMode() == InterfaceModeTypes.INTERFACEMODE_PLANETFALL)))
        _land()
        return true
    end
    _pfTrace(string.format(
        "KEY_UNHANDLED wpRaw=%s wpType=%s tn=%s up=%s down=%s enter=%s nPlots=%s mode_pf=%s",
        tostring(wParam),
        type(wParam),
        tostring(tonumber(wParam)),
        tostring(upLike),
        tostring(downLike),
        tostring(entLike),
        tostring(#g_plots),
        tostring(modePf)))
    return false
end
