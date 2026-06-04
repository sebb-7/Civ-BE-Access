-- CivBEMap_ScannerCore.lua
-- Registers scanner backends (intent layer, future probes) into category list.
if CivBEMap_ScannerCore then return end
CivBEMap_ScannerCore = {}

local Core = CivBEMap_ScannerCore
local _backends = {}

function Core.registerBackend(backend)
    if not backend then return end
    for _, b in ipairs(_backends) do
        if b == backend then return end
    end
    _backends[#_backends + 1] = backend
end

function Core.categoryEntries(baseCategories)
    local out = {}
    if baseCategories then
        for _, c in ipairs(baseCategories) do
            out[#out + 1] = c
        end
    end
    for _, backend in ipairs(_backends) do
        local catId = backend.categoryId or backend.category
        local buildFn = backend.build or backend.buildSubcategories
        if catId and buildFn then
            out[#out + 1] = { categoryId = catId, build = buildFn }
        end
    end
    return out
end

print("CivBEAccess dev: CivBEMap_ScannerCore loaded.")
