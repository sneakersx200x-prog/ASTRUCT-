#!/usr/bin/env python3
"""Every file name the docs write in backticks has to be a file that exists.

The defect this closes: `docs/references/index-gaps.md` told the reader that
`docs/clause-index-ch8-201.tsv` holds the 201 chapter 8 index, and no such file
was ever in the repository. Anyone building on that index built on nothing, and
no test could see it because the docs are not the app. `guide/code-gaps.md` had
two section headings shaped like scripts (`check.page-from-fixed-offset`) that
read as automated checks and were prose.

A doc may still name a file that is not here - saying so is the point of some of
these notes. The name passes when the same line says it is absent: `absent`,
`missing`, `not in the repo`, `does not exist`, `no such file`, or `مش موجود`.

Run from apps/mobile_app:  python3 tool/docs_refs.py
Exit 1 lists every name that has no file.
"""
import os
import re
import subprocess
import sys
import tempfile

EXTS = ("dart", "py", "sh", "tsv", "yaml", "json")
TOKEN = re.compile(r"`([^`\s]+\.(?:%s))`" % "|".join(EXTS))
SCANNED = ("guide", "docs")
EXCUSES = (
    "absent",
    "missing",
    "not in the repo",
    "there is no",
    "not in this repository",
    "does not exist",
    "no such file",
    "مش موجود",
    "مفيش",
)
# A placeholder is not a claim: `foo_<date>.json` and `build/*.json` name a
# shape, not a file.
PLACEHOLDER = re.compile(r"[*<>${}\[\]]")


def repo_root():
    try:
        out = subprocess.run(
            ["git", "rev-parse", "--show-toplevel"],
            capture_output=True, text=True, check=True,
        ).stdout.strip()
        if out:
            return out
    except Exception:
        pass
    return os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def known_names(root):
    """Every file name in the tree, by basename. `tool/x.py` is written from the
    app directory and from the root, so the name is what has to resolve."""
    names = set()
    for base, dirs, files in os.walk(root):
        dirs[:] = [d for d in dirs if d not in (".git", "build", ".dart_tool", "__pycache__")]
        for f in files:
            names.add(f)
    return names


def scan(root, names):
    missing = []
    checked = 0
    for folder in SCANNED:
        top = os.path.join(root, folder)
        if not os.path.isdir(top):
            continue
        for base, dirs, files in os.walk(top):
            dirs[:] = [d for d in dirs if d not in ("build", "__pycache__")]
            for f in sorted(files):
                if not f.endswith(".md"):
                    continue
                path = os.path.join(base, f)
                with open(path, encoding="utf-8", errors="replace") as fh:
                    for n, line in enumerate(fh, 1):
                        for m in TOKEN.finditer(line):
                            name = m.group(1)
                            if PLACEHOLDER.search(name) or name.startswith("http"):
                                continue
                            low = line.lower()
                            if any(e in low for e in EXCUSES):
                                continue
                            checked += 1
                            if os.path.basename(name) not in names:
                                rel = os.path.relpath(path, root)
                                missing.append((rel, n, name))
    return checked, missing


def report(checked, missing):
    for rel, n, name in missing:
        print("%s:%d: `%s` is not a file in this tree" % (rel, n, name))
    print("docs-refs: %d name(s) checked, %d without a file" % (checked, len(missing)))
    return 1 if missing else 0


def selftest():
    """The gate has to be shown failing. A checker that only ever printed zero
    is a checker nobody has tried."""
    root = tempfile.mkdtemp()
    os.makedirs(os.path.join(root, "guide"))
    doc = os.path.join(root, "guide", "a.md")
    with open(doc, "w", encoding="utf-8") as fh:
        fh.write("`real_thing.py`\n`ghost_thing.py` is the script\n")
    with open(os.path.join(root, "real_thing.py"), "w", encoding="utf-8") as fh:
        fh.write("")
    names = known_names(root)
    checked, missing = scan(root, names)
    if checked != 2:
        print("selftest: expected 2 names checked, got %d" % checked)
        return 1
    if [m[2] for m in missing] != ["ghost_thing.py"]:
        print("selftest: expected only ghost_thing.py, got %r" % [m[2] for m in missing])
        return 1
    with open(doc, "w", encoding="utf-8") as fh:
        fh.write("`ghost_thing.py` is missing from the tree\n")
    checked, missing = scan(root, known_names(root))
    if checked != 0 or missing:
        print("selftest: the absent marker did not excuse the name")
        return 1
    print("docs-refs selftest: the gate fails on a name without a file, and "
          "passes when the line says the file is missing")
    return 0


def main(argv):
    if "--selftest" in argv:
        return selftest()
    root = repo_root()
    checked, missing = scan(root, known_names(root))
    return report(checked, missing)


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
