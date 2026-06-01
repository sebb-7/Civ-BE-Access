-- tests/test_screen_base.lua
-- Drives Screen.new with a fake spec through the full lifecycle.
local _pass, _fail = 0, 0
local function expect(desc, cond)
    if cond then print("  PASS  " .. desc); _pass = _pass + 1
    else            print("  FAIL  " .. desc); _fail = _fail + 1 end
end
print("\n[ScreenBase]")

-- Fresh modules
HandlerStack = nil; Input = nil
CivBEAccess_Foreground = nil
CivBEAccess_ScreenIntro = nil
CivBEAccess_ScreenBase  = nil
Screen = nil
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Foreground")
include("CivBEAccess_ScreenIntro")
include("CivBEAccess_ScreenBase")

-- Hook dispatch
local _dispatch = nil
local _real_SIH = ContextPtr.SetInputHandler
ContextPtr.SetInputHandler = function(_, fn) _dispatch = fn end
HandlerStack.install()
ContextPtr.SetInputHandler = _real_SIH

local function fakeSpec(opts)
    opts = opts or {}
    local items = opts.items or {"Alpha","Beta","Gamma"}
    local closed = false
    return {
        name         = opts.name or "Fake",
        titleText    = "Fake screen",
        engineClose  = function() closed = true end,
        buildItems   = function(self) self._items = items; return #items end,
        formatFocused = function(self)
            return (self._items[self:focus()] or "?") .. ", item " .. self:focus() .. " of " .. self:itemCount()
        end,
        selectFocused = function(self) self._selected = self._items[self:focus()] end,
    }, function() return closed end
end

-- Test 1: open with items announces a single speakInterrupt with title+count+first
do
    _spoken = {}
    local spec, isClosed = fakeSpec()
    local s = Screen.new(spec)
    s:open()
    expect("one speak fired on open", #_spoken == 1)
    expect("first text combines title/count/first",
        _spoken[1].text == "Fake screen. 3 items. Alpha, item 1 of 3.")
    expect("first text is speakInterrupt", _spoken[1].interrupt == true)
    s:close()
end

-- Test 2: empty list announces and Escape closes engine
do
    _spoken = {}
    local spec, isClosed = fakeSpec({items={}})
    local s = Screen.new(spec)
    s:open()
    expect("empty announces with Escape hint",
        _spoken[1].text == "Fake screen. Nothing available. Press Escape to close.")
    _dispatch(KeyEvents.KeyDown, 103, 0)  -- Escape (CivBE vk=103)
    expect("empty Escape called engineClose", isClosed() == true)
    s:close()
end

-- Test 3: Up/Down navigate and speak focused
do
    _spoken = {}
    local spec, _ = fakeSpec()
    local s = Screen.new(spec); s:open()
    _dispatch(KeyEvents.KeyDown, 86, 0)  -- Down (CivBE vk=86)
    expect("Down speaks Beta",
        _spoken[#_spoken].text == "Beta, item 2 of 3." and _spoken[#_spoken].interrupt == true)
    _dispatch(KeyEvents.KeyDown, 84, 0)  -- Up (vk=84)
    expect("Up speaks Alpha",
        _spoken[#_spoken].text == "Alpha, item 1 of 3.")
    s:close()
end

-- Test 4: Enter calls selectFocused
do
    local _selected = nil
    local spec, _ = fakeSpec()
    spec.selectFocused = function(self) _selected = self._items[self:focus()] end
    local s = Screen.new(spec); s:open()
    _dispatch(KeyEvents.KeyDown, 102, 0)  -- Enter (vk=102)
    expect("Enter calls selectFocused with focused item", _selected == "Alpha")
    s:close()
end

-- Test 5: Escape always calls engineClose, never just pops
do
    local spec, isClosed = fakeSpec()
    local s = Screen.new(spec); s:open()
    _dispatch(KeyEvents.KeyDown, 103, 0)
    expect("Escape called engineClose", isClosed() == true)
    s:close()
end

-- Test 6: open then close cycle leaves stack without Cycle and Foreground released
do
    local spec, _ = fakeSpec({name="Cycle"})
    local s = Screen.new(spec)
    s:open()
    expect("stack has Cycle on top",   HandlerStack.active_name() == "Cycle")
    s:close()
    -- Don't assert empty stack — prior tests may legitimately have left
    -- handlers behind via paths we don't control. Assert only that OUR
    -- handler was removed.
    local stillContainsCycle = false
    for _, n in ipairs(HandlerStack.snapshot()) do
        if n == "Cycle" then stillContainsCycle = true; break end
    end
    expect("Cycle removed from stack after close", not stillContainsCycle)
    expect("Foreground released",      CivBEAccess_Foreground.current() == nil)
end

print(string.format("\n[ScreenBase] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
