#!/usr/bin/env python3
"""Render docs/unwired.md from test/wiring/unwired.txt.

The register is the source of truth and the guard is
`test/wiring/unwired_from_lib_test.dart`: the test walks lib/, works out what
`lib/main.dart` reaches, and fails when a dead file is not on the register or a
line on the register no longer describes the tree. This script adds nothing to
that rule. It only lays the same lines out for a reader, because a tab-separated
list is a good thing to check and a poor thing to read.

Run from deck/:  python3 tool/unwired_report.py
"""

from __future__ import annotations

import collections
import pathlib
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
REGISTER = ROOT / "test" / "wiring" / "unwired.txt"
OUT = ROOT / "docs" / "unwired.md"

DECISIONS = {
    "wire": "مكتوب ومش موصول: the code is there and no live path calls it. "
    "The reason names what would call it.",
    "superseded": "a live file does this job now. It can go when the owner of "
    "the drawing line says so; until then it stays, and the register says why.",
    "remove": "nothing needs it and nothing holds a clause in it.",
}


def read_register() -> list[tuple[str, str, str]]:
    rows = []
    for number, line in enumerate(REGISTER.read_text(encoding="utf-8").splitlines(), 1):
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        parts = line.split("|")
        if len(parts) != 3:
            raise SystemExit(f"line {number}: wanted path|decision|reason, got {line!r}")
        path, decision, reason = (p.strip() for p in parts)
        if decision not in DECISIONS:
            raise SystemExit(f"line {number}: {decision!r} is not a decision")
        rows.append((path, decision, reason))
    return rows


def lines_of(path: str) -> str:
    file = ROOT / path
    if not file.exists():
        return "-"
    with file.open(encoding="utf-8", errors="replace") as handle:
        return str(sum(1 for _ in handle))


def area(path: str) -> str:
    """The directory a file sits in, under lib: `dxf`, `engine/design/beam`, ``."""
    parts = path.split("/")
    if len(parts) <= 2:
        return ""
    return "/".join(parts[1:-1])


def main() -> int:
    rows = read_register()
    counts = collections.Counter(decision for _, decision, _ in rows)
    total_lines = 0
    for path, _, _ in rows:
        lines = lines_of(path)
        if lines != "-":
            total_lines += int(lines)

    out = [
        "# مكتوب ومش موصول — written, and no live path reaches it",
        "",
        f"{len(rows)} files under `deck/lib` are not reached from `lib/main.dart`: "
        f"{counts.get('wire', 0)} that should be wired, "
        f"{counts.get('superseded', 0)} that a live file has replaced, "
        f"{counts.get('remove', 0)} that can go. "
        f"{total_lines} lines of code.",
        "",
        "This page is generated from `test/wiring/unwired.txt`, which is the "
        "source of truth, and `test/wiring/unwired_from_lib_test.dart` is the "
        "guard: a file under lib that nothing reaches and this register does "
        "not name fails the build, and so does a line here whose file is "
        "reached again. The list only shrinks by wiring or deleting, never by "
        "editing the number in this paragraph.",
        "",
        "**Dead here means unreachable from `lib/main.dart`,** not \"imported "
        "by nobody\". On 30 December, 47 of the 105 were imported by another "
        "lib file - by another dead one. `lib/dxf/sheet_compose.dart` had "
        "fifteen importers and not one of them was reachable, so counting "
        "imports called the whole drawing line wired.",
        "",
        "## What each decision means",
        "",
    ]
    for decision, meaning in DECISIONS.items():
        out.append(f"- **{decision}** ({counts.get(decision, 0)}) — {meaning}")
    out.append("")

    by_area: dict[str, list[tuple[str, str, str]]] = collections.defaultdict(list)
    for path, decision, reason in rows:
        by_area[area(path)].append((path, decision, reason))

    for group in sorted(by_area):
        entries = sorted(by_area[group])
        where = f"lib/{group}/" if group else "lib/ (the root)"
        out.append(f"## `{where}` — {len(entries)}")
        out.append("")
        out.append("| file | lines | decision | what it holds and why it is not reached |")
        out.append("|---|---:|---|---|")
        for path, decision, reason in entries:
            name = path.split("/", 1)[1]
            out.append(f"| `{name}` | {lines_of(path)} | {decision} | {reason} |")
        out.append("")

    rendered = "\n".join(out) + "\n"
    current = OUT.read_text(encoding="utf-8") if OUT.exists() else ""
    summary = (f"{OUT.relative_to(ROOT)}: {len(rows)} files, {total_lines} lines, "
               f"{dict(counts)}")

    # A report that writes is a trap for the guard that runs after it: this
    # script wrote docs/unwired.md, index_guard.sh then said the index and the
    # disk disagreed, and the disagreement was the report's own output. The
    # default is a check now - it says whether the committed copy is current
    # and leaves the tree alone - and `--write` is how the doc is regenerated,
    # by a person who then commits it.
    if "--write" in sys.argv[1:]:
        OUT.write_text(rendered, encoding="utf-8")
        print(f"wrote {summary}")
        return 0

    if rendered == current:
        print(f"{summary} - committed copy is current")
        return 0

    was = current.splitlines()
    now = rendered.splitlines()
    print(f"{summary} - committed copy differs: {len(was)} lines committed, "
          f"{len(now)} rendered. Run with --write and commit the result.")
    return 1


if __name__ == "__main__":
    sys.exit(main())
