-- Test file for CivBEAccess_DiplomacyCornerAccess.lua
-- Tests Fear/Respect stage lookup and announcement composition

-- Include the Speech and Keys modules for dependency injection
include("CivBEAccess_Speech")
include("CivBEAccess_Keys")

-- Mock GameInfo.Stages for testing
local _original_stages = GameInfo.Stages
GameInfo.Stages = setmetatable({}, {
    __index = function(_, stageID)
        local stageLookup = {
            [0] = { Type = "STAGE_TERROR", UIOrder = 0 },
            [1] = { Type = "STAGE_FEAR", UIOrder = 1 },
            [2] = { Type = "STAGE_NERVOUS", UIOrder = 2 },
            [3] = { Type = "STAGE_NEUTRAL", UIOrder = 3 },
            [4] = { Type = "STAGE_RESPECT", UIOrder = 4 },
            [5] = { Type = "STAGE_ESTEEM", UIOrder = 5 },
            [6] = { Type = "STAGE_CONTEMPT", UIOrder = 0 },
            [7] = { Type = "STAGE_DISRESPECT", UIOrder = 1 },
        }
        return stageLookup[stageID]
    end
})

-- Mock Players for testing Fear/Respect lookups
local _original_players = Players
Players = setmetatable({}, {
    __index = function(_, pid)
        return {
            GetNameKey = function() return "TXT_KEY_CIV_" .. tostring(pid) end,
            GetName = function() return "Civ" .. tostring(pid) end,
            GetFearStage = function(_, observer_id)
                if pid == 1 and observer_id == 0 then return 0 end   -- Terror
                if pid == 2 and observer_id == 0 then return 2 end   -- Nervous
                return nil
            end,
            GetRespectStage = function(_, observer_id)
                if pid == 1 and observer_id == 0 then return 5 end   -- Esteem
                if pid == 2 and observer_id == 0 then return 3 end   -- Neutral
                return nil
            end,
            GetTeam = function() return pid end,
            IsTurnActive = function() return true end,
        }
    end
})

-- Mock Game API
Game = {
    GetActivePlayer = function() return 0 end,
}

-- Mock Locale for text conversion
Locale = {
    ConvertTextKey = function(k) return k end,
    Lookup = function(k) return k end,
}

-- ── Test section ──────────────────────────────────────────────────────────
local section_name = "DiploCorner Fear/Respect"
print("\n[" .. section_name .. "]")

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

-- Load the module under test
include("CivBEAccess_DiplomacyCornerAccess")

-- Test 1: Stage type to label conversion
local fear_label = DiplomacyCornerAccess and DiplomacyCornerAccess.stageTypeToLabel and
    DiplomacyCornerAccess.stageTypeToLabel("STAGE_TERROR")
expect("stageTypeToLabel converts STAGE_TERROR to Terror",
    fear_label == "Terror")

-- Test 2: Stage type to label for STAGE_ESTEEM
local respect_label = DiplomacyCornerAccess and DiplomacyCornerAccess.stageTypeToLabel and
    DiplomacyCornerAccess.stageTypeToLabel("STAGE_ESTEEM")
expect("stageTypeToLabel converts STAGE_ESTEEM to Esteem",
    respect_label == "Esteem")

-- Test 3: Unknown stage type handling
local unknown_label = DiplomacyCornerAccess and DiplomacyCornerAccess.stageTypeToLabel and
    DiplomacyCornerAccess.stageTypeToLabel("STAGE_UNKNOWN")
expect("stageTypeToLabel returns original type string for unknown",
    unknown_label == "STAGE_UNKNOWN")

-- Test 4: Fear/Respect lookup returns readable labels
local ok, fear_and_respect = pcall(function()
    if DiplomacyCornerAccess and DiplomacyCornerAccess.getFearAndRespectLabels then
        return DiplomacyCornerAccess.getFearAndRespectLabels(1, 0)  -- Player 1, observer 0
    end
end)
expect("getFearAndRespectLabels returns two values",
    ok and fear_and_respect ~= nil)

if ok and fear_and_respect then
    expect("getFearAndRespectLabels returns Terror for fear stage 0",
        fear_and_respect.fear == "Terror")
    expect("getFearAndRespectLabels returns Esteem for respect stage 5",
        fear_and_respect.respect == "Esteem")
end

-- Test 5: Announcement composition
local ok2, announcement = pcall(function()
    if DiplomacyCornerAccess and DiplomacyCornerAccess.composeAnnouncementForSponsor then
        return DiplomacyCornerAccess.composeAnnouncementForSponsor(1)  -- Player 1
    end
end)
expect("composeAnnouncementForSponsor returns a string",
    ok2 and type(announcement) == "string")

if ok2 and announcement then
    expect("announcement includes sponsor name",
        announcement:find("Civ1") ~= nil)
    expect("announcement includes Fear label",
        announcement:find("Terror") ~= nil)
    expect("announcement includes Respect label",
        announcement:find("Esteem") ~= nil)
    expect("announcement has correct format (Fear before Respect)",
        announcement:find("Fear") and announcement:find("Respect") and
        announcement:find("Fear") < announcement:find("Respect"))
end

-- Test 6: Nil stage handling (player without fear/respect)
local ok3, far = pcall(function()
    if DiplomacyCornerAccess and DiplomacyCornerAccess.getFearAndRespectLabels then
        return DiplomacyCornerAccess.getFearAndRespectLabels(99, 0)  -- Non-existent player
    end
end)
expect("getFearAndRespectLabels handles nil stages gracefully",
    ok3 and far ~= nil)

if ok3 and far then
    expect("nil fear stage returns empty/nil",
        far.fear == nil or far.fear == "")
    expect("nil respect stage returns empty/nil",
        far.respect == nil or far.respect == "")
end

-- Restore originals
GameInfo.Stages = _original_stages
Players = _original_players

-- ── Summary ───────────────────────────────────────────────────────────
print(string.format("\n%s: %d passed, %d failed\n", section_name, _pass, _fail))
if _fail > 0 then os.exit(1) end
