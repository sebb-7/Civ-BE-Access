-- CivBEAccess_QuestLogAccess.lua
-- Accessibility layer for the Quest Log popup.
-- Wraps ShowHideHandler and InputHandler to add keyboard navigation.
-- Loaded by QuestLogPopup.lua via be_injector.py (base + Expansion1).
if CivBEAccess_QuestLogAccess then return end
CivBEAccess_QuestLogAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Shared")
include("CivBEAccess_WorldMapAnnounce")
include("CivBEAccess_OverlayRouting")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Keys")
include("CivBEAccess_ScreenBase")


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
-- ── State ────────────────────────────────────────────────────────────────────
local _filterIdx = 1   -- which tab is active: 1=quests, 2=domestic, 3=victory
local _quests    = {}  -- cached list for the current tab (rebuilt on open/tab switch)

-- ── Tab descriptors ───────────────────────────────────────────────────────────
-- Base game has two tabs (no domestic); Expansion1 adds a third.
-- OnTabDomesticQuests is a global in the Expansion1 version only.
local function _hasDomestic()
    return (type(OnTabDomesticQuests) == "function")
end

local function _tabList()
    if _hasDomestic() then
        return {
            { label = "Exploration quests", fn = OnTabQuests,         isVictory = false, isDomestic = false },
            { label = "Domestic quests",    fn = OnTabDomesticQuests, isVictory = false, isDomestic = true  },
            { label = "Victory quests",     fn = OnTabVictory,        isVictory = true,  isDomestic = false },
        }
    else
        return {
            { label = "Exploration quests", fn = OnTabQuests,  isVictory = false, isDomestic = false },
            { label = "Victory quests",     fn = OnTabVictory, isVictory = true,  isDomestic = false },
        }
    end
end

local function _currentTab()
    local t = _tabList()
    if _filterIdx < 1 then _filterIdx = 1 end
    if _filterIdx > #t then _filterIdx = #t end
    return t[_filterIdx]
end

-- ── Quest helpers ─────────────────────────────────────────────────────────────
local function _getVisibleQuests()
    local ok, player = pcall(function() return Players[Game.GetActivePlayer()] end)
    if not ok or not player then return {} end
    local ok2, all = pcall(function() return player:GetQuests() end)
    if not ok2 or not all then return {} end

    local tab = _currentTab()
    local out = {}
    for _, quest in ipairs(all) do
        local ok3, info = pcall(function() return GameInfo.Quests[quest:GetType()] end)
        if ok3 and info then
            local isVic = info.Victory == true
            local isDom = info.Domestic == true
            if tab.isVictory and isVic then
                table.insert(out, quest)
            elseif tab.isDomestic and isDom then
                table.insert(out, quest)
            elseif not tab.isVictory and not tab.isDomestic and not isVic and not isDom then
                table.insert(out, quest)
            end
        end
    end
    return out
end

local function _questLabel(quest)
    local nameKey = ""
    local ok1, ov = pcall(function() return quest:GetNameOverride() end)
    if ok1 and ov and ov ~= "" then
        nameKey = ov
    else
        local ok2, info = pcall(function() return GameInfo.Quests[quest:GetType()] end)
        if ok2 and info and info.Description then
            nameKey = info.Description
        end
    end
    local name = (nameKey ~= "") and Locale.Lookup(nameKey) or "Quest"
    if not name or name == "" then name = "Quest" end

    local okI, inProg = pcall(function() return quest:IsInProgress() end)
    if okI and not inProg then
        local okF, failed = pcall(function() return quest:DidFail() end)
        if okF and failed then return name .. ". Failed."
        else return name .. ". Completed." end
    end
    return name
end

local function _questPrologueText(quest)
    -- The quest prologue is the narrative/story description text for the quest.
    -- Read via quest:GetPrologue() — same method used by QuestLogPopup.lua.
    local ok, text = pcall(function() return quest:GetPrologue() end)
    if not ok or not text or text == "" then return "" end
    local ok2, localized = pcall(function() return Locale.ConvertTextKey(text) end)
    return (ok2 and localized) or text
end

