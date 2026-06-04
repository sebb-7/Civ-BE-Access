import os
import shutil
import re

from core_logger import setup_logger

logger = setup_logger("be_injector", "injector.log")

# Override with env when Steam/library path differs (also used by tools/verify_injector_anchors.py).
_GAME_PATH_DEFAULT = (
    r"C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization Beyond Earth"
)
GAME_PATH = os.environ.get("CIVBE_GAME_ROOT", _GAME_PATH_DEFAULT)
BACKUP_DIR = "be_mod_backups"

# ── InterfaceModeTypes polyfill (2026-06-03) ─────────────────────────────────
# Rising Tide's CivBEInterfaceModes.xml has rows with Mission="NONE" that fail DB
# validation ("Invalid Reference on InterfaceModes.Mission - 'NONE' does not exist
# in Missions"), so InterfaceModeTypes.INTERFACEMODE_EMBARK and friends never
# register. WorldView.lua and InGame.lua then fail at top-level "table index is
# nil" while building their handler tables — no map nav, no key probe, no
# CivBEAccess_GameReady, every gated popup dead. This polyfill ensures every
# referenced enum key is at least a unique sentinel number so the table loads.
_IMT_POLYFILL = (
    "\n-- ACCESSIBILITY: polyfill InterfaceModeTypes nil keys so the table below loads."
    "\n-- Rising Tide's CivBEInterfaceModes.xml references missions that don't exist"
    "\n-- (\"NONE\"), so INTERFACEMODE_EMBARK and others fail to register in the enum."
    "\n-- Without this guard, WorldView.lua / InGame.lua die at top-level with"
    "\n-- \"table index is nil\", breaking every InGame UI feature."
    "\nif InterfaceModeTypes then"
    "\n    local _accModes = {"
    "\n        \"INTERFACEMODE_DEBUG\",\"INTERFACEMODE_SELECTION\",\"INTERFACEMODE_MOVE_TO\","
    "\n        \"INTERFACEMODE_ROUTE_TO\",\"INTERFACEMODE_AIRLIFT\",\"INTERFACEMODE_PARADROP\","
    "\n        \"INTERFACEMODE_ATTACK\",\"INTERFACEMODE_RANGE_ATTACK\",\"INTERFACEMODE_CITY_RANGE_ATTACK\","
    "\n        \"INTERFACEMODE_CITY_ORBITAL_ATTACK\",\"INTERFACEMODE_ORBITAL_ATTACK\",\"INTERFACEMODE_AIRSTRIKE\","
    "\n        \"INTERFACEMODE_AIR_SWEEP\",\"INTERFACEMODE_REBASE\",\"INTERFACEMODE_EMBARK\","
    "\n        \"INTERFACEMODE_DISEMBARK\",\"INTERFACEMODE_PLACE_UNIT\",\"INTERFACEMODE_GIFT_UNIT\","
    "\n        \"INTERFACEMODE_GIFT_TILE_IMPROVEMENT\",\"INTERFACEMODE_LAUNCH_ORBITAL_UNIT\","
    "\n        \"INTERFACEMODE_PLANETFALL\""
    "\n    }"
    "\n    local _accNext = -1000"
    "\n    for _i = 1, #_accModes do"
    "\n        local _name = _accModes[_i]"
    "\n        if InterfaceModeTypes[_name] == nil then"
    "\n            InterfaceModeTypes[_name] = _accNext"
    "\n            _accNext = _accNext - 1"
    "\n        end"
    "\n    end"
    "\nend\n"
)

