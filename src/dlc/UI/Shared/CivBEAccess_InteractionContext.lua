-- CivBEAccess_InteractionContext.lua
-- Lightweight interaction ownership stack for future deterministic input routing.
-- Speech hook only today — push/pop records do not yet gate WorldView routing.
if CivBEAccess_InteractionContext then return end
CivBEAccess_InteractionContext = {}

include("CivBEAccess_Speech")

local Ctx = CivBEAccess_InteractionContext

local _stack = {}

function Ctx.push(tag, meta)
    table.insert(_stack, { tag = tag, meta = meta, tick = (CivBEAccess and CivBEAccess.GetTickCount and CivBEAccess.GetTickCount()) or 0 })
    if Speech and Speech.logDev then
        Speech.logDev("CTX push " .. tostring(tag))
    end
end

function Ctx.pop(expectedTag)
    local top = _stack[#_stack]
    if not top then return nil end
    if expectedTag and top.tag ~= expectedTag and Speech and Speech.logDev then
        Speech.logDev("CTX pop mismatch want=" .. tostring(expectedTag) .. " top=" .. tostring(top.tag))
    end
    _stack[#_stack] = nil
    if Speech and Speech.logDev then
        Speech.logDev("CTX pop " .. tostring(top.tag))
    end
    return top
end

function Ctx.peek()
    return _stack[#_stack]
end

function Ctx.depth()
    return #_stack
end

function Ctx.clear()
    _stack = {}
    if Speech and Speech.logDev then
        Speech.logDev("CTX clear")
    end
end

print("CivBEAccess dev: InteractionContext loaded.")
