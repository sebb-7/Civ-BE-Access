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

print(string.format("\n[ScreenBase regressions] %d pass, %d fail", _pass, _fail))
if _fail > 0 then os.exit(1) end
