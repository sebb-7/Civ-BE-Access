-- CivBEAccess_PreGameAccess.lua
-- Keyboard navigation for the Setup Game loadout flow.
-- Injected into assets\UI\FrontEnd\PreGameScreen.lua after its InputHandler
-- is registered.  PreGameScreen is the actual popup context that receives all
-- key events for the entire Sponsor → Colonists → Spacecraft → Cargo → Planet
-- sequence; wrapping its handlers here is the correct single interception point.
--
-- Controls:
--   Up/Down  -- browse options in the current loadout section
--   Enter    -- select focused option and advance to the next section;
--              when all five sections are assigned, start the game instead
--   Space    -- skip to next unassigned section without selecting (original
--              game behaviour, now announced after the section changes)
--   Escape   -- go back to Single Player menu (original behaviour)
if CivBEAccess_PreGameAccess then return end
CivBEAccess_PreGameAccess = true

print("CIVBEACCESS_TRACE: [PreGame] LOAD v=1")
include("CivBEAccess_Speech")
include("CivBEAccess_DbgNdjson")
include("CivBEAccess_PlanetKeyBridge")
include("CivBEAccess_Keys")

-- Pre-register planet nav LuaEvents in the PreGame Lua context so that
-- _planetTryKey() can fire them.  In CivBE, calling LuaEvents.Foo() fails
-- (nil call error) if Foo was never initialized in the current context.
-- Registering a no-op listener here creates the event object, enabling
-- PreGame to fire it and the C++ engine to dispatch to SelectPlanet's real
-- listeners.  The pcall means a missing LuaEvents global won't crash boot.
pcall(function()
    local _noop = function() end
    LuaEvents.AccPlanetNavUp.Add(_noop)
    LuaEvents.AccPlanetNavDown.Add(_noop)
    LuaEvents.AccPlanetNavConfirm.Add(_noop)
    LuaEvents.AccPlanetNavSpace.Add(_noop)
end)

-- Monotonic counter stamped on every LuaEvent fire.  SelectPlanetAccess listeners
-- check this serial and skip if they have already processed it, preventing
-- the triple-dispatch that occurs when the popup reinitialises between open/close
-- cycles and the C++ LuaEvents engine keeps stale registrations from prior opens.
local _navSerial = 0

-- Win32 VK codes (WinUser.h). Input handlers must not rely on strict equality with
-- Keys.VK_* alone — some contexts deliver wParam as a string or non-matching type.
local _VK_SPACE  = 32

local function _vkNorm(wp)
    return tonumber(wp) or wp
end

-- CivBE Havok routing uses remapped arrows (VK_UP=84/T, DOWN=86/V …), not WM 38/40.
-- See CivBEAccess_Keys.lua — PreGame MUST match overlays or arrows never consume here.
local function _arrowUpLike(wParam)
    local nk = KeyNorm(wParam)
    return KeyIsUp(nk)
        or nk == 38 -- rare raw WM
        or (Keys and wParam == Keys.VK_UP)
end

local function _arrowDownLike(wParam)
    local nk = KeyNorm(wParam)
    return KeyIsDown(nk)
        or nk == 40 -- rare raw WM
        or (Keys and wParam == Keys.VK_DOWN)
end

local function _safeSection()
    local ok, v = pcall(_acc_current_section)
    if ok and type(v) == "number" and v >= 1 and v <= 5 then return v end
    if not ok then
        print("CIVBEACCESS_TRACE: [PreGame] SECTION_QUERY_ERROR err=" .. tostring(v))
    else
        print("CIVBEACCESS_TRACE: [PreGame] SECTION_QUERY_INVALID v=" .. tostring(v) .. " type=" .. type(v))
    end
    -- Fallback: return SPONSOR so handler has a valid section to process
    return SPONSOR
end

--- Readable diagnostics in Lua.log; proxy mirrors CIVBEACCESS_TRACE + ACCESSIBILITY lines to
--- CivBEAccess_debug\civbeaccess_keyboard_trace.log (truncates each DLL attach — per session).
local function _kbTrace(msg)
    print("CIVBEACCESS_TRACE: [PreGame] " .. tostring(msg))
end

