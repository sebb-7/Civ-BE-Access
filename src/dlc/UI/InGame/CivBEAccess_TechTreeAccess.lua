-- CivBEAccess_TechTreeAccess.lua
-- Keyboard browsing for BUTTONPOPUP_TECH_TREE (Technology Web popup).
-- Firaxis binds Enter like Escape — both dismiss the popup, so researching from
-- the web was impossible without a mouse. Wrapped here after TechTree.lua
-- installs InputHandler: arrows browse research‑eligible techs, Enter invokes
-- OnClickTech (Shift semantics match mouse via UIManager:GetShift()), Escape
-- still delegates to Firaxis closure.
--
-- Requires globals from TechTree.lua: OnClickTech, InputHandler (as _origTechTreeInputCapture).
if CivBEAccess_TechTreeAccess then return end
CivBEAccess_TechTreeAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Shared")

include("CivBEAccess_Keys")
include("CivBEAccess_WorldMapAnnounce")
include("CivBEAccess_OverlayRouting")
include("CivBEAccess_HandlerStack")
TRACE_LOAD("TechTree")

-- Key constants now come from CivBEAccess_Keys.lua which has the correct CivBE values
-- (VK_UP=84/T, VK_DOWN=86/V, VK_RETURN=13, VK_ESCAPE=27, etc.)
-- VK_NUM6 = 102 (numpad 6 / right). Do NOT use 102 as Enter — C++ has close binding.

local _acc_techs     = {}  -- sorted GameInfo.Technology rows
local _acc_cursorIdx = 1
local _acc_stickyId  = nil
local _acc_introSeen = false

local function _webVisibleForInput()
    -- ContextPtr:IsHidden() returns true even when the tech web is open in CivBE.
    -- Use the shared flag set by ShowHideHandler instead.
    return CivBEAccess_Shared.get("acc_tech_web_visible") == true
end

local function _vkNorm(w)
    return tonumber(w) or w
end

local function _arrowUpLike(wp)
    local n = _vkNorm(wp)
    if n == 84 or n == 87 then
        print(string.format("CIVBEACCESS_TRACE: [TechTree] UP_CHECK n=%d Keys.UP=%s",
            n, Keys and tostring(Keys.VK_UP) or "nil"))
    end
    -- Check CivBE's Keys.VK_UP (84/T), fallback to W (87)
    if Keys and Keys.VK_UP ~= nil and n == Keys.VK_UP then return true end
    return n == 87  -- W key (alternate Up)
end

local function _arrowDnLike(wp)
    local n = _vkNorm(wp)
    if n == 86 or n == 83 then
        print(string.format("CIVBEACCESS_TRACE: [TechTree] DN_CHECK n=%d Keys.DOWN=%s Keys=%s",
            n, Keys and tostring(Keys.VK_DOWN) or "nil", tostring(Keys ~= nil)))
    end
    -- Check CivBE's Keys.VK_DOWN (86/V), fallback to S (83)
    if Keys and Keys.VK_DOWN ~= nil and n == Keys.VK_DOWN then return true end
    return n == 83  -- S key (alternate Down)
end

local function _arrowLeftLike(wp)
    -- Left arrow is C++ consumed in tech web.
    return false
end

local function _arrowRightLike(wp)
    -- Right arrow is C++ consumed in tech web.
    -- Note: VK_NUM6 (102) also has C++ engine-level close binding.
    return false
end

local function _enterLike(wp)
    -- Check CivBE's Keys.VK_RETURN (13) or numpad 5 (101)
    local n = _vkNorm(wp)
    if Keys and Keys.VK_RETURN ~= nil and n == Keys.VK_RETURN then return true end
    if n == 101 then return true end  -- Numpad 5 as alternate Enter
    return n == 13
end

local function _playerCanPickTechnology(player, techID)
    if Game.IsOption(GameOptionTypes.GAMEOPTION_NO_SCIENCE) then
        return false
    end
    if player == nil or not player:CanResearch(techID) then
        return false
    end
    local nFree = player:GetNumFreeTechs()
    if nFree > 0 then
        return player:CanResearchForFree(techID)
    end
    return true
end

