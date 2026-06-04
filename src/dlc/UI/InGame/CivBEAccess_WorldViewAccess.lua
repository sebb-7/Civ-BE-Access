-- CivBEAccess_WorldViewAccess.lua
-- Keyboard navigation for the world view: map cursor, surveyor, bookmarks,
-- unit action menu, unit quick-actions, end turn.
--
-- Key map mirrors Civ V Access (see CivBEAccess_CivVKeyRegistry for full table):
--   Q E A D Z C / numpad 7 9 4 6 1 3 — move cursor one hex
--   S / numpad 5 — units on cursor tile
--   W / numpad 8 — tile yields
--   X / numpad 2 — tile combat detail
--   1-4 — city info tiers on a city tile
--   Enter — activate tile
--   Shift+S — distance to capital; Ctrl+S — jump cursor to capital
--   Shift+W/X — surveyor radius +/-
--   Shift+Q/A/Z/E/D/C — surveyor yields/resources/terrain/own/enemy/cities
--   Ctrl+0-9 — save bookmark; Shift+0-9 — jump; Alt+0-9 — speak vector
--   Tab — unit action menu; Alt+Q/E/A/D/Z/C — move selected unit
--   Shift+F1 — toggle verbose vs concise accessibility narration
--   Space / Ctrl+Space — end turn (blocked turns announce and open research/production choosers when applicable)
--   Ctrl+Shift+Space — force end turn
--   Ctrl+/Shift/plain/Alt + PgUp/PgDn — map scanner categories / subcategories /
--     items / instances (CivBEMap_Scanner.lua); Home/End cursor jump+distance;
--     Ctrl+F filter; Backspace restores cursor after scanner jump only.
--   Ctrl+Shift+D — fear/respect readout for every met civilization
--   Ctrl+Alt+D — open diplomacy overview (same popup as diplomacy HUD)
--
-- Uses direct InputHandler wrap so modifier keys (UIManager:GetControl/Shift/Alt)
-- stay correct. PLANETFALL is handled first; CivBEAccess_Targeting runs before other
-- non-SELECTION modes so MOVE_TO confirm Enter is not lost to the vanilla handler.
if CivBEAccess_WorldViewAccess then return end
CivBEAccess_WorldViewAccess = true

include("CivBEAccess_Shared")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_KeyProbe")
include("CivBEAccess_Keys")
TRACE_LOAD("WorldView")
include("CivBEAccess_CivVKeyRegistry")
include("CivBEAccess_MapCursor")
include("CivBEMap_Scanner")
include("CivBEAccess_ScannerContext")
include("CivBEAccess_ScannerNav")
include("CivBEAccess_ScannerHandler")
include("CivBEAccess_OverlayRouting")
include("CivBEAccess_Speech")
include("CivBEAccess_AccessibilityTextService")
include("CivBEAccess_BaseMenu")
include("CivBEAccess_Targeting")
include("CivBEAccess_UnitActions")
_acc_unit_actions     = _acc_unit_actions or {}
_acc_action_cursor    = _acc_action_cursor or 0
_acc_action_menu_open = false
_acc_menu_depth       = _acc_menu_depth or "root"
_acc_menu_group_idx   = _acc_menu_group_idx or 1
_acc_action_groups    = _acc_action_groups or {}
-- Toggle: when true, MapCursor.moveDirection (called from the QEADZC hex
-- block in _baselineHandler.handleKey) appends "<x>, <y>" via speakQueued
-- after the normal terrain glance. Toggle on/off with Alt+K. Bare K reads
-- the current cursor coordinates regardless of the toggle.
_acc_announce_coords  = _acc_announce_coords or false

local VK_OEM_PERIOD = 190
local VK_OEM_COMMA = 188
local VK_DECIMAL = 110

local function _isPeriodWp(wp)
    local n = KeyNorm(wp)
    if n == VK_OEM_PERIOD or n == VK_DECIMAL or n == 190 or n == 110 then return true end
    if Keys then
        if Keys.VK_OEM_PERIOD and wp == Keys.VK_OEM_PERIOD then return true end
        if Keys.PERIOD and wp == Keys.PERIOD then return true end
    end
    return false
end

local function _isCommaWp(wp)
    local n = KeyNorm(wp)
    if n == VK_OEM_COMMA or n == 188 then return true end
    if Keys then
        if Keys.VK_OEM_COMMA and wp == Keys.VK_OEM_COMMA then return true end
        if Keys.COMMA and wp == Keys.COMMA then return true end
    end
    return false
end

local function _openPopupType(popupConst, data)
    if not ButtonPopupTypes or not CivBEAccess_OverlayRouting then return false end
    local t = ButtonPopupTypes[popupConst]
    if not t then return false end
    return CivBEAccess_OverlayRouting.openPopup(t, data or {})
end

local function _tryForceEndTurn()
    local tried = false
    for _, gid in ipairs({ "CONTROL_FORCEENDTURN", "CONTROL_FORCE_END_TURN", "CONTROL_FORCE_ENDTURN" }) do
        local ok, t = pcall(function() return GameInfoTypes[gid] end)
        if ok and t then
            tried = true
            pcall(function() Game.DoControl(t) end)
            break
        end
    end
    if not tried then
        pcall(function() if OnEndTurnClicked then OnEndTurnClicked() end end)
    end
end