FILES_TO_PATCH = [
    # ── InterfaceModeTypes polyfill for Rising Tide's WorldView + InGame ────────
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\WorldView\\WorldView.lua",
        "pattern": r"-- Add any interface modes that need special processing to this table",
        "marker": "ACCESSIBILITY: polyfill InterfaceModeTypes",
        "injection": _IMT_POLYFILL,
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\InGame.lua",
        "pattern": r"local InterfaceModeMessageHandler\s*=\s*\r?\n\{",
        "marker": "ACCESSIBILITY: polyfill InterfaceModeTypes",
        "multiline": True,
        "replacement": _IMT_POLYFILL + "local InterfaceModeMessageHandler =\n{",
    },
    # Same polyfill for the base-game versions, in case base loads instead of RT.
    {
        "path": "assets\\UI\\InGame\\WorldView\\WorldView.lua",
        "pattern": r"-- Add any interface modes that need special processing to this table",
        "marker": "ACCESSIBILITY: polyfill InterfaceModeTypes",
        "injection": _IMT_POLYFILL,
    },
    {
        "path": "assets\\UI\\InGame\\InGame.lua",
        "pattern": r"local InterfaceModeMessageHandler\s*=\s*\r?\n\{",
        "marker": "ACCESSIBILITY: polyfill InterfaceModeTypes",
        "multiline": True,
        "replacement": _IMT_POLYFILL + "local InterfaceModeMessageHandler =\n{",
    },
    {
        "path": "assets\\UI\\FrontEnd\\FrontEnd.lua",
        "pattern": r'print\("ACCESSIBILITY: Main Menu Loaded"\)',
        "marker": "CIVBEACCESS_TRACE: Main Menu Loaded",
        "replacement": 'print("CIVBEACCESS_TRACE: Main Menu Loaded")',
    },
    {
        "path": "assets\\UI\\FrontEnd\\FrontEnd.lua",
        # Shipping FrontEnd.lua defines ShowHideHandler (not OnShow).
        "pattern": r"function ShowHideHandler\(\s*bIsHide,\s*bIsInit\s*\)",
        "marker": "CIVBEACCESS_TRACE: Main Menu Loaded",
        "injection": "\n    print(\"CIVBEACCESS_TRACE: Main Menu Loaded\")"
    },
    {
        "path": "assets\\UI\\FrontEnd\\FrontEnd.lua",
        "pattern": r"ContextPtr:SetShowHideHandler\(\s*ShowHideHandler\s*\);",
        "marker": "pcall(include, \"CivBEAccess_FrontEnd_Boot\")",
        "injection": (
            "\nlocal _acc_fe_ok, _acc_fe_err = pcall(include, \"CivBEAccess_FrontEnd_Boot\")"
            "\nif not _acc_fe_ok then print(\"ACCESSIBILITY: ERROR FrontEnd Boot include: \" .. tostring(_acc_fe_err)) end"
        ),
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\MainMenu.lua",
        "pattern": r"Initialize\(\);",
        "marker": "pcall(include, \"CivBEAccess_MainMenu\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_MainMenu\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR MainMenu include: \" .. tostring(_acc_err)) end"
    },
    # ── SelectPlanet BASE: _acc_planet_folder bridge + shared Vk queue (from vanilla) ─
    # Bootstrap rule. The migration rules further below (markers "shared Vk queue ACCBE"
    # and "LUA Vk queue + proxy/file drain") only UPGRADE an already-bootstrapped file;
    # they cannot build it from vanilla. These two base rules produce the final form
    # directly from the shipped file, so a clean re-patch (e.g. after Steam verify)
    # reproduces a working SelectPlanet.lua. Because each injects the migration rule's
    # marker string, those migration rules then skip (already patched).
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\GameSetup\\SelectPlanet.lua",
        "marker": "function _acc_planet_folder()",
        "pattern": r"local m_currentFolder\s*=\s*nil;",
        "injection": (
            "\n-- ACCESSIBILITY: shared Vk queue ACCBE\n"
            "if type(ACCBEPlanetVkQueue) ~= \"table\" then ACCBEPlanetVkQueue = {} end\n"
            "-- ACCESSIBILITY: _acc_planet_folder bridge\n"
            "function _acc_planet_folder() return m_currentFolder end"
        ),
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\GameSetup\\SelectPlanet.lua",
        "marker": "ACCESSIBILITY: LUA Vk queue + proxy/file drain",
        "pattern": r"\tView\(m_currentFolder\);\s*\r?\nend",
        "multiline": True,
        "replacement": (
            "\tView(m_currentFolder);\n"
            "\t-- ACCESSIBILITY: LUA Vk queue + proxy/file drain (Havok has no io in PreGame)\n"
            "\tpcall(function()\n"
            "\t\tlocal q = ACCBEPlanetVkQueue;\n"
            "\t\tif type(q) == \"table\" then\n"
            "\t\t\twhile #q > 0 do\n"
            "\t\t\t\tif AccSelectPlanetTryKeyDown == nil then break end\n"
            "\t\t\t\tAccSelectPlanetTryKeyDown(table.remove(q, 1));\n"
            "\t\t\tend\n"
            "\t\tend\n"
            "\t\tif AccSelectPlanetDrainQueuedKeys then AccSelectPlanetDrainQueuedKeys(); end\n"
            "\tend);\n"
            "end"
        ),
    },
    # ── SelectPlanet: LUA Vk queue drain migration (upgrades older patched form) ────
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\GameSetup\\SelectPlanet.lua",
        "marker": "ACCESSIBILITY: LUA Vk queue + proxy/file drain",
        "pattern": (
            r"\tView\(m_currentFolder\);\s*\r?\n\t-- ACCESSIBILITY:[^\r\n]*\r?\n\t"
            r"pcall\(function\(\) if AccSelectPlanetDrainQueuedKeys then AccSelectPlanetDrainQueuedKeys\(\) end "
            r"end\);\s*\r?\nend"
        ),
        "multiline": True,
        "replacement": (
            "\tView(m_currentFolder);\n"
            "\t-- ACCESSIBILITY: LUA Vk queue + proxy/file drain (Havok has no io in PreGame)\n"
            "\tpcall(function()\n"
            "\t\tlocal q = ACCBEPlanetVkQueue;\n"
            "\t\tif type(q) == \"table\" then\n"
            "\t\t\twhile #q > 0 do\n"
            "\t\t\t\tif AccSelectPlanetTryKeyDown == nil then break end\n"
            "\t\t\t\tAccSelectPlanetTryKeyDown(table.remove(q, 1));\n"
            "\t\t\tend\n"
            "\t\tend\n"
            "\t\tif AccSelectPlanetDrainQueuedKeys then AccSelectPlanetDrainQueuedKeys(); end\n"
            "\tend);\n"
            "end"
        ),
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\SinglePlayer.lua",
        "pattern": r"Initialize\(\);",
        "marker": "pcall(include, \"CivBEAccess_SinglePlayerAccess\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_SinglePlayerAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR SinglePlayer include: \" .. tostring(_acc_err)) end"
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\SinglePlayer.lua",
        "pattern": (
            r"local leader = nil;\s*\r?\n\t\t\tfor leaderRow in "
            r"GameInfo\.Civilization_Leaders\{CivilizationType = civ\.Type\} do\s*\r?\n"
            r"\t\t\t\tleader = GameInfo\.Leaders\[ leaderRow\.LeaderheadType \];\s*\r?\n"
            r"\t\t\tend\s*\r?\n\t\t\tlocal leaderDescription = leader\.Description;\s*\r?\n"
            r"\s*\r?\n\s{12}str = str .. Locale\.ConvertTextKey\( "
            r"\"TXT_KEY_RANDOM_LEADER_CIV\", Locale\.ConvertTextKey\( leaderDescription \), "
            r"Locale\.ConvertTextKey\( civ\.ShortDescription \)\) .. \"\[NEWLINE\]\";"
        ),
        "multiline": True,
        "marker": "ACCESSIBILITY: SinglePlayer leader nil guard",
        "satisfied_pattern": (
            r"civ\s*=\s*GameInfo\.Civilizations\[\s*civIndex\s*\];\s*\r?\n\s*if\s+civ\s*~=\s*nil\s+then\s*\r?\n"
            r"\s*local leader = nil;"
        ),
        "replacement": (
            "\t\t\tif civ ~= nil then\n"
            "\t\t\tlocal leader = nil;\n"
            "\t\t\tfor leaderRow in GameInfo.Civilization_Leaders{CivilizationType = civ.Type} do\n"
            "\t\t\t\tlocal cand = GameInfo.Leaders[ leaderRow.LeaderheadType ];\n"
            "\t\t\t\tif cand ~= nil then leader = cand end\n"
            "\t\t\tend\n"
            "\t\t\tif leader ~= nil then\n"
            "\t\t\tlocal leaderDescription = leader.Description;\n"
            "\n"
            "            str = str .. Locale.ConvertTextKey( "
            "\"TXT_KEY_RANDOM_LEADER_CIV\", Locale.ConvertTextKey( leaderDescription ), "
            "Locale.ConvertTextKey( civ.ShortDescription )) .. \"[NEWLINE]\";\n"
            "\t\t\telse\n"
            "            str = str .. Locale.ConvertTextKey( civ.ShortDescription ) .. \"[NEWLINE]\";\n"
            "\t\t\tend\n"
            "\t\t\telse\n"
            "            str = str .. Locale.ConvertTextKey( \"TXT_KEY_RANDOM_LEADER\" ) .. \"[NEWLINE]\";\n"
            "\t\t\tend"
        ),
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\SinglePlayer.lua",
        "pattern": (
            r"(civ\s*=\s*GameInfo\.Civilizations\[\s*civIndex\s*\];)\s*\r?\n"
            r"(\s*local leader = nil;\s*\r?\n"
            r"\s*for leaderRow in GameInfo\.Civilization_Leaders\{CivilizationType = civ\.Type\} do\s*\r?\n"
            r"\s*local cand = GameInfo\.Leaders\[\s*leaderRow\.LeaderheadType\s*\];\s*\r?\n"
            r"\s*if cand ~= nil then leader = cand end\s*\r?\n"
            r"\s*end\s*\r?\n"
            r"\s*if leader ~= nil then\s*\r?\n"
            r"\s*local leaderDescription = leader\.Description;\s*\r?\n"
            r"\s*\r?\n\s*str = str \.\. Locale\.ConvertTextKey\(\s*"
            r"\"TXT_KEY_RANDOM_LEADER_CIV\", Locale\.ConvertTextKey\( leaderDescription \), "
            r"Locale\.ConvertTextKey\( civ\.ShortDescription \)\) \.\. \"\[NEWLINE\]\";\s*\r?\n"
            r"\s*else\s*\r?\n"
            r"\s*str = str \.\. Locale\.ConvertTextKey\(\s*civ\.ShortDescription\s*\) \.\. \"\[NEWLINE\]\";\s*\r?\n"
            r"\s*end)"
        ),
        "multiline": True,
        "satisfied_pattern": (
            r"civ\s*=\s*GameInfo\.Civilizations\[\s*civIndex\s*\];\s*\r?\n\s*if\s+civ\s*~=\s*nil\s+then\s*\r?\n"
            r"\s*local leader = nil;"
        ),
        "replacement": (
            r"\1\n"
            r"\tif civ ~= nil then\n"
            r"\2\n"
            r"\telse\n"
            '            str = str .. Locale.ConvertTextKey( "TXT_KEY_RANDOM_LEADER" ) .. "[NEWLINE]";\n'
            r"\tend"
        ),
    },
    # ── SinglePlayer.lua: migrate bad Lua from earlier injector (escaped quotes in source) ───
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\SinglePlayer.lua",
        "marker": "ACCESSIBILITY_FIXED_SP_ESCAPES",
        "satisfied_pattern": (
            r"str\s*=\s*str\s*\.\.\s*Locale\.ConvertTextKey\(\s*\"TXT_KEY_RANDOM_LEADER\"\s*\)"
        ),
        "pattern": (
            r"([\t ]*)str = str \.\. Locale\.ConvertTextKey\( \\\"TXT_KEY_RANDOM_LEADER\\\" \) "
            r"\.\. \\\"\[NEWLINE\]\\\";"
        ),
        "multiline": False,
        "replacement": (
            r'\1str = str .. Locale.ConvertTextKey( "TXT_KEY_RANDOM_LEADER" ) .. "[NEWLINE]"; '
            "-- ACCESSIBILITY_FIXED_SP_ESCAPES"
        ),
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\LoadMenu.lua",
        "pattern": r'g_IsModVersion = \(contextID == "ModdingSinglePlayer"\);',
        "marker": "pcall(include, \"CivBEAccess_LoadMenuAccess\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_LoadMenuAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR LoadMenu include: \" .. tostring(_acc_err)) end"
    },
    # ── ExitConfirm: Enter=Yes, Escape=No, announces on show ──────────────────
    {
        "path": "assets\\UI\\FrontEnd\\ExitConfirm.lua",
        "pattern": r"ContextPtr:SetInputHandler\( InputHandler \);",
        "marker": "pcall(include, \"CivBEAccess_ExitConfirmAccess\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_ExitConfirmAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR ExitConfirm include: \" .. tostring(_acc_err)) end"
    },
    # ── SelectSponsor: expose g_sponsors local + include ──────────────────────
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\GameSetup\\SelectSponsor.lua",
        "pattern": r"Controls\.SelectButton:RegisterCallback\( Mouse\.eLClick, OnAcceptSelectedSponsor \);",
        "marker": "pcall(include, \"CivBEAccess_SelectSponsorAccess\")",
        "injection": "\nfunction _acc_sponsors() return g_sponsors end\nfunction _acc_traits_query() return g_traitsQuery end\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_SelectSponsorAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR SelectSponsor include: \" .. tostring(_acc_err)) end"
    },
    # ── SelectSponsor: add traits accessor for installs patched before traits bridge
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\GameSetup\\SelectSponsor.lua",
        "pattern": (
            r"(function _acc_sponsors\(\) return g_sponsors end)(\s*\r?\n)(local _acc_ok, _acc_err = pcall\(include, \"CivBEAccess_SelectSponsorAccess\"\))"
        ),
        "multiline": True,
        "marker": "function _acc_traits_query()",
        "replacement": (
            r"\1\2function _acc_traits_query() return g_traitsQuery end\2\3"
        ),
    },
    # ── SelectPlanet: shared Vk queue (PreGame enqueue / SelectPlanet consume)
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\GameSetup\\SelectPlanet.lua",
        "marker": "ACCESSIBILITY: shared Vk queue ACCBE",
        "pattern": (
            r"(local m_currentFolder\s*=\s*nil;\s*\r?\n)(-- ACCESSIBILITY: _acc_planet_folder bridge)"
        ),
        "multiline": True,
        "replacement": (
            r"\1-- ACCESSIBILITY: shared Vk queue ACCBE\n"
            "if type(ACCBEPlanetVkQueue) ~= \"table\" then ACCBEPlanetVkQueue = {} end\n"
            r"\2"
        ),
    },
    # ── SelectPlanet: include access layer (folder bridge + queue above)
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\GameSetup\\SelectPlanet.lua",
        "pattern": r"function OnAcceptSelectedPlanet\(\)\s*\r?\n\tLuaEvents\.NextLoadout\(\);",
        "marker": "ACCBE_PlanetConfirmed",
        "replacement": (
            "function OnAcceptSelectedPlanet()\n"
            "\tACCBE_PlanetConfirmed = true;\n"
            "\tACCBE_PlanetConfirmSerial = (ACCBE_PlanetConfirmSerial or 0) + 1;\n"
            "\tif LuaEvents and LuaEvents.AccPlanetConfirmed then pcall(LuaEvents.AccPlanetConfirmed, ACCBE_PlanetConfirmSerial); end\n"
            "\tLuaEvents.NextLoadout();"
        ),
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\GameSetup\\SelectPlanet.lua",
        "pattern": (
            r"function OnAcceptSelectedPlanet\(\)\s*\r?\n"
            r"\tACCBE_PlanetConfirmed = true;\s*\r?\n"
            r"\tLuaEvents\.NextLoadout\(\);"
        ),
        "marker": "ACCBE_PlanetConfirmed_LuaEvent",
        "replacement": (
            "function OnAcceptSelectedPlanet()\n"
            "\tACCBE_PlanetConfirmed = true;\n"
            "\tACCBE_PlanetConfirmSerial = (ACCBE_PlanetConfirmSerial or 0) + 1;\n"
            "\tif LuaEvents and LuaEvents.AccPlanetConfirmed then pcall(LuaEvents.AccPlanetConfirmed, ACCBE_PlanetConfirmSerial); end\n"
            "\tLuaEvents.NextLoadout();"
        ),
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\GameSetup\\SelectPlanet.lua",
        "pattern": (
            r"function OnAcceptSelectedPlanet\(\)\s*\r?\n"
            r"\tACCBE_PlanetConfirmed = true;\s*\r?\n"
            r"\tif LuaEvents and LuaEvents\.AccPlanetConfirmed then pcall\(LuaEvents\.AccPlanetConfirmed\); end\s*\r?\n"
            r"\tLuaEvents\.NextLoadout\(\);"
        ),
        "marker": "ACCBE_PlanetConfirmSerial",
        "replacement": (
            "function OnAcceptSelectedPlanet()\n"
            "\tACCBE_PlanetConfirmed = true;\n"
            "\tACCBE_PlanetConfirmSerial = (ACCBE_PlanetConfirmSerial or 0) + 1;\n"
            "\tif LuaEvents and LuaEvents.AccPlanetConfirmed then pcall(LuaEvents.AccPlanetConfirmed, ACCBE_PlanetConfirmSerial); end\n"
            "\tLuaEvents.NextLoadout();"
        ),
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\GameSetup\\SelectPlanet.lua",
        "pattern": r"Initialize\(\);",
        "marker": "pcall(include, \"CivBEAccess_SelectPlanetAccess\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_SelectPlanetAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR SelectPlanet include: \" .. tostring(_acc_err)) end"
    },
    # ── SelectPlanet: remove legacy EOF duplicate _acc_planet_folder (early bridge owns it)
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\GameSetup\\SelectPlanet.lua",
        "pattern": (
            r"Initialize\(\);\s*"
            r"function _acc_planet_folder\(\) return m_currentFolder end\s*"
            r'(local _acc_ok, _acc_err = pcall\(include, "CivBEAccess_SelectPlanetAccess"\))'
        ),
        "satisfied_pattern": (
            r"Initialize\(\);\s*"
            r'local _acc_ok, _acc_err = pcall\(include, "CivBEAccess_SelectPlanetAccess"\)'
        ),
        "marker": "ACCESSIBILITY: SelectPlanet EOF folder dedupe",
        "multiline": True,
        "replacement": (
            'Initialize();\n'
            '-- ACCESSIBILITY: SelectPlanet EOF folder dedupe\n'
            r"\1"
        ),
    },
    # ── GameSetupScreen: announce difficulty/speed/size, Enter=Accept → PreGameScreen ─
    {
        "path": "assets\\UI\\FrontEnd\\GameSetup\\GameSetupScreen.lua",
        "pattern": r"Initialize\(\);",
        "marker": "pcall(include, \"CivBEAccess_GameSetupAccess\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_GameSetupAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR GameSetup include: \" .. tostring(_acc_err)) end"
    },
    # ── PreGameScreen migration chain ─────────────────────────────────────────
    # The rules below form a versioned upgrade chain. At any given moment the
    # live PreGameScreen.lua is in ONE state — vanilla, v1-patched, or
    # v2-patched — and only the rule matching that state will apply; the others
    # legitimately won't match. tools/verify_injector_anchors.py reports each
    # non-matching rule as FAIL; for this file expect ~6 FAILs that are not
    # actual breakage. Do not delete rules without confirming no install in the
    # field is still on the older state they upgrade from.
    #
    # Chain members (PreGameScreen):
    #   - "ACCESSIBILITY: CivBEAccess_EnqueuePlanetVkLua" upgrades the
    #     "pcall(include, CivBEAccess_PreGameAccess)" vanilla-first-patch.
    #   - "ACCBE_deferNextLoadout_v2" supersedes "ACCBE_deferNextLoadout".
    #   - "ACCBE_deferPreGameUpdateDisplay_v2" supersedes the v1
    #     "_accDeferPreGameUpdateDisplay" body shape.
    #
    # ── PreGameScreen: upgrade — insert Vk enqueue before existing Access include ──
    {
        "path": "assets\\UI\\FrontEnd\\PreGameScreen.lua",
        "marker": "ACCESSIBILITY: CivBEAccess_EnqueuePlanetVkLua",
        "pattern": (
            r"ContextPtr:SetInputHandler\( InputHandler \);\s*\r?\n"
            r"function _acc_current_section\(\)[^\r\n]+\s*\r?\n"
            r"local _acc_ok[^\r\n]+\s*\r?\n"
            r"if not _acc_ok[^\r\n]+\s*\r?\n"
        ),
        "multiline": True,
        "replacement": (
            "ContextPtr:SetInputHandler( InputHandler );\n"
            "-- ACCESSIBILITY: CivBEAccess_EnqueuePlanetVkLua\n"
            "if type(ACCBEPlanetVkQueue) ~= \"table\" then ACCBEPlanetVkQueue = {} end\n"
            "function CivBEAccess_EnqueuePlanetVkLua(v)\n"
            "\tlocal n = tonumber(v);\n"
            "\tif n == nil or n < 1 or n > 512 then return false end\n"
            "\ttable.insert(ACCBEPlanetVkQueue, n);\n"
            "\treturn true\n"
            "end\n"
            "function _acc_current_section() return m_CurrentSection end\n"
            "local _acc_ok, _acc_err = pcall(include, \"CivBEAccess_PreGameAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR PreGame include: \" .. tostring(_acc_err)) end\n"
        ),
    },
    # ── PreGameScreen: first patch (vanilla) — enqueue + Access include after InputHandler ─
    {
        "path": "assets\\UI\\FrontEnd\\PreGameScreen.lua",
        "pattern": r"ContextPtr:SetInputHandler\( InputHandler \);",
        "marker": "pcall(include, \"CivBEAccess_PreGameAccess\")",
        "injection": (
            "\n"
            "-- ACCESSIBILITY: CivBEAccess_EnqueuePlanetVkLua\n"
            "if type(ACCBEPlanetVkQueue) ~= \"table\" then ACCBEPlanetVkQueue = {} end\n"
            "function CivBEAccess_EnqueuePlanetVkLua(v)\n"
            "\tlocal n = tonumber(v);\n"
            "\tif n == nil or n < 1 or n > 512 then return false end\n"
            "\ttable.insert(ACCBEPlanetVkQueue, n);\n"
            "\treturn true\n"
            "end\n"
            "function _acc_current_section() return m_CurrentSection end\n"
            "local _acc_ok, _acc_err = pcall(include, \"CivBEAccess_PreGameAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR PreGame include: \" .. tostring(_acc_err)) end"
        ),
    },
    # ── PreGameScreen: mirror planet-selected flag for DLC (no Forge StartButton reads) ─
    {
        "path": "assets\\UI\\FrontEnd\\PreGameScreen.lua",
        "marker": "ACCBE_PlanetSelected mirror",
        "multiline": True,
        "pattern": (
            r"function OnPlanetSelected\( icon \)\s*\r?\n"
            r"\tif \( icon\[1\] == nil \) then\s*\r?\n"
            r"\t\tm_isPlanetSelected = false;\s*\r?\n"
            r"\t\tg_planetIcon = nil;\s*\r?\n"
            r"\telse\s*\r?\n"
            r"\t\tm_isPlanetSelected = true;\s*\r?\n"
            r"\t\tg_planetIcon = icon;\s*\r?\n"
            r"\tend\s*\r?\n"
            r"\tUpdateDisplay\(\);"
        ),
        "replacement": (
            "function OnPlanetSelected( icon )\n"
            "\tif ( icon[1] == nil ) then\n"
            "\t\tm_isPlanetSelected = false;\n"
            "\t\tg_planetIcon = nil;\n"
            "\t\tACCBE_PlanetSelected = false;\n"
            "\telse\n"
            "\t\tm_isPlanetSelected = true;\n"
            "\t\tg_planetIcon = icon;\n"
            "\t\tACCBE_PlanetSelected = true;\n"
            "\tend\n"
            "\t_accDeferPreGameUpdateDisplay();"
        ),
    },
    # ── PreGameScreen: defer UpdateDisplay off LuaEvents (keyboard path AV fix) ─
    {
        "path": "assets\\UI\\FrontEnd\\PreGameScreen.lua",
        "pattern": r"LuaEvents\.NextLoadout\.Add\( OnNextLoadout \);",
        "marker": "function _accDeferPreGameUpdateDisplay()",
        "injection": (
            "\n-- ACCESSIBILITY: defer PreGame UpdateDisplay off LuaEvents/key stack\n"
            "function _accDeferPreGameUpdateDisplay()\n"
            "\tif ACCBE_PreGameDeferFrames then\n"
            "\t\tACCBE_PreGameDeferFrames(UpdateDisplay, 1);\n"
            "\telseif ContextPtr and ContextPtr.SetUpdate and ContextPtr.ClearUpdate then\n"
            "\t\tContextPtr:SetUpdate(function()\n"
            "\t\t\tContextPtr:ClearUpdate();\n"
            "\t\t\tUpdateDisplay();\n"
            "\t\tend);\n"
            "\telse\n"
            "\t\tUpdateDisplay();\n"
            "\tend\n"
            "end\n"
        ),
    },
    {
        "path": "assets\\UI\\FrontEnd\\PreGameScreen.lua",
        "marker": "ACCBE_deferNextLoadout",
        "multiline": True,
        "pattern": (
            r"function OnNextLoadout\(\)\s*\r?\n"
            r"\tlocal nextSection = GetNextUnassignedSectionTypeAfter\( m_CurrentSection \);\s*\r?\n"
            r"\tif \(nextSection > 0\) then\s*\r?\n"
            r"\t\tRealizeSection\( nextSection \);\s*\r?\n"
            r"\telse\s*\r?\n"
            r"\t\tUpdateDisplay\(\);\s*\r?\n"
            r"\tend\s*\r?\n"
            r"\t\tEvents\.AudioPlay2DSound\(\"AS2D_INTERFACE_MENU_ITEM_MOUSE_OVER\"\);\s*\r?\n"
            r"end"
        ),
        "replacement": (
            "function OnNextLoadout()\n"
            "\tlocal nextSection = GetNextUnassignedSectionTypeAfter( m_CurrentSection );\n"
            "\tlocal function _accApplyNextLoadout()\n"
            "\t\tif (nextSection > 0) then\n"
            "\t\t\tRealizeSection( nextSection );\n"
            "\t\telse\n"
            "\t\t\tUpdateDisplay();\n"
            "\t\tend\n"
            "\tend\n"
            "\tif ACCBE_PreGameDeferFrames then\n"
            "\t\tACCBE_PreGameDeferFrames(_accApplyNextLoadout, 1);\n"
            "\telseif ContextPtr and ContextPtr.SetUpdate and ContextPtr.ClearUpdate then\n"
            "\t\tContextPtr:SetUpdate(function()\n"
            "\t\t\tContextPtr:ClearUpdate();\n"
            "\t\t\t_accApplyNextLoadout();\n"
            "\t\tend);\n"
            "\telse\n"
            "\t\t_accApplyNextLoadout();\n"
            "\tend\n"
            "\t\tEvents.AudioPlay2DSound(\"AS2D_INTERFACE_MENU_ITEM_MOUSE_OVER\");\n"
            "end"
        ),
    },
    {
        "path": "assets\\UI\\FrontEnd\\PreGameScreen.lua",
        "marker": "ACCBE_deferNextLoadout_v2",
        "multiline": True,
        "pattern": (
            r"function OnNextLoadout\(\)\s*\r?\n"
            r"\tlocal nextSection = GetNextUnassignedSectionTypeAfter\( m_CurrentSection \);\s*\r?\n"
            r"\tif ContextPtr and ContextPtr\.SetUpdate and ContextPtr\.ClearUpdate then\s*\r?\n"
            r"\t\tContextPtr:SetUpdate\(function\(\)\s*\r?\n"
            r"\t\t\tContextPtr:ClearUpdate\(\);\s*\r?\n"
            r"\t\t\tif \(nextSection > 0\) then\s*\r?\n"
            r"\t\t\t\tRealizeSection\( nextSection \);\s*\r?\n"
            r"\t\t\telse\s*\r?\n"
            r"\t\t\t\tUpdateDisplay\(\);\s*\r?\n"
            r"\t\t\tend\s*\r?\n"
            r"\t\tend\);\s*\r?\n"
            r"\telse\s*\r?\n"
            r"\t\tif \(nextSection > 0\) then\s*\r?\n"
            r"\t\t\tRealizeSection\( nextSection \);\s*\r?\n"
            r"\t\telse\s*\r?\n"
            r"\t\t\tUpdateDisplay\(\);\s*\r?\n"
            r"\t\tend\s*\r?\n"
            r"\tend\s*\r?\n"
            r"\t\tEvents\.AudioPlay2DSound\(\"AS2D_INTERFACE_MENU_ITEM_MOUSE_OVER\"\);\s*\r?\n"
            r"end"
        ),
        "replacement": (
            "function OnNextLoadout()\n"
            "\tlocal nextSection = GetNextUnassignedSectionTypeAfter( m_CurrentSection );\n"
            "\tlocal function _accApplyNextLoadout()\n"
            "\t\tif (nextSection > 0) then\n"
            "\t\t\tRealizeSection( nextSection );\n"
            "\t\telse\n"
            "\t\t\tUpdateDisplay();\n"
            "\t\tend\n"
            "\tend\n"
            "\tif ACCBE_PreGameDeferFrames then\n"
            "\t\tACCBE_PreGameDeferFrames(_accApplyNextLoadout, 1);\n"
            "\telseif ContextPtr and ContextPtr.SetUpdate and ContextPtr.ClearUpdate then\n"
            "\t\tContextPtr:SetUpdate(function()\n"
            "\t\t\tContextPtr:ClearUpdate();\n"
            "\t\t\t_accApplyNextLoadout();\n"
            "\t\tend);\n"
            "\telse\n"
            "\t\t_accApplyNextLoadout();\n"
            "\tend\n"
            "\t\tEvents.AudioPlay2DSound(\"AS2D_INTERFACE_MENU_ITEM_MOUSE_OVER\");\n"
            "end"
        ),
    },
    {
        "path": "assets\\UI\\FrontEnd\\PreGameScreen.lua",
        "marker": "ACCBE_deferPreGameUpdateDisplay_v2",
        "multiline": True,
        "pattern": (
            r"function _accDeferPreGameUpdateDisplay\(\)\s*\r?\n"
            r"\tif ContextPtr and ContextPtr\.SetUpdate and ContextPtr\.ClearUpdate then\s*\r?\n"
            r"\t\tContextPtr:SetUpdate\(function\(\)\s*\r?\n"
            r"\t\t\tContextPtr:ClearUpdate\(\);\s*\r?\n"
            r"\t\t\tUpdateDisplay\(\);\s*\r?\n"
            r"\t\tend\);\s*\r?\n"
            r"\telse\s*\r?\n"
            r"\t\tUpdateDisplay\(\);\s*\r?\n"
            r"\tend\s*\r?\n"
            r"end"
        ),
        "replacement": (
            "function _accDeferPreGameUpdateDisplay()\n"
            "\tif ACCBE_PreGameDeferFrames then\n"
            "\t\tACCBE_PreGameDeferFrames(UpdateDisplay, 1);\n"
            "\telseif ContextPtr and ContextPtr.SetUpdate and ContextPtr.ClearUpdate then\n"
            "\t\tContextPtr:SetUpdate(function()\n"
            "\t\t\tContextPtr:ClearUpdate();\n"
            "\t\t\tUpdateDisplay();\n"
            "\t\tend);\n"
            "\telse\n"
            "\t\tUpdateDisplay();\n"
            "\tend\n"
            "end"
        ),
    },
    {
        "path": "assets\\UI\\FrontEnd\\PreGameScreen.lua",
        "marker": "ACCBE_deferPlanetSelectedUpdate",
        "multiline": True,
        "pattern": (
            r"(\t\tACCBE_PlanetSelected = true;\s*\r?\n"
            r"\tend\s*\r?\n)"
            r"\tUpdateDisplay\(\);"
        ),
        "replacement": (
            r"\1"
            "\t_accDeferPreGameUpdateDisplay();"
        ),
    },
    # ── PreGameScreen: mirror Start-button gate into globals (avoid DLC Forge reads) ─
    {
        "path": "assets\\UI\\FrontEnd\\PreGameScreen.lua",
        "marker": "ACCESSIBILITY: ACCBE_PreGame_StartGate",
        "multiline": True,
        "pattern": (
            r"\t\tif \( isAdvancedOptionsValid \) then\s*\r?\n"
            r"\t\t\tControls\.StartButton:SetDisabled\( false \);\s*\r?\n"
            r"\t\t\tControls\.StartButton:SetToolTipString\( nil \);\s*\r?\n"
            r"\t\telse\s*\r?\n"
            r"\t\t\tControls\.StartButton:SetDisabled\( true \);\s*\r?\n"
            r"\t\t\tControls\.StartButton:SetToolTipString\( Locale\.ConvertTextKey\(\"TXT_KEY_BAD_TEAMS\"\) \);\s*\r?\n"
            r"\t\tend\s*\r?\n"
            r"\telse\s*\r?\n"
            r"\t\tControls\.StartButton:SetHide\( true \);\s*\r?\n"
            r"\tend"
        ),
        "replacement": (
            "\t\tif ( isAdvancedOptionsValid ) then\n"
            "\t\t\tControls.StartButton:SetDisabled( false );\n"
            "\t\t\tControls.StartButton:SetToolTipString( nil );\n"
            "\t\telse\n"
            "\t\t\tControls.StartButton:SetDisabled( true );\n"
            "\t\t\tControls.StartButton:SetToolTipString( Locale.ConvertTextKey(\"TXT_KEY_BAD_TEAMS\") );\n"
            "\t\tend\n"
            "\t\t-- ACCESSIBILITY: ACCBE_PreGame_StartGate (mirrors Forge state for DLC)\n"
            "\t\tACCBE_PreGame_StartGateVisible = true;\n"
            "\t\tACCBE_PreGame_StartClickOk = isAdvancedOptionsValid;\n"
            "\n"
            "\telse\n"
            "\t\tControls.StartButton:SetHide( true );\n"
            "\t\tACCBE_PreGame_StartGateVisible = false;\n"
            "\t\tACCBE_PreGame_StartClickOk = false;\n"
            "\tend"
        ),
    },
    # ── PreGameScreen: mouse Start must use minimal hide (same as keyboard start) ─
    {
        "path": "assets\\UI\\FrontEnd\\PreGameScreen.lua",
        "marker": "ACCBE_PreGameMarkSyncStart wrap",
        "pattern": (
            r"if not _acc_ok then print\(\"ACCESSIBILITY: ERROR PreGame include: \" \+ tostring\(_acc_err\)\) end"
        ),
        "injection": (
            "\n"
            "-- ACCESSIBILITY: ACCBE_PreGameMarkSyncStart wrap\n"
            "do\n"
            "\tlocal _acc_vanillaOnStart = OnStart;\n"
            "\tfunction OnStart()\n"
            "\t\tif ACCBE_PreGameMarkSyncStart then pcall(ACCBE_PreGameMarkSyncStart); end\n"
            "\t\treturn _acc_vanillaOnStart();\n"
            "\tend\n"
            "end\n"
        ),
    },
    # ── PreGameScreen: fire SectionChanged after RealizeSection updates m_CurrentSection ─
    {
        "path": "assets\\UI\\FrontEnd\\PreGameScreen.lua",
        "pattern": r"m_CurrentSection = sectionEnum;",
        "marker": "LuaEvents.SectionChanged(sectionEnum)",
        "injection": (
            "\n\tpcall(function() "
            "if LuaEvents.SectionChanged then LuaEvents.SectionChanged(sectionEnum) end "
            "end)"
        ),
    },
    # ── AdvancedSetup: Enter=Start, Escape=Back, Up/Down reads settings ───────
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\GameSetup\\AdvancedSetup.lua",
        "pattern": r"CreateSlotInstances\(\);",
        "marker": "pcall(include, \"CivBEAccess_AdvancedSetupAccess\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_AdvancedSetupAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR AdvancedSetup include: \" .. tostring(_acc_err)) end"
    },
    # ── OptionsMenu: audio slider navigation, Enter=OK, Escape=Cancel ─────────
    {
        "path": "assets\\UI\\Options\\OptionsMenu.lua",
        "pattern": r"Controls\.PinchSpeedSlider:SetValue\( OptionsManager\.GetPinchSpeed\(\) \/ 2 \);",
        "marker": "pcall(include, \"CivBEAccess_OptionsAccess\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_OptionsAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR Options include: \" .. tostring(_acc_err)) end"
    },
    # ── DLC/PremiumContentMenu: announce + toggle + Enter=OK ─────────────────
    {
        "path": "assets\\UI\\FrontEnd\\PremiumContentMenu.lua",
        "pattern": r"ContextPtr:SetShowHideHandler\( ShowHideHandler \);",
        "marker": "pcall(include, \"CivBEAccess_DLCAccess\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_DLCAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR DLC include: \" .. tostring(_acc_err)) end"
    },
    # ── WorldView: expose InterfaceModeMessageHandler helper + WorldViewAccess ──
    # _G is nil in CivBE's HavokScript — never use _G.x = y here.
    {
        "path": "assets\\UI\\InGame\\WorldView\\WorldView.lua",
        "pattern": r"InitializeWorldView\(\);",
        "marker": "pcall(include, \"CivBEAccess_WorldViewAccess\")",
        "injection": (
            "\nfunction _acc_wv_add_mode_handler(mode, event, fn)\n"
            "    if InterfaceModeMessageHandler[mode] then\n"
            "        InterfaceModeMessageHandler[mode][event] = fn\n"
            "    end\n"
            "end\n"
            "local _acc_ok, _acc_err = pcall(include, \"CivBEAccess_WorldViewAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR WorldView include: \" .. tostring(_acc_err)) end"
        )
    },
    # ── Expansion1 WorldView: Rising Tide overrides base WorldView.lua ────────
    # _G is nil in CivBE's HavokScript — never use _G.x = y here.
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\WorldView\\WorldView.lua",
        "pattern": r"InitializeWorldView\(\);",
        "marker": "pcall(include, \"CivBEAccess_WorldViewAccess\")",
        "injection": (
            "\nfunction _acc_wv_add_mode_handler(mode, event, fn)\n"
            "    if InterfaceModeMessageHandler[mode] then\n"
            "        InterfaceModeMessageHandler[mode][event] = fn\n"
            "    end\n"
            "end\n"
            "local _acc_ok, _acc_err = pcall(include, \"CivBEAccess_WorldViewAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR WorldView include: \" .. tostring(_acc_err)) end"
        )
    },
    # ── Expansion1 Advisors: stash event for keyboard dismiss / Show Me parity
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\WorldView\\Advisors.lua",
        "pattern": r"function OnAdvisorDisplayShow \(eventInfo\)\r?\n",
        "marker": "_acc_advisor_last_event",
        "injection": (
            "\t_acc_advisor_last_event = eventInfo;\n"
        )
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\WorldView\\Advisors.lua",
        "pattern": r"ContextPtr:SetInputHandler\( InputHandler \);",
        "marker": "pcall(include, \"CivBEAccess_AdvisorsAccess\")",
        "injection": (
            "\nlocal _acc_ok3, _acc_err3 = pcall(include, \"CivBEAccess_AdvisorsAccess\")\n"
            "if not _acc_ok3 then print(\"ACCESSIBILITY: ERROR Advisors include: \" .. tostring(_acc_err3)) end"
        )
    },
    # ── Advisor concept detail popup (opened from advisor questions)
    # Expose g_strConcept / g_strConceptList as globals BEFORE the include runs,
    # so our included DLC can read the active article concept. These are declared
    # `local` in vanilla AdvisorInfoPopup.lua (lines 7 and 70), making them
    # invisible to code loaded by `include()`. Without these getters our intro
    # speech read "Article. 2 items. Article." because _strConcept was nil and
    # the article title/body collapsed to the placeholder "Article".
    {
        "path": "assets\\UI\\InGame\\Popups\\AdvisorInfoPopup.lua",
        "pattern": r"local g_strConceptList = \{\};",
        "marker": "function _acc_advisor_concept_list()",
        "injection": (
            "\n-- ACCESSIBILITY: cross-file getters (locals aren't visible to include)\n"
            "function _acc_advisor_concept_list() return g_strConceptList end"
        ),
    },
    {
        "path": "assets\\UI\\InGame\\Popups\\AdvisorInfoPopup.lua",
        "pattern": r"local g_strConcept;",
        "marker": "function _acc_advisor_concept()",
        "injection": (
            "\nfunction _acc_advisor_concept() return g_strConcept end"
        ),
    },
    {
        "path": "assets\\UI\\InGame\\Popups\\AdvisorInfoPopup.lua",
        "pattern": r"ContextPtr:SetInputHandler\( InputHandler \);",
        "marker": "pcall(include, \"CivBEAccess_AdvisorInfoAccess\")",
        "injection": (
            "\nlocal _acc_ok4, _acc_err4 = pcall(include, \"CivBEAccess_AdvisorInfoAccess\")\n"
            "if not _acc_ok4 then print(\"ACCESSIBILITY: ERROR AdvisorInfo include: \" .. tostring(_acc_err4)) end"
        )
    },
    # ── TutorialPopup (base): keyboard + per-step accessors + wrap (non-RT installs)
    {
        "path": "assets\\UI\\InGame\\Popups\\TutorialPopup.lua",
        "pattern": r"ContextPtr:SetInputHandler\(InputHandler\);",
        "marker": "pcall(include, \"CivBEAccess_TutorialAccess\")",
        "injection": (
            "\nfunction _acc_tutorial_title()\n"
            "    if m_TutorialInfo then return Locale.ConvertTextKey(m_TutorialInfo.Description) end\n"
            "    return \"\"\n"
            "end\n"
            "function _acc_tutorial_step()\n"
            "    if m_CurrentStepInfo then return Locale.ConvertTextKey(m_CurrentStepInfo.Text) end\n"
            "    return \"\"\n"
            "end\n"
            "function _acc_nav_visible_step_count()\n"
            "    local n = m_CurrentStepInfoIndex\n"
            "    if n == nil or n < 1 then return 1 end\n"
            "    return n\n"
            "end\n"
            "function _acc_nav_step_text(stepIndex)\n"
            "    if m_StepInfos == nil or stepIndex < 1 then return \"\" end\n"
            "    local row = m_StepInfos[stepIndex]\n"
            "    if row == nil then return \"\" end\n"
            "    return Locale.ConvertTextKey(row.Text)\n"
            "end\n"
            "function _acc_nav_protip()\n"
            "    if m_TutorialInfo and m_TutorialInfo.ProTip then\n"
            "        return Locale.ConvertTextKey(m_TutorialInfo.ProTip)\n"
            "    end\n"
            "    return \"\"\n"
            "end\n"
            "local _acc_ok, _acc_err = pcall(include, \"CivBEAccess_TutorialAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR Tutorial include: \" .. tostring(_acc_err)) end"
        )
    },
    {
        "path": "assets\\UI\\InGame\\Popups\\TutorialPopup.lua",
        "pattern": r"Controls\.ProceedButton:RegisterCallback\(Mouse\.eLClick, Proceed\);",
        "marker": "pcall(include, \"CivBEAccess_TutorialWrap\")",
        "injection": (
            "\nlocal _acc_ok2, _acc_err2 = pcall(include, \"CivBEAccess_TutorialWrap\")\n"
            "if not _acc_ok2 then print(\"ACCESSIBILITY: ERROR TutorialWrap include: \" .. tostring(_acc_err2)) end"
        )
    },
    # ── Expansion1 TutorialPopup (2nd injection): TutorialWrap loads after ──────
    # Proceed, ShowWindow, HideWindow are all defined by line 163. This second
    # injection happens after Controls.ProceedButton:RegisterCallback so the
    # wrapping captures the real functions, not nil.
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Popups\\TutorialPopup.lua",
        "pattern": r"Controls\.ProceedButton:RegisterCallback\(Mouse\.eLClick, Proceed\);",
        "marker": "pcall(include, \"CivBEAccess_TutorialWrap\")",
        "injection": (
            "\nlocal _acc_ok2, _acc_err2 = pcall(include, \"CivBEAccess_TutorialWrap\")\n"
            "if not _acc_ok2 then print(\"ACCESSIBILITY: ERROR TutorialWrap include: \" .. tostring(_acc_err2)) end"
        )
    },
    # ── Expansion1 TutorialPopup (1st injection): keyboard handler ───────────
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Popups\\TutorialPopup.lua",
        "pattern": r"ContextPtr:SetInputHandler\(InputHandler\);",
        "marker": "pcall(include, \"CivBEAccess_TutorialAccess\")",
        "injection": (
            "\nfunction _acc_tutorial_title()\n"
            "    if m_TutorialInfo then return Locale.ConvertTextKey(m_TutorialInfo.Description) end\n"
            "    return \"\"\n"
            "end\n"
            "function _acc_tutorial_step()\n"
            "    if m_CurrentStepInfo then return Locale.ConvertTextKey(m_CurrentStepInfo.Text) end\n"
            "    return \"\"\n"
            "end\n"
            "function _acc_nav_visible_step_count()\n"
            "    local n = m_CurrentStepInfoIndex\n"
            "    if n == nil or n < 1 then return 1 end\n"
            "    return n\n"
            "end\n"
            "function _acc_nav_step_text(stepIndex)\n"
            "    if m_StepInfos == nil or stepIndex < 1 then return \"\" end\n"
            "    local row = m_StepInfos[stepIndex]\n"
            "    if row == nil then return \"\" end\n"
            "    return Locale.ConvertTextKey(row.Text)\n"
            "end\n"
            "function _acc_nav_protip()\n"
            "    if m_TutorialInfo and m_TutorialInfo.ProTip then\n"
            "        return Locale.ConvertTextKey(m_TutorialInfo.ProTip)\n"
            "    end\n"
            "    return \"\"\n"
            "end\n"
            "local _acc_ok, _acc_err = pcall(include, \"CivBEAccess_TutorialAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR Tutorial include: \" .. tostring(_acc_err)) end"
        )
    },
    # ── TechPopup: research chooser keyboard nav (arrow keys + Enter to select) ──
    {
        "path": "assets\\UI\\InGame\\TechPopup.lua",
        "pattern": r"ContextPtr:SetInputHandler\( InputHandler \);",
        "marker": "pcall(include, \"CivBEAccess_TechPopupAccess\")",
        "injection": (
            "\nfunction _acc_tech_steal_target() return stealingTechTargetPlayerID end\n"
            "local _acc_ok, _acc_err = pcall(include, \"CivBEAccess_TechPopupAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR TechPopup include: \" .. tostring(_acc_err)) end"
        )
    },
    # ── TechTree (radial web): arrow/Enter research; vanilla Enter only closed popup ──
    {
        "path": "assets\\UI\\InGame\\TechTree\\TechTree.lua",
        "pattern": r"Initialize\(\);\s*$",
        "multiline": True,
        "marker": "pcall(include, \"CivBEAccess_TechTreeAccess\")",
        "injection": (
            "\nlocal _acc_tt_ok, _acc_tt_err = pcall(include, \"CivBEAccess_TechTreeAccess\")\n"
            "if not _acc_tt_ok then print(\"ACCESSIBILITY: ERROR TechTree include: \" .. tostring(_acc_tt_err)) end"
        ),
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\TechTree\\TechTree.lua",
        "pattern": r"Initialize\(\);\s*$",
        "multiline": True,
        "marker": "pcall(include, \"CivBEAccess_TechTreeAccess\")",
        "injection": (
            "\nlocal _acc_tt_ok, _acc_tt_err = pcall(include, \"CivBEAccess_TechTreeAccess\")\n"
            "if not _acc_tt_ok then print(\"ACCESSIBILITY: ERROR TechTree include: \" .. tostring(_acc_tt_err)) end"
        ),
    },
    # ── GameMenu (pause / ESC): arrows + Enter; vanilla only Esc/Enter as dismiss ───
    {
        "path": "assets\\UI\\InGame\\Menus\\GameMenu.lua",
        "pattern": r"ContextPtr:SetInputHandler\( InputHandler \);",
        "marker": "CivBEAccess_GameMenu_InputDispatch",
        "injection": (
            "\ndo\n"
            "local _acc_gm_inc_ok, _acc_gm_inc_err = pcall(include, \"CivBEAccess_GameMenuAccess\")\n"
            "if not _acc_gm_inc_ok then print(\"ACCESSIBILITY: ERROR GameMenu include: \" .. tostring(_acc_gm_inc_err)) end\n"
            "local _acc_gm_in = InputHandler\n"
            "function CivBEAccess_GameMenu_InputDispatch(uiMsg, wParam, lParam)\n"
            "  if CivBEAccess_GameMenuTryKey and CivBEAccess_GameMenuTryKey(uiMsg, wParam, lParam) then\n"
            "    return true\n"
            "  end\n"
            "  return _acc_gm_in(uiMsg, wParam, lParam)\n"
            "end\n"
            "end\n"
        ),
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\GameMenu.lua",
        "pattern": r"ContextPtr:SetInputHandler\( InputHandler \);",
        "marker": "CivBEAccess_GameMenu_InputDispatch",
        "injection": (
            "\ndo\n"
            "local _acc_gm_inc_ok, _acc_gm_inc_err = pcall(include, \"CivBEAccess_GameMenuAccess\")\n"
            "if not _acc_gm_inc_ok then print(\"ACCESSIBILITY: ERROR GameMenu include: \" .. tostring(_acc_gm_inc_err)) end\n"
            "local _acc_gm_in = InputHandler\n"
            "function CivBEAccess_GameMenu_InputDispatch(uiMsg, wParam, lParam)\n"
            "  if CivBEAccess_GameMenuTryKey and CivBEAccess_GameMenuTryKey(uiMsg, wParam, lParam) then\n"
            "    return true\n"
            "  end\n"
            "  return _acc_gm_in(uiMsg, wParam, lParam)\n"
            "end\n"
            "end\n"
        ),
    },
    # ── LoadScreen: announce sponsor intro quote, Enter skips prologue ───────────
    # _acc_loadscreen_quote is set as a global before include so the file can read it.
    # On subsequent shows _acc_announce_loadscreen_quote is called directly (no re-include).
    {
        "path": "assets\\DLC\\Expansion1\\UI\\FrontEnd\\LoadScreen.lua",
        "pattern": r"Controls\.BackgroundText:LocalizeAndSetText\(quote\);",
        "marker": "CivBEAccess_LoadScreenAccess",
        "injection": (
            "\n_acc_loadscreen_quote = Locale.ConvertTextKey(quote)\n"
            "if _acc_announce_loadscreen_quote then\n"
            "    pcall(_acc_announce_loadscreen_quote)\n"
            "else\n"
            "    local _acc_ok, _acc_err = pcall(include, \"CivBEAccess_LoadScreenAccess\")\n"
            "    if not _acc_ok then print(\"ACCESSIBILITY: ERROR LoadScreen include: \" .. tostring(_acc_err)) end\n"
            "end"
        )
    },
    # ── Expansion1 ProductionPopup: announce + keyboard navigation ────────────
    # SetShowHideHandler is at line 1446, after InputHandler is defined (1405) and
    # registered (1421). Our file saves InputHandler and replaces ContextPtr handler.
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Popups\\ProductionPopup.lua",
        "pattern": r"ContextPtr:SetShowHideHandler\( ShowHideHandler \);",
        "marker": "pcall(include, \"CivBEAccess_ProductionPopupAccess\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_ProductionPopupAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR ProductionPopup include: \" .. tostring(_acc_err)) end"
    },
    # ── VirtuesPopup: choose virtue keyboard nav (arrow keys + Enter to select) ──
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Popups\\VirtuesPopup.lua",
        "pattern": r"ContextPtr:SetInputHandler\(InputHandler\);",
        "marker": "pcall(include, \"CivBEAccess_VirtuesPopupAccess\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_VirtuesPopupAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR VirtuesPopup include: \" .. tostring(_acc_err)) end"
    },
    # ── ChooseInternationalTradeRoute: browse + confirm keyboard nav ─────────────
    # Injection after SetShowHideHandler so both InputHandler and ShowHideHandler
    # are defined; the access file wraps both and re-registers them.
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Popups\\ChooseInternationalTradeRoutePopup.lua",
        "pattern": r"ContextPtr:SetShowHideHandler\( ShowHideHandler \);",
        "marker": "pcall(include, \"CivBEAccess_TradeRouteAccess\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_TradeRouteAccess\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR TradeRoute include: \" .. tostring(_acc_err)) end"
    },
    # ── UnitUpgradePopup: browse units + perks, apply perk keyboard nav ──────────
    # Injects accessor functions that expose the popup's local state (m_state,
    # m_unit, m_allUnits, etc.) as globals, then includes the access file.
    # Injection after Initialize() so State, m_*, Refresh, UpdateCurrentUpgrade
    # are all defined and ContextPtr:SetInputHandler(OnInput) has already run
    # (we re-register the wrapped OnInput immediately after the include).
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Popups\\UnitUpgradePopup.lua",
        "pattern": r"Initialize\(\);",
        "marker": "pcall(include, \"CivBEAccess_UnitUpgradeAccess\")",
        "injection": (
            "\nfunction _acc_upgrade_state() return m_state end\n"
            "function _acc_upgrade_unit() return m_unit end\n"
            "function _acc_upgrade_all_units() return m_allUnits end\n"
            "function _acc_upgrade_current_upgrade() return m_currentUpgrade end\n"
            "function _acc_upgrade_do_set_unit(u)\n"
            "    m_state = u.HasPendingUpgrade and State.UPGRADE_UNIT or State.VIEW_UNIT\n"
            "    m_unit = u; m_selectedUpgrade = nil; m_selectedPerk = nil\n"
            "    Refresh()\n"
            "end\n"
            "function _acc_upgrade_do_pick(upgrade, perk)\n"
            "    m_selectedUpgrade = upgrade; m_selectedPerk = perk\n"
            "    UpdateCurrentUpgrade()\n"
            "end\n"
            "local _acc_ok, _acc_err = pcall(include, \"CivBEAccess_UnitUpgradeAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR UnitUpgrade include: \" .. tostring(_acc_err)) end"
        )
    },
    # ── InGame boot: wrap ShowHideHandler + hook turn-start announcement ─────────
    {
        "path": "assets\\UI\\InGame\\InGame.lua",
        "pattern": r"ContextPtr:SetShowHideHandler\( ShowHideHandler \);",
        "marker": "pcall(include, \"CivBEAccess_InGame_Boot\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_InGame_Boot\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR InGame Boot include: \" .. tostring(_acc_err)) end"
    },
    # ── Expansion1 InGame: Rising Tide overrides base InGame.lua ─────────────
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\InGame.lua",
        "pattern": r"ContextPtr:SetShowHideHandler\( ShowHideHandler \);",
        "marker": "pcall(include, \"CivBEAccess_InGame_Boot\")",
        "injection": "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_InGame_Boot\")\nif not _acc_ok then print(\"ACCESSIBILITY: ERROR InGame Boot include: \" .. tostring(_acc_err)) end"
    },
    # ── InGame: chain planetfall arrow/Enter keys to AccPlanetfallKeyDown ────────
    {
        "path": "assets\\UI\\InGame\\InGame.lua",
        "pattern": (
            r"InterfaceModeMessageHandler\[InterfaceModeTypes\.INTERFACEMODE_PLANETFALL\]"
            r"\[KeyEvents\.KeyDown\]\s*=\s*function\(\s*wParam\s*,\s*lParam\s*\)\s*"
            r"if\(\s*wParam\s*==\s*Keys\.VK_ESCAPE\s*\)\s*then\s*"
            r"--[^\n]*\n\s*return true;\s*end\s*return false;\s*end"
        ),
        "marker": "AccPlanetfallKeyDown",
        "multiline": True,
        "replacement": (
            "InterfaceModeMessageHandler[InterfaceModeTypes.INTERFACEMODE_PLANETFALL]"
            "[KeyEvents.KeyDown] =\n"
            "function( wParam, lParam )\n"
            "\tif( wParam == Keys.VK_ESCAPE ) then\n"
            "\t\t-- don't allow escape key during planetfall\n"
            "        return true;\n"
            "    end\n"
            "    local _acc_okpf, _acc_retpf = pcall(function()\n"
            "        return AccPlanetfallKeyDown and AccPlanetfallKeyDown(wParam, lParam)\n"
            "    end)\n"
            "    if _acc_okpf and _acc_retpf then return true end\n"
            "    return false;\n"
            "end"
        ),
    },
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\InGame.lua",
        "pattern": (
            r"InterfaceModeMessageHandler\[InterfaceModeTypes\.INTERFACEMODE_PLANETFALL\]"
            r"\[KeyEvents\.KeyDown\]\s*=\s*function\(\s*wParam\s*,\s*lParam\s*\)\s*"
            r"if\(\s*wParam\s*==\s*Keys\.VK_ESCAPE\s*\)\s*then\s*"
            r"--[^\n]*\n\s*return true;\s*end\s*return false;\s*end"
        ),
        "marker": "AccPlanetfallKeyDown",
        "multiline": True,
        "replacement": (
            "InterfaceModeMessageHandler[InterfaceModeTypes.INTERFACEMODE_PLANETFALL]"
            "[KeyEvents.KeyDown] =\n"
            "function( wParam, lParam )\n"
            "\tif( wParam == Keys.VK_ESCAPE ) then\n"
            "\t\t-- don't allow escape key during planetfall\n"
            "        return true;\n"
            "    end\n"
            "    local _acc_okpf, _acc_retpf = pcall(function()\n"
            "        return AccPlanetfallKeyDown and AccPlanetfallKeyDown(wParam, lParam)\n"
            "    end)\n"
            "    if _acc_okpf and _acc_retpf then return true end\n"
            "    return false;\n"
            "end"
        ),
    },
    {
        "path": "assets\\UI\\FrontEnd\\LegalScreen.lua",
        "pattern": r"end\);",
        "marker": "ACCESSIBILITY: Auto-continue Legal Screen",
        "injection": "\n\n-- ACCESSIBILITY: Auto-continue Legal Screen\nlocal __acc_timer = 0\nContextPtr:SetUpdate(function(dTime)\n    __acc_timer = __acc_timer + dTime\n    if __acc_timer > 0.5 then\n        print(\"ACCESSIBILITY: Auto-continue Legal Screen\")\n        UIManager:DequeuePopup(ContextPtr)\n        ContextPtr:ClearUpdate()\n    end\nend)\n"
    },
    {
        "path": "assets\\UI\\InGame\\CityView\\CityView.lua",
        # City screen opens via OnEnterCityScreen; pCity is not file-global in shipping Lua.
        "pattern": r"function OnEnterCityScreen\(\)\s*\n\s*\n\tlocal city = UI\.GetHeadSelectedCity\(\);",
        "marker": "ACCESSIBILITY: City Screen Opened:",
        "injection": (
            "\n\tif city ~= nil then\n"
            "\t\tprint(\"ACCESSIBILITY: City Screen Opened: \" .. (city:GetName() or \"Unknown City\"))\n"
            "\tend"
        ),
    },
    # ── CityView (base): full access layer at end of file ─────────────────────────
    # ClearCachedDynamicUI is the last function in both CityView files. We inject
    # the include after it so OnEnterCityScreen and InputHandler are already defined
    # and can be wrapped by the access file.
    {
        "path": "assets\\UI\\InGame\\CityView\\CityView.lua",
        "pattern": (
            r"(function ClearCachedDynamicUI\(\)\s*\r?\n"
            r"\t-- Cache of \(sub\) UI elements\.\s*\r?\n"
            r"\tfor _,ui in pairs\( m_uiSpecialistStackCache \) do\s*\r?\n"
            r"\t\tui\.specialistsIM:ResetInstances\(\);\s*\r?\n"
            r"\tend\s*\r?\nend)"
        ),
        "multiline": True,
        "marker": "pcall(include, \"CivBEAccess_CityViewAccess\")",
        "replacement": (
            r"\1"
            "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_CityViewAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR CityView include: \" .. tostring(_acc_err)) end"
        ),
    },
    # ── CityView (Expansion1): Rising Tide overrides base CityView.lua ───────────
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\CityView\\CityView.lua",
        "pattern": (
            r"(function ClearCachedDynamicUI\(\)\s*\r?\n"
            r"\t-- Cache of \(sub\) UI elements\.\s*\r?\n"
            r"\tfor _,ui in pairs\( m_uiSpecialistStackCache \) do\s*\r?\n"
            r"\t\tui\.specialistsIM:ResetInstances\(\);\s*\r?\n"
            r"\tend\s*\r?\nend)"
        ),
        "multiline": True,
        "marker": "pcall(include, \"CivBEAccess_CityViewAccess\")",
        "replacement": (
            r"\1"
            "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_CityViewAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR CityView include: \" .. tostring(_acc_err)) end"
        ),
    },
    # ── QuestLogPopup (base): keyboard navigation ─────────────────────────────────
    # Injects after the last callback registration; ShowHideHandler and InputHandler
    # are both defined earlier so the access file can wrap them.
    {
        "path": "assets\\UI\\InGame\\Popups\\QuestLogPopup.lua",
        "pattern": r"Controls\.FilterShowFailed:RegisterCheckHandler\( OnFilterFailed \);",
        "marker": "pcall(include, \"CivBEAccess_QuestLogAccess\")",
        "injection": (
            "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_QuestLogAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR QuestLog include: \" .. tostring(_acc_err)) end"
        ),
    },
    # ── QuestLogPopup (Expansion1): Rising Tide overrides base ───────────────────
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Popups\\QuestLogPopup.lua",
        "pattern": r"Controls\.FilterShowFailed:RegisterCheckHandler\( OnFilterFailed \);",
        "marker": "pcall(include, \"CivBEAccess_QuestLogAccess\")",
        "injection": (
            "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_QuestLogAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR QuestLog include: \" .. tostring(_acc_err)) end"
        ),
    },
    # ── CovertOpsPanel (Expansion1): espionage agent/city navigation ─────────
    # Initialize() is the last call in the file. Inject after it.
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Popups\\CovertOpsPanel.lua",
        "pattern": r"Initialize\(\);",
        "marker": "pcall(include, \"CivBEAccess_CovertOpsAccess\")",
        "injection": (
            "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_CovertOpsAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR CovertOps include: \" .. tostring(_acc_err)) end"
        ),
    },
    # ── DiplomacyState_Actions (Expansion1): action list navigation ───────────
    # Injected after ContextPtr:SetInitHandler to ensure OnInitialize + global
    # functions like AddAction are already defined when the include runs.
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Diplomacy\\States\\DiplomacyState_Actions.lua",
        "pattern": r"ContextPtr:SetInitHandler\(OnInitialize\);",
        "marker": "pcall(include, \"CivBEAccess_DiplomacyStateAccess\")",
        "injection": (
            "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_DiplomacyStateAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR DiplomacyState include: \" .. tostring(_acc_err)) end"
        ),
    },
    # ── ArtifactsPopup (Expansion1): artifact combiner keyboard navigation ────
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Popups\\ArtifactsPopup.lua",
        "pattern": r"Initialize\(\);",
        "marker": "pcall(include, \"CivBEAccess_ArtifactsAccess\")",
        "injection": (
            "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_ArtifactsAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR ArtifactsAccess include: \" .. tostring(_acc_err)) end"
        ),
    },
    # ── DiplomacySummaryPopup (Expansion1): leader scoreboard navigation ──────
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Popups\\DiplomacySummaryPopup.lua",
        "pattern": r"Controls\.SortByWondersButton:RegisterCallback\(Mouse\.eLClick, OnSortByWonders\);",
        "marker": "pcall(include, \"CivBEAccess_DiplomacySummaryAccess\")",
        "injection": (
            "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_DiplomacySummaryAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR DiplomacySummary include: \" .. tostring(_acc_err)) end"
        ),
    },
    # ── TradeRouteOverview (Expansion1): browse active/available routes ───────
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Popups\\TradeRouteOverview.lua",
        "pattern": r"Initialize\(\);",
        "marker": "pcall(include, \"CivBEAccess_TradeRouteOverviewAccess\")",
        "injection": (
            "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_TradeRouteOverviewAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR TradeRouteOverview include: \" .. tostring(_acc_err)) end"
        ),
    },
    # ── EconomicOverview (Expansion1): row/column city navigation ─────────────
    {
        "path": "assets\\DLC\\Expansion1\\UI\\InGame\\Popups\\EconomicOverview.lua",
        "pattern": r"Initialize\(\);",
        "marker": "pcall(include, \"CivBEAccess_EconomicOverviewAccess\")",
        "injection": (
            "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_EconomicOverviewAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR EconOverview include: \" .. tostring(_acc_err)) end"
        ),
    },
    # ── EconomicOverview (base game): row/column city navigation ──────────────
    {
        "path": "assets\\UI\\InGame\\Popups\\EconomicOverview.lua",
        "pattern": r"Initialize\(\);",
        "marker": "pcall(include, \"CivBEAccess_EconomicOverviewAccess\")",
        "injection": (
            "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_EconomicOverviewAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR EconOverview include: \" .. tostring(_acc_err)) end"
        ),
    },
    # ── MilitaryOverview (base game): row/column unit navigation ──────────────
    {
        "path": "assets\\UI\\InGame\\Popups\\MilitaryOverview.lua",
        "pattern": r"Events\.GameplaySetActivePlayer\.Add\(OnClose\);",
        "marker": "pcall(include, \"CivBEAccess_MilitaryOverviewAccess\")",
        "injection": (
            "\nlocal _acc_ok, _acc_err = pcall(include, \"CivBEAccess_MilitaryOverviewAccess\")\n"
            "if not _acc_ok then print(\"ACCESSIBILITY: ERROR MilOverview include: \" .. tostring(_acc_err)) end"
        ),
    },
]

