#!/usr/bin/env python3
"""Extract overlay_event keys from src and emit Lua table entries."""
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "src"
# Known messages from migration (overlayId.eventId -> text)
MANUAL = {
    "world_view_access.choose_production": "Choose production.",
    "world_view_access.choose_research": "Choose research.",
    "world_view_access.select_a_landing_site": "Select a landing site.",
    "world_view_access.choose_virtue": "Choose virtue.",
    "world_view_access.unit_can_be_promoted": "Unit can be promoted.",
    "world_view_access.unit_needs_orders": "Unit needs orders.",
    "world_view_access.quest_decision_pending": "Quest decision pending.",
    "world_view_access.unit_upgrade_pending": "Unit upgrade pending.",
    "world_view_access.choose_affinity_bonus": "Choose affinity bonus.",
    "world_view_access.cannot_end_turn_yet_resolve_the_pending_decision_first": "Cannot end turn yet. Resolve the pending decision first.",
    "world_view_access.ending_turn": "Ending turn.",
}

pat = re.compile(
    r'Speech\.announce\("overlay_event",\s*\{\s*overlayId\s*=\s*"([^"]+)",\s*eventId\s*=\s*"([^"]+)"',
)

found = dict(MANUAL)
for path in ROOT.rglob("*.lua"):
    if "Speech.lua" in str(path):
        continue
    text = path.read_text(encoding="utf-8", errors="replace")
    for m in pat.finditer(text):
        key = f"{m.group(1)}.{m.group(2)}"
        if key not in found:
            # derive human text from eventId
            msg = m.group(2).replace("_", " ").strip()
            if msg:
                msg = msg[0].upper() + msg[1:] + "."
            found[key] = msg

lines = ["Speech._overlayStatic = {"]
for k in sorted(found.keys()):
    v = found[k].replace("\\", "\\\\").replace('"', '\\"')
    lines.append(f'    ["{k}"] = "{v}",')
lines.append("}")
print("\n".join(lines[:20]))
print(f"... {len(found)} total keys")
Path(__file__).with_name("overlay_static_snippet.lua").write_text("\n".join(lines), encoding="utf-8")