--- City id for production popup when end-turn is blocked (head-selected city is often nil).
local function _cityIdNeedingProduction(player)
    if not player then return -1 end
    local ok, cid = pcall(function()
        if UI and UI.GetHeadSelectedCity then
            local head = UI.GetHeadSelectedCity()
            if head and head.GetID and (not head.IsPuppet or not head:IsPuppet()) then
                if head.IsProductionProcess and not head:IsProductionProcess() then
                    return head:GetID()
                end
            end
        end
        for city in player:Cities() do
            if city and (not city.IsPuppet or not city:IsPuppet()) then
                if city.IsProductionProcess and not city:IsProductionProcess() then
                    return city:GetID()
                end
            end
        end
        return -1
    end)
    if ok and cid and cid >= 0 then return cid end
    return -1
end

local function _tryOpenChooserForEndTurnBlocker(btype, noBlock)
    if btype == noBlock or not ButtonPopupTypes or not Events or not Events.SerialEventGameMessagePopup then
        return
    end
    local pid = nil
    pcall(function() pid = Game.GetActivePlayer() end)
    if pid == nil then return end
    local player = Players and Players[pid]
    pcall(function()
        if EndTurnBlockingTypes.ENDTURN_BLOCKING_RESEARCH and btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_RESEARCH then
            Events.SerialEventGameMessagePopup({
                Type = ButtonPopupTypes.BUTTONPOPUP_CHOOSETECH,
                Data1 = pid,
                Data2 = -1,
                Data3 = -1,
                Option1 = false,
                Option2 = false,
            })
        elseif EndTurnBlockingTypes.ENDTURN_BLOCKING_PRODUCTION and btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_PRODUCTION then
            local cid = _cityIdNeedingProduction(player)
            Events.SerialEventGameMessagePopup({
                Type = ButtonPopupTypes.BUTTONPOPUP_CHOOSEPRODUCTION,
                Data1 = cid,
                Data2 = -1,
                Data3 = -1,
                Option1 = false,
                Option2 = false,
            })
        elseif EndTurnBlockingTypes.ENDTURN_BLOCKING_POLICY and btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_POLICY then
            Events.SerialEventGameMessagePopup({
                Type = ButtonPopupTypes.BUTTONPOPUP_CHOOSEPOLICY,
                Data1 = pid,
                Data2 = -1,
                Data3 = -1,
                Option1 = false,
                Option2 = false,
            })
        end
    end)
end

local function _endTurnWithBlockerReadout()
    local player = Players and Players[Game.GetActivePlayer()]
    if not player or not player.IsTurnActive or not player:IsTurnActive() then
        return
    end
    local noBlock = EndTurnBlockingTypes and EndTurnBlockingTypes.NO_ENDTURN_BLOCKING_TYPE or 0
    local btype = noBlock
    pcall(function() btype = player:GetEndTurnBlockingType() end)
    if btype ~= noBlock and EndTurnBlockingTypes then
        if btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_PRODUCTION then
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "choose_production" })
        elseif btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_RESEARCH then
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "choose_research" })
        elseif btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_PLANETFALL then
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "select_a_landing_site" })
        elseif btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_POLICY then
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "choose_virtue" })
        elseif btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_UNIT_PROMOTION then
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "unit_can_be_promoted" })
        elseif btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_UNITS
            or btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_UNIT_NEEDS_ORDERS
            or btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_STACKED_UNITS then
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "unit_needs_orders" })
        elseif btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_QUEST_PROMPT then
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "quest_decision_pending" })
        elseif btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_UNIT_UPGRADE_PROMPT then
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "unit_upgrade_pending" })
        elseif btype == EndTurnBlockingTypes.ENDTURN_BLOCKING_FREE_AFFINITY_LEVEL then
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "choose_affinity_bonus" })
        else
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "cannot_end_turn_yet_resolve_the_pending_decision_first" })
        end
        _tryOpenChooserForEndTurnBlocker(btype, noBlock)
    elseif btype == noBlock then
        Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "ending_turn" }, { queued = true })
    end
    if OnEndTurnClicked then
        pcall(OnEndTurnClicked)
    else
        pcall(function() Game.DoControl(GameInfoTypes.CONTROL_ENDTURN) end)
    end
end

local _origInput = InputHandler   -- capture vanilla InGame.lua InputHandler

-- ── Cross-context modal state ──────────────────────────────────────────────────
-- _activeModal: name string when a non-queued overlay (e.g. "DiplomacyState") is
-- active; nil otherwise. Non-queued overlays cannot receive key events themselves
-- (no InputHandler + no QueuePopup), so WorldView forwards nav keys to them via
-- LuaEvents.CivBEAccess_NavKey. Queued popups (TechTree, TradeRoute, QuestLog, etc.)
-- run in their own Lua contexts and receive keys directly from C++ routing.
-- _modalCount: incremented by ALL overlays via CivBEAccess_ModalOpen; used as a
-- guard to suppress cursor/camera movement while any overlay is visible.
local _activeModal = nil
local _modalCount  = 0

-- Set by AdvisorsAccess / AdvisorInfoAccess listeners when they consume a key.
ACCBE_AdvisorPanelConsumed = ACCBE_AdvisorPanelConsumed or false
ACCBE_AdvisorInfoConsumed  = ACCBE_AdvisorInfoConsumed  or false

