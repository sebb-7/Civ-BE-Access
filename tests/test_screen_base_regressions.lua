-- tests/test_screen_base_regressions.lua
-- Locks the three bugs observed in the 2026-05-31 session trace:
--   (1) Escape on EconOverview pops handler but does NOT close the engine popup.
--   (2) Empty Virtues popup with capturesAllInput swallows all input silently.
--   (3) TechTree intro speech is cancelled by the focused-tech announcement.
-- Each test fails today and passes after the matching migration task.

local _pass = 0
local _fail = 0
local function expect(desc, cond)
    if cond then print("  PASS  " .. desc); _pass = _pass + 1
    else            print("  FAIL  " .. desc); _fail = _fail + 1 end
end
print("\n[ScreenBase regressions]")

-- Each individual test lives in Tasks 0.2 / 0.3 / 0.4 below.

-- ── Bug 1: Escape on EconOverview must close the engine popup ────────────────
do
    -- Reset modules
    HandlerStack = nil
    Input        = nil
    include("CivBEAccess_HandlerStack")

    -- Stub the global the EconOverview file looks up at file load time
    OnClose = nil
    local _closedByEngine = false
    OnClose = function() _closedByEngine = true end

    -- Capture dispatch
    local _dispatch = nil
    local _real_SIH = ContextPtr.SetInputHandler
    ContextPtr.SetInputHandler = function(_, fn) _dispatch = fn end
    HandlerStack.install()
    ContextPtr.SetInputHandler = _real_SIH

    -- Load the file under test (it auto-registers ShowHideHandler etc.)
    -- We just need the handler installed on the stack.
    package.loaded["CivBEAccess_EconomicOverviewAccess"] = nil
    CivBEAccess_EconomicOverviewAccess = nil
    include("CivBEAccess_EconomicOverviewAccess")

    -- Drive the show path so the handler pushes
    if type(ShowHideHandler) == "function" then ShowHideHandler(false, false) end

    -- Send Escape (CivBE vk=103)
    _dispatch(KeyEvents.KeyDown, 103, 0)

    expect("Escape on EconOverview calls engine OnClose", _closedByEngine == true)
end

-- ── Bug 2: Empty Virtues popup must announce and remain audibly escapable ────
do
    HandlerStack = nil
    Input        = nil
    include("CivBEAccess_HandlerStack")

    -- Reset speech capture
    _spoken = {}

    -- Stub UIManager.DequeuePopup so the engine-close path is observable.
    -- VirtuesPopup closes via UIManager:DequeuePopup(ContextPtr), not OnClose().
    local _closed = false
    if UIManager == nil then UIManager = {} end
    local _origDQP = UIManager.DequeuePopup
    UIManager.DequeuePopup = function(self, ctx) _closed = true end

    -- Force the player virtue list to be empty by stubbing Game / Players minimally
    -- (the production polyfills in tests/run.lua already provide enough; we just
    -- need to confirm the announce-on-empty contract).
    package.loaded["CivBEAccess_VirtuesPopupAccess"] = nil
    CivBEAccess_VirtuesPopupAccess = nil
    include("CivBEAccess_VirtuesPopupAccess")

    -- Drive the popup-shown event with an empty virtue list (polyfill GameInfo
    -- briefly so the build loop runs without crashing).
    pcall(function()
        Events.SerialEventGameMessagePopup.Fire({
            Type = ButtonPopupTypes and ButtonPopupTypes["BUTTONPOPUP_CHOOSEPOLICY"]
        })
    end)

    local sawEmptyAnnouncement = false
    for _, s in ipairs(_spoken) do
        if s.kind == "speak"
           and s.text:find("Nothing")
           and s.text:find("Escape") then
            sawEmptyAnnouncement = true; break
        end
    end
    expect("Empty Virtues announces 'Nothing... Escape to close'", sawEmptyAnnouncement)

    -- Drive Escape and confirm engine close is called
    local _dispatch = nil
    local _real_SIH = ContextPtr.SetInputHandler
    ContextPtr.SetInputHandler = function(_, fn) _dispatch = fn end
    HandlerStack.install()
    ContextPtr.SetInputHandler = _real_SIH
    if _dispatch then _dispatch(KeyEvents.KeyDown, 103, 0) end
    expect("Escape on empty Virtues calls engine close", _closed == true)

    -- Restore UIManager.DequeuePopup so this stub doesn't leak into other tests
    UIManager.DequeuePopup = _origDQP
end

-- ── Bug 3: TechTree intro speech must not be cancelled by focused-tech speak ─
do
    HandlerStack = nil; Input = nil
    include("CivBEAccess_HandlerStack")

    _spoken = {}
    OnClose = function() end

    package.loaded["CivBEAccess_TechTreeAccess"] = nil
    CivBEAccess_TechTreeAccess = nil
    include("CivBEAccess_TechTreeAccess")
    -- GameReady is what gates the push; fire it then drive show.
    pcall(function() LuaEvents.CivBEAccess_GameReady.Fire() end)
    if type(ShowHideHandler) == "function" then ShowHideHandler(false, false) end

    -- After open, the very first speech utterance must be ONE speakInterrupt that
    -- contains both the title and the first tech — not a queued+interrupt pair.
    local interruptCount = 0
    local queuedCount    = 0
    local firstText      = nil
    for _, s in ipairs(_spoken) do
        if s.kind == "speak" then
            if firstText == nil then firstText = s.text end
            if s.interrupt then interruptCount = interruptCount + 1
            else                  queuedCount    = queuedCount    + 1 end
        end
    end

    expect("TechTree first utterance contains 'Technology Web'",
           firstText ~= nil and firstText:find("Technology Web") ~= nil)
    expect("TechTree opens with exactly one speak (no queue+interrupt race)",
           (interruptCount + queuedCount) == 1)
end

print(string.format("\n[ScreenBase regressions] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
