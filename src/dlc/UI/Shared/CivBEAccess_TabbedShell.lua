-- CivBEAccess_TabbedShell.lua
-- Lightweight LIFO tab container. Manages a collection of tabs, each with
-- display name, preamble, and item list. Integrates with HandlerStack.
--
-- Dependencies: CivBEAccess_BaseMenu, CivBEAccess_HandlerStack, Speech
-- Exports: TabbedShell.create(name, displayName, preamble, tabs, opts) → shell
--
-- Shell object methods: :install(), :uninstall()
-- Per-tab lifecycle: tab.onTabActivated(shell), tab.onTabDeactivated(shell)
-- Tab cycling: Tab/Shift+Tab to cycle; Escape to close
--
-- Usage:
--   local shell = TabbedShell.create("myShell", "Multi-Panel UI", "Choose tab",
--     { { displayName = "Settings", menu = menu1 },
--       { displayName = "About", menu = menu2 } })
--   shell:install()

if CivBEAccess_TabbedShell then return end
CivBEAccess_TabbedShell = {}
local TabbedShell = CivBEAccess_TabbedShell

include("CivBEAccess_BaseMenu")
include("CivBEAccess_HandlerStack")
include("CivBEAccess_Speech")

-- ── TabbedShell instance ──────────────────────────────────────────────────────

local function _createShell(name, displayName, preamble, tabs, opts)
    opts = opts or {}

    local shell = {
        name        = name,
        displayName = displayName,
        preamble    = preamble or "",
        tabs        = tabs or {},
        tabIndex    = 1,

        -- Per-tab callbacks (tab object provides these):
        --   tab.onTabActivated(shell)   — fires when tab becomes active
        --   tab.onTabDeactivated(shell) — fires when tab loses focus
        onShellClose = opts.onShellClose or nil,
    }

    local function _getCurrentTab()
        return shell.tabs[shell.tabIndex]
    end

    local function _announce()
        local tab = _getCurrentTab()
        if not tab then return end

        local msg = shell.preamble
        if msg ~= "" then msg = msg .. ". " end
        msg = msg .. (tab.displayName or "Tab " .. tostring(shell.tabIndex))

        Speech.announce("overlay_event", { overlayId = "tabbed_shell", eventId = "dynamic", payload = { expr = msg } })
    end

    local function _cycleTab(delta)
        local n = #shell.tabs
        if n == 0 then return false end

        local oldTab = _getCurrentTab()
        if oldTab and oldTab.onTabDeactivated then
            pcall(oldTab.onTabDeactivated, shell)
        end

        shell.tabIndex = ((shell.tabIndex - 1 + delta) % n) + 1

        local newTab = _getCurrentTab()
        if newTab and newTab.onTabActivated then
            pcall(newTab.onTabActivated, shell)
        end

        _announce()
        return true
    end

    local function _onKey(uiMsg, wParam, lParam)
        if uiMsg ~= KeyEvents.KeyDown then return false end

        local vkn = tonumber(wParam) or -1

        -- Tab key: next tab
        if vkn == 9 then
            local shift = UIManager:GetShift()
            local delta = shift and -1 or 1
            return _cycleTab(delta)
        end

        -- Escape: close shell
        if vkn == 27 then
            if shell.onShellClose then
                pcall(shell.onShellClose, shell)
            end
            HandlerStack.pop(shell.name)
            return true
        end

        -- Delegate to current tab's menu
        local tab = _getCurrentTab()
        if tab and tab.menu then
            return tab.menu:handleKey(uiMsg, wParam, lParam)
        end

        return false
    end

    function shell:install()
        HandlerStack.push({
            name            = self.name,
            capturesAllInput = false,
            onActivate      = function(h)
                _announce()
                local tab = _getCurrentTab()
                if tab and tab.onTabActivated then
                    pcall(tab.onTabActivated, self)
                end
            end,
            onDeactivate    = function(h)
                local tab = _getCurrentTab()
                if tab and tab.onTabDeactivated then
                    pcall(tab.onTabDeactivated, self)
                end
            end,
            handleKey       = _onKey,
        })
    end

    function shell:uninstall()
        HandlerStack.pop(self.name)
    end

    return shell
end

function TabbedShell.create(name, displayName, preamble, tabs, opts)
    return _createShell(name, displayName, preamble, tabs, opts)
end

print("CivBEAccess dev: TabbedShell loaded.")
