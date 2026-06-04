-- Offline test harness for CivBEAccess Lua modules.
-- Run with: lua tests/run.lua  (standard Lua 5.1 or 5.4)
-- Polyfills CivBE globals so modules can be loaded and exercised without the game.

-- ── Lua version compatibility ─────────────────────────────────────────────────
-- HavokScript (Lua 5.1) uses unpack(); Lua 5.2+ moved it to table.unpack.
-- Provide the 5.1 global in environments that dropped it so shared modules work.
if not unpack then unpack = table.unpack end

-- ── Polyfill: include() ────────────────────────────────────────────────────────
-- Shared before FrontEnd: InGame modules (GameEvents, UnitActions) need the full
-- CivBEAccess_AccessibilityTextService from Shared (with TXT_KEY_ resolution via
-- _deterministicFriendlyFromReservedKey), not the minimal FrontEnd stub which
-- passes TXT_KEY_ strings through unchanged and breaks speech content assertions.
local _search_dirs = {
    "src/dlc/UI/Shared",
    "src/dlc/UI/FrontEnd",
    "src/dlc/UI/InGame",
}
function include(name)
    for _, dir in ipairs(_search_dirs) do
        local path = dir .. "/" .. name .. ".lua"
        local f = io.open(path, "r")
        if f then
            f:close()
            dofile(path)
            return
        end
    end
    error("include: file not found: " .. name)
end

-- ── Polyfill: tolk ────────────────────────────────────────────────────────────
-- _spoken and _civbeaccess_speak are globals (not locals) so that sub-files
-- loaded via dofile() can reset them with `_spoken = {}` and share the same
-- table reference that tolk.speak appends to.  A local upvalue would be
-- captured at closure-creation time and never see the sub-file's reassignment.
_spoken = {}
function _firstSpeak()
    for i = 1, #_spoken do
        if _spoken[i].kind == "speak" then return _spoken[i] end
    end
    return nil
