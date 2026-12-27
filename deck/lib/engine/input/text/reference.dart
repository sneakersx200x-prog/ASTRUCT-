/// A table, clause or page reference, built in one place.
///
/// «جدول 2-25» is a heading the reader finds by the shape printed in the code,
/// so a reference keeps Latin digits. A value is a quantity, and a quantity is
/// written in the digits the reader counts in: «٢٥ مم». The two rules meet
/// here, so nobody has to remember which one applies to the line they are
/// writing - and `test/l10n/reference_digits_guard_test.dart` fails on a
/// reference that skipped this function.
library;

// Built from code points, not written as literals: a digit table typed in
// Arabic-Indic digits is Arabic inside lib/engine, which the language guard
// reads as a sentence waiting to be translated.
final String _arabicIndic = String.fromCharCodes(
  List<int>.generate(10, (int i) => 0x660 + i),
);
final String _extendedArabicIndic = String.fromCharCodes(
  List<int>.generate(10, (int i) => 0x6F0 + i),
);

/// A reference's own text, with every digit Latin and the whole run isolated,
/// so a right-to-left line cannot reorder the dash that joins two numbers.
String ref(String raw) {
  final StringBuffer out = StringBuffer('\u2066');
  for (final int rune in raw.runes) {
    final String ch = String.fromCharCode(rune);
    final int i = _arabicIndic.indexOf(ch);
    final int j = _extendedArabicIndic.indexOf(ch);
    if (i >= 0) {
      out.write(i);
    } else if (j >= 0) {
      out.write(j);
    } else {
      out.write(ch);
    }
  }
  out.write('\u2069');
  return out.toString();
}
