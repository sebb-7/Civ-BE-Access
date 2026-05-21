# -*- coding: utf-8 -*-
"""
Scan CivBE Steam UI assets and emit docs/civbe_ui-audit.md.
"""

from __future__ import annotations

import re
import sys
from pathlib import Path

# Default install path; override with argv[1]
DEFAULT_UI_ROOT = Path(
    r"C:\Program Files (x86)\Steam\steamapps\common\Sid Meier's Civilization Beyond Earth\assets\UI"
)

SUBDIRS_IN_ORDER = ["FrontEnd", "InGame", "Shared"]


def read_text(p: Path) -> str:
    return p.read_text(encoding="utf-8", errors="replace")


def balanced_inner(s: str, open_paren_idx: int) -> str | None:
    if open_paren_idx >= len(s) or s[open_paren_idx] != "(":
        return None
    depth = 0
    for i in range(open_paren_idx, len(s)):
        c = s[i]
        if c == "(":
            depth += 1
        elif c == ")":
            depth -= 1
            if depth == 0:
                return s[open_paren_idx + 1 : i]
    return None


def split_args_top_level(args: str) -> tuple[str, str]:
    """Split at first ',' at depth 0; rest may contain further commas."""
    depth = 0
    for i, ch in enumerate(args):
        if ch == "(":
            depth += 1
        elif ch == ")":
            depth -= 1
        elif ch == "," and depth == 0:
            return args[:i].strip(), args[i + 1 :].strip()
    return args.strip(), ""


def normalize_handler(rest: str) -> str:
    r = rest.strip()
    low = r.lower()
    if low.startswith("function"):
        return "(anonymous function)"
    return r.split("\n")[0].strip() if r else ""


RCB_RE = re.compile(
    r"([\w`\.\[\]0-9]+(?:\s*\.\s*[\w`\[\]0-9]+)*)\s*:\s*RegisterCallback\s*\(",
    re.MULTILINE,
)


def extract_register_callbacks(src: str) -> list[tuple[str, str, str]]:
    """(receiver_expression, Mouse.* or arg1, handler summary)."""
    out: list[tuple[str, str, str]] = []
    for m in RCB_RE.finditer(src):
        recv = m.group(1).strip()
        open_idx = m.end() - 1
        inner = balanced_inner(src, open_idx)
        if inner is None:
            continue
        arg1, rest = split_args_top_level(inner)
        evt = arg1.strip()
        h_raw = normalize_handler(rest) if rest else ""
        if not h_raw:
            short = inner.replace("\n", " ").strip()
            if len(short) > 140:
                short = short[:137] + "…"
            h_raw = "(anonymous function)" if "function" in short.lower() else short
        out.append((recv, evt, h_raw))
    return out


def receiver_to_control_id(recv: str) -> str:
    """Prefer bare XML Control ID when Lua uses Controls.Foo exclusively."""
    recv = recv.strip()
    if recv.startswith("Controls."):
        rest = recv[len("Controls.") :]
        if "." not in rest and "[" not in rest:
            return rest
    return recv


def format_click_handler_line(recv: str, handler: str) -> str:
    if handler.startswith("(anonymous"):
        hn = handler
    else:
        hn = f"{handler}()" if handler else "()"
    cid = receiver_to_control_id(recv)
    return f"- {hn} → triggered by {cid}"


INCLUDE_DQ = re.compile(r'include\s*\(\s*"([^"]*)"\s*\)')
INCLUDE_SQ = re.compile(r"include\s*\(\s*'([^']*)'\s*\)")


def extract_includes_ordered(src: str) -> list[str]:
    items: list[tuple[int, str]] = []
    for mm in INCLUDE_DQ.finditer(src):
        items.append((mm.start(), mm.group(1)))
    for mm in INCLUDE_SQ.finditer(src):
        items.append((mm.start(), mm.group(1)))
    items.sort(key=lambda x: x[0])
    return [t[1] for t in items]


EVENTS_HDR = re.compile(r"\bEvents\.(\w+)\s*\.\s*Add\s*\(")
LUA_EVENTS_HDR = re.compile(r"\bLuaEvents\.(\w+)\s*\.\s*Add\s*\(")


