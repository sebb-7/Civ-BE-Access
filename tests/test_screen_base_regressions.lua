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

    -- Send Escape (CivBE vk=108)
    _dispatch(KeyEvents.KeyDown, 108, 0)

    expect("Escape on EconOverview calls engine OnClose", _closedByEngine == true)
end

print(string.format("\n[ScreenBase regressions] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
