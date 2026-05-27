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

-- Install input dispatch for this popup's own ContextPtr.
HandlerStack.install()

-- Game-ready guard: suppress ShowHideHandler fires during game initialization.
local _gameReady = false
pcall(function()
    LuaEvents.CivBEAccess_GameReady.Add(function() _gameReady = true end)
end)

local function _vkNum(wParam)
    return tonumber(wParam) or -1
end

--- Firaxis sometimes delivers Escape as numeric VK; vanilla QuestLog only compares Keys.VK_ESCAPE.
local function _escapeLike(wParam)
    if Keys and Keys.VK_ESCAPE ~= nil and wParam == Keys.VK_ESCAPE then
        return true
    end
    return _vkNum(wParam) == 27
end

-- ── State ────────────────────────────────────────────────────────────────────
local _focus    = 1   -- index into the current tab's visible quest list
local _filterIdx = 1  -- which tab is active: 1=quests, 2=domestic, 3=victory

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

-- ── Speech helpers ────────────────────────────────────────────────────────────
local function _clampFocus(quests)
    if _focus < 1 then _focus = 1 end
    if #quests > 0 and _focus > #quests then _focus = #quests end
end

local function _speakFocus(quests)
    if #quests == 0 then Speech.speakInterrupt("No quests."); return end
    _clampFocus(quests)
    Speech.speakInterrupt(_questLabel(quests[_focus]))
end

local function _speakTab()
    local tab = _currentTab()
    local quests = _getVisibleQuests()
    local n = #quests
    local suffix = n == 1 and " quest." or " quests."
    local header = tab.label .. ". " .. tostring(n) .. suffix
    if n == 0 then
        Speech.speakInterrupt(header .. " No quests.")
    else
        -- One speakInterrupt combining header + first quest label so neither is cancelled.
        _clampFocus(quests)
        Speech.speakInterrupt(header .. " " .. _questLabel(quests[_focus]))
    end
end

-- ── handler table ─────────────────────────────────────────────────────────────

local _handler = {
    name             = "QuestLog",
    capturesAllInput = true,

    onActivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(true) end)
        CivBEAccess_Shared.set("acc_quest_log_visible", true)
        if CivBEAccess_OverlayRouting and CivBEAccess_OverlayRouting.closeOtherPopupsExcept then
            pcall(function()
                CivBEAccess_OverlayRouting.closeOtherPopupsExcept(
                    ButtonPopupTypes and ButtonPopupTypes.BUTTONPOPUP_QUEST_LOG)
            end)
        end
        _focus     = 1
        _filterIdx = 1
        _speakTab()
    end,

    onDeactivate = function(self)
        pcall(function() LuaEvents.CivBEAccess_ModalOpen(false) end)
        CivBEAccess_Shared.set("acc_quest_log_visible", false)
        CivBEAccess_WorldMapAnnounce.afterOverlayHide("quest_log")
    end,

    handleKey = function(self, nk, ctrl, shift, alt)
        -- Up: previous quest
        if KeyIsUp(nk) then
            local quests = _getVisibleQuests()
            _focus = _focus - 1
            _speakFocus(quests)
            return true
        end

        -- Down: next quest
        if KeyIsDown(nk) then
            local quests = _getVisibleQuests()
            _focus = _focus + 1
            _speakFocus(quests)
            return true
        end

        -- Enter: read current quest with full detail (prologue + objectives)
        if KeyIsEnter(nk) then
            local quests = _getVisibleQuests()
            if #quests == 0 then Speech.speakInterrupt("No quests."); return true end
            _clampFocus(quests)
            local q       = quests[_focus]
            local label   = _questLabel(q)
            local prologue = _questPrologueText(q)
            local objs    = _questObjectiveText(q)
            local parts   = { label }
            if prologue ~= "" then table.insert(parts, prologue) end
            if objs     ~= "" then table.insert(parts, objs) end
            Speech.speakInterrupt(table.concat(parts, ". "))
            return true
        end

        -- Tab: cycle through filter tabs
        if nk == Keys.VK_TAB then
            local t = _tabList()
            _filterIdx = (_filterIdx % #t) + 1
            _focus     = 1
            local tab  = t[_filterIdx]
            if tab.fn then pcall(tab.fn, nil) end
            _speakTab()
            return true
        end

        -- Slash: re-read current state
        if nk == Keys.VK_OEM_2 then
            local quests = _getVisibleQuests()
            _speakFocus(quests)
            return true
        end

        -- Escape: always close explicitly
        if _escapeLike(nk) then
            if OnClose then pcall(OnClose) end
            return true
        end

        -- F1: let through (do not swallow)
        local isF1 = (Keys and nk == Keys.VK_F1) or nk == 112
        if isF1 then return false end

        return false  -- capturesAllInput swallows unhandled
    end,
}

-- ── Wrap ShowHideHandler ──────────────────────────────────────────────────────
local _pushed      = false   -- guard: ShowHideHandler fires multiple times on show
local _origShowHide = ShowHideHandler
function ShowHideHandler(isHide, isInit)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, isHide, isInit)
        if not ok then
            print("ACCESSIBILITY: ERROR QuestLog ShowHide: " .. tostring(err))
        end
    end
    if not isInit then HandlerStack.install() end
    if isInit then return end
    -- Ignore fires during game initialization (before GameReady signal).
    if not _gameReady then return end
    if not isHide then
        if not _pushed then HandlerStack.push(_handler); _pushed = true end
    else
        if _pushed then HandlerStack.pop("QuestLog"); _pushed = false end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)

print("ACCESSIBILITY: QuestLogAccess loaded.")
