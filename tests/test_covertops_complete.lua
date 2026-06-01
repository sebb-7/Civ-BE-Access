-- tests/test_covertops_complete.lua
-- Offline tests for CivBEAccess_CovertOpsAccess.lua (Screen.new-based migration)
--
-- This file runs in the context of run.lua which has already loaded:
--   CivBEAccess_Keys (VK_* globals, KeyIs* functions)
--   CivBEAccess_Speech (Speech.say / Speech.speakInterrupt / Speech.speakNavigation)
--   CivBEAccess_HandlerStack (real HandlerStack with install/push/pop/peek)
--   CivBEAccess_Foreground, CivBEAccess_ScreenIntro, CivBEAccess_ScreenBase (Screen.new)
-- We must NOT nil those guards — the module reloads would override our mocks.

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

print("\n[CovertOps Complete]")

-- ── Reset only CovertOps itself so include() re-executes it ──────────────────
CivBEAccess_CovertOpsAccess = nil

-- ── Capture speech via _spoken (set by run.lua's tolk mock) ─────────────────
-- run.lua defines: tolk.speak(text, interrupt) → _spoken[...] = {kind="speak",...}
-- Speech.speakInterrupt calls tolk.speak with interrupt=true.
-- We read _spoken after each action.
local function _clearSpoken() _spoken = {} end
local function _spokens()
    local out = {}
    for _, s in ipairs(_spoken) do
        if s.kind == "speak" then out[#out+1] = s.text end
    end
    return out
end
local function _lastSpoken()
    local ss = _spokens()
    return ss[#ss]
end
local function _anySpoken(substr)
    for _, t in ipairs(_spokens()) do
        if string.find(t, substr, 1, true) then return true end
    end
    return false
end

-- ── Mock game data ────────────────────────────────────────────────────────────
local _agents = {}
local _cities = {}

local function _mockAgent(name, rank, isDead, city)
    return {
        GetName = function() return name or "Agent Name" end,
        GetRank = function() return rank or 1 end,
        IsDead  = function() return isDead or false end,
        GetCity = function() return city or nil end,
        CanTravel = function() return not city end,
        IsDoingCounterIntelligence = function() return false end,
        IsRunningBlackMarket       = function() return false end,
        IsEstablishingBlackMarket  = function() return false end,
        GetTurnsUntilTravel        = function() return nil end,
        AssignToCity = function(self, c) self._assignedCity = c end,
        _assignedCity = nil,
    }
end

local function _mockCity(name, owner)
    return {
        GetName  = function() return name or "City Name" end,
        GetOwner = function() return owner or 0 end,
        GetIntrigue = function() return 0 end,
    }
end

-- Rebuild Players so Cities() iterator works for _getCities()
-- _getCities loops: for i=0, MAX_MAJOR_CIVS-1 do; other:Cities() do ...
local function _rebuildPlayers()
    local function _citiesIter(t, i)
        i = i + 1
        local v = t[i]
        if v then return i, v else return nil end
    end
    local function _makeCitiesIter()
        return function() return _citiesIter, _cities, 0 end
    end
    Players = setmetatable({}, {
        __index = function(_, pid)
            if pid == 0 then
                return {
                    IsTurnActive  = function() return true end,
                    IsEverAlive   = function() return true end,
                    GetTeam       = function() return 0 end,
                    GetCovertAgents = function() return _agents end,
                    Cities        = _makeCitiesIter(),
                    StartNationalSecurityProject = function() end,
                }
            elseif pid < GameDefines.MAX_MAJOR_CIVS then
                return {
                    IsEverAlive = function() return false end,
                    Cities      = function() return function() return nil end end,
                }
            end
        end
    })
end

GameDefines = GameDefines or { MAX_MAJOR_CIVS = 8 }
_rebuildPlayers()

-- GameInfo stubs needed by CovertOpsAccess
GameInfo.NationalSecurityProjects = function()
    return ipairs({
        { ID = 1, Description = "TXT_KEY_PROJECT_A", Unlocked = true },
        { ID = 2, Description = "TXT_KEY_PROJECT_B", Unlocked = false },
    })
end
GameInfo.Resources = function()
    return ipairs({
        { ID = 1, Description = "TXT_KEY_RESOURCE_GOLD", Cost = 10, SellValue = 8, AvailableOnBlackMarket = true },
    })
end

Teams = Teams or {}
Teams[0] = { IsResourceRevealed = function() return true end }

-- Stub WorldMapAnnounce if not loaded
if not CivBEAccess_WorldMapAnnounce then
    CivBEAccess_WorldMapAnnounce = { afterOverlayHide = function() end }
end

-- LuaEvents needed by CovertOpsAccess
LuaEvents = LuaEvents or {}
if not LuaEvents.CivBEAccess_GameReady then
    LuaEvents.CivBEAccess_GameReady = { Add = function() end }
end
if not LuaEvents.CivBEAccess_ModalOpen then
    LuaEvents.CivBEAccess_ModalOpen = { Add = function() end, Fire = function() end }
end
-- Make LuaEvents.CivBEAccess_ModalOpen callable (it's pcall'd as a function)
local _modalOpenFn = LuaEvents.CivBEAccess_ModalOpen
if type(_modalOpenFn) ~= "function" then
    LuaEvents.CivBEAccess_ModalOpen = function() end
end

-- ── Restore HandlerStack if test_tick_pump.lua replaced it with a stub ───────
-- test_tick_pump.lua replaces HandlerStack with a minimal stub (only .peek).
-- Re-include CivBEAccess_HandlerStack to get the real module back.
if type(HandlerStack.install) ~= "function" then
    HandlerStack = nil   -- clear guard so include() reloads it
    include("CivBEAccess_HandlerStack")
    HandlerStack.install()  -- prime the input handler
end

-- ── Load the module ───────────────────────────────────────────────────────────
-- HandlerStack is already loaded; its internal _stack persists across tests.
-- Save and restore stack around our test.
local _savedStack = HandlerStack._stack
HandlerStack._stack = {}

-- Reset ShowHideHandler to a bare stub so CovertOpsAccess captures a no-op as
-- _origSHH. Without this, ShowHideHandler would be the TechTree/EconOverview
-- chain from earlier tests, whose :open() calls would also fire and pollute the
-- HandlerStack with unrelated handlers.
ShowHideHandler = function() end

-- test_screen_stack.lua (which runs before this file) sets Screen = CivBEAccess_Screen,
-- which clobbers the Screen.new alias from CivBEAccess_ScreenBase. Re-point Screen
-- at the ScreenBase class so Screen.new works when CovertOpsAccess is loaded.
-- We do NOT reset CivBEAccess_ScreenBase guard (that would reload the module and
-- cause side effects); we just reset the Screen alias.
Screen = CivBEAccess_ScreenBase

include("CivBEAccess_CovertOpsAccess")

-- Fire game-ready so the _gameReady guard passes
pcall(function() LuaEvents.CivBEAccess_GameReady.Fire() end)

-- Helper: simulate show. Optionally set agents/cities first; this just fires SHH.
local function _simShow(agents, cities)
    if agents ~= nil then _agents = agents end
    if cities ~= nil then _cities = cities end
    _rebuildPlayers()
    _clearSpoken()
    ShowHideHandler(false, false)  -- isHide=false, isInit=false
end

local _defaultAgents = { _mockAgent("Alice", 2), _mockAgent("Bob", 1) }
local _defaultCities = { _mockCity("Capital", 0), _mockCity("Colony", 1) }

local function _h() return HandlerStack.peek() end

-- ── Test 1: Initial state ─────────────────────────────────────────────────────
print("\n[Test 1: MODE_AGENTS initialization]")
_simShow(_defaultAgents, _defaultCities)

local h = _h()
expect("handler is registered",     h ~= nil)
expect("handler name is CovertOps", h ~= nil and h.name == "CovertOps")

local ss = _spokens()
expect("opening speech was produced", #ss > 0)
local intro = table.concat(ss, " ")
expect("intro mentions agent info",
    string.find(intro, "Alice") ~= nil or string.find(intro, "Covert") ~= nil
    or string.find(intro, "agent") ~= nil)

-- ── Test 2: MODE_AGENTS Up/Down navigation ────────────────────────────────────
print("\n[Test 2: MODE_AGENTS navigation]")
_clearSpoken()

local handled = h:handleKey(VK_DOWN, false, false, false)
expect("Down returns true", handled == true)
expect("Down speaks agent", #_spokens() > 0)
expect("Down announcement contains Bob", _anySpoken("Bob"))

_clearSpoken()
handled = h:handleKey(VK_UP, false, false, false)
expect("Up returns true", handled == true)
expect("Up speaks agent", #_spokens() > 0)
expect("Up announcement contains Alice", _anySpoken("Alice"))

-- Slash: re-read
_clearSpoken()
handled = h:handleKey(VK_SLASH, false, false, false)
expect("Slash returns true", handled == true)
expect("Slash re-reads agent", #_spokens() > 0)

-- ── Test 3: MODE_AGENTS → MODE_CITIES (Enter) ────────────────────────────────
print("\n[Test 3: MODE_AGENTS → MODE_CITIES transition]")
_clearSpoken()

handled = h:handleKey(VK_RETURN, false, false, false)
expect("Enter returns true", handled == true)
local ss3 = _spokens()
expect("Enter triggers speech", #ss3 > 0)
local text3 = table.concat(ss3, " ")
expect("city or assignment announced",
    string.find(text3, "Capital") ~= nil or string.find(text3, "assignment") ~= nil
    or string.find(text3, "City") ~= nil)

-- ── Test 4: MODE_CITIES Up/Down navigation ────────────────────────────────────
print("\n[Test 4: MODE_CITIES navigation]")
_clearSpoken()

handled = h:handleKey(VK_DOWN, false, false, false)
expect("Down in cities returns true", handled == true)
expect("Down in cities speaks city info", #_spokens() > 0)

_clearSpoken()
handled = h:handleKey(VK_UP, false, false, false)
expect("Up in cities returns true", handled == true)
expect("Up in cities speaks city info", #_spokens() > 0)

-- ── Test 5: MODE_CITIES confirm (Enter) ──────────────────────────────────────
print("\n[Test 5: MODE_CITIES confirm (Enter)]")
_clearSpoken()

handled = h:handleKey(VK_RETURN, false, false, false)
expect("Enter in cities returns true", handled == true)
expect("Enter confirms and speaks", #_spokens() > 0)
local ss5 = _spokens()
local text5 = table.concat(ss5, " ")
expect("mode restored to agents (Agent mentioned)", string.find(text5, "Agent") ~= nil)

-- ── Test 6: Escape in MODE_AGENTS closes screen (base owns Escape) ────────────
print("\n[Test 6: Escape in MODE_AGENTS]")
_clearSpoken()

handled = h:handleKey(VK_ESCAPE, false, false, false)
-- After Screen.new migration, base owns Escape → calls engineClose → returns true
expect("Escape returns true (base closes screen)", handled == true)

-- ── Test 7: Left/Right black market toggle in MODE_CITIES ────────────────────
print("\n[Test 7: Black market Buy/Sell toggle]")
-- Re-open since Escape closed the screen in Test 6.
_simShow(_defaultAgents, _defaultCities)
h = _h()

-- Enter to go to cities mode
h:handleKey(VK_RETURN, false, false, false)
_clearSpoken()

handled = h:handleKey(VK_LEFT, false, false, false)
expect("Left returns true", handled == true)
expect("Left speaks (buy/resource)", #_spokens() > 0)

_clearSpoken()
handled = h:handleKey(VK_RIGHT, false, false, false)
expect("Right returns true", handled == true)
expect("Right speaks (sell/resource)", #_spokens() > 0)

-- ── Test 8: Handler deactivate ───────────────────────────────────────────────
print("\n[Test 8: Handler deactivate]")
-- Close via ShowHideHandler so Screen:close() runs and _pushed is reset.
ShowHideHandler(true, false)
expect("handler deactivated", HandlerStack.active_name() ~= "CovertOps")

-- ── Test 9: Empty agents list ─────────────────────────────────────────────────
print("\n[Test 9: Empty agents list]")
_simShow({}, {})
h = _h()

expect("handler registered even with no agents", h ~= nil)
local ss9 = _spokens()
expect("empty list produces speech", #ss9 > 0)
local text9 = table.concat(ss9, " ")
expect("empty speech mentions Nothing or no agents",
    string.find(text9, "Nothing") ~= nil or string.find(text9, "No agents") ~= nil
    or string.find(text9, "nothing") ~= nil)

-- ── Test 10: Wrapping navigation ─────────────────────────────────────────────
print("\n[Test 10: Wrapping navigation]")
-- Close Test 9 so _pushed resets before reopening with 2 agents.
ShowHideHandler(true, false)
_simShow(
    { _mockAgent("A1", 1), _mockAgent("A2", 2) },
    { _mockCity("C1", 0), _mockCity("C2", 1) })
h = _h()
_clearSpoken()

h:handleKey(VK_DOWN, false, false, false)
h:handleKey(VK_DOWN, false, false, false)
_clearSpoken()
h:handleKey(VK_DOWN, false, false, false)
expect("wrap-around navigation speaks", #_spokens() > 0)

-- ── Restore HandlerStack state ────────────────────────────────────────────────
HandlerStack._stack = _savedStack

-- ── Summary ───────────────────────────────────────────────────────────────────
print(string.format("\nCovertOps: %d passed, %d failed", _pass, _fail))
if _fail > 0 then
    error("CovertOps tests FAILED: " .. _fail .. " failure(s)", 0)
end
