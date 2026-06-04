-- EventStream normalization and GameEvents gateway contract.
local _pass, _fail = 0, 0
local function expect(msg, cond)
    if cond then _pass = _pass + 1; print("  PASS  " .. msg)
    else _fail = _fail + 1; print("  FAIL  " .. msg) end
end

local function readFile(path)
    local f = io.open(path, "r")
    if not f then return "" end
    local s = f:read("*a")
    f:close()
    return s
end

print("\n[EventStream architecture]")

local streamSrc = readFile("src/dlc/UI/InGame/CivBEAccess_EventStream.lua")
local speechSrc = readFile("src/dlc/UI/InGame/CivBEAccess_EventSpeech.lua")
local gameSrc = readFile("src/dlc/UI/InGame/CivBEAccess_GameEvents.lua")
local popupSrc = readFile("src/dlc/UI/InGame/CivBEAccess_EventPopupService.lua")

expect("EventStream has no Speech.announce", not streamSrc:find("Speech.announce", 1, true))
expect("EventStream has no speakInterrupt", not streamSrc:find("speakInterrupt", 1, true))
expect("EventStream uses WorldVisibility", streamSrc:find("WorldVisibility", 1, true) ~= nil)
expect("EventStream.emit defined", streamSrc:find("function ES.emit", 1, true) ~= nil)
expect("EventStream.emitBatch defined", streamSrc:find("function ES.emitBatch", 1, true) ~= nil)
expect("EventStream.emitTurnTransition defined", streamSrc:find("function ES.emitTurnTransition", 1, true) ~= nil)
expect("EventStream dedupe", streamSrc:find("function ES.isDuplicate", 1, true) ~= nil)
expect("EventSpeech consumes via announce", speechSrc:find("Speech.announce", 1, true) ~= nil)
expect("GameEvents has no Speech.announce", not gameSrc:find("Speech.announce", 1, true))
expect("GameEvents calls EventStream", gameSrc:find("EventStream", 1, true) ~= nil)
expect("EventPopupService unchanged gateway", popupSrc:find("Speech.announce", 1, true) ~= nil)

print("\n[EventStream runtime]")

function include(name)
    if name == "CivBEAccess_Shared" then dofile("src/dlc/UI/Shared/CivBEAccess_Shared.lua") end
    if name == "WorldVisibility" then dofile("src/dlc/UI/Shared/WorldVisibility.lua") end
    if name == "CivBEAccess_Speech" then dofile("src/dlc/UI/FrontEnd/CivBEAccess_Speech.lua") end
    if name == "CivBEAccess_Unit" then dofile("src/dlc/UI/InGame/CivBEAccess_Unit.lua") end
    if name == "CivBEAccess_UnitTruth" then dofile("src/dlc/UI/InGame/CivBEAccess_UnitTruth.lua") end
    if name == "CivBEAccess_EventStream" then dofile("src/dlc/UI/InGame/CivBEAccess_EventStream.lua") end
    if name == "CivBEAccess_EventSpeech" then dofile("src/dlc/UI/InGame/CivBEAccess_EventSpeech.lua") end
end

dofile("src/dlc/UI/Shared/CivBEAccess_Shared.lua")
dofile("src/dlc/UI/Shared/WorldVisibility.lua")
dofile("src/dlc/UI/FrontEnd/CivBEAccess_Speech.lua")

Game = { GetActivePlayer = function() return 0 end, GetGameTurn = function() return 5 end }
Players = { [0] = { GetTeam = function() return 1 end, GetUnitByID = function() return nil end } }
Map = {
    GetPlot = function() return { GetPlotIndex = function() return 1 end, IsVisible = function() return true end, IsRevealed = function() return true end } end,
    GetPlotByIndex = function() return Map.GetPlot() end,
}
Locale = { ConvertTextKey = function(k) return k end }
GameInfo = { Technologies = { [3] = { Description = "Tech Three" } }, Buildings = {} }

include("CivBEAccess_EventStream")

local consumed = {}
EventStream.setConsumer(function(evt) consumed[#consumed + 1] = evt end)
EventStream.resetDedupe()

EventStream.emit({
    eventType = "test",
    speechKind = "player_turn",
    payload = { turn = 5 },
    priority = 10,
    dedupeKey = "turn:5",
})
expect("emit delivers one event", #consumed == 1)
expect("normalized speechKind", consumed[1].speechKind == "player_turn")
expect("has sequence", type(consumed[1].sequence) == "number")

consumed = {}
EventStream.resetDedupe()
EventStream.emit({
    eventType = "test_dup_a",
    speechKind = "player_turn_end",
    payload = {},
    dedupeKey = "dup:test:1",
})
EventStream.emit({
    eventType = "test_dup_b",
    speechKind = "player_turn_end",
    payload = {},
    dedupeKey = "dup:test:1",
})
expect("dedupe suppresses repeat", #consumed == 1)

EventStream.resetDedupe()
consumed = {}
EventStream.emitTurnTransition("start")
expect("turn batch emits", #consumed >= 1)
expect("turn batch structured", consumed[1].eventType == "turn_start")
expect("last turn batch cached", EventStream.getLastTurnBatch() and #EventStream.getLastTurnBatch() >= 1)

table.sort(consumed, EventStream.compare)
expect("deterministic ordering by priority", consumed[1].priority <= (consumed[#consumed].priority or 99))

print(string.format("\n[EventStream] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
