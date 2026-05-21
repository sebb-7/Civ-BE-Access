"""Extract every English TXT_KEY entry from Civilization: Beyond Earth.

Scans the shipped English text XML for the base game and Rising Tide
(`Expansion1`), plus any other DLC that follows the same
`Gameplay/XML/Text/en_US` layout. Emits a markdown index of all discovered
`TXT_KEY_*` rows, grouped by source text file.

Run from this directory:
    python _extract.py

Output: text-keys.md next to this script.
"""

from __future__ import annotations

import argparse
import html
import os
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path
from xml.etree import ElementTree as ET

DEFAULT_GAME_ROOT = Path(
    r"C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization Beyond Earth"
)

TAG_RE = re.compile(r'<Row\s+Tag\s*=\s*"(TXT_KEY_[A-Z0-9_]+)"\s*>', re.IGNORECASE)
ROW_TEXT_RE = re.compile(
    r'<Row\s+Tag\s*=\s*"(TXT_KEY_[A-Z0-9_]+)"\s*>\s*<Text>(.*?)</Text>',
    re.IGNORECASE | re.DOTALL,
)


def resolve_game_root(arg: str | None) -> Path:
    if arg:
        return Path(arg)
    env_root = os.environ.get("CIVBE_GAME_ROOT")
    if env_root:
        return Path(env_root)
    return DEFAULT_GAME_ROOT


def find_text_files(game_root: Path) -> list[Path]:
    """Return English text XML files in base and DLC text directories."""
    roots: list[Path] = []

    base = game_root / "assets" / "Gameplay" / "XML" / "Text" / "en_US"
    if base.is_dir():
        roots.append(base)

    dlc_root = game_root / "assets" / "DLC"
    if dlc_root.is_dir():
        for text_dir in dlc_root.glob("*/Gameplay/XML/Text/en_US"):
            if text_dir.is_dir():
                roots.append(text_dir)

    out: list[Path] = []
    for root in roots:
        out.extend(root.rglob("*.xml"))
    return sorted(out, key=lambda p: str(p).lower())


def parse_file(path: Path) -> list[tuple[str, str]]:
    """Yield (tag, text) from a CivBE English text XML file."""
    try:
        tree = ET.parse(path)
    except ET.ParseError:
        return regex_parse(path)

    out: list[tuple[str, str]] = []
    for row in tree.iter("Row"):
        tag = row.get("Tag")
        if not tag or not tag.upper().startswith("TXT_KEY_"):
            continue
        text_el = row.find("Text")
        if text_el is None:
            continue
        text = "".join(text_el.itertext()).strip()
        out.append((tag, text))
    return out


def regex_parse(path: Path) -> list[tuple[str, str]]:
    raw = path.read_text(encoding="utf-8", errors="replace")
    out: list[tuple[str, str]] = []
    for match in ROW_TEXT_RE.finditer(raw):
        out.append((match.group(1), html.unescape(match.group(2).strip())))
    return out


def relpath(path: Path, game_root: Path) -> str:
    try:
        return str(path.relative_to(game_root)).replace("\\", "/")
    except ValueError:
        return str(path).replace("\\", "/")


def source_group(path: Path, game_root: Path) -> str:
    rp = relpath(path, game_root)
    parts = rp.split("/")
    if len(parts) >= 3 and parts[0].lower() == "assets" and parts[1].lower() == "dlc":
        dlc_name = parts[2]
        stem = path.stem
        return f"{dlc_name} / {stem}"
    return f"Base / {path.stem}"


def normalize_text(text: str) -> str:
    text = text.replace("\r\n", "[NEWLINE]").replace("\n", "[NEWLINE]")
    text = re.sub(r"\s+", " ", text).strip()
    return text


