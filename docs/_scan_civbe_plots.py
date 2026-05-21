# Scan CivBE assets\UI\InGame\*.lua for Map.* and plausible CvPlot :Method(...) usage.
# Writes civbe-plot-api.md in this folder.

import re
from collections import Counter, defaultdict
from pathlib import Path

DOC_DIR = Path(__file__).resolve().parent
ROOT = Path(
    r"C:\Program Files (x86)\Steam\steamapps\common"
    r"\Sid Meier's Civilization Beyond Earth\assets\UI\InGame"
)
OUT_MD = DOC_DIR / "civbe-plot-api.md"

# Receiver before :Method( — dotted chains ok; avoids greedy nested parens
CALL_RE = re.compile(
    r"\b([\w\$][\w\d\[\]\.\$\"\']*(?:\(.*?\))?)\s*:\s*"
    r"((?:Get|Is|Has|Can|_|Count)?[A-Z][a-zA-Z\d_]*)\s*\("
)

MAP_CALL_RE = re.compile(r"\bMap\.(\w+)\s*\(")

CHAIN_RE = re.compile(
    r"([\w\.\[\]()]+?)\s*:\s*GetPlot\s*\(\s*\)"
    r"\s*:\s*((?:Get|Is|Has|Can|_|Count)?[A-Z][a-zA-Z\d_]*)\s*\("
)


def recv_leaf(receiver: str) -> str:
    r = receiver.strip()
    if "[" in r:
        r = r.split("[", 1)[0].strip()
    return r.split(".")[-1].strip().strip("\"'")


def looks_like_plot_receiver(leaf: str) -> bool:
    lm = leaf.lower()
    if not lm:
        return False
    # UI controls often contain Plot in the stem (ProductionPopup PlotSelectAnchoredButton, …)
    ui_markers = (
        "button", "anchor", "backing", "stack", "grid", "panel", "scrollbar",
        "pulldown", "slider", "thumb", "label", "icon", "image", "box", "bar",
        "scroll", "header", "select", "container", "instance", "control",
        "popup", "dialog", "window", "help", "text", "string", "field",
        "buyplot", "plotbutton", "plotanchor",
    )
    if any(marker in lm for marker in ui_markers):
        return False
    if lm in {"plot", "plotx", "ploty"}:
        return True
    if lm.endswith("plot"):
        return True
    return lm in {"pplot", "kplot", "tplot", "rplot", "mouseplot", "theplot", "loopplot", "adjacentplot"}


def recv_looks_plotish_for_substring(recv: str) -> bool:
    """For line-level filters (GetNumUnits etc.): reject Player/City/Team gets."""
    s = recv.strip().lower()
    if "player" in s or s.endswith("player"):
        return False
    if s.startswith("pcontrol") or s.startswith("control"):
        return False
    return "plot" in s


def log_wanted(wanted, rel, lineno, line, key):
    s = line.strip()
    if len(s) > 240:
        s = s[:237] + "..."
    wanted[key].append(f"{rel}:{lineno}:{s}")


def maybe_log_get_num_units(wanted, rel, lineno, line):
    if ":GetNumUnits(" not in line:
        return
    for m in re.finditer(r"([\w\.\[\]_\d]+)\s*:\s*GetNumUnits\s*\(", line):
        if recv_looks_plotish_for_substring(m.group(1)):
            log_wanted(wanted, rel, lineno, line, ":GetNumUnits(")
            return


def scan():
    plot_methods_cc: Counter[str] = Counter()
    plot_method_files: defaultdict[str, set[str]] = defaultdict(set)
    chain_methods_cc: Counter[str] = Counter()
    chain_method_files: defaultdict[str, set[str]] = defaultdict(set)
    map_methods_cc: Counter[str] = Counter()
    map_method_files: defaultdict[str, set[str]] = defaultdict(set)
    wanted: dict[str, list[str]] = defaultdict(list)

    for lua in sorted(ROOT.rglob("*.lua")):
        rel = lua.relative_to(ROOT).as_posix()
        try:
            text = lua.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue

        for m in MAP_CALL_RE.finditer(text):
            key = "Map." + m.group(1)
            map_methods_cc[key] += 1
            map_method_files[key].add(rel)

        lines = text.splitlines()
        for lineno, line in enumerate(lines, 1):
            if "Map.GetPlot(" in line:
                log_wanted(wanted, rel, lineno, line, "Map.GetPlot")

            if ":GetTerrainType(" in line:
                log_wanted(wanted, rel, lineno, line, ":GetTerrainType")
            if ":GetFeatureType(" in line:
                log_wanted(wanted, rel, lineno, line, ":GetFeatureType")

            # Resource can appear on pseudo-plots — keep all substring lines user asked for
            if ":GetResourceType(" in line:
                log_wanted(wanted, rel, lineno, line, ":GetResourceType")

            if ":GetPlotCity(" in line:
                log_wanted(wanted, rel, lineno, line, ":GetPlotCity")

            maybe_log_get_num_units(wanted, rel, lineno, line)

            # GetUnit(index) — substring but filter Players etc.
            if re.search(r":GetUnit\s*\(", line):
                for m in re.finditer(r"([\w\.\[\]_\d]+)\s*:\s*GetUnit\s*\(", line):
                    if recv_looks_plotish_for_substring(m.group(1)):
                        log_wanted(wanted, rel, lineno, line, ":GetUnit")
                        break

            for m in CHAIN_RE.finditer(line):
                meth = ":" + m.group(2)
                chain_methods_cc[meth] += 1
                chain_method_files[meth].add(rel)

            for m in MAP_CALL_RE.finditer(line):
                key = "Map." + m.group(1)
                map_method_files[key].add(rel)

            for m in CALL_RE.finditer(line):
                leaf = recv_leaf(m.group(1))
                if not looks_like_plot_receiver(leaf):
                    continue
                meth = ":" + m.group(2)
                plot_methods_cc[meth] += 1
                plot_method_files[meth].add(rel)

    return (
        plot_methods_cc,
        plot_method_files,
        chain_methods_cc,
        chain_method_files,
        map_methods_cc,
        map_method_files,
        wanted,
    )


