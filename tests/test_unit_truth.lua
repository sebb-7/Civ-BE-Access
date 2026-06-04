-- UnitTruth reconciliation layer contract.
local _pass, _fail = 0, 0
local function expect(msg, cond)
    if cond then _pass = _pass + 1; print("  PASS  " .. msg)
    else _fail = _fail + 1; print("  FAIL  " .. msg) end
end

function include(name)
    if name == "WorldVisibility" then dofile("src/dlc/UI/Shared/WorldVisibility.lua") end
    if name == "CivBEAccess_Unit" then dofile("src/dlc/UI/InGame/CivBEAccess_Unit.lua") end
    if name == "CivBEAccess_UnitTruth" then dofile("src/dlc/UI/InGame/CivBEAccess_UnitTruth.lua") end
    if name == "CivBEAccess_SystemConsistency" then dofile("src/dlc/UI/Shared/CivBEAccess_SystemConsistency.lua") end
end

print("\n[UnitTruth contract]")

dofile("src/dlc/UI/Shared/WorldVisibility.lua")
dofile("src/dlc/UI/InGame/CivBEAccess_Unit.lua")
dofile("src/dlc/UI/InGame/CivBEAccess_UnitTruth.lua")

Game = { GetActivePlayer = function() return 0 end }
Players = { [0] = { GetTeam = function() return 1 end } }
GameInfo = { Units = { [42] = { Description = "Unit 42" } }, UnitPromotions = {} }
GameInfoActions = {
    [0] = { Visible = true, Type = "MISSION_SLEEP", TextKey = "TXT_KEY_SLEEP" },
    [1] = { Visible = true, Type = "INTERFACEMODE_MOVE_TO", TextKey = "TXT_KEY_MOVE_TO" },
}
Game.CanHandleAction = function(iAction, _, visibleOnly)
    if visibleOnly then return GameInfoActions[iAction] ~= nil end
    return iAction == 0
end

local unit = {
    GetOwner = function() return 0 end,
    GetID = function() return 5 end,
    GetUnitType = function() return 42 end,
    GetMaxHitPoints = function() return 100 end,
    GetDamage = function() return 10 end,
    MovesLeft = function() return 2 end,
    MaxMoves = function() return 2 end,
    GetBaseCombatStrength = function() return 10 end,
    GetBaseRangedCombatStrength = function() return 0 end,
    GetX = function() return 3 end,
    GetY = function() return 4 end,
    IsAutomated = function() return false end,
    IsEmbarked = function() return false end,
    IsFortified = function() return true end,
    IsTrade = function() return false end,
    IsReadyToMove = function() return true end,
}

local raw = CivBEAccess_Unit.rawSnapshot(unit)
expect("raw has no actionsAvailable", raw.actionsAvailable == nil)
expect("raw has hp", raw.hp == 90)

local truth = CivBEAccess_UnitTruth.resolve(unit, nil, 0, 1)
expect("truth snapshot exists", truth and truth.snapshot ~= nil)
expect("derived fortified", truth.derivedState.fortified == true)
expect("actionMask ordered", #truth.actionMask.orderedTypes >= 1)
expect("legality sorted", truth.legality.actions[1].index <= (truth.legality.actions[2] and truth.legality.actions[2].index or 999))

local recs = CivBEAccess_UnitTruth.actionRecords(truth)
expect("action records from truth", #recs >= 1)

-- Five-turn consistency: embark, automation, promotion flag, action mask stability.
local states = {
    { embarked = false, automated = false, canPromote = false },
    { embarked = true,  automated = false, canPromote = false },
    { embarked = true,  automated = true,  canPromote = false },
    { embarked = false, automated = true,  canPromote = true },
    { embarked = false, automated = false, canPromote = true },
}
local gen0 = CivBEAccess_UnitTruth.getGeneration()
include("CivBEAccess_SystemConsistency")
Consistency.bumpEpoch()
expect("generation bumps with epoch", CivBEAccess_UnitTruth.getGeneration() > gen0)

for turn, st in ipairs(states) do
    unit.IsEmbarked = function() return st.embarked end
    unit.IsAutomated = function() return st.automated end
    unit.CanPromote = function() return st.canPromote end
    local t = CivBEAccess_UnitTruth.resolve(unit, nil, 0, 1)
    expect("turn " .. turn .. " embarked sync", t.derivedState.embarked == st.embarked)
    expect("turn " .. turn .. " automated sync", t.derivedState.automated == st.automated)
    expect("turn " .. turn .. " canPromote sync", t.derivedState.canPromote == st.canPromote)
    expect("turn " .. turn .. " snapshot canPromote", t.snapshot.canPromote == st.canPromote)
    expect("turn " .. turn .. " action mask stable", #t.actionMask.orderedTypes >= 1)
end

print(string.format("\n[UnitTruth] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
