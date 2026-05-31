#!/usr/bin/env python3
"""
be_listener.py — CivBE-Access speech bridge.

Tails My Games\\...\\Logs\\Lua.log for lines containing ACCESSIBILITY: and speaks
the text after the tag via Tolk (32-bit). Run with env32\\Scripts\\python.exe.

This is the primary player audio path when in-process proxy speech is unavailable.
"""

from __future__ import annotations

import logging
import os
import sys
import time
from ctypes import CDLL, CFUNCTYPE, c_bool, c_wchar_p

TAG = "ACCESSIBILITY:"
POLL_INTERVAL_S = 0.12
HEARTBEAT_INTERVAL_S = 30.0

_REPO_ROOT = os.path.dirname(os.path.abspath(__file__))
_LOG_DIR = os.path.join(_REPO_ROOT, "Logs")


def _setup_logging() -> logging.Logger:
    os.makedirs(_LOG_DIR, exist_ok=True)
    log = logging.getLogger("be_listener")
    log.setLevel(logging.DEBUG)
    if log.handlers:
        return log
    fmt = logging.Formatter("%(asctime)s - be_listener - %(levelname)s - %(message)s")
    fh = logging.FileHandler(os.path.join(_LOG_DIR, "listener.log"), encoding="utf-8")
    fh.setFormatter(fmt)
    sh = logging.StreamHandler(sys.stdout)
    sh.setFormatter(fmt)
    log.addHandler(fh)
    log.addHandler(sh)
    return log


def _lua_log_path() -> str:
    profile = os.environ.get("USERPROFILE", "")
    return os.path.join(
        profile,
        "Documents",
        "My Games",
        "Sid Meier's Civilization Beyond Earth",
        "Logs",
        "Lua.log",
    )


def _steam_game_dir() -> str | None:
    if os.name != "nt":
        return None
    try:
        import winreg

        with winreg.OpenKey(winreg.HKEY_CURRENT_USER, r"Software\Valve\Steam") as key:
            steam_path, _ = winreg.QueryValueEx(key, "SteamPath")
        if not steam_path:
            return None
        candidate = os.path.join(
            steam_path,
            "steamapps",
            "common",
            "Sid Meier's Civilization Beyond Earth",
        )
        return candidate if os.path.isdir(candidate) else None
    except Exception:
        return None


def _tolk_dll_dirs() -> list[str]:
    dirs: list[str] = []
    game = _steam_game_dir()
    if game:
        dirs.append(game)
    for rel in (
        os.path.join("third_party", "tolk"),
        os.path.join("src", "proxy", "build"),
        os.path.join("tolk", "bin", "x86"),
        _REPO_ROOT,
    ):
        dirs.append(os.path.join(_REPO_ROOT, rel))
    dirs.append(_REPO_ROOT)
    seen: set[str] = set()
    out: list[str] = []
    for d in dirs:
        d = os.path.abspath(d)
        if d not in seen and os.path.isdir(d):
            seen.add(d)
            out.append(d)
    return out


def _load_tolk(log: logging.Logger):
    last_err = None
    for d in _tolk_dll_dirs():
        dll_path = os.path.join(d, "Tolk.dll")
        if not os.path.isfile(dll_path):
            continue
        if hasattr(os, "add_dll_directory"):
            try:
                os.add_dll_directory(d)
            except OSError as exc:
                last_err = exc
        os.environ["PATH"] = d + os.pathsep + os.environ.get("PATH", "")
        try:
            lib = CDLL(dll_path)
            log.debug("Loaded %s", dll_path)
            return lib
        except OSError as exc:
            last_err = exc
    raise RuntimeError(
        "Could not load Tolk.dll (x86). Copy Tolk x86 DLLs into third_party\\tolk "
        "or the game folder, then retry."
    ) from last_err


def _bind_tolk(lib):
    proto_load = CFUNCTYPE(None)
    load = proto_load(("Tolk_Load", lib))

    proto_is_loaded = CFUNCTYPE(c_bool)
    is_loaded = proto_is_loaded(("Tolk_IsLoaded", lib))

    proto_try_sapi = CFUNCTYPE(None, c_bool)
    try_sapi = proto_try_sapi(("Tolk_TrySAPI", lib))

    proto_prefer_sapi = CFUNCTYPE(None, c_bool)
    prefer_sapi = proto_prefer_sapi(("Tolk_PreferSAPI", lib))

    proto_speak = CFUNCTYPE(c_bool, c_wchar_p, c_bool)
    speak = proto_speak(("Tolk_Speak", lib))

    proto_silence = CFUNCTYPE(c_bool)
    silence = proto_silence(("Tolk_Silence", lib))

    return load, is_loaded, try_sapi, prefer_sapi, speak, silence


