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

print("CIVBEACCESS_TRACE: [PreGame] LOAD v=34 minimal-hide-uninstall-while-alive")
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
    Speech.announce("overlay_event", { overlayId = "pre_game_access", eventId = "speech_line", payload = { text = text } }, { queued = true, screenId = SPEECH_OWNER })
end

local function _si(text)
    Speech.announce("overlay_event", { overlayId = "pre_game_access", eventId = "speech_line", payload = { text = text } }, { screenId = SPEECH_OWNER })
end

local function _snav(text)
    Speech.announce("overlay_event", { overlayId = "pre_game_access", eventId = "speech_line", payload = { text = text } }, { navigation = true, screenId = SPEECH_OWNER })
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

--- Drop planet "locked in confirmed" so the user can change loadout sections or re-pick a map.
local function _clearPlanetConfirmed(reason)
    if not _planetConfirmedFlag()
        and ACCBE_PlanetConfirmHandled ~= true
        and not ACCBE_PlanetLastKeyHandled then
        return
    end
    ACCBE_PlanetConfirmed = false
    ACCBE_PlanetConfirmHandled = false
    ACCBE_PlanetLastKeyHandled = false
    ACCBE_PlanetReleaseEnter = false
    g_planet_nav_warned = false
    if CivBEAccess_PlanetKeyBridge and CivBEAccess_PlanetKeyBridge.clearSessionState then
        pcall(CivBEAccess_PlanetKeyBridge.clearSessionState)
    elseif CivBEAccess_PlanetKeyBridge and CivBEAccess_PlanetKeyBridge.setPlanetConfirmed then
        pcall(CivBEAccess_PlanetKeyBridge.setPlanetConfirmed, false)
    end
    pcall(function()
        if LuaEvents and LuaEvents.AccPlanetResetConfirm then
            LuaEvents.AccPlanetResetConfirm()
        end
    end)
    _kbTrace("PLANET_CONFIRM_CLEARED reason=" .. tostring(reason))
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
        LuaEvents.AccPlanetResetConfirm.Add(_noop)
        local _lastPlanetConfirmSerial = nil
        LuaEvents.AccPlanetConfirmed.Add(function(serial)
            if serial ~= nil then
                if serial == _lastPlanetConfirmSerial then return end
                _lastPlanetConfirmSerial = serial
            end
            if ACCBE_PlanetConfirmHandled == true then return end
            ACCBE_PlanetConfirmHandled = true
            ACCBE_PlanetConfirmed = true
            ACCBE_PlanetReleaseEnter = true
            g_planet_nav_warned = false
            _kbTrace(string.format(
                "PLANET_CONFIRMED cross_vm LuaEvent serial=%s release_enter=1",
                tostring(serial)))
        end)
    end)
end
_registerPreGamePlanetEvents()

local function _enterLike(wParam)
    local n = tonumber(wParam)
    if n == nil then return false end
    return KeyIsEnter(n)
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
        elseif KeyIsEnter(nkPlanet) then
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
        SELECT Civilizations.ID,
               Civilizations.Type,
               Civilizations.Personality,
               Civilizations.ShortDescription,
               Leaders.Description AS LeaderDescription
        FROM   Civilizations, Leaders, Civilization_Leaders
        WHERE  Civilizations.Type = Civilization_Leaders.CivilizationType
          AND  Leaders.Type       = Civilization_Leaders.LeaderheadType
          AND  Civilizations.Playable = 1
    ]]
    local rows = {}
    for row in DB.Query(sql) do
        table.insert(rows, {
            label       = Locale.Lookup(row.ShortDescription),
            leader      = Locale.Lookup(row.LeaderDescription),
            sort        = Locale.Lookup(row.LeaderDescription),
            id          = row.ID,
            personality = row.Personality,
            civType     = row.Type,
        })
    end
    table.sort(rows, function(a, b) return Locale.Compare(a.sort, b.sort) == -1 end)
    for _, r in ipairs(rows) do
        table.insert(items, {
            label       = r.label,
            id          = r.id,
            leader      = r.leader,
            personality = r.personality,
            civType     = r.civType,
        })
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