-- Same Enter detection as planetfall / GameSetup; Keys.* may compare only by reference.
local function _enterLike(wParam)
    if Keys then
        if wParam == Keys.VK_RETURN then return true end
        if Keys.RETURN ~= nil and wParam == Keys.RETURN then return true end
        if Keys.ENTER ~= nil and wParam == Keys.ENTER then return true end
    end
    local n = tonumber(wParam)
    if n == nil then return false end
    -- vk 102 is VK_NUMPAD6 (East) — never treat as Enter (conflicts hex map binds).
    if n == 13 then return true end
    return KeyIsEnter(n) -- adds numpad 5 where engine maps it as confirm alternate
end

-- One spoken hint per Planet-section visit when routing fails (avoid repeat spam).
local g_planet_nav_warned = false

local function _planetRoutingFailureSpeech()
    local proxyLoaded = false
    if Speech and Speech.is_proxy_loaded then
        local okp, v = pcall(Speech.is_proxy_loaded)
        proxyLoaded = okp and v
    end
    if proxyLoaded then
        Speech.say("Planet map did not respond. Try arrow keys again after the map list refreshes.", true)
    else
        Speech.say(
            "Planet routing unavailable. Install the speech proxy plus prep_game, or use the mouse.",
            true)
    end
end

-- Section index constants mirror PreGameScreen.lua's SectionType locals.
local SPONSOR    = 1
local COLONISTS  = 2
local SPACECRAFT = 3
local CARGO      = 4
local PLANET     = 5

local SectionNames = {
    [SPONSOR]    = "Sponsor",
    [COLONISTS]  = "Colonists",
    [SPACECRAFT] = "Spacecraft",
    [CARGO]      = "Cargo",
    [PLANET]     = "Planet",
}

-- #region agent log
local function _accDbgPreGamePlanet(msg, extra)
    if CivBEAccess_DbgNdjsonWrite then
        CivBEAccess_DbgNdjsonWrite(
            "H_LUA_PLANET",
            "PreGameAccess._planetTryKey",
            msg,
            tostring(extra or ""))
    end
end
-- #endregion agent log

