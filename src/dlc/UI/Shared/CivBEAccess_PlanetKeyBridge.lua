-- CivBEAccess_PlanetKeyBridge.lua
-- PreGameScreen and SelectPlanet.lua run in different Lua VMs; planet keys cannot
-- call AccSelectPlanetTryKeyDown globally. Prefer proxy CivBEAccess.PublishPlanetSetupKey;
-- fall back to a flat file Havok sandbox can reach (TEMP) then Documents mirrors.
if CivBEAccess_PlanetKeyBridge then return end
CivBEAccess_PlanetKeyBridge = {}

local QUEUE_FILENAME = "planet_setup_vk.queue"
local CONFIRMED_FILENAME = "planet_setup_confirmed.flag"

local function _getenv(name)
    if not (os and type(os.getenv) == "function") then return nil end
    local v = os.getenv(name)
    if v == nil then return nil end
    local s = tostring(v):gsub("%s+$", ""):gsub("^%s+", "")
    if s == "" then return nil end
    return s
end

local function _trimtrailbs(p)
    p = tostring(p or "")
    p = p:gsub("[%s]+$", "")
    while #p > 0 and (p:sub(-1) == "\\" or p:sub(-1) == "/") do p = p:sub(1, -2) end
    return p
end

--- Same order in every Lua VM: PreGame appends to first openable path; drain walks all.
local function _candidateBaseDirs()
    local out = {}
    local function add(p)
        if p and p ~= "" then out[#out + 1] = p end
    end
    local t = _getenv("TEMP") or _getenv("TMP")
    if t then add(_trimtrailbs(t)) end
    local up = _getenv("USERPROFILE")
    if up then
        add(up .. "\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth\\CivBEAccess_debug")
    end
    local hd, hp = _getenv("HOMEDRIVE"), _getenv("HOMEPATH")
    if hd and hp then
        add(
            _trimtrailbs(hd .. hp)
                .. "\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth\\CivBEAccess_debug")
    end
    add(".")
    return out
end

local function _candidateQueuePaths()
    local out = {}
    local bases = _candidateBaseDirs()
    for i = 1, #bases do
        out[#out + 1] = bases[i] .. "\\" .. QUEUE_FILENAME
    end
    return out
end

local function _candidateConfirmedPaths()
    local out = {}
    local bases = _candidateBaseDirs()
    for i = 1, #bases do
        out[#out + 1] = bases[i] .. "\\" .. CONFIRMED_FILENAME
    end
    return out
end

local function _appendVkTo(path, vk)
    local o = io and io.open
    if type(o) ~= "function" then return false, "no_io" end
    local f = o(path, "a")
    if not f then return false, "open_fail" end
    local ok = pcall(function()
        f:write(tostring(vk) .. "\n")
        f:close()
    end)
    if not ok then
        pcall(function() f:close() end)
        return false, "write_close_fail"
    end
    return true, "ok"
end

local function _readTruncate(path)
    local o = io and io.open
    if type(o) ~= "function" then return nil end
    local f = o(path, "r")
    if not f then return nil end
    local payload = f:read("*a")
    f:close()
    if not payload or payload == "" then return nil end
    pcall(function()
        local w = o(path, "w")
        if w then w:close() end
    end)
    return payload
end

--- Try C proxy publish; otherwise append vk to first writable fallback file.
function CivBEAccess_PlanetKeyBridge.publishSetupKey(rawVk)
    local vk = tonumber(rawVk)
    if vk == nil or vk < 1 or vk > 512 then return false, "vk_range" end
    local pub =
        CivBEAccess
        and type(CivBEAccess.PublishPlanetSetupKey) == "function"
            and CivBEAccess.PublishPlanetSetupKey
    if pub then
        local ok, err = pcall(pub, vk)
        if ok then return true, "proxy" end
        return false, ("proxy_err=" .. tostring(err))
    end
    local paths = _candidateQueuePaths()
    if #paths == 0 then return false, "no_queue_candidates" end
    for i = 1, #paths do
        local pth = paths[i]
        local okW, why = _appendVkTo(pth, vk)
        if okW then return true, "file" end
        if i == #paths then return false, ("file_all_failed last=" .. tostring(why)) end
    end
    return false, "file_unexpected"
end

--- Drain every non-empty queue file (covers PreGame writing temp while doc path exists empty).
--- Cross-VM planet confirm flag (SelectPlanet VM sets; PreGame VM reads).
function CivBEAccess_PlanetKeyBridge.setPlanetConfirmed(confirmed)
    local paths = _candidateConfirmedPaths()
    if #paths == 0 then return false end
    if confirmed == true then
        for i = 1, #paths do
            local o = io and io.open
            if type(o) == "function" then
                local f = o(paths[i], "w")
                if f then
                    pcall(function()
                        f:write("1\n")
                        f:close()
                    end)
                    return true
                end
            end
        end
        return false
    end
    for i = 1, #paths do
        pcall(function()
            if os and type(os.remove) == "function" then
                os.remove(paths[i])
            end
        end)
    end
    return true
end

--- Wipe cross-session disk state (proxy also deletes on DLL attach).
function CivBEAccess_PlanetKeyBridge.clearSessionState()
    CivBEAccess_PlanetKeyBridge.setPlanetConfirmed(false)
    if os and type(os.remove) == "function" then
        for _, pth in ipairs(_candidateQueuePaths()) do
            pcall(os.remove, pth)
        end
        for _, pth in ipairs(_candidateConfirmedPaths()) do
            pcall(os.remove, pth)
        end
    end
end

function CivBEAccess_PlanetKeyBridge.readPlanetConfirmed()
    local paths = _candidateConfirmedPaths()
    for i = 1, #paths do
        local o = io and io.open
        if type(o) ~= "function" then break end
        local f = o(paths[i], "r")
        if f then
            local payload = f:read("*a")
            f:close()
            if payload and payload:match("1") then
                return true
            end
        end
    end
    return false
end

function CivBEAccess_PlanetKeyBridge.drainQueuedKeysInto(fnVk)
    if type(fnVk) ~= "function" then return 0 end
    local paths = _candidateQueuePaths()
    local n = 0
    for i = 1, #paths do
        local payload = _readTruncate(paths[i])
        if payload and payload ~= "" then
            for line in payload:gmatch("[^\r\n]+") do
                local v = tonumber(line:match("^%s*(%d+)"))
                if v and v >= 1 and v <= 512 then
                    fnVk(v)
                    n = n + 1
                end
            end
        end
    end
    return n
end