def write_md(plot_cc, plot_files, chain_cc, chain_files, map_cc, map_files, wanted) -> None:
    lines = [
        "# CivBE plot API usage (`assets\\\\UI\\\\InGame` Lua)\n",
        "Source tree: Steam install `Sid Meier's Civilization Beyond Earth\\\\assets\\\\UI\\\\InGame\\\\**\\\\*.lua` "
        "(**149 files**).\n",
        "",
        "### How this doc was built",
        "- **`Map.*(`**: every distinct `Map` call and `Map.GetPlot` line list.",
        "- **Plot `:Method(`**: substring match on receivers whose **basename** looks like a map plot (`plot`, `mousePlot`, `pDestPlot`, `workingPlot`, `*Plot`, etc.), **excluding** UI widget names containing `PlotButton`, `PlotAnchor`, `BuyPlot`.",
        "- **`receiver:GetPlot():Method()`** chain: extra section (often `unit:GetPlot():GetFeatureType()`, etc.).",
        "- **`:GetNumUnits` / `:GetUnit` line lists**: only lines where the receiver token contains `plot` (filters `pPlayer:GetNumUnits`, etc.).",
        "",
        "### Caveats",
        "- Identical method names exist on other userdata (`GetX`, `GetY`, `GetTeam`, etc.).",
        "- Locals named `tile`, `hex`, `cell` are **not** classified as plots here.",
        "",
        "## Quick index: distinct `:Method` on plot-like receivers",
        "",
    ]
    for k in sorted(plot_cc.keys(), key=str.lower):
        lines.append(f"- `{k}`")
    lines.append("")

    lines.append("## `Map.GetPlot` call sites (substring `Map.GetPlot(`)\n")
    lines.append(f"**Lines:** {len(wanted['Map.GetPlot'])}\n")
    for e in wanted["Map.GetPlot"]:
        lines.append(f"- `{e}`")
    lines.append("")

    for title, key in [
        (":GetTerrainType(", ":GetTerrainType"),
        (":GetFeatureType(", ":GetFeatureType"),
        (":GetResourceType(", ":GetResourceType"),
        (":GetNumUnits(", ":GetNumUnits("),
        (":GetUnit(", ":GetUnit"),
        (":GetPlotCity(", ":GetPlotCity"),
    ]:
        lines.append(f"## Every line containing `{title}`\n")
        lines.append(f"**Count:** {len(wanted[key])}\n")
        for entry in wanted[key]:
            lines.append(f"- `{entry}`")
        lines.append("")

    lines.append("## `receiver:GetPlot():Method(` chains\n")
    lines.append(
        f"**Distinct methods:** {len(chain_cc)} - **Total:** {sum(chain_cc.values())}\n"
    )
    for k in sorted(chain_cc.keys(), key=lambda x: (-chain_cc[x], x)):
        lines.append(
            f"- **`{k}`** - {chain_cc[k]} calls in {len(chain_files[k])} file(s)"
        )
    lines.append("")

    lines.append("## All `Map.*(` calls (any method)\n")
    for k in sorted(map_cc.keys(), key=lambda x: (-map_cc[x], x)):
        lines.append(
            f"- **`{k}`** - {map_cc[k]} call(s) in {len(map_files[k])} file(s)"
        )
    lines.append("")

    lines.append("## Plot-like receivers: `:Method` call counts (heuristic)\n")
    lines.append(
        f"**Distinct methods:** {len(plot_cc)} - **Total calls:** {sum(plot_cc.values())}\n"
    )
    for k in sorted(plot_cc.keys(), key=lambda x: (-plot_cc[x], x)):
        lines.append(
            f"- **`{k}`** - {plot_cc[k]} calls in {len(plot_files[k])} file(s)"
        )

    OUT_MD.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> None:
    if not ROOT.is_dir():
        raise SystemExit(f"Game path not found: {ROOT}")
    (
        plot_cc,
        plot_files,
        chain_cc,
        chain_files,
        map_cc,
        map_files,
        wanted,
    ) = scan()
    write_md(plot_cc, plot_files, chain_cc, chain_files, map_cc, map_files, wanted)
    print(f"Wrote {OUT_MD}")


if __name__ == "__main__":
    main()