--- SelectPlanet.lua runs in a separate Lua VM from PreGameScreen.lua.
--- Direct global sharing only works with the HavokScript proxy installed (proxy
--- creates shared globals across VMs). Without the proxy, we use LuaEvents
--- which the C++ engine dispatches to ALL Lua contexts — the reliable path.
--- Falls back to proxy queue / file queue for environments where LuaEvents
--- cross-context dispatch is not available.
local function _planetTryKey(key)
    local keyNum = _vkNorm(key)
    local nkPlanet = tonumber(keyNum) or -1

    if type(Refresh) == "function" then
        pcall(Refresh)
    end
    if AccSelectPlanetRebuildNav then
        pcall(AccSelectPlanetRebuildNav)
    end

    -- ── 1. Same-VM direct call (works when both files share a Lua state) ────
    local handled = false
    if AccSelectPlanetTryKeyDown then
        local ok, hid = pcall(AccSelectPlanetTryKeyDown, keyNum)
        handled = ok and hid
        if not ok then
            _kbTrace(string.format(
                "PLANET_KEY AccSelectPlanetTryKeyDown_lua_error vk=%s err=%s",
                tostring(keyNum),
                tostring(hid)))
        end
    else
        _kbTrace(string.format(
            "PLANET_KEY_BLOCK no_AccSelectPlanetTryKeyDown vk=%s",
            tostring(keyNum)))
    end
    if handled then
        g_planet_nav_warned = false
        _kbTrace(string.format("PLANET_ROUTE_SAME_VM vk=%s handled=true", tostring(keyNum)))
        return true
    end

    -- ── 2. LuaEvents cross-context (primary cross-VM path; no proxy required) ─
    -- CivBE fires LuaEvents into every Lua context's registered handlers.
    -- CivBEAccess_SelectPlanetAccess.lua registers AccPlanetNav* listeners.
    -- A monotonic serial is passed as the first argument so that SelectPlanet
    -- listeners can detect and skip duplicate dispatches caused by stale
    -- registrations from prior popup open/close cycles.
    _navSerial = _navSerial + 1
    local luaEventFired = false
    pcall(function()
        if KeyIsUp(nkPlanet) or nkPlanet == 38 then
            LuaEvents.AccPlanetNavUp(_navSerial)
            luaEventFired = true
        elseif KeyIsDown(nkPlanet) or nkPlanet == 40 then
            LuaEvents.AccPlanetNavDown(_navSerial)
            luaEventFired = true
        elseif KeyIsEnter(nkPlanet) or nkPlanet == 13 then
            LuaEvents.AccPlanetNavConfirm(_navSerial)
            luaEventFired = true
        elseif keyNum == _VK_SPACE or nkPlanet == 32 then
            LuaEvents.AccPlanetNavSpace(_navSerial)
            luaEventFired = true
        end
    end)
    if luaEventFired then
        g_planet_nav_warned = false
        _kbTrace(string.format("PLANET_LUAEVENT_FIRED vk=%s", tostring(keyNum)))
        return true
    end

    -- ── 3. Proxy queue / file queue (require proxy or io) ────────────────────
    _kbTrace(string.format(
        "PLANET_ROUTE vk=%s handled=%s refresh=%s rebuildNav=%s tryKey_fn=%s",
        tostring(keyNum),
        tostring(handled),
        tostring(type(Refresh)),
        tostring(type(AccSelectPlanetRebuildNav)),
        tostring(type(AccSelectPlanetTryKeyDown))))

    local proxyProbe = "no_CivBEAccess"
    local proxyOk = false
    do
        if CivBEAccess and CivBEAccess.IsProxyLoaded then
            local okP, rp = pcall(function() return CivBEAccess.IsProxyLoaded() end)
            proxyProbe = okP and tostring(rp) or ("pcall_err=" .. tostring(rp))
            proxyOk = okP and rp == true
        elseif CivBEAccess then
            proxyProbe = "CivBEAccess_no_IsProxyLoaded"
        end
    end
    _kbTrace(string.format(
        "PLANET_BRIDGE_CTX CivBEAccess_ty=%s pub_ty=%s IsProxyLoaded=%s",
        tostring(type(CivBEAccess)),
        tostring(type(CivBEAccess and CivBEAccess.PublishPlanetSetupKey)),
        proxyProbe))
    local vkBridge = _vkNorm(keyNum)
    if type(vkBridge) == "number" and vkBridge >= 1 and vkBridge <= 512 then
        local okBridge, route = CivBEAccess_PlanetKeyBridge.publishSetupKey(vkBridge)
        _kbTrace(string.format(
            "PLANET_CROSS_VM vk=%s ok=%s route=%s",
            tostring(vkBridge),
            tostring(okBridge),
            tostring(route)))
        if okBridge then
            if type(Refresh) == "function" then pcall(Refresh) end
            return true
        end
        if type(CivBEAccess_EnqueuePlanetVkLua) == "function"
            and CivBEAccess_EnqueuePlanetVkLua(vkBridge) then
            if proxyOk then
                _kbTrace(string.format(
                    "PLANET_LUA_VM_QUEUE vk=%s proxy_ok=1 (shared queue expected)",
                    tostring(vkBridge)))
                _accDbgPreGamePlanet("enqueue_trusted_proxy", vkBridge)
                return true
            end
            _kbTrace(string.format(
                "PLANET_LUA_VM_QUEUE_DROP vk=%s proxy_ok=0 (do not swallow; passthrough)",
                tostring(vkBridge)))
            _accDbgPreGamePlanet("enqueue_untrusted_no_proxy", vkBridge)
            return false
        end
        _kbTrace(string.format(
            "PLANET_ALL_BRIDGES_FAILED vk=%s (LuaEvents also failed; install proxy & run prep_game.ps1)",
            tostring(vkBridge)))
        return false
    end
    _kbTrace(string.format(
        "PLANET_PUBLISH_SKIP vk_normalized_not_usable vk=%s",
        tostring(vkBridge)))
    return false
end

-- Per-section cursor position; persists while the screen is open.
local g_focus = { 1, 1, 1, 1, 1 }

-- ── Item list builders ────────────────────────────────────────────────────────
-- Each function returns a list of { label=string, id=number } tables.
-- The first entry is always "Random" (ID_EXPLICITLY_RANDOM).
-- Re-queried on every announce so no stale data is held mod-side.

local function _buildSponsors()
    local items = { { label = "Random", id = ID_EXPLICITLY_RANDOM } }
    local sql = [[
        SELECT Civilizations.ID, Civilizations.ShortDescription,
               Leaders.Description AS LeaderDescription
        FROM   Civilizations, Leaders, Civilization_Leaders
        WHERE  Civilizations.Type = Civilization_Leaders.CivilizationType
          AND  Leaders.Type       = Civilization_Leaders.LeaderheadType
          AND  Civilizations.Playable = 1
    ]]
    local rows = {}
    for row in DB.Query(sql) do
        table.insert(rows, {
            label = Locale.Lookup(row.ShortDescription),
            sort  = Locale.Lookup(row.LeaderDescription),
            id    = row.ID,
        })
    end
    table.sort(rows, function(a, b) return Locale.Compare(a.sort, b.sort) == -1 end)
    for _, r in ipairs(rows) do
        table.insert(items, { label = r.label, id = r.id })
    end
    return items