local function _forwardAdvisorKeys(nk, ctrl, shift, alt)
    if _activeModal == "AdvisorInfo" and LuaEvents and LuaEvents.AccAdvisorInfoKey then
        ACCBE_AdvisorInfoConsumed = false
        pcall(function() LuaEvents.AccAdvisorInfoKey(nk, ctrl, shift, alt) end)
        if ACCBE_AdvisorInfoConsumed then return true end
    end
    local panelOpen = false
    pcall(function()
        if type(IsAdvisorDisplayOpen) == "function" then
            panelOpen = IsAdvisorDisplayOpen()
        end
    end)
    if (panelOpen or _activeModal == "Advisors") and LuaEvents and LuaEvents.AccAdvisorPanelKey then
        ACCBE_AdvisorPanelConsumed = false
        pcall(function() LuaEvents.AccAdvisorPanelKey(nk, ctrl, shift, alt) end)
        if ACCBE_AdvisorPanelConsumed then return true end
    end
    return false
end

pcall(function()
    LuaEvents.CivBEAccess_ModalActive.Add(function(modalName)
        _activeModal = (modalName and modalName ~= "") and modalName or nil
        TRACE("WorldView", "MODAL_ACTIVE", "modal=%s", tostring(_activeModal))
    end)
end)

pcall(function()
    LuaEvents.CivBEAccess_ModalOpen.Add(function(isOpen)
        if isOpen then
            _modalCount = _modalCount + 1
        else
            _modalCount = math.max(0, _modalCount - 1)
        end
        TRACE("WorldView", "MODAL_COUNT", "count=%d", _modalCount)
    end)
end)

-- ── UnitActionMenu handler ────────────────────────────────────────────────────
-- This menu is Lua-only — the engine has no popup to close, so we must
-- handle Escape and Enter ourselves. Do NOT set passthroughEsc here:
-- letting Escape escape the loop sends it to the engine, which has no
-- idea what UnitActionMenu is, so nothing closes. Instead we route the
-- keypress to CivBEAccess_BaseMenu.handleKey which maps VK_ESCAPE →
-- Menu.back() (closes the menu) and VK_RETURN → activate the focused item.
local _unitMenuHandler = {
    name             = "UnitActionMenu",
    capturesAllInput = true,

    onActivate = function(self)
        _acc_action_menu_open = true
        TRACE("WorldView", "MENU_PUSH", "open")
    end,

    onDeactivate = function(self)
        _acc_action_menu_open = false
        TRACE("WorldView", "MENU_POP", "closed")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        if not (CivBEAccess_BaseMenu and CivBEAccess_BaseMenu.isOpen and CivBEAccess_BaseMenu.isOpen()) then
            HandlerStack.pop("UnitActionMenu")
            return false
        end
        local mods = { ctrl = ctrl, shift = shift, alt = alt }
        if CivBEAccess_BaseMenu.handleKey(nk, mods) then return true end
        -- Defensive: if BaseMenu somehow didn't recognise Escape (e.g. between
        -- close-animation and re-open), still drop the handler so the player
        -- isn't trapped. capturesAllInput swallows everything else.
        if KeyIsEsc(nk) then
            if CivBEAccess_BaseMenu.back then pcall(CivBEAccess_BaseMenu.back) end
            HandlerStack.pop("UnitActionMenu")
            return true
        end
        return false
    end,
}

-- ── TargetSelector handler ────────────────────────────────────────────────────
-- Same reasoning as UnitActionMenu: Lua-only mode, engine cannot close it.
-- Escape must call Targeting.cancel() (or equivalent) via the Targeting module.
local _targetHandler = {
    name             = "TargetSelector",
    capturesAllInput = true,

    onActivate = function(self)
        TRACE("WorldView", "TARGET_PUSH", "active")
    end,

    onDeactivate = function(self)
        TRACE("WorldView", "TARGET_POP", "done")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        if not (CivBEAccess_Targeting and CivBEAccess_Targeting.isActive
                and CivBEAccess_Targeting.isActive()) then
            HandlerStack.pop("TargetSelector")
            return false
        end
        local mods = { ctrl = ctrl, shift = shift, alt = alt }
        if CivBEAccess_Targeting.handleKey(nk, mods) then return true end
        -- Defensive Escape: cancel targeting and drop the handler.
        if KeyIsEsc(nk) then
            if CivBEAccess_Targeting.cancel then pcall(CivBEAccess_Targeting.cancel) end
            HandlerStack.pop("TargetSelector")
            return true
        end
        return false
    end,
}

-- Helper: push UnitActionMenu handler (called from baseline when Tab opens menu)
local function _pushUnitMenu()
    if HandlerStack.active_name() ~= "UnitActionMenu" then
        HandlerStack.push(_unitMenuHandler)
    end
end

-- Helper: push TargetSelector handler (called from UnitActions when targeting
-- starts, via the global _acc_wv_pushTarget). If targeting was launched from
-- the unit action menu, fully close that menu and drop its handler so it does
-- not capture keys when targeting ends. Targeting.enter() must already have run
-- (TargetSelector.handleKey checks Targeting.isActive()).
local function _pushTarget()
    pcall(function()
        if CivBEAccess_BaseMenu and CivBEAccess_BaseMenu.close then
            CivBEAccess_BaseMenu.close()   -- no label: silent, Targeting already announced
        end
    end)
    HandlerStack.removeByName("UnitActionMenu")
    if HandlerStack.active_name() ~= "TargetSelector" then
        HandlerStack.push(_targetHandler)
    end
