-- CivBEAccess_EconomicOverviewAccess.lua
-- Row/column keyboard navigation for the Economic Overview (F2) screen.
-- TARGET FILE: assets/DLC/Expansion1/UI/InGame/Popups/EconomicOverview.lua
--              assets/UI/InGame/Popups/EconomicOverview.lua
-- Injected by be_injector.py at the end of each file. Runs in the popup's
-- own Lua context — never in InGame context.
-- ShowHideHandler: ShowHideHandler(bIsHide, bInitState)
if CivBEAccess_EconomicOverviewAccess then return end
CivBEAccess_EconomicOverviewAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Keys")
include("CivBEAccess_Shared")
include("CivBEAccess_OverlayRouting")
include("CivBEAccess_WorldMapAnnounce")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Foreground")
include("CivBEAccess_ScreenBase")
TRACE_LOAD("EconOverview")

-- Close this popup cleanly from any context. OnClose() (defined in the base
-- EconomicOverview.lua we inject into) calls UIManager:DequeuePopup(ContextPtr)
-- in THIS popup's own context — the reliable close. Used as the Foreground
-- closeFn so opening another overview dismisses this one.
local function _engineClose()
    if type(OnClose) == "function" then
        local ok, err = pcall(OnClose)
        if not ok then
            print("ACCESSIBILITY: ERROR EconOverview engineClose: " .. tostring(err))
        end
    end
end


-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

-- ── _gameReady fallback (2026-06-03) ─────────────────────────────────────
-- CivBEAccess_GameReady fires from InGame.lua's ShowHideHandler via our boot
-- include. When InGame.lua / WorldView.lua fail to load (e.g. under the
-- QuickStart bypass path, engine InterfaceModeTypes nil at file-load time),
-- the event never fires and every gated popup stays dead. _isGameReady() flips
-- the flag once Game.GetGameTurn() returns a non-negative number — proof that
-- the game is actually running in InGame.
local function _isGameReady()
    if _gameReady then return true end
    local ok, turn = pcall(function()
        return Game and Game.GetGameTurn and Game.GetGameTurn()
    end)
    if ok and type(turn) == "number" and turn >= 0 then
        _gameReady = true
        return true
    end
    return false
end
-- City userdata must not be cached: raze/found/turn updates can invalidate handles
-- and cause native EXCEPTION_ACCESS_VIOLATION (pcall does not catch). Keep IDs only.
local g_cityIds = {}

-- ── yield helper ─────────────────────────────────────────────────────────────

local function _yieldVal(city, key, label)
	if not YieldTypes then return label .. " 0" end
	local yType = YieldTypes[key]
	local v = 0
	if yType ~= nil then
		local ok, vv = pcall(function() return city:GetYieldRateTimes100(yType) end)
		if ok and vv then
			v = math.floor(vv / 100)
		else
			local ok2, vv2 = pcall(function() return city:GetYieldRate(yType) end)
			if ok2 and vv2 then v = math.floor(vv2) end
		end
	end
	return label .. " " .. tostring(v)
end

-- ── column definitions ────────────────────────────────────────────────────────

local COL_DEFS = {
	{
		name = "City",
		fn = function(city)
			local ok, nm = pcall(function()
				local n = (city.GetNameKey and Locale.Lookup(city:GetNameKey()))
					   or (city.GetName and city:GetName())
					   or "City"
				if city.IsCapital and city:IsCapital() then n = n .. ", capital" end
				return n
			end)
			return (ok and nm) or "City"
		end,
	},
	{
		name = "Population",
		fn = function(city)
			local ok, v = pcall(function() return city:GetPopulation() end)
			return (ok and v) and ("population " .. tostring(math.floor(v))) or "population unknown"
		end,
	},
	{
		name = "Production",
		fn = function(city)
			local ok, k = pcall(function() return city:GetProductionNameKey() end)
			if not ok or not k or k == "" then return "idle" end
			local nm = Locale.Lookup(k) or k
			local ok2, turns = pcall(function() return city:GetProductionTurnsLeft() end)
			if ok2 and turns and turns > 0 and turns < 9999 then
				return nm .. " in " .. tostring(turns) .. " turns"
			end
			return nm
		end,
	},
	{
		name = "Food",
		fn = function(city) return _yieldVal(city, "YIELD_FOOD", "food") end,
	},
	{
		name = "Energy",
		fn = function(city) return _yieldVal(city, "YIELD_ENERGY", "energy") end,
	},
	{
		name = "Science",
		fn = function(city) return _yieldVal(city, "YIELD_SCIENCE", "science") end,
	},
	{
		name = "Culture",
		fn = function(city) return _yieldVal(city, "YIELD_CULTURE", "culture") end,
	},
	{
		name = "Health",
		fn = function(city)
			local ok1, hp  = pcall(function() return city:GetMaxHitPoints() end)
			local ok2, dmg = pcall(function() return city:GetDamage() end)
			if ok1 and ok2 and hp and dmg and dmg > 0 then
				return tostring(hp - dmg) .. " of " .. tostring(hp) .. " HP"
			end
			return "full health"
		end,
	},
}

