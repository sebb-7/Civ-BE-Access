import os
import re

# Fixed DLC identity — never regenerate after first deploy.
_DLC_GUID = "{A3F7C2D1-8E4B-4A9F-B6C0-1D2E3F4A5B6C}"
_DLC_KEY  = "a3f7c2d18e4b4a9fb6c01d2e3f4a5b6c"


def _get_steam_root() -> str | None:
    if os.name != "nt":
        return None

    try:
        import winreg  # type: ignore

        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam") as key:
            steam_path, _ = winreg.QueryValueEx(key, "SteamPath")
            if steam_path and os.path.isdir(steam_path):
                return steam_path
    except Exception:
        pass

    program_files_x86 = os.environ.get("ProgramFiles(x86)")
    if program_files_x86:
        candidate = os.path.join(program_files_x86, "Steam")
        if os.path.isdir(candidate):
            return candidate

    return None


def _iter_steam_library_steamapps_dirs(steam_root: str):
    steamapps = os.path.join(steam_root, "steamapps")
    if os.path.isdir(steamapps):
        yield steamapps

    # Parse libraryfolders.vdf for additional library paths.
    vdf_path = os.path.join(steamapps, "libraryfolders.vdf")
    if not os.path.isfile(vdf_path):
        return

    try:
        raw = open(vdf_path, "r", encoding="utf-8", errors="ignore").read()
    except Exception:
        return

    # Handles both older and newer formats where a "path" field exists.
    for match in re.finditer(r"\"path\"\s*\"(?P<path>[^\"]+)\"", raw, flags=re.IGNORECASE):
        lib_path = match.group("path").replace("\\\\", "\\")
        if lib_path and os.path.isdir(lib_path):
            lib_steamapps = os.path.join(lib_path, "steamapps")
            if os.path.isdir(lib_steamapps):
                yield lib_steamapps


def _find_steam_game_install_dir(app_id: str, install_dir_name: str) -> str:
    steam_root = _get_steam_root()
    if not steam_root:
        raise RuntimeError("Could not locate Steam installation (SteamPath registry / ProgramFiles(x86) fallback failed).")

    for steamapps_dir in _iter_steam_library_steamapps_dirs(steam_root):
        manifest_path = os.path.join(steamapps_dir, f"appmanifest_{app_id}.acf")
        if os.path.isfile(manifest_path):
            return os.path.join(steamapps_dir, "common", install_dir_name)

    raise RuntimeError(
        f"Could not find Steam appmanifest for app_id={app_id}. "
        f"Looked in libraries under: {steam_root}"
    )

def deploy_dlc():
    import shutil

    repo_root = os.path.dirname(os.path.abspath(__file__))
    src_dlc   = os.path.join(repo_root, "src", "dlc")

    game_root = _find_steam_game_install_dir(
        app_id="65980",
        install_dir_name="Sid Meier's Civilization Beyond Earth",
    )
    assets_dir = os.path.join(game_root, "assets")
    if not os.path.isdir(assets_dir):
        raise RuntimeError(f"Detected game root does not look valid (missing assets folder): {game_root}")

    base_dir = os.path.join(assets_dir, "DLC", "DLC_CivBEAccess")

    # 1. Manifest
    manifest_path = os.path.join(base_dir, "DLC_CivBEAccess.CivBEPkg")
    os.makedirs(base_dir, exist_ok=True)
    manifest_content = f"""<?xml version="1.0" encoding="utf-8"?>
<CivBEPackage>
  <GUID>{_DLC_GUID}</GUID>
  <SteamApp>65980</SteamApp>
  <Version>100</Version>
  <Priority>200</Priority>
  <Key>{_DLC_KEY}</Key>
  <PTags>
    <Tag>Version</Tag>
  </PTags>
  <Name>
    <Value language="en_US">CivBE Access</Value>
  </Name>
  <Description>
    <Value language="en_US">Full keyboard and screen reader accessibility for Civilization: Beyond Earth</Value>
  </Description>
  <UISkin name="BaseGame" set="BaseGame" platform="Common">
    <Skin>
      <Directory>UI/FrontEnd</Directory>
      <Directory>UI/Shared</Directory>
      <Directory>UI/InGame</Directory>
    </Skin>
  </UISkin>
</CivBEPackage>
"""
    with open(manifest_path, "w", encoding="utf-8") as f:
        f.write(manifest_content)

    # Remove legacy manifest if present
    old_manifest = os.path.join(base_dir, "CivBEAccess.Civ5Pkg")
    if os.path.exists(old_manifest):
        os.remove(old_manifest)

    # 2. Copy all files from src/dlc/ into the DLC directory, mirroring the tree.
    copied = []
    for dirpath, _, filenames in os.walk(src_dlc):
        for fname in filenames:
            src_file = os.path.join(dirpath, fname)
            rel      = os.path.relpath(src_file, src_dlc)
            dst_file = os.path.join(base_dir, rel)
            os.makedirs(os.path.dirname(dst_file), exist_ok=True)
            shutil.copy2(src_file, dst_file)
            copied.append(rel)

    # 3. Remove files in the DLC UI tree that no longer exist in src/dlc/
    #    (guards against stale files from previous inline-generated deployments).
    ui_dir = os.path.join(base_dir, "UI")
    if os.path.isdir(ui_dir):
        for dirpath, _, filenames in os.walk(ui_dir):
            for fname in filenames:
                dst_file = os.path.join(dirpath, fname)
                rel      = os.path.relpath(dst_file, base_dir)
                src_file = os.path.join(src_dlc, rel)
                if not os.path.isfile(src_file):
                    os.remove(dst_file)
                    print(f"  removed stale: {rel}")

    print(f"Deploy complete. DLC folder: {base_dir}")
    print(f"  {len(copied)} file(s) copied:")
    for r in sorted(copied):
        print(f"    {r}")


