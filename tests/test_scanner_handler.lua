-- ScannerHandler must be speech-free; ScannerNav emits structured events only.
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

print("\n[ScannerHandler architecture]")

local handlerSrc = readFile("src/dlc/UI/InGame/CivBEAccess_ScannerHandler.lua")
expect("grep SpeechPipeline in ScannerHandler -> 0", not handlerSrc:find("SpeechPipeline", 1, true))
expect("grep Speech. in ScannerHandler -> 0", not handlerSrc:find("Speech%.", 1, true))
expect("grep Text.key in ScannerHandler -> 0", not handlerSrc:find("Text%.key", 1, true))
expect("grep speakQueued in ScannerHandler -> 0", not handlerSrc:find("speakQueued", 1, true))
expect("grep speakInterrupt in ScannerHandler -> 0", not handlerSrc:find("speakInterrupt", 1, true))
expect("capturesAllInput false", handlerSrc:find("capturesAllInput = false", 1, true) ~= nil)
expect("onActivate calls ScannerNav.onActivate", handlerSrc:find("ScannerNav.onActivate", 1, true) ~= nil)
expect("HELP_ENTRIES present", handlerSrc:find("HELP_ENTRIES", 1, true) ~= nil)

local navSrc = readFile("src/dlc/UI/InGame/CivBEAccess_ScannerNav.lua")
expect("ScannerNav.emit defined", navSrc:find("function Nav.emit", 1, true) ~= nil)
expect("ScannerNav.getState defined", navSrc:find("function Nav.getState", 1, true) ~= nil)
expect("ScannerNav uses ScannerContext not CivBEMap_Scanner", navSrc:find("CivBEAccess_ScannerContext", 1, true) ~= nil)
expect("ScannerNav does not include CivBEMap_Scanner", not navSrc:find("CivBEMap_Scanner", 1, true))
expect("getCurrentView defined", navSrc:find("function Nav.getCurrentView", 1, true) ~= nil)
expect("Nav emits via Speech.announce only", navSrc:find("Speech.announce", 1, true) ~= nil)
expect("no speakQueued in ScannerNav", not navSrc:find("speakQueued", 1, true))

local scannerSrc = readFile("src/dlc/UI/InGame/CivBEMap_Scanner.lua")
expect("CivBEMap_Scanner has no Speech.announce", not scannerSrc:find("Speech.announce", 1, true))
expect("CivBEMap_Scanner delegates HandleKey", scannerSrc:find("CivBEAccess_ScannerHandler.handleKey", 1, true) ~= nil)

-- Actually dofile the module so the engine-side load is exercised. The text-only
-- greps above missed a real regression where `CivBEAccess_ScannerHandler = true`
-- (boolean) made `local Handler = CivBEAccess_ScannerHandler; Handler.HELP_ENTRIES = ...`
-- throw "attempt to index a boolean value" at load time.
-- HavokScript (Lua 5.1) uses global `unpack`; Lua 5.2+ moved it to table.unpack.
if not unpack then unpack = table.unpack end
if not include then
    -- Standalone-run polyfill: minimum needed for ScannerHandler's three includes
    -- (CivBEAccess_Shared, CivBEAccess_Keys, CivBEAccess_ScannerNav). Each is found
    -- by stem under src/dlc/UI/{Shared,InGame}.
    function include(name)
        for _, dir in ipairs({"src/dlc/UI/Shared", "src/dlc/UI/FrontEnd", "src/dlc/UI/InGame"}) do
            local f = io.open(dir .. "/" .. name .. ".lua", "r")
            if f then f:close(); dofile(dir .. "/" .. name .. ".lua"); return end
        end
        error("include polyfill: not found: " .. name)
    end
end
if not print_orig then
    -- Suppress noisy chained-include prints (Speech / Scanner load lines)
    print_orig = print
    print = function() end
end
CivBEAccess_ScannerHandler = nil   -- defeat the load guard so dofile actually executes
local _ok, _err = pcall(dofile, "src/dlc/UI/InGame/CivBEAccess_ScannerHandler.lua")
print = print_orig   -- restore
expect("ScannerHandler dofile succeeds", _ok)
if not _ok then print("    err: " .. tostring(_err)) end
expect("ScannerHandler module is a table", type(CivBEAccess_ScannerHandler) == "table")
expect("Handler.HELP_ENTRIES is a table", _ok and type(CivBEAccess_ScannerHandler.HELP_ENTRIES) == "table")
expect("Handler.handleKey is callable", _ok and type(CivBEAccess_ScannerHandler.handleKey) == "function")
expect("Handler.getHandler is callable", _ok and type(CivBEAccess_ScannerHandler.getHandler) == "function")

print(string.format("\n[ScannerHandler architecture] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