def extract_event_registration(src: str, pattern: re.Pattern[str], prefix: str) -> list[str]:
    bullets: list[str] = []
    for m in pattern.finditer(src):
        name = m.group(1)
        open_idx = m.end() - 1
        inner_raw = balanced_inner(src, open_idx)
        if inner_raw is None:
            bullets.append(f"- {prefix}.{name}.Add(… _(unterminated parens)_)\n")
            continue
        body = inner_raw.strip()
        one = " ".join(body.split())
        if len(one) > 260:
            one = one[:257] + "…"
        if not body:
            bullets.append(f"- {prefix}.{name}.Add()\n")
        else:
            bullets.append(f"- {prefix}.{name}.Add({one})\n")
    return bullets


ID_IN_TAG = re.compile(
    r"<([\w:.-]+)\b[^>]*?\b(?:ID|Id|id)\s*=\s*(?:\"([^\"]+)\"|'([^']+)')",
    re.DOTALL,
)


def extract_xml_controls(xml_text: str) -> list[tuple[str, str]]:
    out: list[tuple[str, str]] = []
    for m in ID_IN_TAG.finditer(xml_text):
        tag = m.group(1)
        cid = m.group(2) or m.group(3) or ""
        out.append((tag, cid))
    return out


def section_from_subdir(name: str) -> str:
    return name if name in ("FrontEnd", "InGame", "Shared") else name


def showhide_bullets(ssh_handlers: list[str]) -> list[str]:
    """Match user template prose when handler is a single identifier."""
    bs: list[str] = []
    for h in ssh_handlers:
        stripped = h.strip()
        if re.fullmatch(r"\w+", stripped):
            bs.append(f"- {stripped}(isHide) registered on ContextPtr\n")
        else:
            compact = " ".join(stripped.split())
            if len(compact) > 200:
                compact = compact[:197] + "…"
            bs.append(f"- ContextPtr:SetShowHideHandler({compact})\n")
    return bs