def write_markdown(
    out_path: Path,
    game_root: Path,
    files: list[Path],
    seen: dict[str, tuple[str, list[str], list[str]]],
    buckets: dict[str, list[tuple[str, str, list[str]]]],
) -> None:
    with out_path.open("w", encoding="utf-8", newline="\n") as handle:
        duplicate_count = sum(1 for _tag, (_text, srcs, _groups) in seen.items() if len(srcs) > 1)
        total_sources = sum(len(srcs) for _text, srcs, _groups in seen.values())

        handle.write("# Civilization: Beyond Earth Text Keys (EN_US)\n\n")
        handle.write(
            "Extracted from the shipped English text XML under "
            "`assets/Gameplay/XML/Text/en_US/` and DLC "
            "`assets/DLC/*/Gameplay/XML/Text/en_US/`.\n\n"
        )
        handle.write(f"- Game root: `{game_root}`\n")
        handle.write(f"- XML files scanned: {len(files)}\n")
        handle.write(f"- Unique TXT_KEY entries: {len(seen)}\n")
        handle.write(f"- Total row sources: {total_sources}\n")
        handle.write(f"- Keys declared in more than one source: {duplicate_count}\n\n")
        handle.write(
            "Lookup at runtime with `Locale.ConvertTextKey(\"TXT_KEY_X\")`. "
            "Text may contain CivBE markup such as `[ICON_ENERGY]`, "
            "`[COLOR_POSITIVE_TEXT]`, `[NEWLINE]`, or numbered placeholders.\n\n"
        )
        handle.write("Regenerate with `python _extract.py` from this directory.\n\n")
        handle.write("---\n\n")

        for group in sorted(buckets, key=str.lower):
            entries = sorted(buckets[group], key=lambda item: item[0])
            handle.write(f"## {group} ({len(entries)})\n\n")
            for tag, text, srcs in entries:
                display_text = normalize_text(text).replace("`", "\\`")
                src_text = ", ".join(f"`{src}`" for src in srcs)
                handle.write(f"- `{tag}` — {display_text}  \n  source: {src_text}\n")
            handle.write("\n")


def extract(game_root: Path, out_path: Path) -> tuple[int, int, int, Counter[str]]:
    files = find_text_files(game_root)
    print(f"Scanning {len(files)} English text XML files...", file=sys.stderr)

    # tag -> (text, source paths, source groups)
    seen: dict[str, tuple[str, list[str], list[str]]] = {}
    group_counts: Counter[str] = Counter()

    for path in files:
        group = source_group(path, game_root)
        rows = parse_file(path)
        group_counts[group] += len(rows)
        for tag, text in rows:
            source = relpath(path, game_root)
            if tag in seen:
                existing_text, sources, groups = seen[tag]
                if source not in sources:
                    sources.append(source)
                if group not in groups:
                    groups.append(group)
                if not existing_text and text:
                    seen[tag] = (text, sources, groups)
            else:
                seen[tag] = (text, [source], [group])

    buckets: dict[str, list[tuple[str, str, list[str]]]] = defaultdict(list)
    for tag, (text, sources, groups) in seen.items():
        group = groups[-1] if groups else "Unknown"
        buckets[group].append((tag, text, sources))

    write_markdown(out_path, game_root, files, seen, buckets)
    duplicate_count = sum(1 for _tag, (_text, srcs, _groups) in seen.items() if len(srcs) > 1)
    return len(files), len(seen), duplicate_count, group_counts


def main() -> int:
    parser = argparse.ArgumentParser(description="Extract CivBE English TXT_KEY rows.")
    parser.add_argument(
        "--game-root",
        default=None,
        help="CivBE game root. Defaults to CIVBE_GAME_ROOT or the standard Steam path.",
    )
    parser.add_argument(
        "--output",
        default=None,
        help="Output markdown path. Defaults to text-keys.md beside this script.",
    )
    args = parser.parse_args()

    game_root = resolve_game_root(args.game_root).resolve()
    if not game_root.is_dir():
        print(f"CivBE install not found at {game_root}", file=sys.stderr)
        return 1

    out_path = Path(args.output) if args.output else Path(__file__).parent / "text-keys.md"
    file_count, key_count, duplicate_count, group_counts = extract(game_root, out_path)

    print(
        f"Wrote {key_count} unique keys from {file_count} XML files "
        f"to {out_path}",
        file=sys.stderr,
    )
    print(f"{duplicate_count} keys were declared in multiple source files.", file=sys.stderr)
    for group, count in group_counts.most_common(10):
        print(f"{count:5d} rows: {group}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
