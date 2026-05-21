-- CivBEAccess_DbgNdjson.lua
-- NDJSON telemetry: print (Lua.log → proxy ingest) + append to CivBEAccess_debug files.
if CivBEAccess_DbgNdjson then return end
CivBEAccess_DbgNdjson = true

local SESSION_ID = "c61bd4"
local DIAG_TAG = "ACCESSIBILITY_NDJSON_DIAG"

local function _escField(s)
    local t = tostring(s or "")
    t = t:gsub("\r\n", " "):gsub("\r", " "):gsub("\n", " ")
    return t:gsub("\\", "\\\\"):gsub('"', '\\"')
end

local g_ndjson_diag_once = false

--- hypothesisId, location, message — short ASCII; detail — freeform (escaped).
function CivBEAccess_DbgNdjsonWrite(hypothesisId, location, message, detail)
    local ts = 0
    if math and math.floor and os and os.time then
        ts = math.floor(os.time() * 1000)
    end
    local line = string.format(
        '{"sessionId":"%s","hypothesisId":"%s","location":"%s","message":"%s","timestamp":%d,"data":{"detail":"%s"}}',
        SESSION_ID,
        _escField(hypothesisId),
        _escField(location),
        _escField(message),
        ts,
        _escField(detail))
    -- Routed by proxy monitor into ...\CivBEAccess_debug\lua_ndjson_mirror.ndjson
    -- (does not trigger Tolk: ACCESSIBILITY: speech uses a different substring).
    pcall(print, "ACCESSIBILITY_NDJSON: " .. line)

    -- #region agent log
    local wrote = false
    pcall(function()
        local openfn = io and io.open
        local paths = {}
        if os and type(os.getenv) == "function" then
            local home = os.getenv("USERPROFILE")
            local temp = os.getenv("TEMP") or os.getenv("TMP")
            local myGames =
                "\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth"
            local baseDbg = "\\CivBEAccess_debug\\"
            local root = "\\Documents\\beyond earth\\.claude\\debug-c61bd4.log"
            if home and home ~= "" then
                paths[#paths + 1] =
                    home .. myGames .. baseDbg .. "telemetry_ndjson.ndjson"
                paths[#paths + 1] =
                    home .. myGames .. "\\Logs\\civbeaccess_telemetry.ndjson"
            end
            if temp and temp ~= "" then
                paths[#paths + 1] = temp .. "\\CivBEAccess_telemetry_ndjson.ndjson"
            end
            if home and home ~= "" then paths[#paths + 1] = home .. root end
        end
        local body = line .. "\n"
        if type(openfn) == "function" then
            for i = 1, #paths do
                local f = openfn(paths[i], "a")
                if f then
                    f:write(body)
                    f:close()
                    wrote = true
                end
            end
        end
        if not wrote and not g_ndjson_diag_once then
            g_ndjson_diag_once = true
            pcall(
                print,
                DIAG_TAG .. ': {"reason":"append_failed","had_io_open":"'
                    .. tostring(type(openfn))
                    .. '"}')
        end
    end)
    -- #endregion agent log
end