end

local function _buildColonists()
    local items = { { label = "Random", id = ID_EXPLICITLY_RANDOM } }
    for colonist in GameInfo.Colonists() do
        local available = true
        if colonist.FiraxisLiveUnlockKey ~= nil then
            available = (FiraxisLive.GetKeyValue(colonist.FiraxisLiveUnlockKey) ~= 0)
        end
        if available then
            table.insert(items, { label = Locale.Lookup(colonist.ShortDescription), id = colonist.ID })
        end
    end
    return items
end

local function _buildSpacecraft()
    local items = { { label = "Random", id = ID_EXPLICITLY_RANDOM } }
    for craft in GameInfo.Spacecraft() do
        local available = true
        if craft.FiraxisLiveUnlockKey ~= nil then
            available = (FiraxisLive.GetKeyValue(craft.FiraxisLiveUnlockKey) ~= 0)
        end
        if available then
            table.insert(items, { label = Locale.Lookup(craft.ShortDescription), id = craft.ID })
        end
    end
    return items
end

local function _buildCargo()
    local items = { { label = "Random", id = ID_EXPLICITLY_RANDOM } }
    for cargo in GameInfo.Cargo() do
        local available = true
        if cargo.FiraxisLiveUnlockKey ~= nil then
            available = (FiraxisLive.GetKeyValue(cargo.FiraxisLiveUnlockKey) ~= 0)
        end
        if available then
            table.insert(items, { label = Locale.Lookup(cargo.ShortDescription), id = cargo.ID })
        end
    end
    return items
end

local function _getItems(section)
    if     section == SPONSOR    then return _buildSponsors()
    elseif section == COLONISTS  then return _buildColonists()
    elseif section == SPACECRAFT then return _buildSpacecraft()
    elseif section == CARGO      then return _buildCargo()
    else   return {}
    end
end

-- ── Announce helpers ──────────────────────────────────────────────────────────

local function _loadoutDescription(iterFn, id)
    if id == ID_EXPLICITLY_RANDOM or iterFn == nil then return "" end
    local ok, text = pcall(function()
        for row in iterFn() do
            if row.ID == id and row.Description ~= nil then
                return Locale.ConvertTextKey(row.Description)
            end
        end
        return ""
    end)
    if ok and type(text) == "string" then return text end
    return ""
end

local function _speakFocus(section, items)
    local item = items[g_focus[section]]
    if not item then return end
    if section == SPONSOR or item.id == ID_EXPLICITLY_RANDOM then
        Speech.say(item.label, true)
        return
    end
    local detail = ""
    if section == COLONISTS then
        detail = _loadoutDescription(GameInfo.Colonists, item.id)
    elseif section == SPACECRAFT then
        detail = _loadoutDescription(GameInfo.Spacecraft, item.id)
    elseif section == CARGO then
        detail = _loadoutDescription(GameInfo.Cargo, item.id)
    end
    if detail ~= "" then
        Speech.say(item.label .. ". " .. detail, true)
    else
        Speech.say(item.label, true)
    end
end

--- Start-button state mirrored by patched PreGameScreen.lua `UpdateDisplay` into globals so we
--- never touch `Controls.StartButton` during key handling (`pcall` does not catch access violations).
local function _queryStartButton()
    local gv = ACCBE_PreGame_StartGateVisible
    local ck = ACCBE_PreGame_StartClickOk
    -- #region agent log
    do
        if CivBEAccess_DbgNdjsonWrite and (gv ~= nil or ck ~= nil) then
            CivBEAccess_DbgNdjsonWrite(
                "H1_FORGE_MIRROR",
                "PreGameAccess._queryStartButton",
                "mirror_read",
                string.format(
                    "gateVisible=%s clickOk=%s",
                    tostring(gv),
                    tostring(ck)))
        end
    end
    -- #endregion agent log
    if gv == nil and ck == nil then
        -- UpdateDisplay has not run yet or injector patch missing — treat as Start not wired.
        return false, false, nil
    end
    local visible = gv == true
    local disabled = visible and ck ~= true
    return visible, disabled, nil
end

