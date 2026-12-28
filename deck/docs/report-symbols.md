# Symbols a report sheet may print

Measured, not assumed. Each symbol was rendered into a real PDF by the report's
own fonts and read back out with `pdftotext`; the lists live in
`lib/report/report_symbols.dart` and `test/report/glyph_round_trip_test.dart`
re-measures them every run.

Why it matters: a glyph the font does not have draws as **nothing**, and an empty
cell in a table reads as a verdict the sheet never gave. The quantities page
printed `CheckVerdict.mark` and its check mark came out empty; every test that
asked whether the string reached the page passed, because it did.

## May print

| char | code | what it is |
|---|---|---|
| middle dot | U+00B7 | the separator the rows use |
| multiplication | U+00D7 | 15.00 x 12.00 |
| superscript two | U+00B2 | m2 |
| superscript three | U+00B3 | m3 |
| bar diameter | U+00D8 | the O with a stroke |
| arrow | U+2192 | from here to there |
| greater or equal | U+2265 | a check against its limit |
| less or equal | U+2264 | a check against its limit |
| degree | U+00B0 | an angle |
| delta | U+0394 | a difference |
| em dash | U+2014 | nothing was computed |
| minus sign | U+2212 | as the dictionary writes a negative |
| square root | U+221A | the dictionary's own arithmetic |
| empty set | U+2205 | the code is silent |

## Must not print

| char | code | why |
|---|---|---|
| check mark | U+2713 | CheckVerdict.pass's mark: the fonts have no glyph |
| cross | U+2715 | CheckVerdict.fail's mark: the fonts have no glyph |
| circled slash | U+2298 | CheckVerdict.notChecked's mark: the fonts have no glyph |

A verdict on paper prints in **words** (`PASS`, `NOT COMPUTED`), not as a mark.
The app's screens keep the marks: their fonts have them.

## Adding a symbol

Render it through `ReportFonts` into a PDF, read it back, and put it in the list
it belongs to. A symbol pasted into a row without that check is caught by the
source scan in the same test.
