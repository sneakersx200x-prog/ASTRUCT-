#!/usr/bin/env python3
"""Refuse a patch whose base is behind the official branch.

Three times in one day a patch arrived built on a tree that had moved:
`layout_engine.dart` did not exist on one base, `sheet_scaffold.dart` was
eighteen hours older on another, and a third branch was 256 files behind. Each
time the mismatch showed up after the work was done, because the report carried
`base:` and `head:` and nobody compared them.

This compares them. A patch is accepted only when the official head is an
ancestor of the base it was built on, and the base is no more than
MAX_COMMITS_BEHIND commits behind it. Anything else is refused by name, with
the count, before a single hunk is applied.

Usage:
    python3 tool/patch_base.py --official HEAD --base <sha> [--repo DIR]
    python3 tool/patch_base.py --selftest
"""

import argparse
import os
import subprocess
import sys
import tempfile

# The ceiling, not the target. Zero is the target; this number only goes down.
MAX_COMMITS_BEHIND = 20


def git(repo, *args):
    return subprocess.run(
        ["git", *args], cwd=repo, capture_output=True, text=True
    )


def behind(repo, official, base):
    """(ok, message): whether a patch based on `base` may be applied."""
    exists = git(repo, "cat-file", "-t", base)
    if exists.returncode != 0:
        return False, f"base {base} does not exist in this repository"
    anc = git(repo, "merge-base", "--is-ancestor", official, base)
    if anc.returncode != 0:
        count = git(repo, "rev-list", "--count", f"{base}..{official}").stdout.strip()
        return False, (
            f"base {base} is not a descendant of the official head {official}: "
            f"{count} commit(s) on the official branch are missing from it"
        )
    count = int(git(repo, "rev-list", "--count", f"{base}..{official}").stdout.strip() or 0)
    if count > MAX_COMMITS_BEHIND:
        return False, (
            f"base {base} is {count} commits behind the official head {official} "
            f"(the ceiling is {MAX_COMMITS_BEHIND})"
        )
    return True, f"base {base} is {count} commit(s) behind {official}: accepted"


def selftest():
    with tempfile.TemporaryDirectory() as repo:
        git(repo, "init", "-q")
        git(repo, "config", "user.email", "t@t")
        git(repo, "config", "user.name", "t")

        def commit(name):
            with open(os.path.join(repo, name), "w") as f:
                f.write(name)
            git(repo, "add", name)
            git(repo, "commit", "-q", "-m", name)
            return git(repo, "rev-parse", "HEAD").stdout.strip()

        first = commit("a")
        commit("b")
        official = git(repo, "rev-parse", "HEAD").stdout.strip()
        # A branch taken from the official head and moved on: accepted.
        git(repo, "checkout", "-q", "-b", "fresh")
        fresh = commit("c")
        ok, msg = behind(repo, official, fresh)
        assert ok, f"a descendant base was refused: {msg}"

        # A branch taken from an old commit: refused, and the count is right.
        git(repo, "checkout", "-q", "-b", "stale", first)
        stale = commit("d")
        ok, msg = behind(repo, official, stale)
        assert not ok, f"a stale base was accepted: {msg}"
        assert "not a descendant" in msg, msg
        assert "1 commit(s)" in msg, msg

        # Equal to the official head: accepted, zero behind.
        ok, msg = behind(repo, official, official)
        assert ok and "0 commit(s)" in msg, msg

        # A sha that is not here at all.
        ok, msg = behind(repo, official, "0" * 40)
        assert not ok and "does not exist" in msg, msg

    print("patch_base selftest: 4 cases, all as expected")
    return 0


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--official", help="the official branch head")
    ap.add_argument("--base", help="the commit the patch was built on")
    ap.add_argument("--repo", default=".", help="the repository to check in")
    ap.add_argument("--selftest", action="store_true")
    args = ap.parse_args(argv)

    if args.selftest:
        return selftest()
    if not (args.official and args.base):
        ap.error("--official and --base are both required unless --selftest is given")

    ok, msg = behind(args.repo, args.official, args.base)
    print(msg)
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
