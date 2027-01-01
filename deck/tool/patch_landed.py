#!/usr/bin/env python3
"""Which patch files in a folder are in this tree, and which are not.

"Sent" is not "landed". A patch that was mailed and never merged is a patch
nobody can find later, and one that landed under another name looks lost to a
search that only looks for its text. This reads each patch's own hunks and asks
the tree three questions per hunk:

  the lines it adds are there      -> APPLIED
  the lines it removes are there   -> NOT APPLIED (the file is still the old one)
  neither is there                 -> MOVED (the file changed under it)

A patch is APPLIED when every hunk says so, NOT APPLIED when any hunk still
shows the old text, and MOVED when the tree holds neither image. MOVED is not a
verdict about whether its effect landed: `p1-beam-flanged-inertia` is MOVED and
its effect is in the tree as `teeSection()`. It means "ask a person", which is
the honest answer, and it is why this prints UNSURE rather than NOT FOUND.

    python3 deck/tool/patch_landed.py [folder] [--repo .]
"""
import os
import re
import subprocess
import sys


def repo_root(start):
    out = subprocess.run(["git", "rev-parse", "--show-toplevel"], cwd=start,
                         capture_output=True, text=True)
    return out.stdout.strip() or start


def read(path):
    try:
        return open(path, encoding="utf-8", errors="replace").read()
    except OSError:
        return None


def hunks(text):
    """(path, added[], removed[]) per file section of a git patch."""
    cur = None
    done = []
    for line in text.splitlines():
        if line.startswith("+++ b/"):
            if cur is not None:
                done.append(cur)
            cur = {"path": line[6:].strip(), "add": [], "del": []}
            continue
        if cur is None or line.startswith(("--- ", "@@", "+++", "diff ", "index ")):
            continue
        body = line[1:].strip() if line[:1] in "+- " else ""
        if len(body) < 12 or body.startswith(("//", "///", "*", "#")):
            continue
        if line.startswith("+"):
            cur["add"].append(body)
        elif line.startswith("-"):
            cur["del"].append(body)
    if cur is not None:
        done.append(cur)
    for h in done:
        yield h


def verdict(patch_text, root):
    applied = moved = 0
    still_old = []
    seen = 0
    for h in hunks(patch_text):
        p = os.path.join(root, h["path"])
        if not h["add"] and not h["del"]:
            continue
        seen += 1
        text = read(p)
        if text is None:
            still_old.append(h["path"] + " (file is gone)")
            continue
        flat = " ".join(text.split())
        add_in = any(" ".join(a.split()) in flat for a in h["add"]) if h["add"] else None
        del_in = any(" ".join(d.split()) in flat for d in h["del"]) if h["del"] else None
        if add_in and not del_in:
            applied += 1
        elif del_in and not add_in:
            still_old.append(h["path"])
        else:
            moved += 1
    if not seen:
        return "NO CODE", ""
    if still_old:
        return "NOT APPLIED", still_old[0]
    if applied and not moved:
        return "APPLIED", ""
    if applied:
        return "UNSURE", "%d of %d hunks moved under it" % (moved, seen)
    return "UNSURE", "no hunk's text is in the tree either way"


_LOG = None


def subject(text):
    m = re.search(r"^Subject: \[PATCH[^\]]*\]\s*(.+)$", text, re.M)
    return m.group(1).strip() if m else ""


def in_log(subj, root):
    """A commit whose message starts with this patch's subject."""
    if not subj:
        return ""
    key = subj[:34]
    global _LOG
    if _LOG is None:
        _LOG = subprocess.run(["git", "log", "--oneline", "--all", "-3000"],
                              cwd=root, capture_output=True, text=True).stdout
    for line in _LOG.splitlines():
        body = line.split(" ", 1)[1] if " " in line else ""
        if body.startswith(key):
            return line.split(" ", 1)[0]
    return ""


def main(argv):
    folder = next((a for a in argv if not a.startswith("-")), "/downloads")
    root = repo_root(".")
    rows = []
    logcache = {}
    for name in sorted(os.listdir(folder)):
        if not name.endswith((".patch", ".diff")):
            continue
        text = read(os.path.join(folder, name))
        if text is None:
            continue
        v, why = verdict(text, root)
        subj = subject(text)
        if v == "APPLIED":
            why = ""
        elif subj:
            c = in_log(subj, root)
            if c:
                why = (why + "  |  a commit carries its subject: " + c).strip()
        rows.append((name, v, why))
    width = max((len(r[0]) for r in rows), default=10)
    counts = {}
    print("%-*s  %-11s %s" % (width, "PATCH", "VERDICT", "WHY"))
    for name, v, why in rows:
        counts[v] = counts.get(v, 0) + 1
        print("%-*s  %-11s %s" % (width, name, v, why))
    print()
    print(", ".join("%d %s" % (n, k) for k, n in sorted(counts.items())))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
