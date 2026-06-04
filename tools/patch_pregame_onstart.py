"""One-off: ensure PreGameScreen OnStart wrap is present."""
import os
import re

GAME_PATH = os.environ.get(
    "CIVBE_GAME_ROOT",
    r"C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization Beyond Earth",
)
fp = os.path.join(GAME_PATH, "assets", "UI", "FrontEnd", "PreGameScreen.lua")
with open(fp, "r", encoding="utf-8") as f:
    content = f.read()

if "ACCBE_PreGameMarkSyncStart wrap" in content:
    print("already patched")
    raise SystemExit(0)

needle = 'if not _acc_ok then print("ACCESSIBILITY: ERROR PreGame include: " .. tostring(_acc_err)) end'
if needle not in content:
    print("needle missing")
    raise SystemExit(1)
inj = (
    "\n"
    "-- ACCESSIBILITY: ACCBE_PreGameMarkSyncStart wrap\n"
    "do\n"
    "\tlocal _acc_vanillaOnStart = OnStart;\n"
    "\tfunction OnStart()\n"
    "\t\tif ACCBE_PreGameMarkSyncStart then pcall(ACCBE_PreGameMarkSyncStart); end\n"
    "\t\treturn _acc_vanillaOnStart();\n"
    "\tend\n"
    "end\n"
)
new_content = content.replace(needle, needle + inj, 1)
n = 1 if new_content != content else 0
if n != 1:
    print("pattern not found", n)
    raise SystemExit(1)
with open(fp, "w", encoding="utf-8") as f:
    f.write(new_content)
print("ok")