local function _announceSection()
    local section = _acc_current_section()
    local vis, dis, qerr = _queryStartButton()
    if qerr then
        _kbTrace("ANNOUNCE StartButton query failed: " .. qerr)
    end
    _kbTrace(string.format(
        "ANNOUNCE section=%s startVisible=%s startDisabled=%s",
        tostring(SectionNames[section] or section),
        tostring(vis),
        tostring(dis)))
    local name    = SectionNames[section] or "Unknown"

    -- When all sections are assigned the Start button becomes visible.
    if vis == true then
        if dis then
            Speech.say(
                "All selections made. Cannot start: team configuration invalid. "
                    .. "Open Advanced Setup and assign at least one AI to a different team, then Enter to start.",
                false)
        else
            Speech.say("All selections made. Press Enter to start the game.", false)
        end
        return
    end

    if section == PLANET then
        g_planet_nav_warned = false
        if AccSelectPlanetRebuildNav then
            pcall(AccSelectPlanetRebuildNav)
        end
        Speech.say("Planet. Arrow keys to browse maps, Enter to confirm selection.", false)
        return
    end

    local items = _getItems(section)
    Speech.say(name .. ". " .. tostring(#items) .. " options. Up and Down to browse, Enter to select.", false)
    _speakFocus(section, items)
end

-- ── Navigation ────────────────────────────────────────────────────────────────

--- @return boolean true if this key press was consumed mod-side (do not chain to vanilla)
local function _moveFocus(delta)
    local section = _acc_current_section()
    if section == PLANET then
        local key = (delta < 0)
            and ((Keys and Keys.VK_UP) or VK_UP or 84)
            or ((Keys and Keys.VK_DOWN) or VK_DOWN or 86)
        if _planetTryKey(key) then return true end
        if not g_planet_nav_warned then
            _kbTrace("PLANET_NAV_WARN up/down arrow did not reach SelectPlanet (handled=false path). See prior PLANET_ROUTE lines.")
            _planetRoutingFailureSpeech()
            g_planet_nav_warned = true
        end
        return false
    end
    local items = _getItems(section)
    local n = #items
    if n == 0 then
        _kbTrace(string.format(
            "MOVE_BLOCKED section=%s delta=%s zero_items_refresh_list",
            tostring(section),
            tostring(delta)))
        return true
    end
    g_focus[section] = ((g_focus[section] - 1 + delta) % n) + 1
    local it = items[g_focus[section]]
    _kbTrace(string.format(
        "FOCUS_MOVE sec=%s idx=%s/%s label=%s",
        tostring(section),
        tostring(g_focus[section]),
        tostring(n),
        it and tostring(it.label) or "?"))
    _speakFocus(section, items)
    return true
end

--- Planet Enter is handled in InputHandler with raw wParam (vk 13 vs 102).
local function _selectFocus()
    local vis, dis, qerr = _queryStartButton()
    if qerr then
        _kbTrace("GAME_START StartButton query failed: " .. qerr)
        return
    end
    -- When all sections are done the Start button appears; Enter starts the game.
    if vis == true then
        if not dis then
            _kbTrace("GAME_START invoking OnStart")
            pcall(OnStart)
        else
            _kbTrace("GAME_START blocked StartButton disabled (team/settings invalid)")
            Speech.say("Cannot start: team configuration invalid.", true)
        end
        return
    end

    local section = _acc_current_section()

    local items = _getItems(section)
    local item  = items[g_focus[section]]
    if not item then
        _kbTrace(string.format(
            "SELECT_BLOCKED no_item sec=%s focusIdx=%s nItems=%s",
            tostring(section),
            tostring(g_focus[section]),
            tostring(#items)))
        return
    end

    _kbTrace(string.format(
        "SELECT_LOADOUT_APPLY sec=%s focusIdx=%s id=%s lbl=%s",
        tostring(section),
        tostring(g_focus[section]),
        tostring(item.id),
        tostring(item.label)))
    local pid = LoadoutUtils.GetPlayerID()

    if section == SPONSOR then
        PreGame.SetCivilization(pid, item.id)
        LuaEvents.SponsorSelected()
    elseif section == COLONISTS then
        PreGame.SetLoadoutColonist(pid, item.id)
        LuaEvents.ColonistsSelected()
    elseif section == SPACECRAFT then
        PreGame.SetLoadoutSpacecraft(pid, item.id)
        LuaEvents.SpacecraftSelected()
    elseif section == CARGO then
        PreGame.SetLoadoutCargo(pid, item.id)
        LuaEvents.CargoSelected()
    end

    Speech.say(item.label .. " selected.", true)
    -- Advance to next unassigned section; synchronous, updates m_CurrentSection.
    LuaEvents.NextLoadout()
    -- Reset focus to first item in new section
    local newSection = _safeSection()
    if newSection then
        g_focus[newSection] = 1
    end
    _announceSection()
end

-- ── InputHandler wrapper ──────────────────────────────────────────────────────

local _origInput = InputHandler
function InputHandler(uiMsg, wParam, lParam)
    if uiMsg == KeyEvents.KeyDown then
        local wpv = _vkNorm(wParam)
        local sec = _safeSection()

        if _arrowUpLike(wParam) then
            _kbTrace(string.format(
                "KEY_HANDLED arrow_up sec=%s upLike=1 tn=%s",
                tostring(sec),
                tostring(tonumber(wParam))))
            if sec == PLANET then
                if not _moveFocus(-1) then
                    _kbTrace(string.format(
                        "PLANET_FALLTHROUGH_ORIG arrow_up vk=%s",
                        tostring(tonumber(wParam))))
                    if _origInput then return _origInput(uiMsg, wParam, lParam) end
                    return false
                end
                return true
            end
            _moveFocus(-1)
            return true
        elseif _arrowDownLike(wParam) then
            _kbTrace(string.format(
                "KEY_HANDLED arrow_down sec=%s dnLike=1 tn=%s",
                tostring(sec),
                tostring(tonumber(wParam))))
            if sec == PLANET then
                if not _moveFocus(1) then
                    _kbTrace(string.format(
                        "PLANET_FALLTHROUGH_ORIG arrow_down vk=%s",
                        tostring(tonumber(wParam))))
                    if _origInput then return _origInput(uiMsg, wParam, lParam) end
                    return false
                end
                return true
            end
            _moveFocus(1)
            return true
        elseif _enterLike(wParam) then
            _kbTrace(string.format(
                "KEY_HANDLED enter sec=%s tn=%s",
                tostring(sec),
                tostring(tonumber(wParam))))
            if sec == PLANET then
                if _planetTryKey(wParam) then return true end
                if not g_planet_nav_warned then
                    _kbTrace("PLANET_CONFIRM_WARN Enter did not route map confirm; check PLANET_ROUTE for handled=false.")
                    _planetRoutingFailureSpeech()
                    g_planet_nav_warned = true
                end
                _kbTrace(string.format(
                    "PLANET_FALLTHROUGH_ORIG enter vk=%s",
                    tostring(tonumber(wParam))))
                if _origInput then return _origInput(uiMsg, wParam, lParam) end
                return false
            end
            _selectFocus()
            return true
        elseif type(OnAdvanced) == "function"
            and (wpv == 65 or (Keys and wParam == Keys.A)) then
            _kbTrace("KEY_HANDLED advanced_setup sec=" .. tostring(sec))
            pcall(OnAdvanced)
            return true
        elseif wpv == _VK_SPACE then
            _kbTrace(string.format(
                "KEY_HANDLED space skip_section sec=%s",
                tostring(sec)))
            local section = _acc_current_section()
            if section == PLANET then
                if _planetTryKey(_VK_SPACE) then
                    _announceSection()
                    return true
                end
                _kbTrace("PLANET_FALLTHROUGH_ORIG space vk=32")
                if _origInput then return _origInput(uiMsg, wParam, lParam) end
                return false
            end
            if _origInput then _origInput(uiMsg, wParam, lParam) end
            _announceSection()
            return true
        end
        _kbTrace(string.format(
            "KEY_PASSTHROUGH_TO_ORIG sec=%s uiMsg=%s tn=%s wType=%s wpv_norm_tn=%s",
            tostring(sec),
            tostring(uiMsg),
            tostring(tonumber(wParam)),
            type(wParam),
            tostring(tonumber(wpv))))
    end
    if _origInput then return _origInput(uiMsg, wParam, lParam) end
end
ContextPtr:SetInputHandler(InputHandler)

-- ── ShowHideHandler wrapper ───────────────────────────────────────────────────

local _origShowHide = ShowHideHandler
function ShowHideHandler(isHide, isInit)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, isHide, isInit)
        if not ok then
            print("ACCESSIBILITY: ERROR PreGame ShowHideHandler: " .. tostring(err))
        end
    end
    -- Mirror the original guard: ignore the init call; only act on real show/hide.
    if not isInit and not isHide then
        g_focus = { 1, 1, 1, 1, 1 }
        _announceSection()
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
