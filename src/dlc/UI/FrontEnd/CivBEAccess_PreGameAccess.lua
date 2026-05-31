-- CivBEAccess_PreGameAccess.lua
-- Keyboard navigation for the Setup Game loadout flow.
-- Injected into assets\UI\FrontEnd\PreGameScreen.lua after its InputHandler
-- is registered.  Uses HandlerStack (single input owner) + Speech ownership.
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

print("CIVBEACCESS_TRACE: [PreGame] LOAD v=20 planet-teardown-after-serial")
include("CivBEAccess_Speech")
include("CivBEAccess_DbgNdjson")
include("CivBEAccess_PlanetKeyBridge")
include("CivBEAccess_Keys")
pcall(include, "CivBEAccess_SetupFlowDiag")
pcall(include, "CivBEAccess_SpeechDiag")
include("CivBEAccess_HandlerStack")

local SPEECH_OWNER = "PreGameAccess"
local g_liveSection = nil

local function _sq(text)
    Speech.speakQueued(text, SPEECH_OWNER)
end

local function _si(text)
    Speech.speakInterrupt(text, SPEECH_OWNER)
end

local function _snav(text)
    if Speech.speakNavigation then
        Speech.speakNavigation(text, SPEECH_OWNER)
    else
        Speech.speakQueued(text, SPEECH_OWNER)
    end
end

-- Pre-register planet nav LuaEvents in the PreGame Lua context (see _registerPreGamePlanetEvents).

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
    return KeyIsUp(KeyNorm(wParam))
end

local function _arrowDownLike(wParam)
    return KeyIsDown(KeyNorm(wParam))
end

local function _safeSection()
    local ok, v = pcall(_acc_current_section)
    if ok and type(v) == "number" and v >= 1 and v <= 5 then return v end
    if not ok then
        print("CIVBEACCESS_TRACE: [PreGame] SECTION_QUERY_ERROR err=" .. tostring(v))
    else
        print("CIVBEACCESS_TRACE: [PreGame] SECTION_QUERY_INVALID v=" .. tostring(v) .. " type=" .. type(v))
    end
    return SPONSOR
end

local function _currentSection()
    if type(g_liveSection) == "number" and g_liveSection >= 1 and g_liveSection <= 5 then
        return g_liveSection
    end
    return _safeSection()
end

--- Readable diagnostics in Lua.log; proxy mirrors CIVBEACCESS_TRACE + ACCESSIBILITY lines to
--- CivBEAccess_debug\civbeaccess_keyboard_trace.log (truncates each DLL attach — per session).
local function _kbTrace(msg)
    print("CIVBEACCESS_TRACE: [PreGame] " .. tostring(msg))
end

--- SelectPlanet runs in a separate Lua VM; mirror confirm via LuaEvents (io unavailable).
local function _planetConfirmedFlag()
    if ACCBE_PlanetConfirmed == true then return true end
    if CivBEAccess_PlanetKeyBridge
        and CivBEAccess_PlanetKeyBridge.readPlanetConfirmed
        and CivBEAccess_PlanetKeyBridge.readPlanetConfirmed() then
        ACCBE_PlanetConfirmed = true
        return true
    end
    return false
end

local function _registerPreGamePlanetEvents()
    pcall(function()
        local _noop = function() end
        LuaEvents.AccPlanetNavUp.Add(_noop)
        LuaEvents.AccPlanetNavDown.Add(_noop)
        LuaEvents.AccPlanetNavConfirm.Add(_noop)
        LuaEvents.AccPlanetNavSpace.Add(_noop)
        LuaEvents.AccPlanetPrepareGameStart.Add(_noop)
        LuaEvents.AccPlanetTeardownAfterStart.Add(_noop)
        local _lastPlanetConfirmSerial = nil
        LuaEvents.AccPlanetConfirmed.Add(function(serial)
            if serial ~= nil then
                if serial == _lastPlanetConfirmSerial then return end
                _lastPlanetConfirmSerial = serial
            end
            if ACCBE_PlanetConfirmHandled == true then return end
            ACCBE_PlanetConfirmHandled = true
            ACCBE_PlanetConfirmed = true
            g_planet_nav_warned = false
            _kbTrace(string.format(
                "PLANET_CONFIRMED cross_vm LuaEvent serial=%s",
                tostring(serial)))
        end)
    end)
