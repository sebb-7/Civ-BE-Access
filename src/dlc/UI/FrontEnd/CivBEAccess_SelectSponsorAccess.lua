-- CivBEAccess_SelectSponsorAccess.lua
-- Arrow-key navigation for the Select Sponsor (civilization) screen.
-- Injected into assets\DLC\Expansion1\UI\FrontEnd\GameSetup\SelectSponsor.lua.
-- The injection also defines _acc_sponsors() to expose the local g_sponsors table.
--
-- Controls:
--   Up/Down  -- move through the sponsor list (Random + all civs)
--   Enter    -- select focused sponsor AND proceed to the next loadout step
--   Escape   -- close the game setup popup
if CivBEAccess_SelectSponsorAccess then return end
CivBEAccess_SelectSponsorAccess = true

include("CivBEAccess_Speech")
include("CivBEAccess_Input")
include("CivBEAccess_Keys")

local function _enterLike(wParam)
    if Keys then
        if wParam == Keys.VK_RETURN then return true end
        if Keys.RETURN ~= nil and wParam == Keys.RETURN then return true end
        if Keys.ENTER ~= nil and wParam == Keys.ENTER then return true end
    end
    local n = tonumber(wParam)
    return n == 13
end

-- "Random" civ constant -- defined in SeededStartCommon.lua (included by SelectSponsor.lua).
-- Fall back to -1 if for some reason it isn't visible.
local _RANDOM_ID = (type(ID_EXPLICITLY_RANDOM) ~= "nil") and ID_EXPLICITLY_RANDOM or -1

local g_focus = 1  -- 1 = Random; 2..n = g_sponsors[1..n-1]

-- ── List helpers ──────────────────────────────────────────────────────────────

local function _count()
    local sponsors = _acc_sponsors()
    return 1 + #sponsors   -- 1 for Random entry, rest for actual sponsors
end

local function _labelAt(i)
    if i == 1 then return "Random" end
    local sponsors = _acc_sponsors()
    local entry = sponsors[i - 1]
    if not entry then return "Unknown" end
    -- entry[1] = pre-localized leader name (sort key); entry[2] = sponsor DB row
    return entry[1]
end

local function _traitAndBonusTextFor(sponsor)
    if sponsor == nil then return "", "" end
    local traits = ""
    local q      = (_acc_traits_query and _acc_traits_query()) or nil
    if q then
        local okT, traitTextOrErr = pcall(function()
            local traitHelp = nil
            for row in q(sponsor.Personality) do
                traitHelp = row.Help
            end
            if traitHelp ~= nil then return Locale.Lookup(traitHelp) end
            return ""
        end)
        if okT and traitTextOrErr ~= nil and traitTextOrErr ~= "" then
            traits = traitTextOrErr
        elseif not okT then
            if Speech.logDev then
                Speech.logDev("ACCESSIBILITY sponsor trait query failed: "
                    .. tostring(traitTextOrErr))
            end
        end
    end
    local extra = ""
    local okW, wrapErr = pcall(function()
        for row in GameInfo.Civilization_Start_In_Water() do
            if row.CivilizationType == sponsor.Type then
                extra = Locale.Lookup("TXT_KEY_SPONSOR_MENU_WATER_START") or ""
                break
            end
        end
    end)
    if not okW and Speech.logDev then
        Speech.logDev("ACCESSIBILITY sponsor water query failed: "
            .. tostring(wrapErr))
    end
    return traits, extra
end

local function _speakFocus()
    if g_focus == 1 then
        Speech.speakInterrupt("Random civilization.")
        return
    end
    local sponsors = _acc_sponsors()
    local entry    = sponsors[g_focus - 1]
    if not entry then
        Speech.speakInterrupt("Unknown.")
        return
    end
    local sponsor = entry[2]
    local leader  = entry[1]
    local civName =
        Locale.Lookup((sponsor and sponsor.ShortDescription) or "")
            or ""

    local traitTxt, bonusTxt =
        _traitAndBonusTextFor(sponsor)

    local parts = { leader }

    if civName ~= "" then parts[#parts + 1] = civName end
    if traitTxt ~= "" then parts[#parts + 1] = traitTxt end
    if bonusTxt ~= "" then parts[#parts + 1] = bonusTxt end

    Speech.speakInterrupt(table.concat(parts, ". "))
end

local function _moveFocus(delta)
    local n = _count()
    if n == 0 then return end
    g_focus = ((g_focus - 1 + delta) % n) + 1
    _speakFocus()
end

-- ── Activation ────────────────────────────────────────────────────────────────

local function _selectFocused()
    local playerID = LoadoutUtils.GetPlayerID()
    if g_focus == 1 then
        -- Random
        PreGame.SetCivilization(playerID, _RANDOM_ID)
    else
        local sponsors = _acc_sponsors()
        local entry = sponsors[g_focus - 1]
        if not entry then return end
        local sponsorID = entry[2].ID
        PreGame.SetCivilization(playerID, sponsorID)
    end
    -- Refresh UI highlight, then advance to next loadout step.
    local ok, err = pcall(UpdateWindow)
    if not ok then
        print("ACCESSIBILITY: ERROR SelectSponsor UpdateWindow: " .. tostring(err))
    end
    pcall(LuaEvents.SponsorSelected)
    pcall(OnAcceptSelectedSponsor)
end

-- ── Key handler ───────────────────────────────────────────────────────────────

local function _onKey(key)
    if     KeyIsUp(key)    then _moveFocus(-1)
    elseif KeyIsDown(key)  then _moveFocus(1)
    elseif _enterLike(key) then _selectFocused()
    elseif KeyIsEsc(key)   then pcall(UIManager.DequeuePopup, UIManager, ContextPtr)
    end
end

-- ── ShowHideHandler wrapper ───────────────────────────────────────────────────

local _pushed = false   -- guard: game fires ShowHideHandler multiple times on open
local _origShowHide = ShowHideHandler
function ShowHideHandler(bIsHide)
    if _origShowHide then
        local ok, err = pcall(_origShowHide, bIsHide)
        if not ok then
            print("ACCESSIBILITY: ERROR SelectSponsor ShowHideHandler: " .. tostring(err))
        end
    end
    if not bIsHide then
        if not _pushed then
            g_focus = 1
            Input.install()
            Input.push(_onKey, "SelectSponsor")
            _pushed = true
            -- g_sponsors is populated by UpdateWindow() called from _origShowHide above.
            local n = _count() - 1   -- exclude Random from count announcement
            Speech.speakQueued("Choose Sponsor. " .. tostring(n) .. " civilizations plus Random. Up and down to browse.")
        end
    else
        if _pushed then
            Input.pop("SelectSponsor")
            _pushed = false
        end
    end
end
ContextPtr:SetShowHideHandler(ShowHideHandler)
