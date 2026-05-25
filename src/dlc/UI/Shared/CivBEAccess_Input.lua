-- CivBEAccess_Input.lua — backward-compatibility shim.
-- HandlerStack supersedes this module. All API is forwarded via the
-- `Input = HandlerStack` alias set inside CivBEAccess_HandlerStack.lua.
-- FrontEnd modules that include("CivBEAccess_Input") continue to work
-- unchanged — Input.push/pop/install/active_name all route to HandlerStack.
if Input then return end   -- HandlerStack already loaded (and set Input = HandlerStack)
include("CivBEAccess_HandlerStack")
-- Input = HandlerStack is set by HandlerStack.lua itself; nothing else needed.