def patch_files():
    print("--- Senior Modder Injection Tool Initialized ---")
    logger.info("Injector started")
    
    if not os.path.exists(BACKUP_DIR):
        os.makedirs(BACKUP_DIR)
        print(f"Created backup directory: {BACKUP_DIR}")
        logger.info(f"Created backup directory: {BACKUP_DIR}")

    for target in FILES_TO_PATCH:
        full_path = os.path.join(GAME_PATH, target["path"])
        try:
            if not os.path.exists(full_path):
                msg = f"Could not find {target['path']}. Check GAME_PATH."
                print(f"Error: {msg}")
                logger.error(msg)
                continue

        # Create Backup
            backup_path = os.path.join(BACKUP_DIR, os.path.basename(full_path))
            if not os.path.exists(backup_path):
                shutil.copy(full_path, backup_path)
                print(f"Backed up {target['path']}")
                logger.info(f"Backed up {target['path']} -> {backup_path}")

        # Read and Inject
            with open(full_path, "r", encoding="utf-8") as f:
                content = f.read()

            marker = target.get("marker")
            if marker and marker in content:
                print(f"File {target['path']} is already patched (marker found). Skipping.")
                logger.info(f"Already patched, skipping: {target['path']}")
                continue

            satisfied_pattern = target.get("satisfied_pattern")
            if satisfied_pattern and re.search(satisfied_pattern, content, re.MULTILINE | re.DOTALL):
                print(f"File {target['path']} is already patched (satisfied pattern found). Skipping.")
                logger.info(f"Already patched, skipping by satisfied_pattern: {target['path']}")
                continue

        # Use regex to find the anchor point and append our injection after the matched text,
        # or replace the match when "replacement" is set.
            if target.get("multiline"):
                regex = re.compile(target["pattern"], re.MULTILINE | re.DOTALL)
            else:
                regex = re.compile(target["pattern"])
            if "replacement" in target:
                new_content, count = regex.subn(target["replacement"], content, count=1)
            else:
                new_content, count = regex.subn(
                    lambda m: m.group(0) + target["injection"], content, count=1
                )

            if count == 0:
                msg = f"Pattern not found in {target['path']} (no changes made)"
                print(f"Warning: {msg}")
                logger.warning(msg)
                continue

            with open(full_path, "w", encoding="utf-8") as f:
                f.write(new_content)

            print(f"Successfully patched: {target['path']}")
            logger.info(f"Successfully patched: {target['path']}")
        except Exception as e:
            logger.exception(f"Failed patching {target.get('path')}: {e}")
            print(f"Error patching {target.get('path')}: {e}")

if __name__ == "__main__":
    patch_files()
