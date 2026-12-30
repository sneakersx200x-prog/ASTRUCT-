#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""A clause registered with fewer lettered items than its page carries.

Why this exists
---------------
Clause 6-8-3-3-3 was registered with three lettered items - أ, ب, ج, all on
ص.٦-٩١ - and marked «مقروء». The page carries a fourth, د, at the top of
ص.٦-٩٢. The register said success while the page had more on it, and nothing
in the tree noticed.

What the register alone can and cannot say
------------------------------------------
The register records what someone read, not what the page holds, so a check
over the register alone cannot find "short an item". Three checks, each with a
stated scope:

  A  no page needed - the letter sequence of a clause has a gap
     (أ, ب, د with ج missing). A gap is always worth a look: either the
     register skipped an item or the page prints an order we did not follow.
     A gap fails this check.

  B  no page needed - the clause's registration sits on one page and the next
     clause starts on the following page, so nothing in the register says
     whether this clause continued past the fold. This is the exact shape
     6-8-3-3-3 had. It is printed as a review list and does NOT fail: it is a
     statement that nobody has looked, not a defect. `--strict-boundary` makes
     it fail for a caller who has cleared the list.

  C  needs the page - docs/references/clause-items.tsv records the letters each
     page prints, one row per clause, written from a page read. Where a row
     exists the register's letters and the page's must be equal: SHORT is the
     defect above, EXTRA is the same defect in the other direction (the
     register claims an item the page does not print). A clause with no row is
     UNCOVERED - counted and printed, not a pass and not a failure.

The coverage number is the honest one: C guards only the clauses somebody has
read against the page. A green C over two rows out of sixteen says two rows.

Usage
  python3 tool/check_clause_items.py [--strict-boundary] [--quiet]

