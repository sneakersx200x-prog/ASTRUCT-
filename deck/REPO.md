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
