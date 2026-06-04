-- Pause / ESC game menu — virtual cursor (keyboard only).
-- ForgeUI userdata must not be cached between calls: hiding sub-panels and
-- UIManager rebuilds can invalidate old control pointers — native crashes
-- (EXCEPTION_ACCESS_VIOLATION in ButtonControl::GetText) are not caught by pcall().
if CivBEAccess_GameMenuAccess then return end
CivBEAccess_GameMenuAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_HandlerStack")

local g_focus = 0
local g_items = {}

--- Defer speech to the next ContextPtr tick so Tolk does not run in the same stack as
--- OnGameDetails / OnGameMods ForgeUI toggles (see CLAUDE.md — native ForgeUI faults).
local function _speechNextFrame(msg)
	if msg == nil or msg == "" then return end
	if ContextPtr and type(ContextPtr.SetUpdate) == "function"
		and type(ContextPtr.ClearUpdate) == "function" then
		local done = false
		ContextPtr:SetUpdate(function(_dt)
			if done then return end
			done = true
			ContextPtr:ClearUpdate()
			pcall(function() Speech.announce("overlay_event", { overlayId = "game_menu_access", eventId = "dynamic", payload = { expr = msg } }, { queued = true }) end)
		end)
	else
		pcall(function() Speech.announce("overlay_event", { overlayId = "game_menu_access", eventId = "dynamic", payload = { expr = msg } }, { queued = true }) end)
	end
end

local function _menuMainVisible()
	local ok, hidden = pcall(function()
		return Controls.MainContainer:IsHidden()
	end)
	return ok and not hidden
end

local function ctrlNow(fieldName)
	return Controls[fieldName]
end

local function visibleActivatable(ctrl)
	if ctrl == nil then
		return false
	end
	if not _menuMainVisible() then
		return false
	end
	local okH, hid = pcall(function()
		return ctrl:IsHidden()
	end)
	if okH and hid then
		return false
	end
	local okD, dis = pcall(function()
		return ctrl:IsDisabled()
	end)
	if okD and dis then
		return false
	end
	return true
end

local function visibleByField(fieldName)
	return visibleActivatable(ctrlNow(fieldName))
end

local function rebuildMenuItems()
	if not _menuMainVisible() then
		return
	end
	g_items = {}
	-- Stack order follows GameMenu.xml (top to bottom), then anchored Exit / Return,
	-- then toggles — same order as vanilla GameMenu.lua RegisterCallback wiring.
	local function push(fieldName, fn, label)
		if visibleByField(fieldName) then
			table.insert(g_items, { field = fieldName, fn = fn, label = label })
		end
	end

	push("RestartGameButton", OnRestartGame, "Restart game")
	push("RetireButton",       OnRetire,      "Retire")
	push("QuickSaveButton",    OnQuickSave,   "Quick save")
	push("SaveGameButton",     OnSave,        "Save game")
	push("LoadGameButton",     OnLoad,        "Load game")
	push("OptionsButton",      OnOptions,     "Options")
	push("StarshipsButton",    OnStarshipsButtonPressed, "Starships")
	push("MainMenuButton",     OnMainMenu,    "Main menu")
	push("ExitGameButton",     OnExitGame,    "Exit to desktop")
	push("ReturnButton",       OnReturn,      "Resume")
	push("DetailsButton",      OnGameDetails, "Game details")
	push("ModsButton",         OnGameMods,    "Mods")

	if g_focus > #g_items then
		g_focus = 0
	end
	if g_focus < 0 then
		g_focus = 0
	end
end