local function _questObjectiveText(quest)
    local ok, objs = pcall(function() return quest:GetObjectives() end)
    if not ok or not objs then return "" end
    local parts = {}
    for _, obj in ipairs(objs) do
        local ok1, s = pcall(function() return obj:GetSummary() end)
        if ok1 and s and s ~= "" then
            local ok2, done = pcall(function() return obj:DidSucceed() end)
            local ok3, prog = pcall(function() return obj:IsInProgress() end)
            if ok2 and done then s = s .. " (done)"
            elseif ok3 and prog then s = s .. " (in progress)" end
            table.insert(parts, s)
        end
    end
    return table.concat(parts, ". ")
end

-- ── Screen instance ───────────────────────────────────────────────────────────

local _screen = Screen.new({
    name         = "QuestLog",
    titleText    = "Quest log",
    afterHideKey = "quest_log",
    engineClose  = function()
        if type(OnClose) == "function" then pcall(OnClose) end
    end,

    buildItems = function(self)
        if CivBEAccess_OverlayRouting and CivBEAccess_OverlayRouting.closeOtherPopupsExcept then
            pcall(function()
                CivBEAccess_OverlayRouting.closeOtherPopupsExcept(
                    ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_QUEST_LOG)
            end)
        end
        _filterIdx = 1
        _quests    = _getVisibleQuests()
        local tab  = _currentTab()
        -- Also compose a richer titleText for the intro that includes tab name.
        -- We inject into the spec temporarily — reset on each rebuild.
        self._spec.titleText = tab.label
        return #_quests
    end,

    formatFocused = function(self)
        local idx = self:focus()
        local q   = _quests[idx]
        if not q then return "Quest unavailable." end
        return _questLabel(q)
    end,

    -- Enter: read focused quest with full detail (prologue + objectives).
    selectFocused = function(self)
        local idx = self:focus()
        local q   = _quests[idx]
        if not q then Speech.announce("overlay_event", { overlayId = "quest_log_access", eventId = "no_quests" }); return end
        local label   = _questLabel(q)
        local prologue = _questPrologueText(q)
        local objs    = _questObjectiveText(q)
        local parts   = { label }
        if prologue ~= "" then table.insert(parts, prologue) end
        if objs     ~= "" then table.insert(parts, objs) end
        Speech.announce("overlay_event", { overlayId = "quest_log_access", eventId = "dynamic", payload = { expr = table.concat(parts, ". ") } })
    end,

    -- Tab: cycle through filter tabs.
    onExtraKey = function(self, nk, ctrl, shift, alt)
        if nk ~= Keys.VK_TAB then return false end
        local t = _tabList()
        _filterIdx = (_filterIdx % #t) + 1
        local tab = t[_filterIdx]
        if tab.fn then pcall(tab.fn, nil) end
        -- Rebuild the quest list for the new tab and reset focus.
        _quests = _getVisibleQuests()
        local count = #_quests
        self._spec.titleText = tab.label
        self._count = count
        self._focus = 1
        -- Announce: tab label + count + first quest (or empty).
        local suffix = count == 1 and " quest." or " quests."
        local header = tab.label .. ". " .. tostring(count) .. suffix
        if count == 0 then
            Speech.announce("overlay_event", { overlayId = "quest_log_access", eventId = "dynamic", payload = { expr = header .. " No quests." } })
        else
            Speech.announce("overlay_event", { overlayId = "quest_log_access", eventId = "dynamic", payload = { expr = header .. " " .. _questLabel(_quests[1]) } })
        end
        return true
    end,

    onTeardown = function(self)
        _quests    = {}
        _filterIdx = 1
        self._spec.titleText = "Quest log"
    end,
})

-- ── show/hide ─────────────────────────────────────────────────────────────────

local _origShow = ShowHideHandler
function ShowHideHandler(bIsHide, bInitState)
    if _origShow then
        local ok, err = pcall(_origShow, bIsHide, bInitState)
        if not ok then print("ACCESSIBILITY: ERROR QuestLog ShowHideHandler: " .. tostring(err)) end
    end
    if not bInitState then HandlerStack.install() end
    if bInitState or not _isGameReady() then return end
    if not bIsHide then _screen:open() else _screen:close() end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

print("ACCESSIBILITY: QuestLogAccess loaded.")
