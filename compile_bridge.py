#!/usr/bin/env python3
"""
compile_bridge.py — optional PyInstaller build for be_listener.exe (32-bit).

Run from repo root with env32:
  env32\\Scripts\\python.exe compile_bridge.py
"""

from __future__ import annotations

import os
import subprocess
import sys

REPO = os.path.dirname(os.path.abspath(__file__))
LISTENER = os.path.join(REPO, "be_listener.py")
DIST = os.path.join(REPO, "dist")
BUILD = os.path.join(REPO, "build")


def main() -> int:
    if not os.path.isfile(LISTENER):
        print("be_listener.py not found", file=sys.stderr)
        return 1
    cmd = [
        sys.executable,
        "-m",
        "PyInstaller",
        "--onefile",
        "--console",
        "--name",
        "be_listener",
        "--distpath",
        DIST,
        "--workpath",
        BUILD,
        "--specpath",
        REPO,
        LISTENER,
    ]
    print("Running:", " ".join(cmd))
    return subprocess.call(cmd, cwd=REPO)


if __name__ == "__main__":
    raise SystemExit(main())