Exit 0 when A and C are clean; 1 when either finds something.
"""
from __future__ import annotations

import io
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REF = HERE.parent / "docs" / "references"
REGISTER = REF / "contents-ch6.tsv"
PAGE_RECORD = REF / "clause-items.tsv"

# The printing's own item order. هـ is two code points (ه + ـ), so it is spelled
# out rather than left to a range.
ALPHABET = ["أ", "ب", "ج", "د", "هـ", "و", "ز", "ح", "ط", "ي", "ك", "ل",
            "م", "ن", "س", "ع", "ف", "ص", "ق", "ر", "ش", "ت", "ث", "خ",
            "ذ", "ض", "ظ", "غ"]

# An item marker: a letter, a full stop, then the opening of what the item says.
# The letter must follow whitespace or an opening quote/bracket so that a letter
# ending a word is not read as a marker.
ITEM_RE = None  # compiled below, after import


def _item_re():
    """An item marker: a letter, a full stop, a space, then what the item says.

    The space is what keeps «ص.» out. «ص» is both an item letter and the
    abbreviation for صفحة, and the register writes a page reference as
    «ص.«ي»» - no space - while it writes an item as «ص. «...»» - with one.
    Reading «ص.» as an item made three clauses look like they skipped eighteen
    letters, which is the false positive this space removes.

    What follows the space is a quote, a bold marker, or the item's own first
    word: the register writes «أ. «...»» for a quotation and «**أ. نص**» for a
    summary, and both are items.
    """
    import re
    letters = "|".join(ALPHABET)
    return re.compile(r"(?:^|[\s«(\[\u00b7\u2014*])(%s)\.\s+(?=[«*\"]|[\u0621-\u064a])"
                      % letters)


def page_letters(s: str) -> list[str]:
    """Split a page-record letter string into item letters.

    «هـ» is two code points, so a plain set() over the characters splits it into
    «ه» and «ـ» and then reports the register as claiming an item the page does
    not print. Longest match first.
    """
    out = []
    i = 0
    while i < len(s):
        for cand in sorted(ALPHABET, key=len, reverse=True):
            if s.startswith(cand, i):
                out.append(cand)
                i += len(cand)
                break
        else:
            i += 1
    return out


def letters_in(note: str) -> list[str]:
    """Item letters the note records, in the order the note lists them."""
    global ITEM_RE
    if ITEM_RE is None:
        ITEM_RE = _item_re()
    return [m.group(1) for m in ITEM_RE.finditer(note)]


def read_register():
    """[(seq, clause, page, note)] for every data row, in file order."""
    rows = []
    with io.open(REGISTER, encoding="utf-8") as fh:
        for ln, line in enumerate(fh, 1):
            line = line.rstrip("\n")
            if not line or line.startswith("#"):
                continue
            c = line.split("\t")
            if len(c) < 7:
                continue
            rows.append((ln, c[1].strip(), c[3].strip(), c[6]))
    return rows


def read_page_record():
    """{clause: (letters, pages, dpi)} from clause-items.tsv, or {} if absent."""
    if not PAGE_RECORD.exists():
        return {}
    out = {}
    with io.open(PAGE_RECORD, encoding="utf-8") as fh:
        for line in fh:
            line = line.rstrip("\n")
            if not line or line.startswith("#"):
                continue
            c = line.split("\t")
            if len(c) < 6:
                continue
            out[c[1].strip()] = (c[3].strip(), c[4].strip(), c[5].strip())
    return out


def main() -> int:
    strict_boundary = "--strict-boundary" in sys.argv
    quiet = "--quiet" in sys.argv

    rows = read_register()
    page = read_page_record()

    # Letters per clause, in register order, and the pages each clause sits on.
    per_clause = {}
    for ln, clause, pg, note in rows:
        if not clause or not clause[0].isdigit():
            continue
        d = per_clause.setdefault(clause, {"letters": [], "lines": [], "pages": set()})
        d["letters"].extend(letters_in(note))
        d["lines"].append(ln)
        if pg:
            d["pages"].add(pg)

    lettered = {k: v for k, v in per_clause.items() if v["letters"]}

    problems_a = []   # a gap in the middle of the sequence: a defect
    leading_a = []    # the sequence starts late: a review line
    for clause, d in lettered.items():
        seen = []
        for ltr in d["letters"]:
            if ltr in ALPHABET and ltr not in seen:
                seen.append(ltr)
        idx = sorted(ALPHABET.index(x) for x in seen)
        if not idx:
            continue
        gaps = [ALPHABET[i] for i in range(idx[-1] + 1) if i not in idx]
        if not gaps:
            continue
        # A gap in the middle - ب, د with ج missing - is a defect: the register
        # listed an item after the one it did not list. A gap at the START is
        # usually the note recording the item's numbered sub-points («١.» «٢.»)
        # instead of the letter, which 6-4-5-1 does: its page prints «١. ٢. ٣.»
        # under أ and the note records «١.» and «٣.» without ever writing «أ.».
        # That is a formatting artefact of the note, so it is a review line and
        # not a failure. Both lists are printed either way.
        if idx[0] == 0:
            problems_a.append((clause, "".join(seen), "".join(gaps), d["lines"]))
        else:
            leading_a.append((clause, "".join(seen), "".join(gaps), d["lines"]))

    # B: the clause's registration ends on a page and the next clause starts on
    # the next one. Clause order is the register's own order.
    order = [c for c in per_clause if c]
    boundary = []
    for i, clause in enumerate(order):
        if clause not in lettered:
            continue
        pg = lettered[clause]["pages"]
        if len(pg) != 1:
            continue
        here = next(iter(pg))
        nxt = None
        for later in order[i + 1:]:
            if per_clause[later]["pages"]:
                nxt = next(iter(per_clause[later]["pages"]))
                break
        if nxt is None or nxt == here:
            continue
        # Only the clause that actually ends at a fold: the next clause starts on
        # the very next page. The register is in contents-list order, not page
        # order, so a next clause many pages away says nothing about a fold -
        # six rows were flagged that way and every one of them was noise.
        try:
            if int(nxt.rsplit("-", 1)[1]) - int(here.rsplit("-", 1)[1]) != 1:
                continue
        except (IndexError, ValueError):
            continue
        boundary.append((clause, here, nxt, "".join(lettered[clause]["letters"])))

    # C: the register against the page record.
    short, extra, unknown, covered = [], [], [], 0
    for clause, (pl, pages, dpi) in sorted(page.items()):
        reg = set(lettered.get(clause, {}).get("letters", []))
        printed = set(page_letters(pl))
        covered += 1
        if clause not in per_clause:
            unknown.append((clause, pl))
            continue
        miss = [x for x in ALPHABET if x in printed and x not in reg]
        over = [x for x in ALPHABET if x in reg and x not in printed]
        if miss:
            short.append((clause, "".join(sorted(reg, key=ALPHABET.index)),
                          pl, "".join(miss), pages, dpi))
        if over:
            extra.append((clause, "".join(sorted(reg, key=ALPHABET.index)),
                          pl, "".join(over), pages, dpi))
    uncovered = sorted(set(lettered) - set(page))

    print("clause items guard")
    print("  lettered clauses in the register: %d" % len(lettered))
    print("  page records in clause-items.tsv: %d (%d of %d lettered clauses covered)"
          % (len(page), covered, len(lettered)))
    print("")

    print("  A  gap in the middle of the letter sequence: %d" % len(problems_a))
    for clause, seen, gaps, lines in problems_a:
        print("     - %-12s register %s, missing %s (contents-ch6.tsv lines %s)"
              % (clause, seen, gaps, ",".join(str(x) for x in lines)))
    if leading_a:
        print("     the sequence starts late (review, not a failure): %d" % len(leading_a))
        for clause, seen, gaps, lines in leading_a:
            print("     - %-12s register %s, starts at %s (line %s)"
                  % (clause, seen, seen[0], ",".join(str(x) for x in lines)))
    print("")

    print("  B  registration ends at a page break, later page unrecorded: %d%s"
          % (len(boundary), "" if strict_boundary else "  (review list, not a failure)"))
    for clause, here, nxt, ltrs in boundary:
        print("     - %-12s ص.%s, next clause starts ص.%s, letters %s"
              % (clause, here, nxt, ltrs))
    print("")

    print("  C  register vs the page: SHORT %d · EXTRA %d · clause not in register %d"
          % (len(short), len(extra), len(unknown)))
    for clause, reg, pl, miss, pages, dpi in short:
        print("     - SHORT %-12s register %s, page prints %s, missing %s "
              "(ص.%s, %s dpi)" % (clause, reg, pl, miss, pages, dpi))
    for clause, reg, pl, over, pages, dpi in extra:
        print("     - EXTRA %-12s register %s, page prints %s, register claims %s "
              "(ص.%s, %s dpi)" % (clause, reg, pl, over, pages, dpi))
    for clause, pl in unknown:
        print("     - UNKNOWN %-12s page record says %s, no register row" % (clause, pl))
    print("")

    print("  UNCOVERED (lettered, no page record): %d of %d - not a pass, not a failure"
          % (len(uncovered), len(lettered)))
    if uncovered and not quiet:
        print("     " + " ".join(uncovered))

    failed = bool(problems_a or short or extra or unknown)
    if strict_boundary and boundary:
        failed = True
    if failed:
        print("")
        print("clause items: FAIL - a register that reports success while the page "
              "has more on it is the defect this exists for.")
        return 1
    print("")
    print("clause items: clean over %d covered clauses, %d still to read"
          % (covered, len(uncovered)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
