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

-- City userdata must not be cached: raze/found/turn updates can invalidate handles
-- and cause native EXCEPTION_ACCESS_VIOLATION (pcall does not catch). Keep IDs only.
local g_cityIds = {}
local g_row     = 1
local g_col     = 1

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

local function _buildCities()
	_collectCityIds()
	g_row = 1
	g_col = 1
	TRACE("EconOverview", "BUILD", "count=%d", #g_cityIds)
end

local function _syncListAndClamp()
	_collectCityIds()
	local n = #g_cityIds
	if n == 0 then return end
	if g_row > n then g_row = n end
	if g_row < 1 then g_row = 1 end
end

local function _cityAtRow(row)
	local p = _activePlayer()
	if not p or row < 1 or row > #g_cityIds then return nil end
	local cid = g_cityIds[row]
	local ok, c = pcall(function() return p:GetCityByID(cid) end)
	if ok and c then return c end
	return nil
end

local function _cell()
	_syncListAndClamp()
	local n = #g_cityIds
	if n == 0 then return "No cities." end
	local city = _cityAtRow(g_row)
	if not city then
		return string.format(
			"City no longer available, row %d of %d. Close and reopen the overview.",
			g_row, n
		)
	end
	local col = COL_DEFS[g_col]
	local ok, val = pcall(col.fn, city)
	if not ok then
		print("ACCESSIBILITY: ERROR EconOverview cell col=" .. g_col .. ": " .. tostring(val))
		val = "error"
	end
	return string.format("%s, row %d of %d, column %d of %d.",
		tostring(val), g_row, n, g_col, #COL_DEFS)
end

local function _speak()
	Speech.speakInterrupt(_cell())
	TRACE("EconOverview", "CELL", "row=%d col=%d", g_row, g_col)
end

-- ── handler table ─────────────────────────────────────────────────────────────

local _handler = {
	name             = "EconOverview",
	capturesAllInput = false,

	onActivate = function(self)
		pcall(function() LuaEvents.CivBEAccess_ModalOpen(true) end)
		CivBEAccess_Foreground.claim("EconOverview", _engineClose)
		local ok, err = pcall(_buildCities)
		if not ok then
			print("ACCESSIBILITY: ERROR EconOverview buildCities: " .. tostring(err))
		end
		TRACE("EconOverview", "ACTIVATE", "cities=%d", #g_cityIds)
		if #g_cityIds > 0 then
			-- One speakInterrupt: title + first cell combined. Two separate calls
			-- (speakQueued then speakInterrupt) cause the queued part to be cancelled.
			Speech.speakInterrupt("Economic overview. " .. tostring(#g_cityIds) .. " cities. " .. _cell())
		else
			Speech.speakInterrupt("Economic overview. No cities.")
		end
	end,

	onDeactivate = function(self)
		pcall(function() LuaEvents.CivBEAccess_ModalOpen(false) end)
		CivBEAccess_Foreground.release("EconOverview")
		g_cityIds = {}
		pcall(function() CivBEAccess_WorldMapAnnounce.afterOverlayHide("econ_overview") end)
		TRACE("EconOverview", "DEACTIVATE", "ok")
	end,

	handleKey = function(self, nk, ctrl, shift, alt)
		TRACE_KEY("EconOverview", nk)
		-- Escape: pop handler (panel close is handled by game's own ShowHideHandler).
		if KeyIsEsc(nk) then HandlerStack.pop("EconOverview"); return true end
		-- Up: previous row
		if KeyIsUp(nk) then
			_syncListAndClamp()
			local n = #g_cityIds
			if n == 0 then return false end
			g_row = ((g_row - 2) % n) + 1
			_speak()
			return true
		end
		-- Down: next row
		if KeyIsDown(nk) then
			_syncListAndClamp()
			local n = #g_cityIds
			if n == 0 then return false end
			g_row = (g_row % n) + 1
			_speak()
			return true
		end
		-- Left: previous column
		if KeyIsLeft(nk) then
			g_col = ((g_col - 2) % #COL_DEFS) + 1
			_speak()
			return true
		end
		-- Right: next column
		if KeyIsRight(nk) then
			g_col = (g_col % #COL_DEFS) + 1
			_speak()
			return true
		end
		-- Slash: re-read current cell
		if KeyIsSlash(nk) then
			_speak()
			return true
		end
		-- Enter: jump to city on world map
		if KeyIsEnter(nk) then
			_syncListAndClamp()
			if #g_cityIds > 0 then
				local city = _cityAtRow(g_row)
				if city then
					local ok, err = pcall(function()
						UI.LookAt(Map.GetPlot(city:GetX(), city:GetY()), 0)
					end)
					if not ok then
						print("ACCESSIBILITY: ERROR EconOverview jump: " .. tostring(err))
					end
					local nm = "city"
					local okN, nameStr = pcall(function() return COL_DEFS[1].fn(city) end)
					if okN and nameStr then nm = tostring(nameStr) end
					Speech.speakInterrupt("Jumped to " .. nm .. ".")
				else
					Speech.speakInterrupt("City not found. Reopen the overview.")
				end
			end
			return true
		end

		return false
	end,
}

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _pushed   = false   -- guard: ShowHideHandler fires multiple times on show
local _origShow = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
	if _origShow then
		local ok, err = pcall(_origShow, bIsHide, bInitState)
		if not ok then
			print("ACCESSIBILITY: ERROR EconOverview ShowHideHandler: " .. tostring(err))
		end
	end
	-- Re-install _dispatch after calling original SHH (defensive; prevents original from overwriting).
	if not bInitState then HandlerStack.install() end
	if bInitState then return end
	-- Ignore fires during game initialization (before GameReady signal).
	if not bIsHide then
		if not _pushed then
			HandlerStack.push(_handler)
			_pushed = true
		end
	else
		if _pushed then
			HandlerStack.pop("EconOverview")
			_pushed = false
		end
	end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

TRACE("EconOverview", "INIT", "registered")
