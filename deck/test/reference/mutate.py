# -*- coding: utf-8 -*-
"""Break a reference case on purpose and watch the harness notice.

Why this exists: a patch that adds a computed case cannot go red before it is
applied - the case is new, so nothing was failing without it. "The suite is
green" then proves the file parses, not that the case computes. This tool turns
that into a measurement: it breaks one case, runs the real `verify.py
--selftest` against the broken copy, and prints which quantities moved and by
how much.

    python3 mutate.py                 # every case refdata declares as computed
    python3 mutate.py --case C06      # one case
    python3 mutate.py --factor 1.01   # how far to move the load (default 1%)

Three rules the tool obeys, each learned by getting it wrong:

  * It refuses a target it cannot pin to exactly one place. The first version
    matched a line of source text, and C02, C06 and C07 share the line
    `L, w, E, I = 6.0, 10.0 + p` - so it broke C02 three times and reported
    C06 and C07 with zero failures. Zero failures reads as "safe" to anyone
    reading quickly; it meant "not touched". The break is applied inside the
    case's own function, and if the target is not unique there, the case is
    refused by name instead of guessed at.
  * Every row separates three states, because they mean different things:
    moved outside tolerance (verify will name it), moved inside tolerance (it
    changed, but not enough to fail - the place a real regression would hide),
    and did not move at all. A case with nothing outside tolerance is reported
    as not touched, never as a pass.
  * It reads the file it just wrote, never a cached import. A stale
    `__pycache__` next to `--src` once made every row read "0 moved, nothing
    touched" while the broken text sat on disk unread - the same false calm the
    tool exists to remove. Modules are now loaded from an explicit path with
    bytecode writing off, and the selftest runs with `-B`.

The tree is never modified: the copy that gets broken lives in a temporary
directory that is removed on the way out.
"""
import argparse
import importlib.util
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile

sys.dont_write_bytecode = True

HERE = os.path.dirname(os.path.abspath(__file__))
FILES = ["refdata.py", "verify.py", "structural-cases.json"]


def function_body(src, case_id):
    """(start, end) of the case function's text in src, or None."""
    head = "def c%d(p=0.0):" % int(case_id[1:])
    i = src.find(head)
    if i < 0:
        return None
    rest = src[i + len(head):]
    m = re.search(r"\n(?=def |# =)", rest)
    return i, i + len(head) + (m.start() if m else len(rest))


def load_target(chunk):
    """The numeric literal the case adds `p` to: `50.0 + p`."""
    hits = re.findall(r"([\d.]+) \+ p", chunk)
    return hits[0] if len(hits) == 1 else None


def load_refdata(path):
    """Import the refdata.py at this exact path, bypassing every cache."""
    spec = importlib.util.spec_from_file_location("refdata_under_test", path)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


def run_selftest(workdir):
    env = dict(os.environ, PYTHONDONTWRITEBYTECODE="1")
    r = subprocess.run([sys.executable, "-B", "verify.py", "--selftest"],
                       cwd=workdir, capture_output=True, text=True, env=env)
    failed = []
    m = re.search(r"FAILED: (.+)", r.stdout)
    if m:
        failed = [s.strip() for s in m.group(1).split(",")]
    return failed


def quantities_of(workdir, case_id):
    """name -> value, read from the file on disk."""
    mod = load_refdata(os.path.join(workdir, "refdata.py"))
    return {q["name"]: q["value"]
            for q in getattr(mod, "c%d" % int(case_id[1:]))()}


def tolerances(workdir):
    """case -> {quantity: tolerance}. The tolerance lives in the reference JSON
    and only there; refdata.py carries none, so there is nothing to disagree."""
    with open(os.path.join(workdir, "structural-cases.json"), encoding="utf-8") as f:
        d = json.load(f)
    return {c["id"]: {q["name"]: q["tol"] for q in c["quantities"]} for c in d["cases"]}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--case", default=None, help="one case id, e.g. C06")
    ap.add_argument("--factor", type=float, default=1.01,
                    help="multiply the case's load by this (default 1.01)")
    ap.add_argument("--src", default=HERE, help="where refdata.py lives")
    a = ap.parse_args()

    src_path = os.path.join(a.src, "refdata.py")
    src = open(src_path, encoding="utf-8").read()
    computed = sorted(getattr(load_refdata(src_path), "COMPUTED", set()))
    if not computed:
        print("refdata.py declares no COMPUTED cases: nothing to break")
        return 1

    cases = [a.case] if a.case else computed
    work = tempfile.mkdtemp(prefix="mutate-")
    try:
        for f in FILES:
            shutil.copy(os.path.join(a.src, f), work)
        base = {cid: quantities_of(work, cid) for cid in computed}
        tolmap = tolerances(work)

        print("%-5s %-7s %-8s %-7s %-6s %s"
              % ("case", "broken", "outside", "inside", "still",
                 "first names that moved outside tolerance"))
        refused = 0
        silent = 0
        for cid in cases:
            span = function_body(src, cid)
            if span is None:
                print("%-5s refused: no function c%d(p=0.0) in refdata.py"
                      % (cid, int(cid[1:])))
                refused += 1
                continue
            chunk = src[span[0]:span[1]]
            literal = load_target(chunk)
            if literal is None:
                print("%-5s refused: the case adds `p` to more than one number, so the tool "
                      "will not guess which one is its load" % cid)
                refused += 1
                continue
            broken_chunk = chunk.replace("%s + p" % literal,
                                         "%r + p" % (float(literal) * a.factor), 1)
            broken_path = os.path.join(work, "refdata.py")
            with open(broken_path, "w", encoding="utf-8") as f:
                f.write(src[:span[0]] + broken_chunk + src[span[1]:])
            failed = run_selftest(work)
            mine = [x for x in failed if x.startswith(cid + ".")]
            values = quantities_of(work, cid)
            outside, inside, still = [], [], 0
            for k, v in values.items():
                if k not in base[cid]:
                    continue
                ref = base[cid][k]
                tol = tolmap.get(cid, {}).get(k, 1e-9)
                d = abs(v - ref)
                if d > tol * max(1.0, abs(ref)):
                    outside.append(k)          # verify names this one
                elif d > 1e-12 * max(1.0, abs(ref)):
                    inside.append(k)           # it moved, but stayed inside tolerance
                else:
                    still += 1
            print("%-5s %-7s %-8d %-7d %-6d %s"
                  % (cid, "x%.3g" % a.factor, len(outside), len(inside), still,
                     ", ".join(outside[:3]) or "-"))
            named = [x.split(".", 1)[1] for x in mine]
            if len(named) != len(outside):
                print("      note: verify named %d of %d outside tolerance: %s"
                      % (len(named), len(outside),
                         ", ".join(sorted(set(named) ^ set(outside))) or "same count"))
            if not outside:
                silent += 1
            with open(broken_path, "w", encoding="utf-8") as f:
                f.write(src)

        print()
        if silent:
            print("%d case(s) moved nothing outside tolerance when broken: they are comparing "
                  "something to itself" % silent)
        if refused:
            print("%d case(s) refused: the tool will not report on a case it could not target"
                  % refused)
        if not silent and not refused:
            print("every case broke, and the harness named it")
        return 0 if (silent == 0 and refused == 0) else 1
    finally:
        shutil.rmtree(work, ignore_errors=True)


if __name__ == "__main__":
    sys.exit(main())
