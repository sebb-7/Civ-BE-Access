-- CivBEAccess_ScreenIntro.lua
-- Build the single-utterance opening string for an overview screen.
-- One speak per open. Never two speak calls (queued+interrupt cancels itself).
if CivBEAccess_ScreenIntro then return end
CivBEAccess_ScreenIntro = {}

local function _plural(n, singular, plural)
    if n == 1 then return singular end
    return plural
end

--- spec fields:
---   title     (string, required) — e.g. "Economic overview"
---   count     (integer, required) — items available right now
---   firstItem (string, required when count > 0) — full formatted first item
---   emptyText (string, optional, default "Nothing available") — when count == 0
function CivBEAccess_ScreenIntro.build(spec)
    if type(spec) ~= "table" or type(spec.title) ~= "string" or spec.title == "" then
        error("ScreenIntro.build: spec.title is required")
    end
    local count = tonumber(spec.count) or 0
    if count > 0 then
        local item = spec.firstItem or ""
        return string.format("%s. %d %s. %s",
            spec.title, count, _plural(count, "item", "items"), item)
    end
    local empty = spec.emptyText or "Nothing available"
    return spec.title .. ". " .. empty .. ". Press Escape to close."
end
