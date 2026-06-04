-- CivBEAccess_InGame_Boot.lua
-- InGame Lua state entry point. Injected at the bottom of InGame.lua via
-- be_injector.py, after all InGame functions and handlers are defined.
-- Does NOT touch ContextPtr:SetInputHandler: InGame.lua owns that handler
-- during load, and WorldViewAccess installs its HandlerStack after GameReady.
if CivBEAccess_InGame_Boot then return end
CivBEAccess_InGame_Boot = true

-- CivBEAccess_Shared must load first — it defines TRACE_LOAD, TRACE, TRACE_KEY
-- used by every module in the boot chain. EventPopupService is included before
-- WorldViewAccess (which also includes Shared), so Boot must guarantee Shared
-- is available explicitly.
local function safeInclude(name)
    local ok, err = pcall(include, name)
    if not ok then
        print("CIVBEACCESS_TRACE: [Boot] INCLUDE_FAILED module=" .. name ..
              " err=" .. tostring(err))
    else
        print("CIVBEACCESS_TRACE: [Boot] INCLUDE_OK module=" .. name)
    end
end

safeInclude("CivBEAccess_Shared")
safeInclude("CivBEAccess_HandlerStack")

-- Create the cross-VM install-mutex LuaEvents so they exist before any popup
-- VM tries to .Add to them.  Firing an empty event creates it in the engine's
-- event registry; all subsequent VMs can then register listeners.
-- CivBEAccess_InputQuery(ctx_id) — VM asks "is anyone installed for this ctx?"
-- CivBEAccess_InputClaim(ctx_id) — VM says "I'm installed for this ctx, skip it"
pcall(function() LuaEvents.CivBEAccess_InputQuery("__init__") end)
pcall(function() LuaEvents.CivBEAccess_InputClaim("__init__") end)
pcall(function() LuaEvents.AccAdvisorPanelKey("__init__") end)
pcall(function() LuaEvents.AccAdvisorInfoKey("__init__") end)
pcall(function() LuaEvents.AccAdvisorInfoForceClose("__init__") end)

-- Do not call HandlerStack.install() here. InGame.lua has just registered its
-- own InputHandler during UI construction; calling SetInputHandler again from
-- this boot include can recurse through AddInputPreProcessor while controls are
-- still being built. WorldViewAccess installs on CivBEAccess_GameReady instead.
print("CIVBEACCESS_TRACE: [Boot] HandlerStack loaded; install deferred")
safeInclude("CivBEAccess_Speech")
safeInclude("CivBEAccess_PopupAccessibilityService")
safeInclude("CivBEAccess_EventPopupService")
safeInclude("CivBEAccess_PlanetfallNav")

