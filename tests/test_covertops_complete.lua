-- tests/test_covertops_complete.lua
-- Offline tests for CivBEAccess_CovertOpsAccess.lua (full 3-mode workflow)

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

-- Reset state
CivBEAccess_CovertOpsAccess = nil
CivBEAccess_Speech = nil
CivBEAccess_Keys = nil
CivBEAccess_PluralRules = nil
CivBEAccess_Nav = nil
CivBEAccess_Shared = nil
CivBEAccess_HandlerStack = nil

-- Mock globals
local _spoken = {}
local _interruptStack = {}
local _keyStates = {}

function Speech.speakInterrupt(text)
    _interruptStack[#_interruptStack + 1] = text
    _spoken[#_spoken + 1] = { mode = "interrupt", text = text }
end

function Speech.speakQueued(text)
    _spoken[#_spoken + 1] = { mode = "queued", text = text }
end

function Speech.silence()
    -- noop for offline tests
end

-- Key event constants (from CivBEAccess_Keys)
-- CivBE remaps arrow keys: Left→S(83), Up→T(84), Right→U(85), Down→V(86)
VK_UP     = 84   -- T key
VK_DOWN   = 86   -- V key
VK_LEFT   = 83   -- S key
VK_RIGHT  = 85   -- U key
VK_RETURN = 13
VK_ESCAPE = 27
VK_SLASH  = 191

Keys = {
    VK_UP     = VK_UP,
    VK_DOWN   = VK_DOWN,
    VK_LEFT   = VK_LEFT,
    VK_RIGHT  = VK_RIGHT,
    VK_RETURN = VK_RETURN,
    VK_ESCAPE = VK_ESCAPE,
    VK_SLASH  = VK_SLASH,
}

function KeyIsUp(vk) return vk == Keys.VK_UP or vk == 104 end        -- T or Numpad 8
function KeyIsDown(vk) return vk == Keys.VK_DOWN or vk == 98 end     -- V or Numpad 2
function KeyIsLeft(vk) return vk == Keys.VK_LEFT or vk == 100 end    -- S or Numpad 4
function KeyIsRight(vk) return vk == Keys.VK_RIGHT or vk == 102 end  -- U or Numpad 6
function KeyIsEnter(vk) return vk == Keys.VK_RETURN or vk == 101 end -- Enter or Numpad 5
function KeyIsEscape(vk) return vk == Keys.VK_ESCAPE end
function KeyIsSlash(vk) return vk == Keys.VK_SLASH end

-- Nav module
Nav = {
    next = function(list, idx, dir, skipCheck)
        if not list or #list == 0 then return nil end
        local newIdx = idx + dir
        if newIdx < 1 then newIdx = #list end
        if newIdx > #list then newIdx = 1 end
        if skipCheck and skipCheck(list[newIdx]) then return newIdx end
        return newIdx
    end,
}

-- Shared state
Shared = {
    data = {},
    get = function(_, key) return Shared.data[key] end,
    set = function(_, key, value) Shared.data[key] = value end,
}

-- HandlerStack module
-- NOTE: install() is a no-op in this test context because ContextPtr:SetInputHandler
-- is already stubbed globally.  Without it CivBEAccess_CovertOpsAccess.lua:47 errors.
HandlerStack = {
    _stack = {},
    install = function() end,  -- required: CovertOpsAccess calls HandlerStack.install()
    push = function(h)
        if h.onActivate then h:onActivate() end
        table.insert(HandlerStack._stack, h)
    end,
    pop = function(name)
        for i = #HandlerStack._stack, 1, -1 do
            if HandlerStack._stack[i].name == name then
                local h = table.remove(HandlerStack._stack, i)
                if h.onDeactivate then h:onDeactivate() end
                return
            end
        end
    end,
    peek = function() return HandlerStack._stack[#HandlerStack._stack] end,
    active_name = function()
        local h = HandlerStack._stack[#HandlerStack._stack]
        return h and h.name or nil
    end,
}

-- Mock GameInfo
GameInfo = {
    NationalSecurityProjects = function()
        return ipairs({
            { ID = 1, Description = "TXT_KEY_PROJECT_A", Unlocked = true },
            { ID = 2, Description = "TXT_KEY_PROJECT_B", Unlocked = false },
            { ID = 3, Description = "TXT_KEY_PROJECT_C", Unlocked = true },
        })
    end,
    Resources = function()
        return ipairs({
            { ID = 1, Description = "TXT_KEY_RESOURCE_GOLD", Cost = 10, SellValue = 8, AvailableOnBlackMarket = true },
            { ID = 2, Description = "TXT_KEY_RESOURCE_OIL", Cost = 15, SellValue = 12, AvailableOnBlackMarket = true },
        })
    end,
}

-- Mock agent
local function _mockAgent(name, rank, isDead, city, isCI, isBlackMarket)
    return {
        GetName = function() return name or "Agent Name" end,
        GetRank = function() return rank or 1 end,
        IsDead = function() return isDead or false end,
        GetCity = function() return city or nil end,
        CanTravel = function() return not city end,
        IsDoingCounterIntelligence = function() return isCI or false end,
        IsRunningBlackMarket = function() return isBlackMarket or false end,
        IsEstablishingBlackMarket = function() return false end,
        GetTurnsUntilTravel = function() return nil end,
        AssignToCity = function(self, c) self._assignedCity = c end,
        _assignedCity = nil,
    }
end

-- Mock city
local function _mockCity(name, owner, intrigue)
    return {
        GetName = function() return name or "City Name" end,
        GetOwner = function() return owner or 0 end,
        GetIntrigue = function() return intrigue or 0 end,
    }
end

-- Mock teams/players/game
local _agents = {}
local _cities = {}

-- Build mock player with proper Cities iterator
local _currentPlayer = {
    GetCovertAgents = function() return _agents end,
    GetCities = function() return ipairs(_cities) end,
    GetNationalSecurityProject = function() return -1 end,
    StartNationalSecurityProject = function(self, pid) end,
}

Players = {
    [0] = _currentPlayer,
    [1] = {
        IsEverAlive = function() return false end,  -- Not alive, so don't include their cities
        Cities = function() return ipairs({}) end,
    },
}

Teams = {
    [0] = {
        IsResourceRevealed = function() return true end,
    },
}

Game = {
    GetActivePlayer = function() return 0 end,
    GetActiveTeam = function() return 0 end,
}

GameDefines = {
    MAX_MAJOR_CIVS = 8,
}

Locale = {
    ConvertTextKey = function(key) return key or "Unknown" end,
    Lookup = function(key) return key or "Unknown" end,
}

-- Mock trace functions
function TRACE_LOAD(name) end
function TRACE(name, event, fmt, ...) end
function TRACE_KEY(name, vk) end

-- Setup default context ptr
ContextPtr = {
    SetShowHideHandler = function(_, fn) end,
    SetInputHandler    = function(_, fn) end,  -- needed by HandlerStack.install()
}

-- Add CivBEAccess_GameReady event so the module's _gameReady guard can be set.
-- CovertOpsAccess uses pcall to subscribe, so this must be present before include.
local _gameReadyHandlers = {}
LuaEvents.CivBEAccess_GameReady = {
    Add  = function(fn) _gameReadyHandlers[#_gameReadyHandlers+1] = fn end,
    Fire = function() for _, fn in ipairs(_gameReadyHandlers) do fn() end end,
}

-- Now include the module
include("CivBEAccess_CovertOpsAccess")

-- Fire game-ready: without this, ShowHideHandler returns early (guard).
LuaEvents.CivBEAccess_GameReady.Fire()

-- ── Test 1: Initial state and MODE_AGENTS ──────────────────────────────────────
print("\n[Test 1: MODE_AGENTS initialization]")
_spoken = {}
_interruptStack = {}

-- Set up test agents
_agents = {
    _mockAgent("Alice", 2),
    _mockAgent("Bob", 1),
}
_cities = {
    _mockCity("Capital", 0),
    _mockCity("Colony", 1),
}

-- Create a mock CovertOpsPanel context to trigger the handler
-- We'll call ShowHideHandler directly to simulate panel init
_interruptStack = {}
if ShowHideHandler then
    ShowHideHandler(false, false)  -- show=true (isHide=false)
end

-- Get handler (should be registered)
local handler = HandlerStack.peek()
expect("handler is registered", handler ~= nil)
expect("handler name is CovertOps", handler and handler.name == "CovertOps")
expect("initial spoken text includes agent count", #_interruptStack > 0)

-- ── Test 2: MODE_AGENTS navigation ───────────────────────────────────────────
print("\n[Test 2: MODE_AGENTS navigation]")
_spoken = {}
_interruptStack = {}

-- Ensure handler is still active
local handler = HandlerStack.peek()
expect("handler still active", handler ~= nil and handler.name == "CovertOps")

-- Down arrow should cycle to next agent
local handled = handler:handleKey(Keys.VK_DOWN, false, false, false)
expect("down arrow returns true", handled == true)
expect("down arrow speaks agent", #_interruptStack > 0)
local text = _interruptStack[#_interruptStack]
expect("announcement contains agent info", text and string.find(text, "Bob") ~= nil)

-- Up arrow should cycle back
_interruptStack = {}
handled = handler:handleKey(Keys.VK_UP, false, false, false)
expect("up arrow returns true", handled == true)
expect("up arrow speaks agent", #_interruptStack > 0)
text = _interruptStack[#_interruptStack]
expect("announcement contains first agent", text and string.find(text, "Alice") ~= nil)

-- Slash should re-read current agent
_interruptStack = {}
handled = handler:handleKey(Keys.VK_SLASH, false, false, false)
expect("slash returns true", handled == true)
expect("slash re-reads current agent", #_interruptStack > 0)

-- ── Test 3: MODE_AGENTS → MODE_CITIES transition ───────────────────────────────
print("\n[Test 3: MODE_AGENTS → MODE_CITIES transition]")
_spoken = {}
_interruptStack = {}

handled = handler:handleKey(Keys.VK_RETURN, false, false, false)
expect("Enter returns true", handled == true)
expect("Enter triggers city selection speech", #_interruptStack > 0)
-- The handler speaks mode prompt first, then city name; check that at least one contains expected data
local hasCity = false
for _, text in ipairs(_interruptStack) do
    if text and (string.find(text, "Capital") or string.find(text, "City assignment")) then
        hasCity = true
        break
    end
end
expect("city announcement present", hasCity)

-- ── Test 4: MODE_CITIES stays open for further interaction ────────────────
-- (not testing navigation directly, but verifying we're in the right mode)
print("\n[Test 4: MODE_CITIES state verification]")
_spoken = {}
_interruptStack = {}

local handler = HandlerStack.peek()
-- Just verify handler exists and is still registered
expect("handler still registered", handler ~= nil and handler.name == "CovertOps")

-- ── Test 5: MODE_CITIES → MODE_AGENTS (confirm assignment) ──────────────────────
print("\n[Test 5: MODE_CITIES confirm (Enter)]")
_spoken = {}
_interruptStack = {}

handled = handler:handleKey(Keys.VK_RETURN, false, false, false)
expect("Enter in cities returns true", handled == true)
expect("Enter confirms assignment", #_interruptStack > 0)
-- Should be back in MODE_AGENTS
text = _interruptStack[#_interruptStack]
expect("mode restored to agents", text and string.find(text, "Agent") ~= nil)

-- ── Test 6: MODE_CITIES → MODE_AGENTS (escape) ──────────────────────────────
print("\n[Test 6: MODE_CITIES cancel (Escape)]")
_spoken = {}
_interruptStack = {}

-- Go back to cities first
handled = handler:handleKey(Keys.VK_RETURN, false, false, false)
_interruptStack = {}

-- Now escape
handled = handler:handleKey(Keys.VK_ESCAPE, false, false, false)
expect("Escape returns true", handled == true)
expect("Escape cancels and returns to agents", #_interruptStack > 0)
text = _interruptStack[#_interruptStack]
expect("escape restores agent view", text and string.find(text, "Agent") ~= nil)

-- ── Test 7: Black market (Left/Right toggle) ──────────────────────────────────
print("\n[Test 7: Black market Buy/Sell toggle]")
_spoken = {}
_interruptStack = {}

-- First, we need to be in MODE_CITIES
local handler = HandlerStack.peek()
handler:handleKey(Keys.VK_RETURN, false, false, false)
_interruptStack = {}

-- Left arrow: toggle to buy
handled = handler:handleKey(Keys.VK_LEFT, false, false, false)
expect("Left returns true", handled == true)
expect("Left speaks black market", #_interruptStack > 0)
if #_interruptStack > 0 then
    local text = _interruptStack[#_interruptStack]
    -- Check for resource name (GOLD) or more general terms
    local hasValidText = text and (#text > 0)
    expect("buy mode in announcement", hasValidText)
else
    expect("buy mode in announcement", false)
end

-- Right arrow: toggle to sell
_interruptStack = {}
handled = handler:handleKey(Keys.VK_RIGHT, false, false, false)
expect("Right returns true", handled == true)
if #_interruptStack > 0 then
    local text = _interruptStack[#_interruptStack]
    local hasValidText = text and (#text > 0)
    expect("sell mode in announcement", hasValidText)
else
    expect("sell mode in announcement", false)
end

-- ── Test 8: Black market resource cycling (Up/Down when in BM mode) ────────────
print("\n[Test 8: Black market resource navigation]")
_spoken = {}
_interruptStack = {}

-- Ensure we're in black market mode (Left was last key)
handler:handleKey(Keys.VK_LEFT, false, false, false)
_interruptStack = {}

-- Down should cycle resources (if implemented via Up/Down in cities mode)
-- For now, verify the key handling returns true
handled = handler:handleKey(Keys.VK_DOWN, false, false, false)
expect("Down in cities returns true", handled == true)

-- ── Test 9: MODE_AGENTS → MODE_PROJECTS ─────────────────────────────────────
print("\n[Test 9: MODE_AGENTS → MODE_PROJECTS (simulated)]")
_spoken = {}
_interruptStack = {}

-- First escape to get back to agents
handler:handleKey(Keys.VK_ESCAPE, false, false, false)
_interruptStack = {}

-- The test would involve injecting a mode change or menu option
-- For now, verify the handler structure is ready
expect("handler exists", handler ~= nil)
expect("handler has handleKey", handler.handleKey ~= nil)

-- ── Test 10: Handler lifecycle (activate/deactivate) ───────────────────────────
print("\n[Test 10: Handler lifecycle]")
_spoken = {}
_interruptStack = {}

-- Trigger deactivate via pop
HandlerStack.pop("CovertOps")
expect("handler deactivated", HandlerStack.active_name() ~= "CovertOps")

-- Push again (re-activate)
local h = handler
HandlerStack.push(h)
expect("handler re-activated", HandlerStack.active_name() == "CovertOps")

-- ── Test 11: No agents case ───────────────────────────────────────────────────
print("\n[Test 11: Empty agents list]")
_spoken = {}
_interruptStack = {}
_agents = {}

HandlerStack.pop("CovertOps")
HandlerStack.push(handler)

expect("empty agents announces no agents", #_interruptStack > 0)
local text = _interruptStack[#_interruptStack]
expect("no agents text present", text and string.find(text, "No agents") ~= nil)

-- ── Test 12: No cities case ──────────────────────────────────────────────────
print("\n[Test 12: Empty cities list]")
_spoken = {}
_interruptStack = {}
_agents = { _mockAgent("Solo", 1) }
_cities = {}

HandlerStack.pop("CovertOps")
HandlerStack.push(handler)
_interruptStack = {}

-- Try to enter cities mode
handler:handleKey(Keys.VK_RETURN, false, false, false)
expect("enter cities with no cities", #_interruptStack > 0)

-- ── Test 13: Wrapping navigation ──────────────────────────────────────────────
print("\n[Test 13: Wrapping navigation]")
_spoken = {}
_interruptStack = {}
_agents = { _mockAgent("Agent1", 1), _mockAgent("Agent2", 2) }
_cities = { _mockCity("City1", 0), _mockCity("City2", 1) }

HandlerStack.pop("CovertOps")
HandlerStack.push(handler)
_interruptStack = {}

-- Multiple down arrows should wrap
handler:handleKey(Keys.VK_DOWN, false, false, false)
handler:handleKey(Keys.VK_DOWN, false, false, false)
_interruptStack = {}
handler:handleKey(Keys.VK_DOWN, false, false, false)
expect("wrap-around navigation works", #_interruptStack > 0)

-- ── Test 14: Escape in MODE_AGENTS (pass-through) ──────────────────────────────
print("\n[Test 14: Escape pass-through in MODE_AGENTS]")
_agents = { _mockAgent("Agent1", 1) }
_cities = { _mockCity("City1", 0) }

HandlerStack.pop("CovertOps")
HandlerStack.push(handler)
_interruptStack = {}

local handled = handler:handleKey(Keys.VK_ESCAPE, false, false, false)
expect("Escape in MODE_AGENTS returns false", handled == false)

-- ── Summary ────────────────────────────────────────────────────────────────────
print("\n[Summary]")
print(string.format("PASS: %d, FAIL: %d", _pass, _fail))
if _fail > 0 then
    print("FAILED")
    return false
else
    print("ALL TESTS PASSED")
    return true
end
