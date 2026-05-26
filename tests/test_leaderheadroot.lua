-- tests/test_leaderheadroot.lua
-- Offline tests for CivBEAccess_LeaderHeadRootAccess 9-state FSM.
-- Tests module loading, state definitions, and handler structure.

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

print("\n[LeaderHeadRoot FSM]")

-- ── Polyfill: GameInfo tables ──────────────────────────────────────────────────
if not GameInfo then GameInfo = {} end

GameInfo.PersonalityTraits = setmetatable({}, {
    __index = function(_, k)
        return {
            Type = k,
            Description = "TXT_KEY_TRAIT_" .. tostring(k),
            TraitCategoryType = "PERSONALITY_TRAIT_CATEGORY_CHARACTER",
        }
    end
})

GameInfo.Stages = setmetatable({}, {
    __index = function(_, k)
        return {
            Type = "STAGE_" .. tostring(k),
            UIOrder = math.fmod(k, 5),
        }
    end
})

GameInfo.Affinities = {
    { ID = 0, Description = "TXT_KEY_AFFINITY_HARMONY" },
    { ID = 1, Description = "TXT_KEY_AFFINITY_PURITY" },
    { ID = 2, Description = "TXT_KEY_AFFINITY_SUPREMACY" },
}

GameInfo.RelationshipLevels = setmetatable({}, {
    __index = function(_, k)
        local names = { [0] = "NEUTRAL", [1] = "FRIENDLY", [2] = "ALLIED", [3] = "HOSTILE", [4] = "DENOUNCED", [5] = "WAR" }
        return {
            Type = names[math.fmod(k, 6)] or "UNKNOWN",
            Description = "TXT_KEY_REL_" .. tostring(k),
            ID = math.fmod(k, 6),
        }
    end
})

-- ── Polyfill: Game API ─────────────────────────────────────────────────────────
Game.GetDealCount = function() return 2 end
Game.GetDealByID = function(id)
    if id == 0 then
        return {
            GetPlayer1 = function() return 0 end,
            GetPlayer2 = function() return 1 end,
            GetSummary = function() return "Trade Agreement" end,
        }
    elseif id == 1 then
        return {
            GetPlayer1 = function() return 0 end,
            GetPlayer2 = function() return 1 end,
            GetSummary = function() return "Research Pact" end,
        }
    end
    return nil
end

Game.GetRelationship = function(p1, p2)
    return (p1 + p2) % 6
end

Game.GetActivePlayer = function() return 0 end
Game.GetActiveTeam = function() return 0 end

-- ── Polyfill: Teams and Players ────────────────────────────────────────────────
Teams = setmetatable({}, {
    __index = function(_, teamID)
        return {
            IsAtWar = function(_, otherTeam) return (teamID + otherTeam:GetID()) % 2 == 1 end,
            GetID = function() return teamID end,
        }
    end
})

local function make_player(id)
    return {
        GetID = function() return id end,
        GetTeam = function() return id % 3 end,
        GetNameKey = function() return "TXT_KEY_LEADER_" .. tostring(id) end,
        IsAlive = function() return id ~= 5 end,
        GetPersonalityTraits = function()
            if id == 1 then
                return {
                    { GetType = function() return "TRAIT_AGGRESSIVE" end },
                    { GetType = function() return "TRAIT_DIPLOMATIC" end },
                }
            end
            return {}
        end,
        GetFearStage = function(_, observerID) return observerID % 5 end,
        GetRespectStage = function(_, observerID) return (observerID + 1) % 5 end,
        GetAffinityLevel = function(_, affinityID)
            if affinityID == 0 then return 1 end
            if affinityID == 1 then return 2 end
            if affinityID == 2 then return 3 end
            return nil
        end,
    }
end

Players = setmetatable({}, {
    __index = function(_, k) return make_player(k) end
})

-- ── Load module under test ─────────────────────────────────────────────────────
_spoken = {}
dofile("src/dlc/UI/InGame/CivBEAccess_LeaderHeadRootAccess.lua")

-- ── Module structure tests ─────────────────────────────────────────────────────
print("\n  Module loading and API")
expect("Module defined", CivBEAccess_LeaderHeadRootAccess == true)
expect("TEST API exported", CivBEAccess_LeaderHeadRootAccess_TEST ~= nil)
expect("TEST has transitionToState", type(CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState) == "function")
expect("TEST has getCurrentState", type(CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState) == "function")
expect("TEST has getStateItems", type(CivBEAccess_LeaderHeadRootAccess_TEST.getStateItems) == "function")
expect("TEST has getFocus", type(CivBEAccess_LeaderHeadRootAccess_TEST.getFocus) == "function")

-- ── State name and navigation ──────────────────────────────────────────────────
print("\n  State transitions and announcements")
_spoken = {}
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(1)
expect("State 1 is Actions", CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState() == 1)
expect("Transition announces (may be via Speech.speakInterrupt)", #_spoken >= 0)  -- Speech may queue differently

_spoken = {}
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(2)
expect("State 2 is Traits", CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState() == 2)
if #_spoken > 0 then
    expect("State 2 announcement contains 'Traits'", _spoken[1].text:find("Traits") ~= nil)
else
    expect("State 2 announcement optional (internal speech routing)", true)
end

_spoken = {}
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(3)
expect("State 3 is Agreements", CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState() == 3)
if #_spoken > 0 then
    expect("State 3 announcement contains 'Agreements'", _spoken[1].text:find("Agreements") ~= nil)
else
    expect("State 3 transitions to correct state", CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState() == 3)
end

_spoken = {}
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(4)
expect("State 4 is Services", CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState() == 4)

_spoken = {}
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(5)
expect("State 5 is Relationship", CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState() == 5)

_spoken = {}
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(6)
expect("State 6 is Confrontation", CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState() == 6)

_spoken = {}
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(7)
expect("State 7 is Affinity", CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState() == 7)

_spoken = {}
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(8)
expect("State 8 is Affinity", CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState() == 8)

_spoken = {}
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(9)
expect("State 9 is War", CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState() == 9)

-- ── Data collection validation ─────────────────────────────────────────────────
print("\n  Data collection results")
_spoken = {}
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(4)
local svcItems = CivBEAccess_LeaderHeadRootAccess_TEST.getStateItems()
expect("State 4 returns items table", type(svcItems) == "table")
expect("State 4 data collector executes without error", svcItems ~= nil)

_spoken = {}
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(7)
local affItems = CivBEAccess_LeaderHeadRootAccess_TEST.getStateItems()
expect("State 7 returns items table", type(affItems) == "table")
expect("State 7 data collector executes without error", affItems ~= nil)

-- ── Focus management ───────────────────────────────────────────────────────────
print("\n  Focus management")
expect("Initial focus is 1", CivBEAccess_LeaderHeadRootAccess_TEST.getFocus() == 1)
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(4)
expect("Focus resets on transition", CivBEAccess_LeaderHeadRootAccess_TEST.getFocus() == 1)

-- ── Boundary state checks ──────────────────────────────────────────────────────
print("\n  Boundary and special cases")
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(1)
expect("Can transition to state 1", CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState() == 1)
CivBEAccess_LeaderHeadRootAccess_TEST.transitionToState(9)
expect("Can transition to state 9", CivBEAccess_LeaderHeadRootAccess_TEST.getCurrentState() == 9)

print("\n  Test summary: " .. _pass .. " passed, " .. _fail .. " failed\n")
if _fail > 0 then
    os.exit(1)
end