def audit_folder(ui_root: Path, out_lines: list[str]) -> None:
    for sub in SUBDIRS_IN_ORDER:
        d = ui_root / sub
        if not d.is_dir():
            out_lines.append(f"\n# Missing folder: UI/{sub} (not found)\n\n")
            continue
        lua_files = sorted(d.rglob("*.lua"))
        audited_xml_paths: set[Path] = set()

        for lua_path in lua_files:
            xml_path = lua_path.with_suffix(".xml")
            has_xml = xml_path.is_file()
            if has_xml:
                audited_xml_paths.add(xml_path.resolve())

            rel = Path("UI") / lua_path.relative_to(ui_root)
            stem = lua_path.stem
            sect = section_from_subdir(sub)

            out_lines.append(f"## {stem} ({sect})\n")
            out_lines.append(f"**File:** {rel.as_posix()}\n")
            if has_xml:
                out_lines.append(f"**XML:** {(Path('UI') / xml_path.relative_to(ui_root)).as_posix()}\n")
            else:
                out_lines.append(
                    "**XML:** none _(no sibling `.xml` with matching basename beside this Lua file)_\n"
                )

            try:
                lua_src = read_text(lua_path)
            except OSError as e:
                out_lines.append(f"\n_(Failed to read Lua: {e})_\n\n---\n\n")
                continue

            # --- Controls ---
            out_lines.append("\n### Controls\n")
            if has_xml:
                try:
                    xtxt = read_text(xml_path)
                except OSError as e:
                    out_lines.append(f"- _(XML read error: {e})_\n")
                    ctrls = []
                else:
                    ctrls = extract_xml_controls(xtxt)
                if not ctrls:
                    out_lines.append("- _(no `id`, `Id`, or `ID` attributes found in XML)_\n")
                else:
                    for tag, cid in ctrls:
                        out_lines.append(f"- {cid} — {tag}\n")
            else:
                out_lines.append(
                    "- _(no paired XML filename — control IDs unknown from this Lua file alone)_\n"
                )

            # --- RegisterCallback (mouse / primary activation) ---
            out_lines.append("\n### Click Handlers\n")
            rcs = extract_register_callbacks(lua_src)
            if not rcs:
                out_lines.append("- _(no `:RegisterCallback(` matches)_\n")
            else:
                for recv, _evt, handler in rcs:
                    out_lines.append(format_click_handler_line(recv, handler) + "\n")

            # --- Show / Hide ---
            out_lines.append("\n### Show/Hide\n")
            ssh = []
            ssh_pat = re.compile(r"ContextPtr\s*:\s*SetShowHideHandler\s*\(", re.MULTILINE)
            for m in ssh_pat.finditer(lua_src):
                open_idx = m.end() - 1
                inner = balanced_inner(lua_src, open_idx)
                if inner is None:
                    ssh.append("(parse_error)")
                    continue
                fst, _ = split_args_top_level(inner)
                ssh.append(fst.strip() if fst.strip() else inner.strip()[:200])
            if not ssh:
                out_lines.append("- _(no `ContextPtr:SetShowHideHandler` registration)_\n")
            else:
                out_lines.extend(showhide_bullets(ssh))

            # --- Events ---
            out_lines.append("\n### Events\n")
            evb = extract_event_registration(lua_src, EVENTS_HDR, "Events")
            levb = extract_event_registration(lua_src, LUA_EVENTS_HDR, "LuaEvents")
            if evb:
                out_lines.extend(evb)
            if levb:
                out_lines.extend(levb)
            if not evb and not levb:
                out_lines.append("- _(none detected)_\n")

            # --- Input (single line yes/no only, per audit template) ---
            sih_pat = re.compile(r"ContextPtr\s*:\s*SetInputHandler\s*\(", re.MULTILINE)
            inp_calls = bool(sih_pat.search(lua_src))
            out_lines.append("\n### Input\n")
            out_lines.append(
                "- ContextPtr:SetInputHandler(fn) — "
                + ("yes\n" if inp_calls else "no\n")
            )

            includes = extract_includes_ordered(lua_src)
            out_lines.append("\n### Includes\n")
            if not includes:
                out_lines.append("- _(none detected)_\n")
            else:
                for inc in includes:
                    out_lines.append(f'- include("{inc}")\n')

            out_lines.append("\n---\n\n")

        # Standalone XML (no basename-matching Lua alongside this XML file).
        xml_all = sorted(d.rglob("*.xml"))
        for xp in xml_all:
            if xp.resolve() in audited_xml_paths:
                continue
            stem = xp.stem
            relx = Path("UI") / xp.relative_to(ui_root)
            sect = section_from_subdir(sub)
            out_lines.append(f"## {stem} ({sect})\n")
            out_lines.append("**File:** none (no `*.lua` with same basename beside this XML)\n")
            out_lines.append(f"**XML:** {relx.as_posix()}\n")
            out_lines.append("\n### Controls\n")
            try:
                xtxt = read_text(xp)
                ctrls = extract_xml_controls(xtxt)
                if not ctrls:
                    out_lines.append("- _(no `id`, `Id`, or `ID` attributes found)_\n")
                else:
                    for tag, cid in ctrls:
                        out_lines.append(f"- {cid} — {tag}\n")
            except OSError as e:
                out_lines.append(f"- _(XML read error: {e})_\n")
            out_lines.append(
                "\n### Click Handlers\n- _(no paired `.lua`; handlers live in another screen’s Lua)_\n"
            )
            out_lines.append("\n### Show/Hide\n- _(no paired `.lua`)_\n")
            out_lines.append("\n### Events\n- _(no paired `.lua`)_\n")
            out_lines.append("\n### Input\n- ContextPtr:SetInputHandler(fn) — no\n")
            out_lines.append("\n### Includes\n- _(no paired `.lua`)_\n")
            out_lines.append("\n---\n\n")


def main() -> int:
    ui_root = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT_UI_ROOT
    if not ui_root.is_dir():
        print(f"UI root not found: {ui_root}", file=sys.stderr)
        return 2

    out_lines: list[str] = [
        "# Civilization: Beyond Earth — UI audit\n\n",
        "Machine-generated **UI/FrontEnd**, **UI/InGame**, **UI/Shared** (when present); each folder finishes with "
        "**orphan XML** stubs (matching-basename Lua missing).\n\n"
        f"**Steam path:** `{ui_root}`  \n"
        "**Click handlers:** Lua `:RegisterCallback(` only (Firaxis activation / mouse click path). "
        "**Control IDs:** every `ID`/`Id`/`id` attribute instance in sibling XML (`id=` wording in Firaxis).\n\n"
        "---\n\n",
    ]

    audit_folder(ui_root, out_lines)

    repo_root = Path(__file__).resolve().parents[1]
    doc_path = repo_root / "docs" / "civbe-ui-audit.md"
    doc_path.parent.mkdir(parents=True, exist_ok=True)
    doc_path.write_text("".join(out_lines), encoding="utf-8")
    print(f"Wrote {doc_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
