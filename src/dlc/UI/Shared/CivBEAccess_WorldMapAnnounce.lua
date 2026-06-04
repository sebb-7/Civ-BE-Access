-- CivBEAccess_WorldMapAnnounce.lua
-- Single debounced Speech path when leaving DLC-tracked overlays back to the world map.
if CivBEAccess_WorldMapAnnounce then return end
CivBEAccess_WorldMapAnnounce = {}

include("CivBEAccess_Speech")

local DEBOUNCE_MS = 480
local _lastTick = -1e9

local function _nowTick()
    if CivBEAccess and type(CivBEAccess.GetTickCount) == "function" then
        local ok, t = pcall(function() return CivBEAccess.GetTickCount() end)
        if ok and type(t) == "number" then
            return t
        end
    end
    if os and type(os.clock) == "function" then
        return math.floor(os.clock() * 1000)
    end
    return 0
end

--- kind: "city" | "quest_log" | "tech_web" | "game_menu" | string (telemetry only)
function CivBEAccess_WorldMapAnnounce.afterOverlayHide(kind)
    local now = _nowTick()
    if now - _lastTick < DEBOUNCE_MS then
        return
    end
    _lastTick = now

    if kind == "game_menu" then
        Speech.announce("overlay_event", { overlayId = "world_map_announce", eventId = "menu_closed_main_map" }, { queued = true })
        return
    end
    Speech.announce("overlay_event", { overlayId = "world_map_announce", eventId = "main_map" }, { queued = true })
end