end

-- ── WorldViewBaseline handler ─────────────────────────────────────────────────
-- Contains the existing flat InputHandler logic. capturesAllInput=false so
-- unhandled keys fall through to the vanilla InGame handler via _origInput.
local _baselineHandler = {
    name             = "WorldViewBaseline",
    capturesAllInput = false,

    handleKey = function(self, nk, ctrl, shift, alt)
        if CivBEAccess_KeyProbe and CivBEAccess_KeyProbe.checkToggle(nk, ctrl, shift, alt) then return true end
        local mods  = { ctrl = ctrl, shift = shift, alt = alt }
        local _wpnEarly = nk

        -- ── Non-queued overlay: forward nav keys via LuaEvent ─────────────────────
        -- DiplomacyState_Actions.lua has no InputHandler and is not a queued popup.
        -- While it is visible, WorldView is still the active key receiver.
        -- Forward Up/Down/Enter/Slash/Tab as named events; consume them (return true)
        -- so the map cursor and camera do not also move. Escape passes to C++.
        if _activeModal then
            local _wpn = tonumber(nk) or -1
            local keyName = nil
            if     _wpn == 38 or _wpn == 84 then keyName = "up"
            elseif _wpn == 40 or _wpn == 86 then keyName = "down"
            elseif _wpn == 37 or _wpn == 83 then keyName = "left"
            elseif _wpn == 39 or _wpn == 85 then keyName = "right"
            elseif KeyIsEnter(_wpn)
                   then keyName = "enter"
            elseif nk == Keys.VK_OEM_2 or _wpn == 191 then keyName = "slash"
            elseif _wpn == 9                            then keyName = "tab"
            end
            if keyName then
                TRACE("WorldView", "NAV_FORWARD", "modal=%s key=%s", _activeModal, keyName)
                pcall(function() LuaEvents.CivBEAccess_NavKey(keyName) end)
                return true
            end
            -- Escape: pass to engine (C++ closes the overlay)
            if KeyIsEsc(_wpn) then
                return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
            end
            -- All other keys: suppress (don't move cursor/camera while overlay active)
            return true
        end

        local mode = nil
        pcall(function() mode = UI.GetInterfaceMode() end)

        -- ── PLANETFALL mode (before modal guard) ─────────────────────────────────
        -- Advisor article uses CivBEAccess_ModalOpen; a stale _modalCount must not
        -- block landing-site arrows after Thank you dismisses the panel.
        if InterfaceModeTypes and mode == InterfaceModeTypes.INTERFACEMODE_PLANETFALL then
            if KeyIsEsc(nk) then
                return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
            end
            if AccPlanetfallKeyDown then
                local ok, result = pcall(AccPlanetfallKeyDown, nk, 0)
                if ok and result then return true end
            end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- Advisor panel / article popups run in separate Lua VMs; route keys here.
        if _forwardAdvisorKeys(nk, ctrl, shift, alt) then return true end

        -- ── Queued-popup guard: arrows must not reach cursor while any overlay open ─
        -- Queued popups (TechTree, EconOverview, etc.) run in separate Lua contexts and
        -- handle their own keys. If WorldView somehow also receives an arrow during a
        -- queued popup (C++ transition artefact), suppress it rather than moving the
        -- map camera. Space (end turn) still passes through so Escape/menu keys work.
        if _modalCount > 0 then
            local _wpn2 = tonumber(nk) or -1
            if _wpn2 == 37 or _wpn2 == 38 or _wpn2 == 39 or _wpn2 == 40
               or _wpn2 == 83 or _wpn2 == 84 or _wpn2 == 85 or _wpn2 == 86 then
                return true  -- consume: popup context handles this in its own Lua state
            end
            -- All other keys: pass to original handler (Escape, camera, etc.)
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- Pass all other non-SELECTION modes to the original handler.
        if mode ~= nil and InterfaceModeTypes
                and mode ~= InterfaceModeTypes.INTERFACEMODE_SELECTION then
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- Escape on the bare map: open the in-game pause menu. The vanilla
        -- engine InputHandler does NOT recognise this keyboard's Escape (103),
        -- so passing it to _origInput did nothing (the menu never opened).
        -- Fire the same event vanilla fires (InGame.lua line 86:
        -- Events.SerialEventShowInGameMenu()) directly.
        if KeyIsEsc(nk) then
            local ok = pcall(function() Events.SerialEventShowInGameMenu() end)
            if ok then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Shift+F1: toggle verbose vs concise speech (detail / help appendices) ─
        if nk == Keys.VK_F1 and shift and not ctrl and not alt then
            if AccessibilityTextService then
                local wantConcise = AccessibilityTextService.isVerboseTier()
                AccessibilityTextService.setVerbosityTier(wantConcise and "concise" or "verbose")
                Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "dynamic", payload = { expr = wantConcise and "Concise narration." or "Detailed narration." } })
            end
            return true
        end

        local _isSpace = (Keys and nk == Keys.VK_SPACE) or _wpnEarly == 32

        -- ── Ctrl+Shift+Space: force end turn ──────────────────────────────────────
        if _isSpace and ctrl and shift then
            local player = Players[Game.GetActivePlayer()]
            if player and player:IsTurnActive() then
                Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "force_end_turn" })
                _tryForceEndTurn()
            end
            return true
        end

        -- ── Ctrl+Space or plain Space: end turn + blocker speech + chooser routing ─
        if _isSpace and not shift and ((ctrl and not alt) or (not ctrl and not alt)) then
            _endTurnWithBlockerReadout()
            return true
        end

        -- ── Alt+Space: leave for engine / text fields ─────────────────────────────
        if _isSpace then
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Message buffer: [ / ] step; Ctrl+[ / Ctrl+] jump ────────────────────
        -- VK 219 = [ (VK_OEM_4), VK 221 = ] (VK_OEM_6)
        if MessageBuffer then
            local _wpn = tonumber(nk) or -1
            if not shift and not alt then
                if _wpn == 219 then   -- [
                    if ctrl then MessageBuffer.oldest() else MessageBuffer.prev() end
                    return true
                end
                if _wpn == 221 then   -- ]
                    if ctrl then MessageBuffer.newest() else MessageBuffer.next() end
                    return true
                end
            end
        end

        -- ── Slash: selected unit summary ──────────────────────────────────────────
        if nk == Keys.VK_OEM_2 or nk == 191 then
            if ctrl and not shift and not alt then
                if CivBEAccess_UnitActions.recenterSelectedUnit() then return true end
            end
            if CivBEAccess_UnitActions.speakSelectedUnitInfo() then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Unit cycling: OEM period/comma, numpad decimal, Ctrl+ variants ─────────
        if not shift and not alt and (_isPeriodWp(nk) or _isCommaWp(nk)) then
            -- #region agent log
            if CivBEAccess_DbgNdjsonWrite then
                CivBEAccess_DbgNdjsonWrite(
                    "H_KEY",
                    "WorldViewAccess.cycle_dispatch",
                    "dispatch",
                    string.format(
                        "wParam=%s ctrl=%s period=%s comma=%s",
                        tostring(tonumber(nk) or "ref"),
                        tostring(ctrl == true),
                        tostring(_isPeriodWp(nk)),
                        tostring(_isCommaWp(nk))))
            end
            -- #endregion agent log
            if _isPeriodWp(nk) then return CivBEAccess_UnitActions.cycleUnits(1, ctrl == true) end
            return CivBEAccess_UnitActions.cycleUnits(-1, ctrl == true)
        end
        -- ── Tab: action menu ──────────────────────────────────────────────────────
        if nk == Keys.VK_TAB and not alt then
            if CivBEAccess_UnitActions.openActionMenu() then
                _pushUnitMenu()
                return true
            end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- Enter on the map tile = activate (select unit / open city menu).
        -- Gated on no-alt/no-ctrl so Alt+M (vk=13 on this keyboard) is NOT
        -- mistaken for Enter. KeyIsEnter accepts only 102 now; the old raw
        -- `_nkEnter == 13` / `Keys.VK_RETURN`(=13) checks matched the M key.
        if KeyIsEnter(nk) and not alt and not ctrl then
            if CivBEAccess_UnitActions.activateCursorTile() then
                -- If activateCursorTile opened a context menu (city menu, unit picker),
                -- push the UnitActionMenu handler so arrows navigate the menu.
                if CivBEAccess_BaseMenu and CivBEAccess_BaseMenu.isOpen
                        and CivBEAccess_BaseMenu.isOpen() then
                    _pushUnitMenu()
                end
                return true
            end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Bookmark shortcuts (Ctrl/Shift/Alt + 0-9) ─────────────────────────────
        -- Slot mapping: keys 1-9 → slots 1-9; key 0 → slot 10.
        if nk >= 48 and nk <= 57 then
            local slot = (nk == 48) and 10 or (nk - 48)
            if ctrl and not shift and not alt then
                MapCursor.saveBookmark(slot)
                return true
            elseif shift and not ctrl and not alt then
                MapCursor.jumpBookmark(slot)
                return true
            elseif alt and not ctrl and not shift then
                MapCursor.speakVectorToBookmark(slot)
                return true
            end
            -- No modifier: fall through to city-tier / action-menu digit handling.
        end

        -- ── Ctrl+S: jump cursor to capital ───────────────────────────────────────
        if ctrl and nk == Keys.S and not shift and not alt then
            if MapCursor.jumpToCapital() then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Shift+S: distance from capital ───────────────────────────────────────
        if shift and (nk == Keys.S or nk == VK_LETTER_S) and not ctrl and not alt then
            if MapCursor.speakDistanceFromCapital() then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Surveyor (Shift + movement cluster, excluding S) ──────────────────────
        -- Shift+W/X grow/shrink radius; Shift+Q/A/Z/E/D/C query yields/resources/
        -- terrain/own units/enemy units/cities within radius.
        if shift and not ctrl and not alt then
            -- Dual-test pattern: each branch accepts BOTH Keys.<X> (Windows VK)
            -- AND VK_LETTER_<X> (CivBE-internal alphabetical ordinal). On this
            -- empirically-probed keyboard, the engine delivers VK_LETTER_* codes
            -- (A=1, Q=17, etc.) not Windows VKs, so the Keys.X-only checks below
            -- silently failed and the entire scanner was dead. Same fix class as
            -- the documented Alt+letter unit shortcuts bug (CLAUDE.md 2026-06-01).
            if nk == Keys.W or nk == VK_LETTER_W or nk == Keys.VK_NUMPAD8 then
                MapCursor.adjustSurveyorRadius(1)
                return true
            elseif nk == Keys.X or nk == VK_LETTER_X or nk == Keys.VK_NUMPAD2 then
                MapCursor.adjustSurveyorRadius(-1)
                return true
            elseif nk == Keys.Q or nk == VK_LETTER_Q or nk == Keys.VK_NUMPAD7 then
                MapCursor.surveyorYields()
                return true
            elseif nk == Keys.A or nk == VK_LETTER_A or nk == Keys.VK_NUMPAD4 then
                MapCursor.surveyorResources()
                return true
            elseif nk == Keys.Z or nk == VK_LETTER_Z or nk == Keys.VK_NUMPAD1 then
                MapCursor.surveyorTerrain()
                return true
            elseif nk == Keys.E or nk == VK_LETTER_E or nk == Keys.VK_NUMPAD9 then
                MapCursor.surveyorOwnUnits()
                return true
            elseif nk == Keys.D or nk == VK_LETTER_D or nk == Keys.VK_NUMPAD6 then
                MapCursor.surveyorEnemyUnits()
                return true
            elseif nk == Keys.C or nk == VK_LETTER_C or nk == Keys.VK_NUMPAD3 then
                MapCursor.surveyorCities()
                return true
            end
        end

        -- ── Plain S / numpad 5: units on cursor tile ──────────────────────────────
        if (nk == Keys.S or nk == VK_LETTER_S or nk == Keys.VK_NUMPAD5)
                and not ctrl and not shift and not alt then
            if MapCursor.readUnitsOnTile() then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Plain W / numpad 8: tile yields ──────────────────────────────────────
        if (nk == Keys.W or nk == VK_LETTER_W or nk == Keys.VK_NUMPAD8)
                and not ctrl and not shift and not alt then
            if MapCursor.readYields() then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Plain X / numpad 2: tile combat detail ────────────────────────────────
        if (nk == Keys.X or nk == VK_LETTER_X or nk == Keys.VK_NUMPAD2)
                and not ctrl and not shift and not alt then
            if MapCursor.readCombat() then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Plain T: turn number ──────────────────────────────────────────────────
        if (nk == Keys.T or nk == VK_LETTER_T) and not ctrl and not shift and not alt then
            if MapCursor.readTurn() then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Plain R: current research (Tech Web node) ─────────────────────────────
        if (nk == Keys.R or nk == VK_LETTER_R) and not ctrl and not shift and not alt then
            if MapCursor.readResearch() then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Plain G: energy per turn ──────────────────────────────────────────────
        if (nk == Keys.G or nk == VK_LETTER_G) and not ctrl and not shift and not alt then
            if MapCursor.readEnergy() then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Plain H: empire health ────────────────────────────────────────────────
        if (nk == Keys.H or nk == VK_LETTER_H) and not ctrl and not shift and not alt then
            if MapCursor.readHealth() then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Plain P: culture per turn ─────────────────────────────────────────────
        if (nk == Keys.P or nk == VK_LETTER_P) and not ctrl and not shift and not alt then
            if MapCursor.readCulture() then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── Plain F: affinity readout ─────────────────────────────────────────────
        if (nk == Keys.F or nk == VK_LETTER_F) and not ctrl and not shift and not alt then
            if MapCursor.readAffinity() then return true end
            return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
        end

        -- ── F4: diplomacy overview (same popup as diplomacy HUD) ─────────────────
        if (Keys and nk == Keys.VK_F4) or _wpnEarly == 115 then
            local pid = Game.GetActivePlayer()
            if _openPopupType("BUTTONPOPUP_DIPLOMACY_OVERVIEW", { Data1 = -1, Data2 = pid, Data3 = -1 }) then
                return true
            end
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "could_not_open_diplomacy_overview" })
            return true
        end

        -- ── F10: trade route overview ─────────────────────────────────────────────
        if (Keys and nk == Keys.VK_F10) or _wpnEarly == 121 then
            if _openPopupType("BUTTONPOPUP_TRADE_ROUTE_OVERVIEW", { Data1 = -1, Data2 = -1, Data3 = -1 }) then
                return true
            end
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "could_not_open_trade_route_overview" })
            return true
        end

        -- ── Ctrl+Alt+D: diplomacy overview (alternate chord) ─────────────────────
        if nk == Keys.D and ctrl and alt and not shift then
            local pid = Game.GetActivePlayer()
            if _openPopupType("BUTTONPOPUP_DIPLOMACY_OVERVIEW", { Data1 = -1, Data2 = pid, Data3 = -1 }) then
                return true
            end
            Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "could_not_open_diplomacy_overview" })
            return true
        end

        -- ── Ctrl+Shift+D: diplomacy fear/respect readout (all met sponsors) ───────
        if nk == Keys.D and ctrl and shift and not alt then
            local ok, _ = pcall(function()
                local myID = Game.GetActivePlayer()
                local myPlayer = Players[myID]
                local myTeam = Teams[myPlayer:GetTeam()]
                local parts = {}
                for i = 0, GameDefines.MAX_MAJOR_CIVS - 1 do
                    local other = Players[i]
                    if other and other:IsEverAlive() and not other:IsMinorCiv()
                            and i ~= myID
                            and myTeam:HasMet(other:GetTeam()) then
                        local okN, name = pcall(function() return Locale.Lookup(other:GetNameKey()) end)
                        local pname = (okN and name) or ("Player " .. i)
                        local fearLvl, respectLvl = 0, 0
                        pcall(function()
                            local fid = other:GetFearStage(myID)
                            fearLvl = GameInfo.Stages[fid] and GameInfo.Stages[fid].UIOrder or 0
                        end)
                        pcall(function()
                            local rid = other:GetRespectStage(myID)
                            respectLvl = GameInfo.Stages[rid] and GameInfo.Stages[rid].UIOrder or 0
                        end)
                        table.insert(parts, string.format("%s: fear %d, respect %d", pname, fearLvl, respectLvl))
                    end
                end
                if #parts == 0 then
                    Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "no_met_civilizations_yet" })
                else
                    Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "fear_and_respect", payload = { parts = parts } })
                end
            end)
            if not ok then
                Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "diplomacy_info_unavailable" })
            end
            return true
        end

        -- ── No-modifier digits: action-menu shortcuts and city tiers ─────────────
        do
            local n = nil
            if nk >= 49 and nk <= 57 and not ctrl and not shift and not alt then
                n = nk - 48
            elseif nk >= 97 and nk <= 105 and not ctrl and not shift and not alt then
                n = nk - 96   -- numpad 1-9
            end
            if n then
                if CivBEAccess_BaseMenu and CivBEAccess_BaseMenu.isOpen and CivBEAccess_BaseMenu.isOpen() then
                    CivBEAccess_BaseMenu.selectIndex(n)
                    return true
                end
                -- City tiers: 1-4 on regular number keys only (not numpad, to avoid
                -- conflicting with camera zoom on numpad 1-4).
                if n >= 1 and n <= 4 and nk >= 49 and nk <= 52 then
                    if MapCursor.cityTier(n) then return true end
                end
            end
        end

        -- ── Cursor hex movement: Q E A D Z C only (Civ V Access spatial layout) ──
        -- Arrow keys are reserved for menu and overlay navigation; they MUST NEVER
        -- be consumed here. KeyIsHex* matches QEADZC letters only as of the
        -- 2026-06-01 user-requested revert from the brief arrow-key binding.
        if not alt and not ctrl and not shift then
            local dir = nil
            if     KeyIsHexNW(nk) then dir = DirectionTypes.DIRECTION_NORTHWEST
            elseif KeyIsHexNE(nk) then dir = DirectionTypes.DIRECTION_NORTHEAST
            elseif KeyIsHexW(nk)  then dir = DirectionTypes.DIRECTION_WEST
            elseif KeyIsHexE(nk)  then dir = DirectionTypes.DIRECTION_EAST
            elseif KeyIsHexSW(nk) then dir = DirectionTypes.DIRECTION_SOUTHWEST
            elseif KeyIsHexSE(nk) then dir = DirectionTypes.DIRECTION_SOUTHEAST
            end
            if dir then
                MapCursor.moveDirection(dir)
                -- (Coordinate announcement is now handled inside MapCursor's
                -- _announceGlance based on _acc_announce_coords — gates the same
                -- toggle but emits coords as part of the SAME utterance so the
                -- glance and coords don't double up. Dead branch kept below for
                -- safety; never executes because we never set the flag from here.)
                if false and _acc_announce_coords then
                    local plot = MapCursor.currentPlot and MapCursor.currentPlot()
                    if plot then
                        Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "tile_coords", payload = { x = plot:GetX(), y = plot:GetY() } }, { queued = true })
                    end
                end
                return true
            end
        end

        -- ── K: announce current cursor coordinates ───────────────────────────────
        -- Alt+K: toggle auto-announcement of coordinates after each cursor move.
        -- K accepts both the CivBE-internal code (VK_LETTER_K = 11) and the
        -- Firaxis Keys.K (Windows VK_K = 75) so it works on either keymap.
        if (nk == VK_LETTER_K or (Keys and nk == Keys.K)) and not ctrl and not shift then
            if alt then
                _acc_announce_coords = not _acc_announce_coords
                Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "dynamic", payload = { expr = _acc_announce_coords
                    and "Coordinates announce on."
                    or  "Coordinates announce off." } })
                return true
            end
            local plot = MapCursor.currentPlot and MapCursor.currentPlot()
            if plot then
                Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "tile_coords", payload = { x = plot:GetX(), y = plot:GetY() } })
            else
                Speech.announce("overlay_event", { overlayId = "world_view_access", eventId = "no_tile_under_cursor" })
            end
            return true
        end

        -- ── Alt + direction: move selected unit one hex ───────────────────────────
        if alt and not ctrl then
            local _shift = shift == true
            local dir = nil
            if     KeyIsHexNW(nk, _shift) then dir = DirectionTypes.DIRECTION_NORTHWEST
            elseif KeyIsHexNE(nk, _shift) then dir = DirectionTypes.DIRECTION_NORTHEAST
            elseif KeyIsHexW(nk)          then dir = DirectionTypes.DIRECTION_WEST
            elseif KeyIsHexE(nk)          then dir = DirectionTypes.DIRECTION_EAST
            elseif KeyIsHexSW(nk, _shift) then dir = DirectionTypes.DIRECTION_SOUTHWEST
            elseif KeyIsHexSE(nk, _shift) then dir = DirectionTypes.DIRECTION_SOUTHEAST
            end
            if dir then return CivBEAccess_UnitActions.directMove(dir) end

            -- Alt + action shortcuts (no ctrl). Each predicate accepts BOTH the
            -- Firaxis `Keys.<X>` Windows-VK value AND our CivBE-empirical
            -- `VK_LETTER_<X>` (1-26 alphabetical) so the same shortcut works
            -- regardless of which key code the keyboard actually delivers.
            -- Without VK_LETTER_*, every Alt+letter shortcut was dead on the
            -- 2026-06-01-probed keyboard (Keys.M=77 but the M key emits vk=13).
            if     nk == Keys.M or nk == VK_LETTER_M then return CivBEAccess_UnitActions.enterMoveTargetMode()
            elseif nk == Keys.F or nk == VK_LETTER_F then return CivBEAccess_UnitActions.executeFirstActionOfTypes(CivBEAccess_UnitActions.ALT_TYPES.SENTRY)
            elseif nk == Keys.S or nk == VK_LETTER_S or nk == Keys.VK_NUMPAD5 then return CivBEAccess_UnitActions.executeFirstActionOfTypes(CivBEAccess_UnitActions.ALT_TYPES.SLEEP)
            elseif nk == Keys.W or nk == VK_LETTER_W or nk == Keys.VK_NUMPAD8 then return CivBEAccess_UnitActions.executeFirstActionOfTypes(CivBEAccess_UnitActions.ALT_TYPES.WAKE)
            elseif nk == Keys.X or nk == VK_LETTER_X or nk == Keys.VK_NUMPAD2 then return CivBEAccess_UnitActions.executeFirstActionOfTypes(CivBEAccess_UnitActions.ALT_TYPES.SKIP)
            elseif nk == Keys.H or nk == VK_LETTER_H then return CivBEAccess_UnitActions.executeFirstActionOfTypes(CivBEAccess_UnitActions.ALT_TYPES.HEAL)
            elseif nk == Keys.R or nk == VK_LETTER_R then return CivBEAccess_UnitActions.enterRangedTargetMode()
            elseif nk == Keys.P or nk == VK_LETTER_P then return CivBEAccess_UnitActions.executeFirstActionOfTypes(CivBEAccess_UnitActions.ALT_TYPES.PILLAGE)
            elseif nk == Keys.U or nk == VK_LETTER_U then return CivBEAccess_UnitActions.executeFirstActionOfTypes(CivBEAccess_UnitActions.ALT_TYPES.UPGRADE)
            elseif nk == Keys.N or nk == VK_LETTER_N then return CivBEAccess_UnitActions.renameSelectedUnit()
            end
        end

        -- ── Explicit pass-through for arrow keys — they belong to overlays ───────
        -- CivBE remaps arrows: Left=83(S), Up=84(T), Right=85(U), Down=86(V)
        -- Windows remaps: Left=37, Up=38, Right=39, Down=40
        -- Always pass through, never consume.
        local _wpArrow = tonumber(nk) or -1
        if _wpArrow == 37 or _wpArrow == 38 or _wpArrow == 39 or _wpArrow == 40
           or _wpArrow == 83 or _wpArrow == 84 or _wpArrow == 85 or _wpArrow == 86 then
            TRACE("WorldView", "ARROW_PASSTHROUGH", "vk=%d", _wpArrow)
            return false
        end

        -- ── Unhandled: pass to original handler (camera pan, engine defaults) ─────
        return (_origInput and _origInput(KeyEvents.KeyDown, nk, 0)) or false
    end,
}