# ── Real DLL name constants (shared by deploy and uninstall) ──────────────────
_HAVOK_DLL  = "HavokScript2013.2.0_Win32_FinalRelease.dll"
_HAVOK_REAL = "HavokScript2013.2.0_Win32_FinalRelease_real.dll"
_PROXY_SRC  = os.path.join(os.path.dirname(__file__), "src", "proxy", "build",
                            _HAVOK_DLL)
_TOLK_SRC   = os.path.join(os.path.dirname(__file__), "third_party", "tolk")


def deploy_proxy():
    """
    Installs the HavokScript proxy DLL into the game root.
    - Backs up the real DLL as _real.dll (idempotent).
    - Copies the built proxy DLL in its place.
    - Copies Tolk x86 DLLs from third_party/tolk/ into the game root.

    Run build-proxy.ps1 before calling this.
    """
    game_root = _find_steam_game_install_dir(
        app_id="65980",
        install_dir_name="Sid Meier's Civilization Beyond Earth",
    )

    havok_path = os.path.join(game_root, _HAVOK_DLL)
    real_path  = os.path.join(game_root, _HAVOK_REAL)

    if not os.path.isfile(havok_path):
        raise RuntimeError(f"HavokScript DLL not found: {havok_path}")
    if not os.path.isfile(_PROXY_SRC):
        raise RuntimeError(
            f"Proxy DLL not built yet: {_PROXY_SRC}\n"
            "Run build-proxy.ps1 first."
        )

    # Backup the real DLL (idempotent — skip if already backed up)
    if not os.path.isfile(real_path):
        import shutil
        shutil.copy2(havok_path, real_path)
        print(f"Backed up real DLL -> {real_path}")
    else:
        print(f"Real DLL backup already exists: {real_path}")

    # Copy proxy DLL
    import shutil
    shutil.copy2(_PROXY_SRC, havok_path)
    print(f"Proxy DLL installed -> {havok_path}")

    # Copy Tolk x86 DLLs
    if os.path.isdir(_TOLK_SRC):
        for fname in os.listdir(_TOLK_SRC):
            if fname.lower().endswith(".dll"):
                src = os.path.join(_TOLK_SRC, fname)
                dst = os.path.join(game_root, fname)
                shutil.copy2(src, dst)
                print(f"Tolk DLL installed -> {dst}")
    else:
        print(f"Warning: third_party/tolk not found — Tolk DLLs not copied ({_TOLK_SRC})")

    print("Proxy deploy complete.")
    print(
        "Proxy debug: each Havok DLL attach truncates %TEMP%\\proxy_debug.log and "
        "%USERPROFILE%\\Documents\\My Games\\Sid Meier's Civilization Beyond Earth\\"
        "CivBEAccess_debug\\proxy_console.log, lua_ndjson_mirror.ndjson, "
        "civbeaccess_keyboard_trace.log (+ deletes telemetry_ndjson.ndjson if present)."
    )


def uninstall_proxy():
    """
    Restores the original HavokScript DLL from the _real backup.
    Removes the proxy DLL and Tolk DLLs from the game root.
    """
    game_root = _find_steam_game_install_dir(
        app_id="65980",
        install_dir_name="Sid Meier's Civilization Beyond Earth",
    )

    havok_path = os.path.join(game_root, _HAVOK_DLL)
    real_path  = os.path.join(game_root, _HAVOK_REAL)

    if not os.path.isfile(real_path):
        print("No _real backup found — proxy may not have been installed. Nothing to do.")
        return

    import shutil
    shutil.copy2(real_path, havok_path)
    os.remove(real_path)
    print(f"Original DLL restored: {havok_path}")

    # Remove Tolk DLLs we copied
    if os.path.isdir(_TOLK_SRC):
        for fname in os.listdir(_TOLK_SRC):
            if fname.lower().endswith(".dll"):
                target = os.path.join(game_root, fname)
                if os.path.isfile(target):
                    os.remove(target)
                    print(f"Removed: {target}")

    print("Proxy uninstall complete.")


if __name__ == "__main__":
    import sys
    cmd = sys.argv[1] if len(sys.argv) > 1 else "dlc"
    if cmd == "proxy":
        deploy_proxy()
    elif cmd == "uninstall-proxy":
        uninstall_proxy()
    else:
        deploy_dlc()