-- ── WorldView + dependencies (NOT including WorldViewAccess - it's injected via be_injector.py) ──
safeInclude("WorldVisibility")
safeInclude("CivBEAccess_MapCursor")     -- cursor movement
safeInclude("CivBEAccess_Targeting")      -- unit targeting overlay
safeInclude("CivBEMap_Scanner")
safeInclude("CivBEAccess_ScannerNav")
safeInclude("CivBEAccess_ScannerHandler")
safeInclude("CivBEAccess_Unit")
safeInclude("CivBEAccess_UnitTruth")
safeInclude("CivBEAccess_SystemConsistency")
safeInclude("CivBEAccess_ActionCollector")
safeInclude("CivBEAccess_EventStream")
safeInclude("CivBEAccess_EventSpeech")
safeInclude("CivBEAccess_GameEvents")

-- ── Core handler + standalone overlays (no base-file injection) ────────────────
safeInclude("CivBEAccess_UnitActions")
safeInclude("CivBEAccess_DiplomacyCornerAccess")
safeInclude("CivBEAccess_LeaderHeadRootAccess")

-- NOTE: The following modules are injected via be_injector.py into their base files
-- (base game .lua file inclusion) and must NOT be loaded at boot time:
-- - CivBEAccess_WorldViewAccess (injected into InGame.lua after setup)
-- - CivBEAccess_GameMenuAccess (injected into GameMenu.lua)
-- - CivBEAccess_TechTreeAccess (injected into TechTree.lua)
-- - CivBEAccess_TechPopupAccess (injected into TechPopup.lua)
-- - CivBEAccess_TradeRouteAccess (injected into TradeRoute.lua)
-- - CivBEAccess_TradeRouteOverviewAccess (injected into TradeRouteOverview.lua)
-- - CivBEAccess_EconomicOverviewAccess (injected into EconomicOverview.lua, base + Expansion1)
-- - CivBEAccess_MilitaryOverviewAccess (injected into MilitaryOverview.lua)
-- - CivBEAccess_ProductionPopupAccess (injected into ProductionPopup.lua)
-- - CivBEAccess_CityViewAccess (injected into CityView.lua)
-- - CivBEAccess_DiplomacyStateAccess (injected into DiplomacyState_*.lua)
-- - CivBEAccess_DiplomacySummaryAccess (injected into DiplomacySummary.lua)
-- - CivBEAccess_CovertOpsAccess (injected into CovertOpsOverview.lua)
-- - CivBEAccess_UnitUpgradeAccess (injected into UnitUpgradePopup.lua)
-- - CivBEAccess_VirtuesPopupAccess (injected into VirtuesPopup.lua)
-- - CivBEAccess_QuestLogAccess (injected into QuestLogPopup.lua)
-- - CivBEAccess_ArtifactsAccess (injected into ArtifactsPopup.lua)
-- - CivBEAccess_AdvisorsAccess (injected into Advisors.lua)
-- - CivBEAccess_AdvisorInfoAccess (injected into AdvisorInfoPopup.lua)
-- - CivBEAccess_TutorialAccess (injected into TutorialPopup.lua)

local _announced = false

-- Turn-start/end speech and scanner invalidation: CivBEAccess_GameEvents.lua

-- ── Wrap ShowHideHandler ──────────────────────────────────────────────────────
-- ShowHideHandler is a global in InGame.lua; capture it before wrapping.
-- Re-registering with ContextPtr:SetShowHideHandler is required — reassigning
-- the global alone does not update the registered callback.
local _origSHH = ShowHideHandler
function ShowHideHandler(bIsHide)
    if _origSHH then
        local ok2, err2 = pcall(_origSHH, bIsHide)
        if not ok2 then
            if Speech and Speech.logDev then
                Speech.logDev("ERROR InGame ShowHideHandler: " .. tostring(err2))
            end
        end
    end
    if not bIsHide and not _announced then
        _announced = true
        -- Signal all overlay contexts that the game is ready.
        -- Each overlay's ShowHideHandler guards against firing during load using this event.
        pcall(function() LuaEvents.CivBEAccess_GameReady() end)
        Speech.announce("overlay_event", { overlayId = "in_game_boot", eventId = "game_loaded_world_view_active" }, { queued = true })
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

-- Game menu opens here (Escape on world view → SerialEventShowInGameMenu). WorldView
-- passes Escape straight through; narration must hook this event chain.
pcall(function()
    if Events and Events.SerialEventShowInGameMenu and Events.SerialEventShowInGameMenu.Add then
        local _lastMenuTick = 0
        Events.SerialEventShowInGameMenu.Add(function()
            local nowTick = (CivBEAccess and CivBEAccess.GetTickCount and CivBEAccess.GetTickCount()) or 0
            if nowTick > 0 and _lastMenuTick > 0 and (nowTick - _lastMenuTick) < 450 then
                return
            end
            if nowTick > 0 then _lastMenuTick = nowTick end
            Speech.announce("overlay_event", {
                overlayId = "in_game_boot",
                eventId = "speech_line",
                payload = { text = "Game menu. Arrow keys to move, Enter to activate, Escape to close." },
            }, { queued = true })
        end)
    end
end)

pcall(function()
    if PopupAccessibilityService and Events and Events.SerialEventGameMessagePopup then
        Events.SerialEventGameMessagePopup.Add(PopupAccessibilityService.handleSerialPopup)
    end
end)

print("CivBEAccess dev: InGame boot registered.")
