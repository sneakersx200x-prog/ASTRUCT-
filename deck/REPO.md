# Rules for this repository

## A regex that counts or classifies is tested on every digit set

Any regex that counts, classifies or matches a number, a clause address or a
clause letter must be tested against every form the code and the print can
produce:

- Latin digits `0123456789`
- Arabic-Indic digits `٠١٢٣٤٥٦٧٨٩`
- Extended Arabic-Indic digits `۰۱۲۳۴۵۶۷۸۹`
- Clause letters `أ ب ج د هـ و ز ح ط ي`

Two defects in one night came from skipping this:

1. `tool/arabic_baseline.py` used Python `\d`, which accepts Arabic-Indic
   digits, while the Dart guard's `\d` does not. The baseline moved 1190 to
   1192 on the same tree, and the two tools disagreed about what a digit is.
2. The clause-promise counter's regex accepted Latin digits only, so a note
   that addressed a clause in Arabic-Indic digits was invisible. A promise was
   missing from the count from the day it was written.

A counter test carries one sample per digit set and one per letter, so the
next such divergence fails in CI instead of in a review.

## A clause address is an address, not words

The 2025 print reverses Arabic-Indic digits inside a number: `٣-٦` on paper is
`6-3`. An address is stored in Latin digits in a field or a constant and
printed into a sentence from there. It is never typed inside a translated
string, where the reversal, the direction and the guard all act on it at once.

## The guard and the file it compares against are one rule

`test/l10n/arabic_scan.dart` decides whether a line fails the build;
`tool/arabic_baseline.py` writes the baseline that line is compared against. They
are two languages holding one rule, and they drifted: Python's `\d` accepts
Arabic-Indic digits, Dart's does not, so the tool left a line out of the baseline
that the guard then counted as new. The baseline said 1190 and the guard said
1192 on the same tree, and no regeneration could close the gap, because the tool
that writes the reference read a different rule than the test that checks it.

`tool/parity_check.sh` fails when the two patterns stop agreeing, on a sample of
every digit set and every clause letter. A rule that lives in two languages is
not a rule until something compares the two readings.
## A rule with a boundary is a function, tested on numbers

A rule that turns on a comparison or a condition - a landing holds `Ld` or it
does not, a value is above a threshold or below it - is a function of the
numbers it turns on, and it is tested on those numbers directly. The sample
stair is then tested for *using* the function, never for re-implementing it.

Two shapes, one right and one wrong:

- `s1aShapeFor(landingMm:, ldMm:, coverMm:, bendProjectionMm:)` returns the
  shape and the cut length. The detailer calls it; `stair_s1a_shape_test` calls
  it with numbers and no stair in the file, and covers landings shorter than
  `Ld`, equal to it and longer - the range a single legal sample never spans,
  because one stair has one landing.
- A rule written inline in the detailer and tested through a whole stair covers
  only the branches that stair happens to reach. The cranked branch of the same
  rule was written, compiled and never executed by a test until the rule was
  extracted.

The reason is not tidiness. A legal sample cannot sit on a boundary, so a rule
tested through samples is a rule whose boundary is untested; and a rule copied
into a second place drifts from the first the moment either changes.
