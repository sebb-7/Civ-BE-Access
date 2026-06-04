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
-- Some FrontEnd popups are pre-created as sibling Lua VMs. They report distinct
-- tostring(ContextPtr) values, so HandlerStack.install(scope) uses explicit
-- logical scopes to let only the first sibling call ContextPtr:SetInputHandler.
-- Firing these events here (early, from Boot) creates them in the engine's
-- LuaEvents registry so popup VMs can safely .Add listeners when they include
-- CivBEAccess_HandlerStack.lua.
pcall(function() LuaEvents.CivBEAccess_InputQuery("__init__") end)
pcall(function() LuaEvents.CivBEAccess_InputClaim("__init__") end)
pcall(function() LuaEvents.CivBEAccess_InputRelease("__init__") end)

-- Planet confirm/queue files live on disk (TEMP + CivBEAccess_debug) and survive
-- a full quit. A stale "confirmed" flag on the 2nd app launch can skew Setup Game
-- even when you always use Setup Game (not Play Now).
pcall(include, "CivBEAccess_PlanetKeyBridge")
pcall(function()
    if CivBEAccess_PlanetKeyBridge and CivBEAccess_PlanetKeyBridge.clearSessionState then
        CivBEAccess_PlanetKeyBridge.clearSessionState()
    end
end)

print("CivBEAccess dev: FrontEnd boot stub loaded (planet bridge session cleared).")
