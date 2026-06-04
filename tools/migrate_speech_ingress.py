#!/usr/bin/env python3
"""One-shot migrator: Speech.speakInterrupt/Queued -> Speech.announce('overlay_event', ...)."""
from __future__ import annotations

import re
import os
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "src"
SPEECH_FILE = ROOT / "dlc" / "UI" / "FrontEnd" / "CivBEAccess_Speech.lua"
SKIP = {
    SPEECH_FILE,
    ROOT / "dlc" / "UI" / "Shared" / "CivBEAccess_SpeechDiag.lua",
}

# overlayId from path
def overlay_id(path: Path) -> str:
    name = path.stem.replace("CivBEAccess_", "").replace("CivBEMap_", "")
    return re.sub(r"([a-z])([A-Z])", r"\1_\2", name).lower()


def slug(s: str) -> str:
    s = s.strip().strip('"').strip("'")
    s = re.sub(r"[^a-zA-Z0-9]+", "_", s).strip("_").lower()
    return (s[:60] or "event")


def event_id_from_literal(lit: str) -> str:
    if lit.startswith('"') or lit.startswith("'"):
        return slug(lit[1:lit.rfind(lit[0])])
    return "dynamic"


def replace_calls(text: str, oid: str) -> tuple[str, list[tuple[str, str]]]:
    events: list[tuple[str, str]] = []

    def repl_interrupt(m: re.Match) -> str:
        arg = m.group(1).strip()
        if arg.startswith("overlay_event"):
            return m.group(0)
        eid = event_id_from_literal(arg) if (arg.startswith('"') or arg.startswith("'")) else "dynamic"
        if eid == "dynamic":
            return (
                f'Speech.announce("overlay_event", '
                f'{{ overlayId = "{oid}", eventId = "dynamic", payload = {{ expr = {arg} }} }})'
            )
        events.append((f"{oid}.{eid}", arg.strip('"')))
        return (
            f'Speech.announce("overlay_event", '
            f'{{ overlayId = "{oid}", eventId = "{eid}" }})'
        )

    def repl_queued(m: re.Match) -> str:
        arg = m.group(1).strip()
        if arg.startswith("overlay_event"):
            return m.group(0)
        eid = event_id_from_literal(arg) if (arg.startswith('"') or arg.startswith("'")) else "dynamic"
        if eid == "dynamic":
            return (
                f'Speech.announce("overlay_event", '
                f'{{ overlayId = "{oid}", eventId = "dynamic", payload = {{ expr = {arg} }} }}, '
                f'{{ queued = true }})'
            )
        events.append((f"{oid}.{eid}", arg.strip('"')))
        return (
            f'Speech.announce("overlay_event", '
            f'{{ overlayId = "{oid}", eventId = "{eid}" }}, {{ queued = true }})'
        )

    text = re.sub(r"Speech\.speakInterrupt\s*\(\s*([^)]+)\)", repl_interrupt, text)
    text = re.sub(r"Speech\.speakQueued\s*\(\s*([^)]+)\)", repl_queued, text)
    return text, events


def main() -> None:
    all_events: dict[str, str] = {}
    for path in ROOT.rglob("*.lua"):
        if path in SKIP or "Speech.lua" in str(path) and path != SPEECH_FILE:
            if path.name == "CivBEAccess_Speech.lua":
                continue
        content = path.read_text(encoding="utf-8")
        if "Speech.speakInterrupt" not in content and "Speech.speakQueued" not in content:
            continue
        if path in SKIP:
            continue
        oid = overlay_id(path)
        new_content, evs = replace_calls(content, oid)
        if new_content != content:
            path.write_text(new_content, encoding="utf-8")
            print(f"updated {path.relative_to(ROOT.parent)}")
        for k, v in evs:
            all_events[k] = v

    print(f"collected {len(all_events)} static overlay events")


if __name__ == "__main__":
    main()
