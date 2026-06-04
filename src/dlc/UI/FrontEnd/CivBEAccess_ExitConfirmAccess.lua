-- CivBEAccess_ExitConfirmAccess.lua
-- Keyboard access for the Exit Game confirmation dialog.
-- Injected into assets\UI\FrontEnd\ExitConfirm.lua.
-- Alt+F4 already fires Events.UserRequestClose → OnExitGame which shows this dialog.
-- This module adds: Enter = Yes (quit), Y = Yes, N/Escape = No (cancel).
if CivBEAccess_ExitConfirmAccess then return end
CivBEAccess_ExitConfirmAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Input")
include("CivBEAccess_Keys")

local _origShowHide = OnShowHide

function OnShowHide(isHide, isInit)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, isHide, isInit)
        if not ok then
            print("ACCESSIBILITY: ERROR ExitConfirm ShowHide: " .. tostring(err))
        end
    end
    if not isHide then
        Input.install("FrontEnd.ExitConfirm")
        Input.push(_onKey, "ExitConfirm")
        Speech.announce("overlay_event", { overlayId = "exit_confirm_access", eventId = "quit_game_enter_to_confirm_escape_to_cancel" }, { queued = true })
    else
        Input.pop("ExitConfirm")
    end
end
ContextPtr:SetShowHideHandler(OnShowHide)

-- _onKey defined before ShowHideHandler reference so Lua can forward-ref it.
-- (Lua closures capture by upvalue reference so definition order doesn't matter.)
function _onKey(key)
    if KeyIsEnter(key) then
        -- Enter = Yes, quit the game.
        local ok, err = pcall(OnYes)
        if not ok then
            print("ACCESSIBILITY: ERROR ExitConfirm OnYes: " .. tostring(err))
        end
    elseif KeyIsEsc(key) then
        -- Escape = No, cancel.
        local ok, err = pcall(OnNo)
        if not ok then
            print("ACCESSIBILITY: ERROR ExitConfirm OnNo: " .. tostring(err))
        end
    end
end
