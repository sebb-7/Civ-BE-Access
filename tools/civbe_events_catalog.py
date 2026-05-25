# -*- coding: utf-8 -*-
"""Scan CivBE assets for Events.* and LuaEvents.* symbols; emit docs/civbe-events-catalog.md."""

from __future__ import annotations

import re
import sys
from collections import defaultdict
from pathlib import Path

DEFAULT_GAME = Path(
    r"C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization Beyond Earth"
)
EVENTS_SYM = re.compile(r"\bEvents\.(\w+)\b")
LUA_EVENTS_SYM = re.compile(r"\bLuaEvents\.(\w+)\b")

# Heuristic tagging for gameplay-moment announcements
_TOPIC_KEYWORDS = [
    ("Turn start/end", r"(?i)turn(batch)?|phase|beginturn|endturn|end.*turn|turnend|refresh.*alliances"),
    ("Unit selection changes", r"(?i)select.*unit|unit.*select|activation|active.*plot|selection|cursor|clicked.*city|clicked.*plot|hotkeyplot"),
    ("City screen open/close", r"(?i)city\s*screen|serial.*city|enter.*city|exit.*city|cityview"),
    ("Tech research complete", r"(?i)research|technology|techtree|grant.*tech"),
    ("Combat results", r"(?i)combat|battle|fight|damage|attack|intercept|bomber|ranged|rangedstrike"),
    ("Notifications/alerts", r"(?i)notification|popup|overlay|blocking|tutorial|achievement|toast|alarm|banner|nexturn"),
    ("Screen transitions", r"(?i)loadscreen|preload|shown|transition|interfaceshow|interfaceshown|context.*shown|uiremove|uireload|fullscreen"),
]


def _rel_display(p: Path, assets_root: Path) -> str:
    try:
        return p.relative_to(assets_root).as_posix()
    except ValueError:
        return p.name


def scan_tree(root: Path, assets_root: Path, bucket_e: dict, bucket_l: dict) -> None:
    if not root.is_dir():
        return
    for lu in sorted(root.rglob("*.lua")):
        try:
            text = lu.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        rel = _rel_display(lu, assets_root)
        for m in EVENTS_SYM.finditer(text):
            bucket_e[m.group(1)].add(rel)
        for m in LUA_EVENTS_SYM.finditer(text):
            bucket_l[m.group(1)].add(rel)


def tag_topics(events: set[str]) -> dict[str, list[str]]:
    """Map topic heading -> matching EventName stems (substring match on concatenated Events.X)."""
    out: dict[str, list[str]] = defaultdict(list)
    for name in sorted(events):
        needle = name
        for topic, rx in _TOPIC_KEYWORDS:
            if re.search(rx, needle):
                if name not in out[topic]:
                    out[topic].append(name)
    return out


def main() -> int:
    game_root = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_GAME
    assets = game_root / "assets"
    ui_root = assets / "UI"
    dlc_root = assets / "DLC"

    ev: dict[str, set[str]] = defaultdict(set)
    lv: dict[str, set[str]] = defaultdict(set)

    scan_tree(ui_root, assets, ev, lv)

    scan_tree(dlc_root, assets, ev, lv)

    repo_root = Path(__file__).resolve().parents[1]
    doc = repo_root / "docs" / "civbe-events-catalog.md"
    doc.parent.mkdir(parents=True, exist_ok=True)

    lines = [
        "# Civilization: Beyond Earth — Events / LuaEvents catalog\n\n",
        "Machine-generated: scans every `.lua` under `assets/UI` then `assets/DLC` for `Events.X` and "
        "`LuaEvents.X` (regex word-boundary after the dot).\nEach unique **X** appears once below with "
        "all referencing paths (**relative to `assets/`**).\n\n",
        f"**Game root:** `{game_root.resolve()}`\n\n---\n\n",
    ]

    tagged = tag_topics(set(ev.keys()) | set(lv.keys()))

    lines.append("## Events\n\n")
    for name in sorted(ev.keys()):
        files_sorted = sorted(ev[name])
        lines.append(f"- Events.{name} — found in: {', '.join(files_sorted)}\n")

    lines.append("\n## LuaEvents\n\n")
    for name in sorted(lv.keys()):
        files_sorted = sorted(lv[name])
        lines.append(f"- LuaEvents.{name} — found in: {', '.join(files_sorted)}\n")

    lines.append(
        "\n---\n\n## Likely gameplay-moment hooks "
        "(heuristic — keyword scan on Events/LuaEvents symbol names)\n\n"
        "_Verify in Lua before wiring accessibility; names alone are ambiguous._\n\n"
    )
    for topic in [
        "Turn start/end",
        "Unit selection changes",
        "City screen open/close",
        "Tech research complete",
        "Combat results",
        "Notifications/alerts",
        "Screen transitions",
    ]:
        syms = tagged.get(topic, [])
        if not syms:
            lines.append(f"### {topic}\n- _(none matched by keyword heuristic)_\n\n")
            continue
        lines.append(f"### {topic}\n")
        for s in sorted(syms):
            is_ev = s in ev
            is_lv = s in lv
            parts = []
            if is_ev:
                parts.append("Events")
            if is_lv:
                parts.append("LuaEvents")
            src = " + ".join(parts) if parts else "?"
            lines.append(f"- `{s}` — referenced via {src}\n")
        lines.append("\n")

    lines.append(
        "---\n\n## Notes\n\n"
        "- Occurrences inside string literals still match the regex sweep.\n"
        "- Paths are **`assets/…`**-relative (`UI/...`, `DLC/...`).\n"
    )

    doc.write_text("".join(lines), encoding="utf-8")
    print(f"Wrote {doc}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
