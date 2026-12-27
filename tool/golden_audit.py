#!/usr/bin/env python3
"""How many goldens a range changed, and how many of them were a white screen.

    python3 tool/golden_audit.py bd498b75 HEAD
    python3 tool/golden_audit.py bd498b75 010e0b12     # one commit

The number the report needs. A re-recorded golden says "changed"; it does not
say "was wrong". A picture whose own ground was near-white in a dark app was a
picture of a screen the user never sees, and counting those is the difference
between a cleanup round and a discovery round.

Ground is read from the pixels around the frame's edge, not from the middle: a
screen's middle is a card or a drawing, its edge is the ground it sits on.
"""
import io
import subprocess
import sys

from PIL import Image

GOLDEN = "/test/goldens/"


def blob(rev, path):
    try:
        return subprocess.run(
            ["git", "show", "%s:%s" % (rev, path)],
            capture_output=True,
            check=True,
        ).stdout
    except subprocess.CalledProcessError:
        return None


def ground(data):
    """Mean luminance of the 2 px border, 0..255."""
    im = Image.open(io.BytesIO(data)).convert("L")
    w, h = im.size
    px = im.load()
    vals = []
    for x in range(w):
        for y in (0, 1, h - 2, h - 1):
            vals.append(px[x, y])
    for y in range(h):
        for x in (0, 1, w - 2, w - 1):
            vals.append(px[x, y])
    return sum(vals) / len(vals)


def main():
    base, head = sys.argv[1], sys.argv[2]
    out = subprocess.run(
        ["git", "diff", "--name-only", base, head],
        capture_output=True,
        text=True,
        check=True,
    ).stdout.split()
    changed = [p for p in out if GOLDEN in p]
    rows = []
    for p in changed:
        old = blob(base, p)
        if old is None:
            rows.append((p, None, None))
            continue
        new = blob(head, p)
        rows.append((p, ground(old), ground(new) if new else None))
    white = [r for r in rows if r[1] is not None and r[1] > 200]
    print("%s..%s: %d golden(s) changed" % (base, head, len(rows)))
    print("  %d were a white ground (>200) before" % len(white))
    for p, o, n in white:
        print("    %-52s %5.0f -> %s" % (p.split("/")[-1], o, "%.0f" % n if n else "-"))


if __name__ == "__main__":
    main()
