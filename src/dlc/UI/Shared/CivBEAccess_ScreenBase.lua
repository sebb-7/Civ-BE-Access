-- CivBEAccess_ScreenBase.lua
-- Constructor for accessible overlay screens. Wires HandlerStack, Foreground,
-- ModalOpen events, intro speech, empty-list audible fallback, and the canonical
-- Escape path (always: engineClose → return true). Subclasses provide only the
-- screen-specific functions (buildItems / formatFocused / engineClose / titleText).
-- There is no onEscape hook — the base owns Escape so the "popup-stays-visible"
-- bug class is structurally impossible.
if CivBEAccess_ScreenBase then return end
CivBEAccess_ScreenBase = {}

include("CivBEAccess_Shared")
include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Foreground")
include("CivBEAccess_ScreenIntro")
if TRACE_LOAD then TRACE_LOAD("ScreenBase") end

-- Optional include — WorldMapAnnounce is InGame-only. FrontEnd overlays don't
-- need afterOverlayHide; pcall the include so this base loads in any VM.
pcall(include, "CivBEAccess_WorldMapAnnounce")

-- Use a renamed local so the bare `Screen = ...` assignment below resolves to
-- a GLOBAL (which is how subclasses reference Screen.new). CivBE's HavokScript
-- UI VMs do not expose `_G` (HandlerStack's INSTALL_PROBE logs `globals=noG`),
-- so the previous `_G.Screen = Screen` crashed at file load and prevented every
-- migrated overlay from registering.
local _ScreenClass = {}
_ScreenClass.__index = _ScreenClass
CivBEAccess_ScreenBase = _ScreenClass
Screen = _ScreenClass   -- global alias used by subclasses: `Screen.new({...})`

local function _required(spec, key, kind)
    if type(spec[key]) ~= kind then
        error(string.format("Screen.new: spec.%s must be a %s", key, kind), 3)
    end
end

-- Normalize item text: ensure it ends with a period so ScreenIntro and
-- speakFocused always produce grammatically complete sentences.
local function _ensurePeriod(text)
    if type(text) ~= "string" or text == "" then return text end
    local last = text:sub(-1)
    if last == "." or last == "!" or last == "?" then return text end
    return text .. "."
end

function Screen.new(spec)
    if type(spec) ~= "table" then error("Screen.new: spec table required", 2) end
    _required(spec, "name",          "string")
    _required(spec, "titleText",     "string")
    _required(spec, "engineClose",   "function")
    _required(spec, "buildItems",    "function")
    _required(spec, "formatFocused", "function")

    local self = setmetatable({
        _spec   = spec,
        _focus  = 1,
        _count  = 0,
        _pushed = false,
        _handler = nil,
    }, Screen)

    -- Build the HandlerStack handler that the dispatch loop sees.
    self._handler = {
        name             = spec.name,
        capturesAllInput = spec.capturesAllInput and true or false,
        onActivate       = function() end,    -- the base does activation in open()
        onDeactivate     = function() end,    -- and teardown in close()
        handleKey        = function(_, nk, ctrl, shift, alt)
            return self:_dispatchKey(nk, ctrl, shift, alt)
        end,
    }
    return self
end

-- ── public lifecycle ──────────────────────────────────────────────────────────

function Screen:open()
    if self._pushed then return end
    pcall(function() LuaEvents.CivBEAccess_ModalOpen(true) end)
    CivBEAccess_Foreground.claim(self._spec.name, function() self:_forcedClose() end)
    HandlerStack.push(self._handler)
    self._pushed = true
    self:rebuild()
    self:_speakIntro()
end

function Screen:close()
    if not self._pushed then return end
    if self._spec.onTeardown then pcall(self._spec.onTeardown, self) end
    HandlerStack.pop(self._spec.name)
    CivBEAccess_Foreground.release(self._spec.name)
    pcall(function() LuaEvents.CivBEAccess_ModalOpen(false) end)
    local key = self._spec.afterHideKey or string.lower(self._spec.name)
    if CivBEAccess_WorldMapAnnounce and CivBEAccess_WorldMapAnnounce.afterOverlayHide then
        pcall(CivBEAccess_WorldMapAnnounce.afterOverlayHide, key)
    end
    self._pushed = false
end

-- Foreground-triggered close (a different screen claimed foreground).
-- Calls engineClose so the popup visually goes away, AND close() so the
-- handler stack / Foreground claim / ModalOpen accounting are released —
-- otherwise event-driven popups (Virtues, Production, etc.) keep their
-- handler on top of the stack after their engine popup has been dismissed,
-- which makes the next overlay's input route to a ghost handler.
function Screen:_forcedClose()
    pcall(self._spec.engineClose)
    self:close()
end

-- ── public helpers for subclasses ─────────────────────────────────────────────

function Screen:focus()      return self._focus end
function Screen:itemCount()  return self._count end
function Screen:setFocus(i)
    if self._count == 0 then self._focus = 1; return end
    if i < 1 then i = self._count end
    if i > self._count then i = 1 end
    self._focus = i
end

function Screen:rebuild()
    local ok, n = pcall(self._spec.buildItems, self)
    if not ok then
        print("ACCESSIBILITY: ERROR Screen[" .. self._spec.name .. "] buildItems: " .. tostring(n))
        self._count = 0
    else
        self._count = tonumber(n) or 0
    end
    if self._focus > self._count then self._focus = math.max(1, self._count) end
    if self._focus < 1 then self._focus = 1 end
end

function Screen:speakFocused()
    if self._count == 0 then return end
    local ok, text = pcall(self._spec.formatFocused, self)
    if not ok then
        print("ACCESSIBILITY: ERROR Screen[" .. self._spec.name .. "] formatFocused: " .. tostring(text))
        return
    end
    Speech.announce("overlay_event", { overlayId = "screen_base", eventId = "dynamic", payload = { expr = _ensurePeriod(text) } })
end

-- ── internal ──────────────────────────────────────────────────────────────────

function Screen:_speakIntro()
    local first = nil
    if self._count > 0 and not self._spec.introSkipFirstItem then
        local ok, t = pcall(self._spec.formatFocused, self)
        if ok then first = _ensurePeriod(t) end
    end
    local text = CivBEAccess_ScreenIntro.build({
        title     = self._spec.titleText,
        count     = self._count,
        firstItem = first,
        emptyText = self._spec.emptyText,
    })
    Speech.announce("overlay_event", { overlayId = "screen_base", eventId = "speech_line", payload = { text = text } })
end

local function _callOrDefault(spec, key, default, self)
    if type(spec[key]) == "function" then return spec[key](self) end
    return default(self)
end

function Screen:_dispatchKey(nk, ctrl, shift, alt)
    -- Escape is owned by the base. Always: engineClose → consume.
    if KeyIsEsc(nk) then
        pcall(self._spec.engineClose)
        self:close()
        return true
    end

    -- Navigation. Defaults speak focused item; grid screens override.
    if KeyIsUp(nk) then
        if self._count > 0 then self:setFocus(self._focus - 1) end
        _callOrDefault(self._spec, "onUp", function(s) s:speakFocused() end, self)
        return true
    end
    if KeyIsDown(nk) then
        if self._count > 0 then self:setFocus(self._focus + 1) end
        _callOrDefault(self._spec, "onDown", function(s) s:speakFocused() end, self)
        return true
    end
    if KeyIsLeft(nk) then
        _callOrDefault(self._spec, "onLeft", function(s) s:speakFocused() end, self)
        return true
    end
    if KeyIsRight(nk) then
        _callOrDefault(self._spec, "onRight", function(s) s:speakFocused() end, self)
        return true
    end
    if KeyIsSlash(nk) then
        self:speakFocused()
        return true
    end
    if KeyIsEnter(nk) then
        if self._spec.selectFocused and self._count > 0 then
            pcall(self._spec.selectFocused, self)
        end
        return true
    end

    -- Subclass extra keys (filter mode, sub-dialogs, screen-specific shortcuts).
    if self._spec.onExtraKey then
        local ok, ret = pcall(self._spec.onExtraKey, self, nk, ctrl, shift, alt)
        if ok and ret == true then return true end
    end

    return false
end
