-- Global coverage completion pass: speech routing, scanner labels, GameEvents hooks.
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

local function listLuaUnder(dir)
    local out = {}
    local function walk(base)
        local p = io.popen('dir /s /b "' .. base:gsub("/", "\\") .. '\\*.lua" 2>nul')
        if not p then return end
        for line in p:lines() do
            if line:lower():match("%.lua$") then
                out[#out + 1] = line:gsub("\\", "/")
            end
        end
        p:close()
    end
    walk(dir)
    if #out == 0 then
        -- fallback: known roots
        for _, sub in ipairs({ "Shared", "FrontEnd", "InGame" }) do
            local root = dir .. "/" .. sub
            local f = io.open(root, "r")
            if f then
                f:close()
                walk(root)
            end
        end
    end
    return out
end

local function stripComments(line)
    local code = line:gsub("%-%-%[%[.-%]%]", ""):gsub("%-%-.*$", "")
    return code
end

local function countDirectSpeechCalls(root)
    local violations = {}
    local files = listLuaUnder(root)
    if #files == 0 then
        for _, rel in ipairs({
            "src/dlc/UI/Shared",
            "src/dlc/UI/FrontEnd",
            "src/dlc/UI/InGame",
        }) do
            for _, f in ipairs(listLuaUnder(rel)) do
                files[#files + 1] = f
            end
        end
    end
    local patterns = {
        { "speakInterrupt%(", "Speech.speakInterrupt(" },
        { "speakQueued%(", "Speech.speakQueued(" },
        { "SpeakAccessible%(", "SpeakAccessible(" },
    }
    for _, path in ipairs(files) do
        local norm = path:gsub("\\", "/")
        if not norm:find("src/dlc/", 1, true) then goto continue end
        if norm:find("CivBEAccess_Speech.lua", 1, true) then goto continue end
        local body = readFile(path)
        if body == "" then goto continue end
        local lineNo = 0
        for line in body:gmatch("[^\r\n]+") do
            lineNo = lineNo + 1
            local code = stripComments(line)
            for _, pat in ipairs(patterns) do
                if code:find(pat[1]) then
                    violations[#violations + 1] = norm .. ":" .. lineNo .. " " .. pat[2]
                end
            end
        end
        ::continue::
    end
    return violations
end

print("\n[Global coverage: speech routing]")
local viol = countDirectSpeechCalls("src/dlc/UI")
expect("no speakInterrupt/speakQueued/SpeakAccessible outside Speech.lua", #viol == 0)
if #viol > 0 then
    for i = 1, math.min(8, #viol) do
        print("    " .. viol[i])
    end
end

local speechSrc = readFile("src/dlc/UI/FrontEnd/CivBEAccess_Speech.lua")
local scannerSrc = readFile("src/dlc/UI/InGame/CivBEMap_Scanner.lua")
local intentSrc = readFile("src/dlc/UI/InGame/CivBEMap_ScannerIntent.lua")
local navSrc = readFile("src/dlc/UI/InGame/CivBEAccess_ScannerNav.lua")
local gameEvtSrc = readFile("src/dlc/UI/InGame/CivBEAccess_GameEvents.lua")
local msgBufSrc = readFile("src/dlc/UI/InGame/CivBEAccess_MessageBuffer.lua")

local requiredCategories = {
    "my_units", "my_cities", "resources", "stations", "enemy_units",
    "improvements", "expedition_sites", "orbital_coverage", "orbital_influence",
    "neutral_units", "intent",
}
for _, cat in ipairs(requiredCategories) do
    expect("scanner_category label for " .. cat,
        speechSrc:find(cat .. " =", 1, true) ~= nil)
end

local placeholderReasons = {}
for reason in scannerSrc:gmatch('_placeholder%("([^"]+)"%)') do
    placeholderReasons[reason] = true
end
for reason in intentSrc:gmatch('no_" %.%. subcategoryId') do end
placeholderReasons["no_settler_sites"] = true
placeholderReasons["no_worker_actions"] = true
for reason, _ in pairs(placeholderReasons) do
    expect("scanner_placeholder speech for " .. reason,
        speechSrc:find(reason .. " =", 1, true) ~= nil)
end

expect("ScannerNav empty subcategory emits nav", navSrc:find("empty = true", 1, true) ~= nil)
expect("GameEvents has no Speech.announce", not gameEvtSrc:find("Speech.announce", 1, true))
expect("GameEvents delegates to EventStream", gameEvtSrc:find("EventStream", 1, true) ~= nil)
expect("EventStream exists", readFile("src/dlc/UI/InGame/CivBEAccess_EventStream.lua") ~= "")
expect("EventStream no Speech.announce", not readFile("src/dlc/UI/InGame/CivBEAccess_EventStream.lua"):find("Speech.announce", 1, true))
expect("EventStream turn batch", readFile("src/dlc/UI/InGame/CivBEAccess_EventStream.lua"):find("emitTurnTransition", 1, true) ~= nil)
expect("EventSpeech bridge", readFile("src/dlc/UI/InGame/CivBEAccess_EventSpeech.lua"):find("EventSpeech.consume", 1, true) ~= nil)
expect("SystemConsistency module", readFile("src/dlc/UI/Shared/CivBEAccess_SystemConsistency.lua") ~= "")
expect("EventSpeech uses Consistency.shouldSpeak", readFile("src/dlc/UI/InGame/CivBEAccess_EventSpeech.lua"):find("shouldSpeak", 1, true) ~= nil)
expect("ActionCollector resolveTruth", readFile("src/dlc/UI/Shared/CivBEAccess_ActionCollector.lua"):find("resolveTruth", 1, true) ~= nil)
expect("MessageBuffer hooks Speech.announce", msgBufSrc:find("function Speech.announce", 1, true) ~= nil)
expect("CivBEMap_Scanner.categoryBuilders present", scannerSrc:find("function CivBEMap_Scanner.categoryBuilders", 1, true) ~= nil)
expect("ScannerIntent registers backend", intentSrc:find("registerBackend", 1, true) ~= nil)

print(string.format("\n[Global coverage] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