-- ── Boot: push WorldViewBaseline on game load ─────────────────────────────────
local function _pushBaseline()
    if not HandlerStack then
        TRACE("WorldView", "BASELINE_PUSH", "skip: HandlerStack not ready")
        return
    end
    HandlerStack.removeByName("WorldViewBaseline")   -- evict stale from prior load
    HandlerStack.push(_baselineHandler)
    HandlerStack.removeByName("Scanner")
    if CivBEAccess_ScannerHandler and CivBEAccess_ScannerHandler.getHandler then
        HandlerStack.push(CivBEAccess_ScannerHandler.getHandler())
    end
    TRACE("WorldView", "BASELINE_PUSH", "ok")
end

pcall(function()
    if Events and Events.LoadScreenClose then
        Events.LoadScreenClose.Add(_pushBaseline)
    end
end)

-- Expose _pushUnitMenu and _pushTarget for UnitActions/Targeting modules
_acc_wv_pushUnitMenu = _pushUnitMenu
_acc_wv_pushTarget   = _pushTarget

-- ShowHideHandler: nothing changes for WorldView's own show/hide
local _origSHHWV = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origSHHWV then pcall(_origSHHWV, bIsHide, bInitState) end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

-- Defer HandlerStack.install() to after LoadScreenClose (GameReady signal).
-- WorldView.lua calls ContextPtr:SetInputHandler(InputHandler) at line 912, before our
-- include at line 1120. Calling install() here (load time) fires AddInputPreProcessor
-- a second time while WorldView controls are still being built (lines 913-1119), which
-- traverses a partially-initialised control tree and corrupts it → crash.
-- CivBEAccess_GameReady fires from Events.LoadScreenClose after all InGame UI contexts
-- are fully initialised and the loading screen has closed — the only safe timing.
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function()
        HandlerStack.install()
        TRACE("WorldView", "INSTALL_DEFERRED", "ok via GameReady")
    end)
end)

print("CivBEAccess dev: WorldViewAccess loaded (Civ V key map + surveyor + bookmarks).")