-- ── navigation helpers ────────────────────────────────────────────────────────

local function _activePlayer()
	if not Players or not Game then return nil end
	return Players[Game.GetActivePlayer()]
end

local function _collectCityIds()
	g_cityIds = {}
	local pPlayer = _activePlayer()
	if not pPlayer then return end
	for city in pPlayer:Cities() do
		local ok, id = pcall(function() return city:GetID() end)
		if ok and id ~= nil then
			g_cityIds[#g_cityIds + 1] = id
		end
	end
end

local function _cityAtRow(row)
	local p = _activePlayer()
	if not p or row < 1 or row > #g_cityIds then return nil end
	local cid = g_cityIds[row]
	local ok, c = pcall(function() return p:GetCityByID(cid) end)
	if ok and c then return c end
	return nil
end

-- ── Screen instance ───────────────────────────────────────────────────────────

-- Grid state: row owned by Screen (focus), col owned here.
local g_col = 1

local function _formatFocused(self)
	local n = self:itemCount()
	if n == 0 then return "No cities." end
	local row  = self:focus()
	local city = _cityAtRow(row)
	if not city then
		return string.format(
			"City no longer available, row %d of %d. Close and reopen the overview.",
			row, n)
	end
	local col = COL_DEFS[g_col]
	local ok, val = pcall(col.fn, city)
	if not ok then val = "error" end
	return string.format("%s, row %d of %d, column %d of %d.",
		tostring(val), row, n, g_col, #COL_DEFS)
end

local _screen = Screen.new({
	name          = "EconOverview",
	titleText     = "Economic overview",
	afterHideKey  = "econ_overview",
	engineClose   = _engineClose,
	buildItems    = function(self)
		_collectCityIds()
		g_col = 1
		return #g_cityIds
	end,
	formatFocused = _formatFocused,
	-- Left/Right move within columns; Up/Down (base default) move within rows.
	onLeft = function(self)
		g_col = ((g_col - 2) % #COL_DEFS) + 1
		self:speakFocused()
	end,
	onRight = function(self)
		g_col = (g_col % #COL_DEFS) + 1
		self:speakFocused()
	end,
	selectFocused = function(self)
		-- Enter opens the city view for the focused city. UI.SelectCity is the
		-- same API CityBannerManager.lua uses when the user clicks a city banner —
		-- it fires Events.SerialEventEnterCityScreen, which is what our
		-- CivBEAccess_CityViewAccess listens for.
		local city = _cityAtRow(self:focus())
		if not city then return end
		local ok, err = pcall(function() UI.SelectCity(city) end)
		if not ok then
			print("ACCESSIBILITY: ERROR EconOverview SelectCity: " .. tostring(err))
			-- Fallback: just jump the camera.
			pcall(function() UI.LookAt(Map.GetPlot(city:GetX(), city:GetY()), 0) end)
		end
	end,
	onTeardown = function(self) g_cityIds = {} end,
})

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _origShow = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
	if _origShow then
		local ok, err = pcall(_origShow, bIsHide, bInitState)
		if not ok then print("ACCESSIBILITY: ERROR EconOverview ShowHideHandler: " .. tostring(err)) end
	end
	if not bInitState then HandlerStack.install() end
	if bInitState then return end
	if not bIsHide then _screen:open() else _screen:close() end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("EconOverview", "INIT", "registered (Screen base)")