local g_pregameTraitsQueryStmt = nil

--- Sponsor trait/bonus text (PreGame VM; cannot rely on SelectSponsor's _acc_traits_query).
local function _getPregameTraitsQuery()
    if g_pregameTraitsQueryStmt ~= nil then return g_pregameTraitsQueryStmt end
    if not DB or not DB.CreateQuery then return nil end
    local ok, q = pcall(DB.CreateQuery, [[SELECT Description, Help FROM PersonalityTraits inner join
 Personalities ON PersonalityTraits.Type = Personalities.UniquePersonalityTrait
 WHERE Personalities.Type = ? LIMIT 1]])
    if ok and q then g_pregameTraitsQueryStmt = q end
    return g_pregameTraitsQueryStmt
end

local function _sponsorTraitText(item)
    if not item or not item.personality or item.personality == "" then
        _kbTrace("SPONSOR_TRAIT_SKIP no_personality id=" .. tostring(item and item.id))
        return ""
    end
    local q = (_acc_traits_query and _acc_traits_query()) or _getPregameTraitsQuery()
    if not q then
        _kbTrace("SPONSOR_TRAIT_SKIP traits_query_unavailable id=" .. tostring(item.id))
        return ""
    end
    local okT, traitTextOrErr = pcall(function()
        local traitHelp = nil
        for row in q(item.personality) do
            traitHelp = row.Help
        end
        if traitHelp ~= nil then return Locale.Lookup(traitHelp) end
        return ""
    end)
    if okT and traitTextOrErr ~= nil and traitTextOrErr ~= "" then
        return traitTextOrErr
    end
    _kbTrace(string.format(
        "SPONSOR_TRAIT_EMPTY id=%s personality=%s ok=%s err=%s",
        tostring(item.id),
        tostring(item.personality),
        tostring(okT),
        tostring(traitTextOrErr)))
    return ""
end

--- Full sponsor utterance (leader + civ + trait help); mirrors SelectSponsorAccess._speakFocus.
local function _sponsorSpeechForItem(item)
    if not item then return "" end
    if item.id == ID_EXPLICITLY_RANDOM then
        return "Random civilization."
    end
    local parts = {}
    if item.leader and item.leader ~= "" then
        parts[#parts + 1] = item.leader
    end
    if item.label and item.label ~= "" then
        parts[#parts + 1] = item.label
    end
    local traits = _sponsorTraitText(item)
    if traits ~= "" then
        parts[#parts + 1] = traits
    end
    if item.civType then
        pcall(function()
            for row in GameInfo.Civilization_Start_In_Water() do
                if row.CivilizationType == item.civType then
                    local extra = Locale.Lookup("TXT_KEY_SPONSOR_MENU_WATER_START") or ""
                    if extra ~= "" then
                        parts[#parts + 1] = extra
                    end
                    break
                end
            end
        end)
    end
    local text = table.concat(parts, ". ")
    if text == "" then
        text = item.label or "Unknown."
    end
    if #text > 480 then
        text = text:sub(1, 480)
    end
    return text
end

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

    if item.id == ID_EXPLICITLY_RANDOM or not includeDetail then
        _emitLabel(item.label)
        return
    end

    if section == SPONSOR then
        _emitLabel(_sponsorSpeechForItem(item))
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

--- Called at the top of vanilla OnStart (mouse Start) and before keyboard start.
--- Ensures PreGame hide uses the minimal teardown path (no SetInputHandler on hide).
function ACCBE_PreGameMarkSyncStart()
    if ACCBE_PreGameSyncStart == true then return end
    ACCBE_PreGameSyncStart = true
    ACCBE_GameStartSerial = (ACCBE_GameStartSerial or 0) + 1
    local startSerial = ACCBE_GameStartSerial
    HandlerStack.blockNextFrame()
    pcall(function()
        if LuaEvents and LuaEvents.AccPlanetPrepareGameStart then
            LuaEvents.AccPlanetPrepareGameStart(startSerial)
        end
    end)
    _kbTrace(string.format(
        "GAME_START mark_sync serial=%s (vanilla OnStart or keyboard)",
        tostring(startSerial)))
end

-- Drop every cross-VM LuaEvents listener our setup screens registered, BEFORE
-- the InGame transition tears down the FrontEnd lua_States.
--
-- ROOT CAUSE (confirmed via crash dump 2026-06-02 + re-analysis): during the
-- FrontEnd→InGame transition the engine destroys a ScrollPanel whose child
-- button destructors luaL_unref against an already-freed FrontEnd lua_State →
-- EXCEPTION_ACCESS_VIOLATION. Our AccPlanet* cross-VM events register listener
-- closures owned by the PreGameScreen / SelectPlanet sibling VMs into the
-- SHARED engine event registry; those cross-state links perturb the engine's
-- teardown ordering (states freed before their controls finish destructing).
-- Vanilla code removes its LuaEvents listeners on teardown (LoadScreen.lua,
-- TechMiniMap.lua) — we never did. RemoveAll() while the states are still alive
-- unrefs every closure cleanly, so no dangling cross-state ref remains when the
-- engine tears the contexts down.
local _ACCBE_CROSSVM_EVENTS = {
    "AccPlanetNavUp", "AccPlanetNavDown", "AccPlanetNavConfirm", "AccPlanetNavSpace",
    "AccPlanetPrepareGameStart", "AccPlanetTeardownAfterStart",
    "AccPlanetResetConfirm", "AccPlanetConfirmed",
}
local function _dropCrossVMRefs(reason)
    if not LuaEvents then return end
    for _, name in ipairs(_ACCBE_CROSSVM_EVENTS) do
        local ev = LuaEvents[name]
        if ev and ev.RemoveAll then
            pcall(function() ev.RemoveAll() end)
        end
    end
    _kbTrace("CROSSVM_REFS_DROPPED reason=" .. tostring(reason))
end

local function _scheduleGameStart()
    if ACCBE_GameStartScheduled then
        _kbTrace("GAME_START already scheduled")
        return
    end
    ACCBE_GameStartScheduled = true
    ACCBE_PreGameMarkSyncStart()
    -- ISOLATION (2026-06-03): mimic vanilla's mouse Start path exactly. Vanilla calls
    -- OnStart() from the Start button click and does NO mod teardown around it. We had
    -- been calling _dropCrossVMRefs() here and HandlerStack.uninstall()/silence on the
    -- subsequent hide — extra native + Lua-ref churn during the FrontEnd→InGame teardown,
    -- which is exactly where the confirmed use-after-free fires (ScrollPanel button
    -- destructors luaL_unref against a freed setup-screen lua_State, ref 383). Set a flag
    -- so our ShowHideHandler hide becomes a pure pass-through to vanilla; do not drop
    -- cross-VM refs here. If the crash persists with this clean path, the fault is the
    -- setup screens' own teardown (base game), not our interference.
    ACCBE_VanillaStartInProgress = true
    local startSerial = ACCBE_GameStartSerial
    _kbTrace(string.format(
        "GAME_START sync_immediate serial=%s onStart_ty=%s",
        tostring(startSerial),
        tostring(type(OnStart))))

    -- Swallow only — do NOT fire AccPlanetTeardownAfterStart before OnStart.
    -- That ran HandlerStack.uninstall in three SelectPlanet sibling VMs (SetInputHandler
    -- during transition), which matches the ScrollPanel luaL_unref crash after HIDE_DONE.
    _si("Loading game.")

    local ok, err
    if type(OnStart) == "function" then
        _kbTrace("GAME_START sync vanilla OnStart()")
        ok, err = pcall(OnStart)
    else
        _kbTrace("GAME_START OnStart global missing -> fallback to inline start")
        ok, err = pcall(function()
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
    end
    _kbTrace(string.format("GAME_START start_returned ok=%s", tostring(ok)))
    ACCBE_GameStartScheduled = false
    if not ok then
        ACCBE_PreGameSyncStart = false
        _kbTrace("GAME_START error: " .. tostring(err))
        print("ACCESSIBILITY: ERROR PreGame game start: " .. tostring(err))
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

    -- Start button visible: only gate speech on the planet step itself.
    -- If the user Escape-backs to Cargo/Sponsor, announce that section normally —
    -- not "All selections made" (start stays visible in the engine).
    if vis == true and section == PLANET then
        if not _planetConfirmedFlag() then
            _lastAnnouncedSection = section
            return
        end
        -- SelectPlanet confirm speech already says "Press Enter to start the game."
        _kbTrace("ANNOUNCE skip start_gate planet_confirm_spoke")
        _lastAnnouncedSection = section
        return
    end

    if section == PLANET then
        g_planet_nav_warned = false
        if AccSelectPlanetRebuildNav then
            pcall(AccSelectPlanetRebuildNav)
        end
        _lastAnnouncedSection = section
        return
    end

    if section == SPONSOR then
        local items = _getItems(SPONSOR)
        local item = items[g_focus[SPONSOR]]
        local header = "Sponsor. " .. tostring(#items) .. " options. Up and Down to browse, Enter to select."
        if item then
            local speech = _sponsorSpeechForItem(item)
            _si(header .. " " .. speech)
        else
            _si(header)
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
        local prev = g_liveSection
        if prev == PLANET and section ~= PLANET then
            _clearPlanetConfirmed("left_planet_section")
        end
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
        if _planetConfirmedFlag() then
            _clearPlanetConfirmed("planet_arrow_repick")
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
    _speakFocus(section, items,
        section == SPONSOR or section == COLONISTS or section == SPACECRAFT or section == CARGO)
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
    local section = _currentSection()

    -- Start is only triggered from the planet section; other sections still apply loadout.
    if vis == true and section == PLANET then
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
    if sec == PLANET then
        _clearPlanetConfirmed("escape_back_from_planet")
    end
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
            ACCBE_PlanetLastKeyHandled = false
            -- Route Enter to the planet list first (folders, select, confirm). Only
            -- start the game when the planet UI did not consume the key AND we are
            -- already confirmed with Start visible (keyboard double-enter flow).
            if _planetTryKey(wParam) then
                if ACCBE_PlanetReleaseEnter == true and _planetConfirmedFlag() and vis == true then
                    ACCBE_PlanetReleaseEnter = false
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
            -- Start only via ACCBE_PlanetReleaseEnter above; never _selectFocus here —
            -- planet section has nItems=0 in PreGame and would log SELECT_BLOCKED.
            if vis == true and _planetConfirmedFlag() and ACCBE_PlanetReleaseEnter then
                ACCBE_PlanetReleaseEnter = false
                if not dis then
                    _selectFocus()
                else
                    _si("Cannot start: team configuration invalid.")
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
local _pgShown = false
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
        ACCBE_GameStartScheduled = false
        ACCBE_PreGameSyncStart = false
        ACCBE_VanillaStartInProgress = false
        if CivBEAccess_PlanetKeyBridge and CivBEAccess_PlanetKeyBridge.clearSessionState then
            pcall(CivBEAccess_PlanetKeyBridge.clearSessionState)
        elseif CivBEAccess_PlanetKeyBridge and CivBEAccess_PlanetKeyBridge.setPlanetConfirmed then
            pcall(CivBEAccess_PlanetKeyBridge.setPlanetConfirmed, false)
        end
        Speech.silenceAll()
        Speech.setActiveScreen(SPEECH_OWNER)
        _pgShown = true
        -- Defer the SetInputHandler registration a few frames so the FrontEnd
        -- control tree has finished building first. Installing synchronously here
        -- (while the setup screen is still constructing) corrupts the process-wide
        -- UIManager input-preprocessor list, which the engine later walks during
        -- InGame UI construction -> AddInputPreProcessor access-violation crash.
        -- Matches the deferred-install pattern already used by SinglePlayer/MainMenu.
        _deferFrames(function()
            if not _pgShown then return end
            HandlerStack.install("FrontEnd.PreGameScreen")
            if HandlerStack.active_name() ~= SPEECH_OWNER then
                HandlerStack.push(_pregameHandler)
            end
        end, 3)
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
        _kbTrace(string.format(
            "HIDE_BEGIN pgShown=%s deferPumpActive=%s jobsRemaining=%s gameStartScheduled=%s",
            tostring(_pgShown),
            tostring(_deferPumpActive),
            tostring(#_deferJobs),
            tostring(ACCBE_GameStartScheduled)))
        _pgShown = false
        -- ISOLATION (2026-06-03): when we triggered the game start ourselves, mimic the
        -- vanilla mouse-Start teardown exactly — run ONLY the original ShowHideHandler and
        -- return. No HandlerStack.pop/uninstall (= a second ContextPtr:SetInputHandler),
        -- no _dropCrossVMRefs, no silence. Those all mutate native input lists / release
        -- Lua refs during the same FrontEnd→InGame teardown where the use-after-free fires.
        -- If the crash persists despite this clean path, the fault is the setup screens'
        -- own teardown (base game), not our hide work. The engine frees this context's VM
        -- and handlers as part of normal teardown, exactly as it does for vanilla.
        if ACCBE_VanillaStartInProgress == true then
            _deferJobs = {}
            if _deferPumpActive and ContextPtr and ContextPtr.ClearUpdate then
                pcall(function() ContextPtr:ClearUpdate() end)
            end
            _deferPumpActive = false
            _kbTrace("HIDE_DONE vanilla_passthrough (no pop/uninstall/droprefs/silence)")
            return
        end
        -- Drop our deferred-frame pump BEFORE the engine tears this context down.
        -- Crash dumps show native teardown faulting in luaL_unref on the freed
        -- PreGameScreen lua_State immediately after this hide returns. Leaving a live
        -- ContextPtr:SetUpdate(_deferPumpTick) callback plus queued job closures bound
        -- to PreGameScreen means our Lua references are still attached to the context
        -- while its state is being freed. Detach everything of ours up front so the
        -- engine destroys a clean context. (The remaining queued jobs were only a
        -- cosmetic "silence" and a SelectPlanet teardown LuaEvent that is moot once the
        -- game is already starting.)
        _deferJobs = {}
        if _deferPumpActive and ContextPtr and ContextPtr.ClearUpdate then
            pcall(function() ContextPtr:ClearUpdate() end)
        end
        _deferPumpActive = false
        -- Belt-and-suspenders: drop cross-VM LuaEvents listeners on hide too,
        -- in case we reach teardown via a path other than _scheduleGameStart.
        _dropCrossVMRefs("hide")
        _kbTrace("HIDE_CLEARED_PUMP setupdate+jobs dropped before native teardown")
        Speech.clearActiveScreen(SPEECH_OWNER)
        Speech.silenceAll()
        if ACCBE_PreGameSyncStart == true then
            ACCBE_PreGameSyncStart = false
            HandlerStack.removeByName(SPEECH_OWNER)
            -- Context is still alive during hide: uninstall removes our _dispatch
            -- before the VM is freed (HandlerStack doc). Skip SetShowHideHandler restore
            -- only — that second native touch correlated with ScrollPanel teardown AVs.
            HandlerStack.uninstall(_origInput)
            _kbTrace("HIDE_DONE game_start_minimal (uninstall ok, no setshowhide restore)")
            return
        end
        _kbTrace("HIDE_BEFORE_POP (next op = HandlerStack.pop -> ContextPtr:SetInputHandler)")
        HandlerStack.pop(SPEECH_OWNER)
        _kbTrace("HIDE_AFTER_POP ok")
        -- Restore vanilla SetInputHandler and release install scope so a second
        -- new-game in the same process can reinstall cleanly. Pop alone leaves
        -- _dispatch registered on this VM until destruction (second setup -> crash).
        HandlerStack.uninstall(_origInput)
        _kbTrace("HIDE_UNINSTALL ok")
        if _diagEnabled() then
            pcall(SetupFlowDiag.snapshotHandlerStack, "PreGame_hide")
        end
        -- Restore the original ShowHideHandler to prevent stale references persisting into next context
        _kbTrace("HIDE_BEFORE_SETSHOWHIDE_RESTORE (next op = ContextPtr:SetShowHideHandler)")
        if _origShowHide then
            pcall(function() ContextPtr:SetShowHideHandler(_origShowHide) end)
        end
        _kbTrace("HIDE_DONE (both pop + setshowhide restore returned; any crash after this is native teardown)")
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
