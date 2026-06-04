#!/usr/bin/env python3
"""Fix migrator-broken Speech.announce overlay_event lines (truncated closing parens)."""
from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "src" / "dlc"

# Migrator closed payload at the first ')' inside expr — restore ') } })' endings.
FIXES = [
    (r"GetButtonLabel\(id \} \}\)\)", r"GetButtonLabel(id) } })"),
    (r"table\.concat\(parts, \"\. \" \} \}\)\)", r'table.concat(parts, ". ") } })'),
    (r"_label\(item \} \}\)\)", r"_label(item) } })"),
    (r"_speak_main_text\( \} \}\)\)", r"_speak_main_text() } })"),
    (r"table\.concat\(parts, \"\. \" \} \}\) \.\. \"\.\"\)", r'table.concat(parts, ". ") .. "." } })'),
    (r"\(ok and msg \} \}\)", r"(ok and msg) } })"),
    (r"_formatAgent\(_agents\[_agentIdx\], _agentIdx, #_agents \} \}\)\)", r"_formatAgent(_agents[_agentIdx], _agentIdx, #_agents) } })"),
    (r"table\.concat\(parts, \"\. \" \} \}\)\)", r'table.concat(parts, ". ") } })'),
    (r"_questLabel\(_quests\[1\] \} \}\)\)", r"_questLabel(_quests[1]) } })"),
    (r"_ensurePeriod\(text \} \}\)\)", r"_ensurePeriod(text) } })"),
    (r'Text\.format\("TXT_KEY_CivBEAccess_SEARCH_NO_MATCH", buf, true \} \}\)\)', r'Text.format("TXT_KEY_CivBEAccess_SEARCH_NO_MATCH", buf, true) } })'),
    (r'Locale\.ConvertTextKey\("TXT_KEY_CivBEAccess_SEARCH_CLEARED", true \} \}\)\)', r'Locale.ConvertTextKey("TXT_KEY_CivBEAccess_SEARCH_CLEARED", true) } })'),
    (r"tostring\(header\.TurnNumber \} \}\) \.\. \"\.\"\)", r'tostring(header.TurnNumber) .. "." } })'),
    (r"\(it and it\.label \} \}\)", r"(it and it.label) } })"),
    (r"header \.\. \(\(ok and routeMsg \} \}\)", r"header .. ((ok and routeMsg) } })"),
    (r"tostring\(plot:GetX\( \} \}, \{ queued = true \}\)\) \.\. \", \" \.\. tostring\(plot:GetY\(\)\)",
     r'payload = { x = plot:GetX(), y = plot:GetY() } }, { queued = true })'),
    (r'eventId = \"tile\" \}\)\) \.\. \", \" \.\. tostring\(plot:GetY\(\)\) \.\. \"\.\"\)',
     r'eventId = "tile_coords", payload = { x = plot:GetX(), y = plot:GetY() } })'),
    (r'eventId = \"fear_and_respect_table_concat_parts\" \}\) \.\. \"\.\"\)',
     r'eventId = "fear_and_respect", payload = { parts = parts } })'),
    (r"payload = \{ expr = text, SCREEN_ID \}", r'payload = { text = text } }, { screenId = SCREEN_ID'),
    (r"payload = \{ expr = text, SPEECH_OWNER \}", r'payload = { text = text } }, { screenId = SPEECH_OWNER'),
    (r'eventId = \"dynamic\", payload = \{ expr = text \}', r'eventId = "speech_line", payload = { text = text }'),
]

WRAPPER_REPLACEMENTS = [
    (
        r'local function _sq\(text\)\s*\n\s*Speech\.announce\("overlay_event", \{ overlayId = "([^"]+)", eventId = "speech_line", payload = \{ text = text \} \}, \{ screenId = ([A-Z_]+) \}, \{ queued = true \}\)\s*\nend',
        None,
    ),
]


def fix_file(path: Path) -> bool:
    text = path.read_text(encoding="utf-8")
    orig = text
    for pat, repl in FIXES:
        text = re.sub(pat, repl, text)
    # speech_line wrappers: remove duplicate screenId in table (invalid); use opts.screenId
    text = re.sub(
        r'Speech\.announce\("overlay_event", \{ overlayId = "([^"]+)", eventId = "speech_line", payload = \{ text = text \} \}, \{ screenId = ([A-Z_]+) \}',
        r'Speech.announce("overlay_event", { overlayId = "\1", eventId = "speech_line", payload = { text = text } }, { screenId = \2',
        text,
    )
    if text != orig:
        path.write_text(text, encoding="utf-8")
        return True
    return False


def main() -> None:
    changed = []
    for path in ROOT.rglob("*.lua"):
        if fix_file(path):
            changed.append(path)
    print(f"fixed {len(changed)} files")
    for p in changed:
        print(" ", p.relative_to(ROOT.parent.parent))


if __name__ == "__main__":
    main()
