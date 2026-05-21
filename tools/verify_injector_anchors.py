#!/usr/bin/env python3
"""Verify CivBE injector anchors against a game install."""
from __future__ import annotations

import argparse
import importlib.util
import os
import re
import sys
from pathlib import Path


def _load_be_injector(repo_root: Path):
    rs = str(repo_root)
    if rs not in sys.path:
        sys.path.insert(0, rs)
    path = repo_root / "be_injector.py"
    spec = importlib.util.spec_from_file_location("be_injector", path)
    if spec is None or spec.loader is None:
        raise RuntimeError(f"Cannot load {path}")
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def _read_text(p: Path) -> str:
    return p.read_text(encoding="utf-8", errors="replace")


def check_entry(entry: dict, game_root: Path) -> str | None:
    rel = entry["path"].replace("\\", os.sep)
    full = game_root / rel
    if not full.is_file():
        return f"missing file: {rel}"

    text = _read_text(full)
    marker = entry.get("marker")
    if marker and marker in text:
        return None

    satisfied_pattern = entry.get("satisfied_pattern")
    if satisfied_pattern and re.search(satisfied_pattern, text, re.MULTILINE | re.DOTALL):
        return None

    pattern = entry["pattern"]
    flags = re.MULTILINE | re.DOTALL if entry.get("multiline") else 0
    rx = re.compile(pattern, flags)
    matches = list(rx.finditer(text))
    if len(matches) == 1:
        return None
    if len(matches) == 0:
        return f"unpatched and pattern not found: {rel}"
    return f"pattern matches {len(matches)} times (expected 1): {rel}"


def main() -> int:
    repo_root = Path(__file__).resolve().parent.parent
    ap = argparse.ArgumentParser(description="Verify be_injector anchors.")
    ap.add_argument(
        "--game-root",
        type=Path,
        default=None,
        help="Game root (default: CIVBE_GAME_ROOT or be_injector.GAME_PATH).",
    )
    args = ap.parse_args()

    mod = _load_be_injector(repo_root)
    game_root = args.game_root
    if game_root is None:
        game_root = Path(os.environ.get("CIVBE_GAME_ROOT", mod.GAME_PATH))
    game_root = game_root.resolve()

    if not game_root.is_dir():
        print(f"ERROR: game root is not a directory: {game_root}", file=sys.stderr)
        return 2

    failures: list[str] = []
    for entry in mod.FILES_TO_PATCH:
        err = check_entry(entry, game_root)
        if err:
            failures.append(err)
            print(f"FAIL  {entry['path']}: {err}")
        else:
            print(f"OK    {entry['path']}")

    if failures:
        print(
            f"\n{len(failures)} failure(s) out of {len(mod.FILES_TO_PATCH)} entries.",
            file=sys.stderr,
        )
        return 1
    print(f"\nAll {len(mod.FILES_TO_PATCH)} injector entries satisfied.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