def _strip_legacy_tags(text: str) -> str:
    if text.startswith("[i] "):
        return text[4:]
    if text.startswith("[q] "):
        return text[4:]
    if text.startswith("[n] "):
        return text[4:]
    return text


def _extract_speech(line: str) -> str | None:
    """Return spoken text from an ACCESSIBILITY line (tags stripped)."""
    idx = line.find(TAG)
    if idx < 0:
        return None
    text = line[idx + len(TAG) :].strip()
    if not text:
        return None
    if text.startswith("ERROR"):
        return None
    if "ACCESSIBILITY_NDJSON" in line:
        return None
    text = _strip_legacy_tags(text)
    return text or None


def _trace_interrupt(line: str) -> bool | None:
    if "CIVBEACCESS_TRACE: [Speech] SPEAK" not in line:
        return None
    if "interrupt=true" in line:
        return True
    if "interrupt=false" in line:
        return False
    return None


def _tail_loop(log: logging.Logger) -> int:
    log.info("Initializing BE Listener with Tolk backend...")
    lib = _load_tolk(log)
    load, is_loaded, try_sapi, prefer_sapi, speak, silence = _bind_tolk(lib)
    try_sapi(True)
    prefer_sapi(False)
    load()
    if not is_loaded():
        log.error("Tolk_Load finished but Tolk_IsLoaded is false")
        return 2
    log.info("Tolk loaded successfully.")
    log.info("Bridge Active and standing by.")

    lua_path = _lua_log_path()
    log.info("Watching Lua.log: %s", lua_path)

    last_heartbeat = time.monotonic()
    last_spoken_text = ""
    last_spoken_at = 0.0
    pending_interrupt = True
    pos = 0

    if os.path.isfile(lua_path):
        try:
            pos = os.path.getsize(lua_path)
            log.info("Tailing Lua.log from offset %d (new lines only)", pos)
        except OSError:
            pos = 0

    while True:
        now = time.monotonic()
        if now - last_heartbeat >= HEARTBEAT_INTERVAL_S:
            log.debug("Heartbeat: Watcher is alive.")
            last_heartbeat = now

        if not os.path.isfile(lua_path):
            time.sleep(POLL_INTERVAL_S)
            continue

        try:
            size = os.path.getsize(lua_path)
        except OSError:
            time.sleep(POLL_INTERVAL_S)
            continue

        if size < pos:
            log.debug("Detected Lua.log truncation; rewound to start")
            pos = 0

        try:
            with open(lua_path, "r", encoding="utf-8", errors="replace") as f:
                f.seek(pos)
                chunk = f.read()
                pos = f.tell()
        except OSError as exc:
            log.debug("Read Lua.log failed: %s", exc)
            time.sleep(POLL_INTERVAL_S)
            continue

        if not chunk:
            time.sleep(POLL_INTERVAL_S)
            continue

        for raw_line in chunk.splitlines():
            line = raw_line.strip()
            if not line:
                continue
            trace_intr = _trace_interrupt(line)
            if trace_intr is not None:
                pending_interrupt = trace_intr
                continue
            text = _extract_speech(line)
            if not text:
                continue
            interrupt = pending_interrupt
            silence_before = interrupt
            now_line = time.monotonic()
            if text == last_spoken_text and (now_line - last_spoken_at) < 0.35:
                continue
            last_spoken_text = text
            last_spoken_at = now_line
            log.info(
                "Speaking (%s): %s",
                "interrupt" if interrupt else "queued",
                text,
            )
            try:
                if silence_before:
                    silence()
                if not speak(text, interrupt):
                    log.warning("Tolk_Speak returned false for: %s", text)
            except Exception as exc:
                log.error("Tolk_Speak failed: %s", exc)

        time.sleep(POLL_INTERVAL_S)


def main() -> int:
    log = _setup_logging()
    try:
        return _tail_loop(log)
    except KeyboardInterrupt:
        log.info("Bridge stopped.")
        return 0
    except Exception as exc:
        log.exception("Bridge failed: %s", exc)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
