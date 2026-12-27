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

## A rule with a boundary is a function, tested on numbers

A rule that turns on a comparison or a condition - a landing holds `Ld` or it
does not, a value is above a threshold or below it - is a function of the
numbers it turns on, and it is tested on those numbers directly. The sample
stair is then tested for *using* the function, never for re-implementing it.

Two shapes, one right and one wrong:

- `s1aShapeFor(landingMm:, ldMm:, coverMm:, bendProjectionMm:)` returns the
  shape and the cut length. The detailer calls it; `stair_s1a_shape_test` calls
  it with numbers and no stair in the file. The boundary case - a landing
  exactly equal to `Ld` - is covered, and it is the case a legal stair never
  produces: on the sample stair the landing is 1187 mm against `Ld` 660, so
  every legal sample takes the same branch and the other branch never runs.
- A rule written inline in the detailer and tested through a whole stair covers
  only the branches that stair happens to reach. The cranked branch of the same
  rule was written, compiled and never executed by a test until the rule was
  extracted.

The reason is not tidiness. A legal sample cannot sit on a boundary, so a rule
tested through samples is a rule whose boundary is untested; and a rule copied
into a second place drifts from the first the moment either changes.
