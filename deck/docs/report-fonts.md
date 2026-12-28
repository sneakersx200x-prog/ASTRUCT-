# What a report sheet may print

The three faces the document writer sets every sheet in are
`Manrope-w400.ttf`, `Manrope-w700.ttf` and `NotoSansArabic-Regular.ttf`. A
character none of them carries draws as nothing, and nothing in a column reads
as a verdict the sheet never gave: the quantities page printed
`CheckVerdict.mark` and its check mark came out as an empty cell, which a reader
takes for "nothing to report".

So the list is measured, not remembered. `test/report/font_coverage_test.dart`
reads each face's own character map and asks it about every character in the
string literals of the code the report prints from: `lib/report`, and the
engine, results, input and dictionary trees it reads its words out of. A page
added tomorrow is covered without anyone remembering to add it. This file is
what the test measures against: a character that stops being carried fails the
test, and one that starts being carried fails it too, because a list nobody
updates is a list that lies.

## Carried, and safe to use

Measured in all three faces: `←` `→` `≠` `±` `≈` `Δ` `Σ` `·` `×` `²` `³` `Ø`
`°` `−` `√` `∅` `≥` `≤` `—`.

The report's own vocabulary is these and the ASCII. `lib/report/report_symbols.dart`
holds the subset a row is allowed to set, with the test that rendered each one
and read it back out of the PDF.

## Not carried, and never printed

Measured in the same run over the same trees:

U+2032 U+2139 U+25A3 U+25B7 U+25C6 U+25C7 U+25CB U+25CF U+25D0 U+26A0 U+2713 U+2717

- `U+2032` prime, `U+2139` information, `U+26A0` warning
- `U+25A3` `U+25B7` `U+25C6` `U+25C7` `U+25CB` `U+25CF` `U+25D0` the geometric
  shapes a legend or a marker glyph was reaching for
- `U+2713` check and `U+2717` cross: the two marks a verdict column wanted, and
  the reason the verdicts are words (`PASS`, `FAIL`) on every sheet

They sit in code today - painters and engine sentences the report reads. None of
them is on a printed page yet, which is why the test names them rather than
passing over them: the first page that prints a check mark or a bullet will
print a hole, and this is the list that says so before it ships.

## What to do instead

Set the verdict in words (`PASS`, `FAIL`, `CODE`, `DESIGN`, `ARITHMETIC ONLY`),
a number and its unit, or one of the carried marks above. When a shape is
wanted, draw it: the sheets draw their ticks, arrows and markers as paths in
`lib/painters`, which no font can refuse.