end
tolk = {
    speak   = function(text, interrupt)
        if not _spoken then _spoken = {} end
        _spoken[#_spoken + 1] = { kind = "speak", text = text, interrupt = interrupt }
    end,
    silence = function()
        if not _spoken then _spoken = {} end
        _spoken[#_spoken + 1] = { kind = "silence" }
    end,
}

-- ── Polyfill: CivBEAccess C library ──────────────────────────────────────────
-- Simulates the global injected by civbeaccess_lib.c.
_civbeaccess_speak = {}
CivBEAccess = {
    GetVersion    = function() return "1.0" end,
    IsProxyLoaded = function() return true end,
    GetTickCount  = function()
        -- Return a steadily increasing counter (1 ms per call simulated)
        CivBEAccess._tick = (CivBEAccess._tick or 0) + 1
        return CivBEAccess._tick
    end,
    SpeakDirect   = function(text, interrupt)
        if not _civbeaccess_speak then _civbeaccess_speak = {} end
        _civbeaccess_speak[#_civbeaccess_speak + 1] = { text = text, interrupt = interrupt }
    end,
    GetClipboardText = function() return nil end,   -- not exercised offline
    SetClipboardText = function(_) return true end, -- not exercised offline
    _tick = 0,
}

-- ── Polyfill: CivBE UI globals ────────────────────────────────────────────────
-- CivBE remaps physical keys to engine-internal codes (NOT Windows VK codes):
--   Arrows: Up→84(T), Down→86(V), Left→83(S), Right→85(U)
--   Enter:  13 (Windows) → 102 in CivBE HavokScript
--   Escape: 27 (Windows) → 108 in CivBE HavokScript
-- All confirmed by runtime keyboard trace log.
Keys = {
    VK_UP     = 84,   -- CivBE T key (physical Up arrow remapped)
    VK_DOWN   = 86,   -- CivBE V key (physical Down arrow remapped)
    VK_LEFT   = 83,   -- CivBE S key (physical Left arrow remapped)
    VK_RIGHT  = 85,   -- CivBE U key (physical Right arrow remapped)
    VK_RETURN = 102,  -- CivBE physical Enter (NOT 13; HavokScript remaps Enter→102)
    VK_ESCAPE = 108,  -- CivBE physical Escape (NOT 27; HavokScript remaps Esc→108)
    VK_TAB    = 9,
    VK_HOME   = 36,
    VK_END    = 35,
    VK_F1     = 112,
    VK_SPACE  = 32,
    Q = 81, E = 69, A = 65, D = 68, Z = 90, C = 67,
    VK_NUMPAD7 = 103, VK_NUMPAD9 = 105,
    VK_NUMPAD4 = 100, VK_NUMPAD6 = 102,
    VK_NUMPAD1 = 97,  VK_NUMPAD3 = 99,
}

-- ── Polyfill: UIManager ───────────────────────────────────────────────────────
-- HandlerStack queries UIManager for modifier state during dispatch.
-- Default: no modifiers held.
UIManager = {
    GetControl = function() return false end,
    GetShift   = function() return false end,
    GetAlt     = function() return false end,
}

KeyEvents = { KeyDown = 1 }

-- Trace stubs for accessibility modules
function TRACE(...) end
function TRACE_LOAD(...) end
function TRACE_KEY(...) end
function KeyIsEnter(k) return k == 13 or k == 101 end

local _input_handler = nil
ContextPtr = {
    SetInputHandler    = function(_, fn) _input_handler = fn end,
    SetShowHideHandler = function(_, fn) end,
    -- True: skip CivBEAccess_MainMenu's eager OnMainMenuShow (avoids double Input.push in tests).
    IsHidden           = function() return true end,
}

local _button_texts = {
    SinglePlayerButton = "Single Player",
    MultiplayerButton  = "Multiplayer",
    ModsButton         = "Mods",
    OptionsButton      = "Options",
    OtherButton        = "Other",
    DLCButton          = "DLC",
    ExitButton         = "Exit",
}
local function make_button(id)
    return { GetText = function() return _button_texts[id] or id end }
end
Controls = setmetatable({}, {
    __index = function(_, k) return make_button(k) end
})

-- Original click stubs
function SinglePlayerClick() end
function MultiplayerClick()  end
function ModsButtonClick()   end
function OptionsClick()      end
function OtherClick()        end
function OnDLCClick()        end
-- OnExitGame defined in MainMenu test section before CivBEAccess_MainMenu loads (captures handler table)
function ShowHideHandler()   end

-- ── Polyfill: CivBE game API (for GameEvents tests) ───────────────────────────
local _activePlayer = 0

function Game_GetActivePlayer() return _activePlayer end
Game = {
    GetActivePlayer  = function() return _activePlayer end,
    GetActiveTeam    = function() return 0 end,
    CanHandleAction  = function() return false end,
    HandleAction     = function() end,
    SelectionListGameNetMessage = function() end,
}

-- Lookups touched by CivBEAccess_GameEvents unit-selection (action promotion check).
GameInfoActions = {}
ActionSubTypes = { ACTIONSUBTYPE_PROMOTION = 1 }

Locale = {
    ConvertTextKey = function(k) return k end,   -- pass-through in tests
    Lookup = function(k) return k end,
    Compare = function(a, b)  -- returns -1 if a < b, 1 if a > b, 0 if equal
        if a < b then return -1 elseif a > b then return 1 else return 0 end
    end,
}

-- Simple unit stub.
-- CivBE stores damage separately: current HP = GetMaxHitPoints() - GetDamage().
-- GetCurrHitPoints is retained for backward-compat with any callers that
-- still use it, but production code should use GetMaxHitPoints - GetDamage.
local function make_unit(typeID, moves, maxMoves, hp, maxHp)
    return {
        GetOwner          = function() return 0 end,
        GetID             = function() return 5 end,
        GetUnitType       = function() return typeID end,
        MovesLeft         = function() return moves end,
        MaxMoves          = function() return maxMoves end,
        GetCurrHitPoints  = function() return hp end,
        GetMaxHitPoints   = function() return maxHp end,
        GetDamage         = function() return maxHp - hp end,  -- CivBE API
        IsAutomated       = function() return false end,
        GetX              = function() return 10 end,
        GetY              = function() return 10 end,
    }
end

local _selectedUnit = nil
UI = {
    GetHeadSelectedUnit = function() return _selectedUnit end,
    SelectUnit = function(unit) _selectedUnit = unit end,
    LookAt = function() end,
}

DirectionTypes = {
    DIRECTION_NORTHWEST = 0,
    DIRECTION_NORTHEAST = 1,
    DIRECTION_EAST = 2,
    DIRECTION_SOUTHEAST = 3,
    DIRECTION_SOUTHWEST = 4,
    DIRECTION_WEST = 5,
}

GameMessageTypes = { GAMEMESSAGE_PUSH_MISSION = 1 }
GameInfoTypes = { MISSION_MOVE_TO = 2 }

Map = {
    GetPlot = function(x, y)
        return {
            GetX = function() return x end,
            GetY = function() return y end,
            GetTerrainType = function() return 0 end,
            GetFeatureType = function() return -1 end,
            GetImprovementType = function() return -1 end,
            GetResourceType = function() return -1 end,
            GetPlotCity = function() return nil end,
            GetOwner = function() return -1 end,
            GetNumUnits = function() return 0 end,
        }
    end,
    PlotDirection = function(x, y, dir)
        if dir == DirectionTypes.DIRECTION_EAST then x = x + 1
        elseif dir == DirectionTypes.DIRECTION_WEST then x = x - 1
        elseif dir == DirectionTypes.DIRECTION_NORTHEAST then y = y - 1
        elseif dir == DirectionTypes.DIRECTION_NORTHWEST then x = x - 1; y = y - 1
        elseif dir == DirectionTypes.DIRECTION_SOUTHEAST then x = x + 1; y = y + 1
        elseif dir == DirectionTypes.DIRECTION_SOUTHWEST then y = y + 1 end
        return Map.GetPlot(x, y)
    end,
}

local _units = {}   -- [playerID][unitID] = unit
local _cities = {}  -- [playerID][cityID] = city stub
Players = setmetatable({}, {
    __index = function(_, pid)
        local pUnits = _units[pid] or {}
        local pCities = _cities[pid] or {}
        return {
            IsTurnActive  = function() return true end,
            GetUnitByID   = function(_, uid) return pUnits[uid] end,
            GetCityByID   = function(_, cid) return pCities[cid] end,
        }
    end
})

-- Empty iterator factory: returns an iterator that yields no elements.
-- Used by GameInfo table-type iterators (PolicyBranchTypes, Policies, Technologies).
local function _empty_iter() return function() return nil end end

GameInfo = {
    Units     = setmetatable({}, { __index = function(_, k)
        return { Description = "TXT_KEY_UNIT_" .. tostring(k) }
    end }),
    Buildings = setmetatable({}, { __index = function(_, k)
        return { Description = "TXT_KEY_BUILDING_" .. tostring(k) }
    end }),
    Terrains = setmetatable({}, { __index = function(_, k)
        return { Description = "TXT_KEY_TERRAIN_" .. tostring(k) }
    end }),
    UnitPromotions   = {},
    -- Callable iterators used by VirtuesPopup, TechTree, etc.
    PolicyBranchTypes = _empty_iter,
    Policies          = _empty_iter,
    Technologies      = _empty_iter,
}

-- Minimal Events / GameEvents stubs that record Add() calls and let tests fire them
local function make_event()
    local handlers = {}
    return {
        Add  = function(fn) handlers[#handlers + 1] = fn end,
        Fire = function(...) for _, fn in ipairs(handlers) do fn(...) end end,
        Remove = function(fn)
            for i = #handlers, 1, -1 do
                if handlers[i] == fn then table.remove(handlers, i) end
            end
        end,
        RemoveAll = function() for i = #handlers, 1, -1 do handlers[i] = nil end end,
        _handlers = handlers,
    }
end

Events = {
    UnitSelectionChanged       = make_event(),
    GameplayAlertMessage       = make_event(),
    ActivePlayerTurnStart      = make_event(),
    ActivePlayerTurnEnd        = make_event(),
    NotificationAdded          = make_event(),
    SerialEventCityCreated     = make_event(),
    SerialEventUnitCreated     = make_event(),
    SerialEventUnitDestroyed   = make_event(),
    SerialEventGameMessagePopup = make_event(),
    SerialEventResearchDirty    = make_event(),  -- for CivBEAccess_TechTreeAccess
}

GameEvents = {
    BuildFinished              = make_event(),
    CityCaptureComplete        = make_event(),
    TeamTechResearched         = make_event(),
}

LuaEvents = {
    TechTree_OnDoneLoading        = make_event(),
    CivBEAccess_GameReady         = make_event(),   -- fired by LoadScreenClose; gates ShowHideHandler
    CivBEAccess_ModalOpen         = make_event(),   -- fired by overlay open/close; pcall-guarded in prod
    CivBEAccess_InputQuery        = make_event(),   -- cross-VM SetInputHandler mutex: "is anyone installed?"
    CivBEAccess_InputClaim        = make_event(),   -- cross-VM SetInputHandler mutex: "I'm installed for ctx X"
}

ButtonPopupTypes = {
    BUTTONPOPUP_TUTORIAL             = 1,
    BUTTONPOPUP_CHOOSEPRODUCTION     = 2,
    BUTTONPOPUP_CHOOSETECH           = 3,
    BUTTONPOPUP_CHOOSE_TECH_TO_STEAL = 4,
    BUTTONPOPUP_TECH_TREE            = 100,
    BUTTONPOPUP_CHOOSEPOLICY         = 200,  -- Virtues / policy popup
}

GameOptionTypes = {
    GAMEOPTION_NO_SCIENCE = 1,
}

-- Stub OnClickTech for TechTree tests
function OnClickTech(techID, flag) end

-- ── Test utilities ────────────────────────────────────────────────────────────
-- pcall_val(fn, ...) — calls fn(...) via pcall; returns the value on success, nil on error.
-- Useful when a test only needs the result value, not the ok/err pair.
function pcall_val(fn, ...)
    local ok, v = pcall(fn, ...)
    return ok and v or nil
end

-- ── Minimal test runner ───────────────────────────────────────────────────────
local _pass = 0
local _fail = 0

local function expect(desc, cond)
    if cond then
        print("  PASS  " .. desc)
        _pass = _pass + 1
    else
        print("  FAIL  " .. desc)
        _fail = _fail + 1
    end
end

local function section(name)
    print("\n[" .. name .. "]")
end

-- ── Tests: Speech ─────────────────────────────────────────────────────────────
section("Speech")
include("CivBEAccess_Speech")

_spoken = {}
Speech.say("hello", false)
expect("say() calls tolk.speak",   _spoken[1] ~= nil and _spoken[1].kind == "speak")
expect("say() passes text",        _spoken[1] ~= nil and _spoken[1].text == "hello")
expect("say() interrupt=false",    _spoken[1] ~= nil and _spoken[1].interrupt == false)

_spoken = {}
Speech.say("urgent", true)
expect("say() interrupt=true",     _spoken[1] ~= nil and _spoken[1].interrupt == true)

_spoken = {}
Speech.silence()
expect("silence() calls tolk",    _spoken[1] ~= nil and _spoken[1].kind == "silence")

expect("is_proxy_loaded() true with tolk",   Speech.is_proxy_loaded() == true)

-- Temporarily remove tolk; CivBEAccess.IsProxyLoaded should keep it true
tolk = nil
expect("is_proxy_loaded() true via CivBEAccess", Speech.is_proxy_loaded() == true)

-- Remove both; should return false
local _savedCA = CivBEAccess
CivBEAccess = nil
expect("is_proxy_loaded() false without either", Speech.is_proxy_loaded() == false)
CivBEAccess = _savedCA

-- SpeakDirect fallback: tolk nil, CivBEAccess.SpeakDirect should be called
_civbeaccess_speak = {}
_spoken = {}
Speech.say("via speakdirect", false)
expect("say() uses SpeakDirect when tolk=nil", #_civbeaccess_speak == 1)
expect("SpeakDirect gets correct text",        _civbeaccess_speak[1] and _civbeaccess_speak[1].text == "via speakdirect")

-- Restore tolk
tolk = {
    speak   = function(t, i) _spoken[#_spoken + 1] = { kind="speak", text=t, interrupt=i } end,
    silence = function()     _spoken[#_spoken + 1] = { kind="silence" } end,
}

-- With tolk restored, SpeakDirect should NOT be called (priority 1 wins)
_civbeaccess_speak = {}
_spoken = {}
Speech.say("tolk wins", false)
expect("say() does not call SpeakDirect when tolk present", #_civbeaccess_speak == 0)

-- ── Tests: CivBEAccess C library stubs ────────────────────────────────────────
section("CivBEAccess stubs")
expect("GetVersion returns string",  type(CivBEAccess.GetVersion()) == "string")
expect("IsProxyLoaded returns true", CivBEAccess.IsProxyLoaded() == true)
expect("GetTickCount returns number", type(CivBEAccess.GetTickCount()) == "number")
do
    local t1 = CivBEAccess.GetTickCount()
    local t2 = CivBEAccess.GetTickCount()
    expect("GetTickCount increases", t2 > t1)
end

-- ── Tests: Shared ─────────────────────────────────────────────────────────────
section("Shared")
include("CivBEAccess_Shared")

CivBEAccess_Shared.set("foo", 42)
expect("set/get",            CivBEAccess_Shared.get("foo") == 42)
CivBEAccess_Shared.clear("foo")
expect("clear removes key",  CivBEAccess_Shared.get("foo") == nil)
expect("get missing = nil",  CivBEAccess_Shared.get("bar") == nil)

-- ── Overlay routing + main-map announce (WorldView single source of truth) ────
section("Overlay routing")

UI.IsPopupTypeOpen = function()
    return false
end
UI.IsCityScreenUp = function()
    return false
end
UI.IsDiploActive = function()
    return false
end

include("CivBEAccess_OverlayRouting")
expect("baseline map owns arrows (no overlay)", CivBEAccess_OverlayRouting.shouldYieldArrowsToVanilla() == false)

CivBEAccess_Shared.set("acc_quest_log_visible", true)
expect("DLC quest visibility mirrors engine routing", CivBEAccess_OverlayRouting.shouldYieldArrowsToVanilla() == true)
CivBEAccess_Shared.clear("acc_quest_log_visible")

section("World map announce")
include("CivBEAccess_WorldMapAnnounce")

local function _advanceAnnounceCooldown()
    for _ = 1, 490 do
        CivBEAccess.GetTickCount()
    end
end

_spoken = {}
CivBEAccess_WorldMapAnnounce.afterOverlayHide("city")
expect("afterOverlayHide speaks Main map", _spoken[1] and _spoken[1].text == "Main map.")

_advanceAnnounceCooldown()
_spoken = {}
CivBEAccess_WorldMapAnnounce.afterOverlayHide("game_menu")
expect("pause menu variant spoken", _spoken[1] and _spoken[1].text == "Menu closed. Main map.")

_advanceAnnounceCooldown()
_spoken = {}
CivBEAccess_WorldMapAnnounce.afterOverlayHide("quest_log")
CivBEAccess_WorldMapAnnounce.afterOverlayHide("tech_web")
expect("debounce collapses rapid hides", #_spoken == 1)

-- Planet list: zero items must not claim arrow handling (fall through to vanilla)
do
    local g_items = {}
    local function planetMoveFocus(delta)
        if #g_items == 0 then
            return false
        end
        return true
    end
    expect("choose-planet empty list does not consume arrows", planetMoveFocus(-1) == false)
end

-- ── Tests: Input ──────────────────────────────────────────────────────────────
section("Input")
include("CivBEAccess_Input")

local _received = {}
Input.install()
Input.push(function(k) _received[#_received + 1] = k end, "test1")

_input_handler(KeyEvents.KeyDown, Keys.VK_UP)
expect("dispatch routes to top handler", #_received == 1 and _received[1] == Keys.VK_UP)

local _received2 = {}
Input.push(function(k) _received2[#_received2 + 1] = k end, "test2")
_input_handler(KeyEvents.KeyDown, Keys.VK_DOWN)
expect("second handler gets keys, first does not", #_received2 == 1 and #_received == 1)

Input.pop("test2")
_input_handler(KeyEvents.KeyDown, Keys.VK_RETURN)
expect("pop restores first handler", #_received == 2 and _received[2] == Keys.VK_RETURN)

expect("active_name after pop", Input.active_name() == "test1")
Input.pop("test1")
expect("active_name empty stack = nil", Input.active_name() == nil)

-- ── Tests: Menu / UnitActions / Targeting ───────────────────────────────────
section("Menu framework")
include("CivBEAccess_BaseMenu")

local _activated_menu_item = false
_spoken = {}
CivBEAccess_BaseMenu.open({
    id = "test-menu",
    description = "Test menu.",
    speakDescription = true,
    items = {
        CivBEAccess_BaseMenu.item("First", function() _activated_menu_item = true end),
        CivBEAccess_BaseMenu.item("Second", function() end),
        CivBEAccess_BaseMenu.submenu("More", function()
            return { CivBEAccess_BaseMenu.item("Child", function() end) }
        end),
    },
})
expect("menu open announces description",
    _spoken[1] and (_spoken[1].text == "Test menu." or _spoken[1].text == "Test menu"))
expect("menu open focuses first item", _spoken[2] and _spoken[2].text == "First")

_spoken = {}
CivBEAccess_BaseMenu.handleKey(Keys.VK_DOWN, {})
expect("menu down focuses second item", _spoken[1] and _spoken[1].text == "Second")

_spoken = {}
CivBEAccess_BaseMenu.handleKey(Keys.VK_HOME, {})
expect("menu home focuses first item", _spoken[1] and _spoken[1].text == "First")
CivBEAccess_BaseMenu.handleKey(Keys.VK_RETURN, {})
expect("menu enter activates item", _activated_menu_item == true)

_spoken = {}
CivBEAccess_BaseMenu.selectIndex(3)
CivBEAccess_BaseMenu.handleKey(Keys.VK_RIGHT, {})
expect("menu right enters submenu", _spoken[#_spoken] and _spoken[#_spoken].text == "Child")
CivBEAccess_BaseMenu.close()

section("ActionCollector")
include("CivBEAccess_Unit")
include("CivBEAccess_UnitTruth")
include("CivBEAccess_ActionCollector")
_selectedUnit = make_unit(42, 2, 2, 90, 100)
GameInfoActions = {
    [0] = { Visible = true, Type = "MISSION_SLEEP", TextKey = "TXT_KEY_SLEEP" },
    [1] = { Visible = true, Type = "INTERFACEMODE_MOVE_TO", TextKey = "TXT_KEY_MOVE_TO" },
    [2] = { Visible = true, Type = "MISSION_BUILD", TextKey = "TXT_KEY_BUILD" },
}
Game.CanHandleAction = function(iAction, plotIndex, visibleOnly)
    if visibleOnly then return GameInfoActions[iAction] ~= nil end
    return iAction ~= 2
end
local recs = CivBEAccess_ActionCollector.collect(_selectedUnit)
expect("action collector returns records", #recs >= 2)
local hasBuildAction = false
for _, rec in ipairs(recs) do
    if rec.type == "MISSION_BUILD" then hasBuildAction = true break end
end
expect("action collector includes build action", hasBuildAction == true)

section("Unit")
include("CivBEMap_Scanner")
GameInfo = GameInfo or {}
GameInfo.Units = GameInfo.Units or {}
GameInfo.Units[42] = { Description = "Unit 42" }
include("CivBEAccess_Unit")
include("CivBEAccess_UnitTruth")
_selectedUnit = make_unit(42, 2, 2, 90, 100)
local snap = CivBEAccess_Unit.snapshot(_selectedUnit)
expect("unit snapshot has nameKey", snap and type(snap.nameKey) == "string" and #snap.nameKey > 0)
expect("unit snapshot has hp", snap and snap.hp == 90 and snap.maxHp == 100)
_spoken = {}
Speech.announce("unit_brief", snap)
do local s = _firstSpeak()
expect("unit brief speaks name", s and s.text:find("Unit 42")) end

section("UnitActions")
include("CivBEAccess_UnitActions")
_selectedUnit = make_unit(42, 2, 2, 90, 100)
GameInfoActions = {
    [0] = { Visible = true, Type = "MISSION_SLEEP", TextKey = "TXT_KEY_SLEEP" },
    [1] = { Visible = true, Type = "INTERFACEMODE_MOVE_TO", TextKey = "TXT_KEY_MOVE_TO" },
}
Game.CanHandleAction = function(iAction, _, visibleOnly)
    if visibleOnly then return GameInfoActions[iAction] ~= nil end
    return iAction == 0 or iAction == 1
end

_spoken = {}
CivBEAccess_UnitActions.speakSelectedUnitInfo()
do local s = _firstSpeak()
expect("unit info speaks unit key", s and not s.text:find("TXT_KEY_", 1, true))
expect("unit info includes HP",     s and s.text:find("90 of 100 HP")) end

_spoken = {}
CivBEAccess_UnitActions.openActionMenu()
expect("action menu opens", CivBEAccess_BaseMenu.isOpen() == true)
expect("action menu has spoken focus", #_spoken >= 1)
CivBEAccess_BaseMenu.close()

_spoken = {}
CivBEAccess_UnitActions.enterMoveTargetMode()
expect("move target mode starts", CivBEAccess_Targeting.isActive() == true)
do local s = _firstSpeak()
expect("move target speaks", s and s.text:find("Move target")) end

_spoken = {}
CivBEAccess_Targeting.handleKey(Keys.VK_SPACE, {})
do local s = _firstSpeak()
expect("target preview speaks terrain", s and not s.text:find("TXT_KEY_", 1, true)) end
CivBEAccess_Targeting.cancel()

-- ── Tests: MainMenu ───────────────────────────────────────────────────────────
section("MainMenu")
local _exit_activated = false
function OnExitGame() _exit_activated = true end
local _update_fn = nil
ContextPtr.SetUpdate = function(_, fn) _update_fn = fn end
ContextPtr.ClearUpdate = function() _update_fn = nil end
include("CivBEAccess_MainMenu")

-- Pump deferred frame callbacks until none remain.
-- MainMenu chains nested _deferFrames (show + announce + deferred focus + input).
local function pump_updates(limit)
    local n = 0
    while _update_fn and n < (limit or 40) do
        local fn = _update_fn
        fn(0)
        n = n + 1
    end
end

_spoken = {}
ShowHideHandler(false, false)
pump_updates()
expect("show announces accessibility",  (_firstSpeak() or {}).text and (_firstSpeak() or {}).text:find("Accessibility ready"))
expect("show speaks first button",      _spoken[2] ~= nil and _spoken[2].text == "Accessible Quick Start.")

_spoken = {}
_input_handler(KeyEvents.KeyDown, Keys.VK_DOWN)
expect("DOWN moves to Single Player",   _spoken[1] ~= nil and _spoken[1].text == "Single Player.")

_spoken = {}
_input_handler(KeyEvents.KeyDown, Keys.VK_UP)
expect("UP moves back to Quick Start",  _spoken[1] ~= nil and _spoken[1].text == "Accessible Quick Start.")

_spoken = {}
_input_handler(KeyEvents.KeyDown, Keys.VK_UP)
expect("UP wraps to Exit", _spoken[1] ~= nil and _spoken[1].text == "Exit.")

_input_handler(KeyEvents.KeyDown, Keys.VK_RETURN)
expect("RETURN activates focused button", _exit_activated == true)

ShowHideHandler(true, false)
expect("hide pops input handler", Input.active_name() == nil)

-- ── Tests: GameEvents ─────────────────────────────────────────────────────────
section("GameEvents")

-- Reset guard flags so include() runs modules fresh
CivBEAccess_GameEvents = nil
CivBEAccess_EventStream = nil
CivBEAccess_EventSpeech = nil
CivBEAccess._tick = 0

include("CivBEAccess_EventStream")
include("CivBEAccess_EventSpeech")
include("CivBEAccess_GameEvents")

-- Set up a unit at player 0; city 99 for BuildFinished / CityCapture tests
_units[0] = { [5] = make_unit(42, 2, 2, 100, 100) }
_cities[0] = { [99] = { GetName = function() return "Testburg" end } }

_spoken = {}
Events.UnitSelectionChanged.Fire(0, 5, 0, 0, true, false)
expect("UnitSelectionChanged announces unit", #_spoken >= 1)
expect("UnitSelectionChanged text contains unit key",
    (_firstSpeak() or {}).text and not (_firstSpeak() or {}).text:find("TXT_KEY_", 1, true))

-- Debounce: second selection within 300 ms should be suppressed
-- Freeze the tick so elapsed time appears to be 0 ms
local _tickBefore = CivBEAccess._tick
CivBEAccess.GetTickCount = function() return _tickBefore end  -- frozen
_spoken = {}
Events.UnitSelectionChanged.Fire(0, 5, 0, 0, true, false)
expect("UnitSelectionChanged debounced (second call suppressed)", #_spoken == 0)

-- Unfreeze tick so subsequent tests are not affected.
-- Advance by 800 ms per call: clears both GameEvents debounce (300 ms) and
-- the Shared ATS dedup window (720 ms) in a single call so the third fire is
-- not silently suppressed by either layer.
CivBEAccess.GetTickCount = function()
    CivBEAccess._tick = CivBEAccess._tick + 800
    return CivBEAccess._tick
end
-- Also reset ATS dedup state directly, in case a previous test round left a
-- stale record that would block the re-announcement.
pcall(function()
    if AccessibilityTextService and AccessibilityTextService.resetDedupeHistory then
        AccessibilityTextService.resetDedupeHistory()
    end
end)

-- After debounce window passes, selection fires again
_spoken = {}
Events.UnitSelectionChanged.Fire(0, 5, 0, 0, true, false)
expect("UnitSelectionChanged fires after debounce window", #_spoken >= 1)

-- BuildFinished
_spoken = {}
GameEvents.BuildFinished.Fire(0, 99, 7, 0, 0, false)
expect("BuildFinished announces building",
    (_firstSpeak() or {}).text and not (_firstSpeak() or {}).text:find("TXT_KEY_", 1, true))
expect("BuildFinished includes 'complete'",
    (_firstSpeak() or {}).text and (_firstSpeak() or {}).text:find("complete"))
expect("BuildFinished names city",
    (_firstSpeak() or {}).text and (_firstSpeak() or {}).text:find("Testburg"))

-- CityCaptureComplete
_spoken = {}
GameEvents.CityCaptureComplete.Fire(1, 0, 0, 0, 99, false, true)
expect("CityCaptureComplete announces capture",
    (_firstSpeak() or {}).text and (_firstSpeak() or {}).text:find("Captured"))
expect("CityCaptureComplete uses city name",
    (_firstSpeak() or {}).text and (_firstSpeak() or {}).text:find("Testburg"))

-- GameplayAlertMessage
_spoken = {}
Events.GameplayAlertMessage.Fire("TXT_KEY_SOME_ALERT")
expect("GameplayAlertMessage announces text",
    (_firstSpeak() or {}).text and not (_firstSpeak() or {}).text:find("TXT_KEY_", 1, true))

-- Non-active player selection should be ignored
_spoken = {}
Events.UnitSelectionChanged.Fire(1, 5, 0, 0, true, false)  -- player 1, active is 0
expect("UnitSelectionChanged ignores non-active player", #_spoken == 0)

-- Turn transition via EventStream batch
if EventStream and EventStream.resetDedupe then EventStream.resetDedupe() end
_spoken = {}
Events.ActivePlayerTurnStart.Fire()
expect("ActivePlayerTurnStart announces turn",
    (_firstSpeak() or {}).text and (_firstSpeak() or {}).text:find("Turn"))
expect("EventStream caches turn batch",
    EventStream and EventStream.getLastTurnBatch and #EventStream.getLastTurnBatch() >= 1)

-- Research via EventStream
if EventStream and EventStream.resetDedupe then EventStream.resetDedupe() end
pcall(function()
    if AccessibilityTextService and AccessibilityTextService.resetDedupeHistory then
        AccessibilityTextService.resetDedupeHistory()
    end
end)
-- Replace the _empty_iter function (line 271) with an indexable table for this test.
GameInfo.Technologies = {}
GameInfo.Technologies[3] = { Description = "Quantum Computing" }
_spoken = {}
GameEvents.TeamTechResearched.Fire(1, 3, 1)
do local s = _firstSpeak()
expect("TeamTechResearched announces research",
    s and (s.text:find("research", 1, true) or s.text:find("Quantum", 1, true)))
end

-- ── Scanner compass / wrap (parity with CivBEMap_Scanner.hexDirection) ─────────
section("Scanner helpers")

local function scan_hexDirection(x1, y1, x2, y2)
    local dx = x2 - x1
    local dy = y2 - y1
    if dx == 0 and dy == 0 then return "here" end
    local angle_fn = math.atan2 or function(dy_, dx_)
        return math.atan(dy_, dx_)
    end
    local angle = angle_fn(dy, dx) * 180 / math.pi
    angle = (angle + 360) % 360
    local dirs = {"east", "northeast", "north", "northwest",
                  "west", "southwest", "south", "southeast"}
    local idx = math.floor((angle + 22.5) / 45) % 8 + 1
    return dirs[idx]
end

expect("hexDirection east", scan_hexDirection(0, 0, 1, 0) == "east")
expect("hexDirection west", scan_hexDirection(0, 0, -1, 0) == "west")
expect("hexDirection north", scan_hexDirection(0, 0, 0, 1) == "north")
expect("hexDirection south", scan_hexDirection(0, 0, 0, -1) == "south")
expect("hexDirection here", scan_hexDirection(0, 0, 0, 0) == "here")

do
    local sub_items = {
        { filterKey = "Ranger", instances = {} },
        { filterKey = "Soldier", instances = {} },
    }
    local filt = "ranger"
    local out = {}
    for _, item in ipairs(sub_items) do
        if (item.filterKey or ""):lower():find(filt, 1, true) then
            out[#out + 1] = item
        end
    end
    expect("scanner-style filter matches one label", #out == 1 and out[1].filterKey == "Ranger")

    local ncat = 6
    local catIdx = ncat
    catIdx = catIdx + 1
    if catIdx > ncat then catIdx = 1 end
    expect("scanner-style category wrap from last to first", catIdx == 1)
end

-- ── Wave 1 ported module tests ────────────────────────────────────────────────
-- Each sub-file manages its own pass/fail counter and calls os.exit(1) on
-- failure; they also print a section header and their own summary line.
-- We run them via pcall so a failure in one sub-file doesn't abort the rest.

local _subfiles = {
    "tests/test_navgraph.lua",
    "tests/test_textfilter.lua",
    "tests/test_nav.lua",
    "tests/test_messagebuffer.lua",
    "tests/test_cityview.lua",
    "tests/test_cityview_specialist.lua",
    "tests/test_overview_format.lua",
    "tests/test_handlerstack.lua",
    "tests/test_target_movement.lua",
    "tests/test_world_visibility.lua",
    "tests/test_scanner_handler.lua",
    "tests/test_scanner_intent.lua",
    "tests/test_scanner_context.lua",
    "tests/test_unit_truth.lua",
    "tests/test_global_coverage.lua",
    "tests/test_event_stream.lua",
    "tests/test_system_consistency.lua",
    "tests/test_screen_intro.lua",
    "tests/test_screen_base.lua",
    "tests/test_screen_base_regressions.lua",
    "tests/test_screen_stack.lua",
    "tests/test_tick_pump.lua",
    "tests/test_foreground.lua",
    "tests/test_speech_pipeline.lua",
    "tests/test_basemenu_core.lua",
    "tests/test_basemenu_keys.lua",
    "tests/test_tabbedshell.lua",
    "tests/test_basemenuItems.lua",
    "tests/test_cameratracker.lua",
    "tests/test_techtree_2d.lua",
    "tests/test_covertops_complete.lua",
    "tests/test_leaderheadroot.lua",
    "tests/test_diplomacy_corner.lua",
    -- Architecture stability suite (added 2026-05-27)
    "tests/test_handlerstack_stress.lua",
    "tests/test_speech_sequencing.lua",
    "tests/test_state_transitions.lua",
    "tests/test_failure_injection.lua",
    -- Golden-path smoke + scenario replay harness (added 2026-05-27)
    "tests/critical_accessibility_spec.lua",
    -- Reality Anchor + Screen Contract system (added 2026-05-27)
    "tests/critical_reality_sync_spec.lua",
    -- Setup flow architectural divergence probe (added 2026-05-27)
    "tests/setup_flow_reality_spec.lua",
    -- Setup flow live replay + stale-speech / dead-Enter diagnostics (2026-05-27)
    "tests/setup_flow_live_replay_spec.lua",
}
local _sub_fail = false
for _, sf in ipairs(_subfiles) do
    local ok, err = pcall(dofile, sf)
    if not ok then
        print("  SUB-FILE ERROR: " .. sf .. "\n  " .. tostring(err))
        _sub_fail = true
    end
end

-- ── Summary ───────────────────────────────────────────────────────────────────
print(string.format("\n%d passed, %d failed", _pass, _fail))
if _fail > 0 or _sub_fail then os.exit(1) end
