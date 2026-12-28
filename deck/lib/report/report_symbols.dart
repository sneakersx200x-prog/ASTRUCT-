/// The characters a report sheet may print, measured rather than assumed.
///
/// A glyph the font does not have draws as nothing, and nothing in a column
/// reads as a verdict the sheet never gave: the quantities page printed
/// `CheckVerdict.mark` and its check mark came out as an empty cell, which a
/// reader takes for "nothing to report". Every test that asked whether the
/// string reached the page would have passed - it reached it.
///
/// So the list is measured: each symbol below was rendered into a real PDF and
/// read back out with `pdftotext`. [reportSymbols] are the ones that came back;
/// [reportForbiddenSymbols] are the ones that did not, and a sheet may not print
/// them. `test/report/glyph_round_trip_test.dart` re-measures both, and fails if
/// a symbol in the first list stops drawing or one in the second starts.
///
/// The table in `docs/report-symbols.md` is the same two lists in prose, for the
/// person about to paste a symbol into a row.
library;

/// The non-letter characters a report sheet may set.
const List<String> reportSymbols = <String>[
  '\u00B7', // middle dot: the separator the rows use
  '\u00D7', // multiplication: 15.00 x 12.00
  '\u00B2', // superscript two: m2
  '\u00B3', // superscript three: m3
  '\u00D8', // capital O with stroke: the bar diameter
  '\u2192', // arrow: from here to there
  '\u2265', // greater or equal
  '\u2264', // less or equal
  '\u00B0', // degree
  '\u0394', // delta: a difference
  '\u2014', // em dash: nothing was computed
  '\u2212', // minus sign, as the dictionary writes a negative
  '\u221A', // square root: the dictionary's own arithmetic
  '\u2205', // empty set: the code is silent
];

/// The characters a report sheet must never print, because the fonts have no
/// glyph for them and the column would read as empty rather than as missing.
const List<String> reportForbiddenSymbols = <String>[
  '\u2713', // check: CheckVerdict.pass's mark
  '\u2715', // cross: CheckVerdict.fail's mark
  '\u2298', // circled slash: CheckVerdict.notChecked's mark
];
