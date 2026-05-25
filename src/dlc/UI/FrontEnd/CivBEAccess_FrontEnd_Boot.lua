-- FrontEnd context boot stub (included from FrontEnd.lua via be_injector.py).
--
-- Do NOT wrap FrontEnd ShowHideHandler here. That handler fires before the MainMenu
-- popup runs Modding.ActivateAllowedDLC(), which can reload UI mid-callback and
-- corrupt the Lua stack (EXCEPTION_ACCESS_VIOLATION in lua_iscfunction).
--
-- Proxy status and keyboard setup are announced from CivBEAccess_MainMenu
-- (defer-after-show, one frame after ActivateAllowedDLC completes).
if CivBEAccess_FrontEnd_Boot then return end
CivBEAccess_FrontEnd_Boot = true

print("CivBEAccess dev: FrontEnd boot stub loaded.")
