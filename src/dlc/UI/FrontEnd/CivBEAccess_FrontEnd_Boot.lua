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

-- Bootstrap the cross-VM install-mutex LuaEvents for the FrontEnd context.
-- FrontEnd pre-creates multiple sibling Lua VMs per popup that all share one
-- C++ ContextPtr. All call HandlerStack.install(); only the first must call
-- ContextPtr:SetInputHandler or the UIManager preprocessor list corrupts.
-- Firing these events here (early, from Boot) creates them in the engine's
-- LuaEvents registry so popup VMs can safely .Add listeners when they include
-- CivBEAccess_HandlerStack.lua.
pcall(function() LuaEvents.CivBEAccess_InputQuery("__init__") end)
pcall(function() LuaEvents.CivBEAccess_InputClaim("__init__") end)

print("CivBEAccess dev: FrontEnd boot stub loaded.")