end
_registerPreGamePlanetEvents()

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
        _si("Planet map did not respond. Try arrow keys again after the map list refreshes.")
    else
        _si(
            "Planet routing unavailable. Install the speech proxy plus prep_game, or use the mouse.")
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

    -- Never call Refresh() here — it rebuilds SelectPlanet ForgeUI on the key stack
    -- (ScrollPanel::CalculateInternalSize / ButtonControl::GetText AV; pcall cannot catch).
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
        local bridged = _planetConfirmedFlag()
        _kbTrace(string.format(
            "PLANET_LUAEVENT_FIRED vk=%s handled=%s bridged=%s",
            tostring(keyNum),
            tostring(ACCBE_PlanetLastKeyHandled),
            tostring(bridged)))
        if ACCBE_PlanetLastKeyHandled == true or bridged then
            return true
        end
        -- Swallow Enter/Space routed via LuaEvents so vanilla PreGame fallthrough
        -- does not double-fire confirm or open exit dialogs on the same key stack.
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

local function _speakFocus(section, items, includeDetail)
    local item = items[g_focus[section]]
    if not item then return end

    local function _emitLabel(text)
        local ok, err = pcall(_snav, text)
        if not ok then
            print("ACCESSIBILITY: ERROR PreGame focus speech: " .. tostring(err))
        end
    end

    if section == SPONSOR or item.id == ID_EXPLICITLY_RANDOM or not includeDetail then
        _emitLabel(item.label)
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
    -- HavokScript has a tight heap; full pedia strings on every arrow key can OOM.
    if detail ~= "" then
        if #detail > 240 then
            detail = detail:sub(1, 240)
        end
        _emitLabel(item.label .. ". " .. detail)
    else
        _emitLabel(item.label)
    end
end

--- Single SetUpdate pump — multiple ContextPtr:SetUpdate calls overwrite each other and
--- silently drop deferred work (e.g. game start never ran while announce ran).
local _deferJobs = {}
local _deferPumpActive = false

local function _deferPumpTick(_dt)
    local i = 1
    while i <= #_deferJobs do
        local job = _deferJobs[i]
        job.left = job.left - 1
        if job.left <= 0 then
            table.remove(_deferJobs, i)
            local ok, err = pcall(job.fn)
            if not ok then
                print("ACCESSIBILITY: ERROR PreGame defer: " .. tostring(err))
            end
        else
            i = i + 1
        end
    end
    if #_deferJobs == 0 and _deferPumpActive and ContextPtr and ContextPtr.ClearUpdate then
        ContextPtr:ClearUpdate()
        _deferPumpActive = false
    end
end