local function _rebuildSelectable()
    local pid = Game.GetActivePlayer()
    local player = Players and pid ~= nil and Players[pid]
    _acc_techs = {}
    if not player then
        _acc_cursorIdx = 1
        return
    end
    local rows = {}
    for tech in GameInfo.Technologies() do
        local techID = tech.ID
        if _playerCanPickTechnology(player, techID) then
            rows[#rows + 1] = tech
        end
    end
    table.sort(rows, function(a, b)
        return Locale.Compare(
            Locale.ConvertTextKey(a.Description),
            Locale.ConvertTextKey(b.Description)) == -1
    end)
    _acc_techs = rows

    local n = #_acc_techs
    if n == 0 then
        _acc_cursorIdx = 1
        return
    end

    local prefer = _acc_stickyId
    if prefer ~= nil then
        for i = 1, n do
            if _acc_techs[i].ID == prefer then
                _acc_cursorIdx = i
                return
            end
        end
    end

    local curResearch = player:GetCurrentResearch()
    if curResearch ~= nil and curResearch ~= -1 then
        for i = 1, n do
            if _acc_techs[i].ID == curResearch then
                _acc_cursorIdx = i
                return
            end
        end
    end

    if _acc_cursorIdx < 1 or _acc_cursorIdx > n then
        _acc_cursorIdx = 1
    end
end

local function _announceFocusedTech()
    if #_acc_techs == 0 then
        Speech.speakInterrupt("No researchable techs.")
        return
    end
    local tech = _acc_techs[_acc_cursorIdx]
    local pid = Game.GetActivePlayer()
    local player = Players and pid ~= nil and Players[pid]

    local name = Locale.ConvertTextKey(tech.Description)
    local extra = ""

    local nFree = 0
    local turns = nil
    if player then
        nFree = player:GetNumFreeTechs()
        local okTurns, tt = pcall(function()
            return player:GetResearchTurnsLeft(tech.ID, true)
        end)
        if okTurns and type(tt) == "number" then
            turns = tt
        end
    end

    if player and player:GetCurrentResearch() == tech.ID then
        extra = ". Current research."
    elseif nFree > 0 then
        extra = ". Free pick."
    end

    if turns ~= nil and turns > 0 and nFree <= 0 then
        extra = extra .. (" " .. tostring(turns) .. " turns.")
    elseif turns ~= nil and turns <= 0 and nFree <= 0 then
        extra = extra .. ". Available now."
    end

    Speech.speakInterrupt(name .. extra)
end

local function _move(delta)
    _rebuildSelectable()
    local n = #_acc_techs
    if n == 0 then
        Speech.speakInterrupt("No research options.")
        return
    end
    _acc_cursorIdx = ((_acc_cursorIdx - 1 + delta) % n) + 1
    _acc_stickyId = _acc_techs[_acc_cursorIdx].ID
    _announceFocusedTech()
end

local function _selectFocused()
    _rebuildSelectable()
    local n = #_acc_techs
    if n == 0 then
        Speech.speakInterrupt("Nothing to select.")
        return
    end
    local techRow = _acc_techs[_acc_cursorIdx]
    _acc_stickyId = techRow.ID
    local ok, err = pcall(OnClickTech, techRow.ID, 0)
    if not ok then
        print("ACCESSIBILITY: ERROR TechTree OnClickTech: " .. tostring(err))
    end
end

local function _onResearchDirtyDirty()
    if not _webVisibleForInput() then
        return
    end
    _rebuildSelectable()
end

Events.SerialEventResearchDirty.Add(_onResearchDirtyDirty)

if LuaEvents then
    local evLoad = LuaEvents.TechTree_OnDoneLoading
    if evLoad and type(evLoad.Add) == "function" then
        evLoad.Add(function()
            if not _webVisibleForInput() then
                return
            end
            _acc_introSeen = false
            _rebuildSelectable()
        end)
    end
end

local _TECH_INTRO_UNAVAILABLE = "Tech web. Nothing available to research yet. Escape closes."
local _TECH_INTRO_FMT =
    "Technology Web. %d selectable techs listed; this list is only branches and leaves you can pick "
        .. "with the keyboard. Use the mouse or on-screen controls for affinity filters or to browse "
        .. "the whole web visually. Up, Down or W moves in this list. Enter researches. Escape closes."

-- ── handler table ─────────────────────────────────────────────────────────────

local _handler = {
    name             = "TechTree",
    capturesAllInput = true,

    onActivate = function(self)
        CivBEAccess_Shared.set("acc_tech_web_visible", true)
        if CivBEAccess_OverlayRouting and CivBEAccess_OverlayRouting.closeOtherPopupsExcept then
            pcall(function()
                CivBEAccess_OverlayRouting.closeOtherPopupsExcept(
                    ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_TECH_TREE)
            end)
        end
        TRACE("TechTree", "SHOW", "via ShowHideHandler")
        _acc_introSeen = false
        local ok, err = pcall(function()
            _rebuildSelectable()
            if #_acc_techs == 0 then
                Speech.speakQueued(_TECH_INTRO_UNAVAILABLE)
            else
                Speech.speakQueued(string.format(_TECH_INTRO_FMT, #_acc_techs))
                _announceFocusedTech()
            end
        end)
        if not ok then
            print("ACCESSIBILITY: ERROR TechTree SHOW speech: " .. tostring(err))
        end
    end,

    onDeactivate = function(self)
        CivBEAccess_Shared.set("acc_tech_web_visible", false)
        TRACE("TechTree", "HIDE", "via ShowHideHandler")
        CivBEAccess_WorldMapAnnounce.afterOverlayHide("tech_web")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        TRACE_KEY("TechTree", nk)

        -- Use documented API: Keys.VK_* constants, verified against game's own code
        local isUp    = _arrowUpLike(nk)
        local isDown  = _arrowDnLike(nk)
        local isEnter = (nk == Keys.VK_RETURN) or nk == 13 or KeyIsEnter(nk)

        if isUp then
            _move(-1)
            return true
        end

        if isDown then
            _move(1)
            return true
        end

        if isEnter then
            _selectFocused()
            return true
        end

        return false  -- capturesAllInput swallows unhandled; Escape passes through engine
    end,
}

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _origTechShowHide = ShowHideHandler
function ShowHideHandler(bIsHide, bIsInit)
    if _origTechShowHide then
        local ok, err = pcall(_origTechShowHide, bIsHide, bIsInit)
        if not ok then
            print("ACCESSIBILITY: ERROR TechTree ShowHideHandler: " .. tostring(err))
        end
    end
    if bIsInit then return end
    if not bIsHide then HandlerStack.push(_handler)
    else                HandlerStack.pop("TechTree") end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

print("ACCESSIBILITY: TechTree keyboard access registered.")