local function indexOfReturnFocus()
	for i, v in ipairs(g_items) do
		if v.fn == OnReturn then
			return i
		end
	end
	return (#g_items > 0) and 1 or 0
end

local function normalizeFocus(reason)
	rebuildMenuItems()
	local n = #g_items
	if n < 1 then
		g_focus = 0
		return false
	end
	if g_focus < 1 or g_focus > n then
		g_focus = indexOfReturnFocus()
	end
	return true
end

local function speakFocus(reason)
	if not normalizeFocus(reason) then
		Speech.announce("overlay_event", { overlayId = "game_menu_access", eventId = "game_menu_no_selectable_items" })
		return
	end
	local it = g_items[g_focus]
	local lbl = (it and it.label) or ("Item " .. tostring(g_focus))
	Speech.announce("overlay_event", { overlayId = "game_menu_access", eventId = "dynamic", payload = { expr = lbl } })
end

local function speakCachedFocus(fallback)
	local it = g_items[g_focus]
	Speech.announce("overlay_event", { overlayId = "game_menu_access", eventId = "dynamic", payload = { expr = (it and it.label) or fallback or "Resume" } })
end

local function moveFocus(delta)
	if not normalizeFocus("move_prep") then
		Speech.announce("overlay_event", { overlayId = "game_menu_access", eventId = "game_menu_no_selectable_items" })
		return
	end
	local n = #g_items
	g_focus = ((g_focus - 1 + delta) % n) + 1
	speakFocus("move")
end

local function activateFocus()
	if not normalizeFocus("activate_prep") then
		Speech.announce("overlay_event", { overlayId = "game_menu_access", eventId = "nothing_to_activate" })
		return
	end
	local it = g_items[g_focus]
	if not it or not it.fn then
		Speech.announce("overlay_event", { overlayId = "game_menu_access", eventId = "nothing_to_activate" })
		return
	end

	local ok, err = pcall(it.fn)
	if not ok then
		print("ACCESSIBILITY: ERROR Game menu activate: " .. tostring(err))
	elseif it.field == "DetailsButton" then
		_speechNextFrame(
			"Game details. Summary and settings. Escape or Enter returns to the menu.")
	elseif it.field == "ModsButton" then
		_speechNextFrame("Mods list. Escape or Enter returns to the menu.")
	elseif it.label then
		Speech.announce("overlay_event", { overlayId = "game_menu_access", eventId = "dynamic", payload = { expr = it.label .. "." } }, { queued = true })
	end

	rebuildMenuItems()
end

local _handler = {
	name = "GameMenu",
	capturesAllInput = true,
	handleKey = function(self, nk, ctrl, shift, alt)
		local ecOk, ecShowing = pcall(function()
			local ec = Controls.ExitConfirm
			return ec ~= nil and not ec:IsHidden()
		end)
		if ecOk and ecShowing then
			return false
		end

		local mainHiddenOk, mainHidden = pcall(function()
			return Controls.MainContainer:IsHidden()
		end)
		if mainHiddenOk and mainHidden then
			local modsOpenOk, modsOpen = pcall(function()
				return not Controls.ModsPanel:IsHidden()
			end)
			local detOpenOk, detOpen = pcall(function()
				return not Controls.DetailsPanel:IsHidden()
			end)
			local subPanelOpen =
				(modsOpenOk and modsOpen)
				or (detOpenOk and detOpen)

			local isEsc = KeyIsEsc(nk)
			local isRet = KeyIsEnter(nk)

			if isEsc or isRet then
				if modsOpenOk and modsOpen then
					pcall(OnGameMods)
				elseif detOpenOk and detOpen then
					pcall(OnGameDetails)
				end
				g_focus = indexOfReturnFocus()
				if g_focus < 1 then g_focus = 1 end
				speakCachedFocus("Resume")
				return true
			end

			if subPanelOpen then
				return false
			end

			return true
		end

		local isUp   = KeyIsUp(nk)    -- CivBE Up=84/T
		local isDown = KeyIsDown(nk)  -- CivBE Down=86/V
		local isReturn = KeyIsEnter(nk)
		if isUp then
			moveFocus(-1)
			return true
		elseif isDown then
			moveFocus(1)
			return true
		elseif isReturn then
			activateFocus()
			return true
		end

		return false
	end,
}

-- GameMenu.lua calls ContextPtr:SetInputHandler(InputHandler) at load, immediately
-- before our injected include runs. Calling HandlerStack.install() here (a second
-- SetInputHandler) during the same construction traversal fires AddInputPreProcessor
-- against a partially-built control tree and corrupts the ForgeUI input-preprocessor
-- list — a native EXCEPTION_ACCESS_VIOLATION in AddInputPreProcessor while the InGame
-- UI is still being constructed right after a new game (before InGame.lua's boot runs).
-- Push the handler now (push never touches SetInputHandler); defer install() to
-- CivBEAccess_GameReady, fired from LoadScreenClose once every InGame context has
-- finished constructing — the only safe timing. GameMenu opens via Escape, well after.
HandlerStack.push(_handler)
pcall(function()
	LuaEvents.CivBEAccess_GameReady.Add(function()
		HandlerStack.install()
		TRACE("GameMenu", "INSTALL_DEFERRED", "ok via GameReady")
	end)
end)

-- CivBEAccess_GameMenuTryKey: superseded by HandlerStack push at load time.
-- Kept as a no-op stub for injector backward compatibility.
function CivBEAccess_GameMenuTryKey(uiMsg, wParam, lParam)
	return false
end