local function _deferFrames(fn, frameCount)
    local frames = frameCount or 1
    if ContextPtr and ContextPtr.SetUpdate then
        _deferJobs[#_deferJobs + 1] = { fn = fn, left = frames }
        if not _deferPumpActive then
            _deferPumpActive = true
            ContextPtr:SetUpdate(_deferPumpTick)
        end
    else
        fn()
    end
end

--- Vanilla PreGameScreen.lua injected helpers call this (shared pump).
function ACCBE_PreGameDeferFrames(fn, frameCount)
    _deferFrames(fn, frameCount)
end

local function _scheduleGameStart()
    if ACCBE_GameStartScheduled then
        _kbTrace("GAME_START already scheduled")
        return
    end
    ACCBE_GameStartScheduled = true
    ACCBE_GameStartSerial = (ACCBE_GameStartSerial or 0) + 1
    local startSerial = ACCBE_GameStartSerial
    HandlerStack.blockNextFrame()
    _kbTrace(string.format(
        "GAME_START scheduled deferred serial only startSerial=%s",
        tostring(startSerial)))

    -- Swallow planet keys only — never pop HandlerStack here (ScrollPanel AV on pop).
    _deferFrames(function()
        pcall(function()
            if LuaEvents and LuaEvents.AccPlanetPrepareGameStart then
                LuaEvents.AccPlanetPrepareGameStart(startSerial)
            end
        end)
    end, 2)

    _deferFrames(function()
        _si("Loading game.")
    end, 6)

    _deferFrames(function()
        _kbTrace("GAME_START invoking SerialEventStartGame (deferred safe)")
        local ok, err = pcall(function()
            if type(PreGame) == "table" and PreGame.SetPersistSettings and type(bIsModding) == "boolean" then
                PreGame.SetPersistSettings(not bIsModding)
            end
            if type(bIsModding) == "boolean" and bIsModding
                and type(IsWBMap) == "function"
                and type(PreGame.GetMapScript) == "function" then
                if IsWBMap(PreGame.GetMapScript()) then
                    PreGame.SetRandomMapScript(false)
                    PreGame.SetLoadWBScenario(PreGame.GetLoadWBScenario())
                    PreGame.SetOverrideScenarioHandicap(true)
                else
                    PreGame.SetLoadWBScenario(false)
                end
            elseif type(PreGame) == "table" and PreGame.SetLoadWBScenario then
                PreGame.SetLoadWBScenario(false)
            end
            if Events and Events.SerialEventStartGame then
                Events.SerialEventStartGame()
            end
            if UIManager and UIManager.SetUICursor then
                UIManager:SetUICursor(1)
            end
        end)
        ACCBE_GameStartScheduled = false
        if not ok then
            _kbTrace("GAME_START error: " .. tostring(err))
            print("ACCESSIBILITY: ERROR PreGame game start: " .. tostring(err))
        end
    end, 18)

    -- After SerialEventStartGame begins UI teardown — silence only, no HandlerStack.pop.
    _deferFrames(function()
        Speech.silenceAll()
        _kbTrace("GAME_START post_serial silence ok")
    end, 22)

    -- Release SelectPlanet input swallow in every SelectPlanet Lua context (deduped by serial).
    _deferFrames(function()
        pcall(function()
            if LuaEvents and LuaEvents.AccPlanetTeardownAfterStart then
                LuaEvents.AccPlanetTeardownAfterStart(startSerial)
            end
        end)
        _kbTrace(string.format(
            "GAME_START post_serial teardown fired startSerial=%s",
            tostring(startSerial)))
    end, 24)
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

local function _diagEnabled()
    return SetupFlowDiag and SetupFlowDiag.isEnabled and SetupFlowDiag.isEnabled()
end

local function _diagSpeechCtx(section)
    if CivBEAccess_SpeechDiag and CivBEAccess_SpeechDiag.setContext then
        CivBEAccess_SpeechDiag.setContext("PreGame", "PreGameAccess", section)
    end
end

local _lastAnnouncedSection = nil

local function _announceSectionImpl()
    local section = _currentSection()
    if _diagEnabled() then
        pcall(SetupFlowDiag.frameBoundary, "PreGame", "announceSection")
        _diagSpeechCtx(section)
    end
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
        if section == PLANET and not _planetConfirmedFlag() then
            _lastAnnouncedSection = section
            return
        end
        -- SelectPlanet confirm speech already says "Press Enter to start the game."
        if section == PLANET and _planetConfirmedFlag() then
            _kbTrace("ANNOUNCE skip start_gate planet_confirm_spoke")
            _lastAnnouncedSection = section
            return
        end
        if dis then
            _sq(
                "All selections made. Cannot start: team configuration invalid. "
                    .. "Open Advanced Setup and assign at least one AI to a different team, then Enter to start.")
        else
            _sq("All selections made. Press Enter to start the game.")
        end
        _lastAnnouncedSection = section
        return
    end

    -- SelectSponsor / SelectPlanet popups own intro speech for these sections.
    if section == SPONSOR or section == PLANET then
        if section == PLANET then
            g_planet_nav_warned = false
            if AccSelectPlanetRebuildNav then
                pcall(AccSelectPlanetRebuildNav)
            end
        end
        _lastAnnouncedSection = section
        return
    end

    if section == _lastAnnouncedSection then
        _kbTrace("ANNOUNCE skip duplicate section=" .. tostring(section))
        return
    end

    local items = _getItems(section)
    -- One coherent in-process utterance on category entry: header + focused item.
    -- Splitting these (queued header + nav-path item) lets the proxy-monitor Tolk
    -- speak of the item interrupt the in-process queued header, so the header is
    -- never heard. Entry is not arrow-spam, so the OOM concern behind the nav path
    -- (_speakFocus/_snav) does not apply here.
    local header = name .. ". " .. tostring(#items) .. " options. Up and Down to browse, Enter to select."
    local item = items[g_focus[section]]
    if item then
        local detail = ""
        if item.id ~= ID_EXPLICITLY_RANDOM then
            if section == COLONISTS then
                detail = _loadoutDescription(GameInfo.Colonists, item.id)
            elseif section == SPACECRAFT then
                detail = _loadoutDescription(GameInfo.Spacecraft, item.id)
            elseif section == CARGO then
                detail = _loadoutDescription(GameInfo.Cargo, item.id)
            end
        end
        if detail ~= "" then
            if #detail > 240 then detail = detail:sub(1, 240) end
            _si(header .. " " .. item.label .. ". " .. detail)
        else
            _si(header .. " " .. item.label)
        end
    else
        _si(header)
    end
    _lastAnnouncedSection = section
    if _diagEnabled() then
        pcall(SetupFlowDiag.recordTransition, {
            screen = "PreGame",
            currentCategory = section,
            speechEmitted = name,
            speechChanged = true,
            inputOwner = (Input and Input.active_name and Input.active_name()) or "InputHandler_wrap",
            transitionCompleted = true,
        })
    end
end

local _announceSeq = 0

--- Coalesce duplicate SectionChanged bursts (vanilla RealizeSection can fire many times per frame).
local function _announceSection()
    _announceSeq = _announceSeq + 1
    local seq = _announceSeq
    _deferFrames(function()
        if seq ~= _announceSeq then
            return
        end
        _announceSectionImpl()
    end, 1)
end

pcall(function()
    LuaEvents.SectionChanged.Add(function(section)
        CIVBE_TRACE("SCREEN", "SectionChanged", tostring(section))
        if type(section) ~= "number" or section < 1 or section > 5 then return end
        g_liveSection = section
        g_focus[section] = 1
        if section == PLANET then
            g_planet_nav_warned = false
        end
        _announceSection()
    end)
end)

-- ── Navigation ────────────────────────────────────────────────────────────────

--- @return boolean true if this key press was consumed mod-side (do not chain to vanilla)
local function _moveFocus(delta)
    local section = _currentSection()
    if section == PLANET then
        local vis, dis = _queryStartButton()
        if vis == true and _planetConfirmedFlag() then
            _kbTrace("PLANET_NAV_BLOCKED post_confirm start_gate_visible")
            return true
        end
        local key = (delta < 0)
            and (VK_UP or 84)
            or (VK_DOWN or 86)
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
    _speakFocus(section, items, section == COLONISTS or section == SPACECRAFT or section == CARGO)
    return true
end

--- Planet Enter is handled in InputHandler with raw wParam (vk 13 vs 102).
local function _selectFocus()
    local sectionBefore = _safeSection()
    local focusBefore = g_focus[sectionBefore]
    if _diagEnabled() then
        pcall(SetupFlowDiag.recordEnter, {
            screen = "PreGame",
            consumed = true,
            category = sectionBefore,
            selectionIndex = focusBefore,
            selectionChanged = false,
            handlerChanged = false,
            speechAck = false,
        })
    end
    local vis, dis, qerr = _queryStartButton()
    if qerr then
        _kbTrace("GAME_START StartButton query failed: " .. qerr)
        return
    end
    -- When all sections are done the Start button appears; Enter starts the game.
    if vis == true then
        if not dis then
            if not _planetConfirmedFlag() then
                _si("Press Enter again to confirm the selected planet.")
                return
            end
            _kbTrace("GAME_START scheduling SerialEventStartGame")
            _scheduleGameStart()
        else
            _kbTrace("GAME_START blocked StartButton disabled (team/settings invalid)")
            _si("Cannot start: team configuration invalid.")
        end
        return
    end

    local section = _currentSection()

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

    _si(item.label .. " selected.")
    _deferFrames(function()
        LuaEvents.NextLoadout()
        local visAfter = _queryStartButton()
        if visAfter == true then
            _announceSection()
        end
        if _diagEnabled() then
            local sectionAfter = _currentSection()
            pcall(SetupFlowDiag.finishEnter, {
                category = sectionAfter,
                selectionIndex = g_focus[sectionAfter],
                recovered = (sectionAfter ~= sectionBefore),
            })
            pcall(SetupFlowDiag.recordTransition, {
                screen = "PreGame",
                previousCategory = sectionBefore,
                currentCategory = sectionAfter,
                selectionIndex = g_focus[sectionAfter],
                speechEmitted = item and item.label,
                speechChanged = true,
                transitionCompleted = true,
            })
        end
    end, 2)
end

-- ── HandlerStack input (single owner; no ContextPtr:SetInputHandler wrap) ───────

local _origInput = InputHandler

--- @return boolean true when this key was handled mod-side
local function _goBackOneSection()
    local sec = _currentSection()
    if sec <= SPONSOR then return false end
    if type(RealizeSection) ~= "function" then return false end
    _lastAnnouncedSection = nil
    HandlerStack.blockNextFrame()
    _deferFrames(function()
        pcall(RealizeSection, sec - 1)
        _announceSection()
    end, 2)
    return true
end

local function _accessKeyDown(wParam)
    local wpv = _vkNorm(wParam)
    local sec = _currentSection()

    if KeyIsEsc(wpv) or wpv == 27 then
        if sec > SPONSOR and _goBackOneSection() then
            _kbTrace("KEY_HANDLED escape back sec=" .. tostring(sec))
            return true
        end
        -- Never forward Escape to vanilla during setup — it opens the quit dialog.
        return true
    end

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
            local vis, dis, qerr = _queryStartButton()
            -- Vanilla shows Start after map pick; keyboard flow requires confirm first.
            if vis == true and _planetConfirmedFlag() then
                if not dis then
                    _selectFocus()
                else
                    _si("Cannot start: team configuration invalid.")
                end
                return true
            end
            ACCBE_PlanetLastKeyHandled = false
            if _planetTryKey(wParam) then
                if _planetConfirmedFlag() then
                    if not dis then
                        _selectFocus()
                    else
                        _si("Cannot start: team configuration invalid.")
                    end
                    return true
                end
                if ACCBE_PlanetLastKeyHandled == true then
                    return true
                end
                return true
            end
            if not g_planet_nav_warned then
                _kbTrace(string.format(
                    "PLANET_CONFIRM_WARN enter vis=%s confirmed=%s handled=%s",
                    tostring(vis),
                    tostring(_planetConfirmedFlag()),
                    tostring(ACCBE_PlanetLastKeyHandled)))
                if vis == true and not _planetConfirmedFlag() then
                    _si("Press Enter again to confirm the selected planet.")
                else
                    _planetRoutingFailureSpeech()
                end
                g_planet_nav_warned = true
            end
            _kbTrace(string.format(
                "PLANET_FALLTHROUGH_ORIG enter vk=%s",
                tostring(tonumber(wParam))))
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
        local section = _currentSection()
        if section == PLANET then
            if _planetTryKey(_VK_SPACE) then
                return true
            end
            _kbTrace("PLANET_FALLTHROUGH_ORIG space vk=32")
            return false
        end
        if _origInput then pcall(_origInput, KeyEvents.KeyDown, wParam, 0) end
        return true
    end
    _kbTrace(string.format(
        "KEY_PASSTHROUGH_TO_ORIG sec=%s tn=%s wType=%s wpv_norm_tn=%s",
        tostring(sec),
        tostring(tonumber(wParam)),
        type(wParam),
        tostring(tonumber(wpv))))
    return false
end

local _pregameHandler = {
    name             = SPEECH_OWNER,
    capturesAllInput = false,
    handleKey = function(self, nk, ctrl, shift, alt)
        if HandlerStack.isBlocked() then
            return false
        end
        local consumed = _accessKeyDown(nk)
        if consumed then return true end
        if _origInput then
            local ok, ret = pcall(_origInput, KeyEvents.KeyDown, nk, 0)
            if ok and ret == true then return true end
        end
        return false
    end,
}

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
        g_liveSection = nil
        _lastAnnouncedSection = nil
        ACCBE_PlanetConfirmed = false
        ACCBE_PlanetConfirmHandled = false
        if CivBEAccess_PlanetKeyBridge and CivBEAccess_PlanetKeyBridge.setPlanetConfirmed then
            pcall(CivBEAccess_PlanetKeyBridge.setPlanetConfirmed, false)
        end
        Speech.silenceAll()
        Speech.setActiveScreen(SPEECH_OWNER)
        HandlerStack.install()
        if HandlerStack.active_name() ~= SPEECH_OWNER then
            HandlerStack.push(_pregameHandler)
        end
        if type(_acc_current_section) == "function" then
            local okSec, secVal = pcall(_acc_current_section)
            if okSec and type(secVal) == "number" then
                g_liveSection = secVal
            end
        end
        if _diagEnabled() then
            if CivBEAccess_SpeechDiag and CivBEAccess_SpeechDiag.install then
                pcall(CivBEAccess_SpeechDiag.install)
            end
            pcall(SetupFlowDiag.stageReached, "PreGame")
            pcall(SetupFlowDiag.snapshotHandlerStack, "PreGame_show")
        end
        _announceSection()
    elseif not isInit and isHide then
        Speech.clearActiveScreen(SPEECH_OWNER)
        Speech.silenceAll()
        HandlerStack.pop(SPEECH_OWNER)
        if _diagEnabled() then
            pcall(SetupFlowDiag.snapshotHandlerStack, "PreGame_hide")
        end
        -- Restore the original ShowHideHandler to prevent stale references persisting into next context
        if _origShowHide then
            pcall(function() ContextPtr:SetShowHideHandler(_origShowHide) end)
        end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
