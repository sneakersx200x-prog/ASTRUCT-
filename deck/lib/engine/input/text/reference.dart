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

/// The one place a finished line is made safe to print.
///
/// A reference written in Latin digits inside an Arabic line comes back with
/// its dash flipped - `4-8` prints as `8-4` - because the dash is a neutral
/// character and the right-to-left paragraph decides where it sits. Isolating
/// the run stops that. Arabic-Indic digits do not flip, but they are not used
/// here any more, so every line that can reach a page goes through this.
///
/// Pure: a string in, a string out. English is returned untouched, and a run
/// that is already isolated is left exactly as it is - wrapping it twice would
/// nest isolates and the reader would see the marks.
String display(String text, {required bool rtl}) {
  if (!rtl) return text;
  final StringBuffer out = StringBuffer();
  int depth = 0;
  int i = 0;
  while (i < text.length) {
    final String ch = text[i];
    if (ch == '\u2066' || ch == '\u2068') {
      depth++;
      out.write(ch);
      i++;
      continue;
    }
    if (ch == '\u2069') {
      if (depth > 0) depth--;
      out.write(ch);
      i++;
      continue;
    }
    // A run is safe when it is already inside an isolate: the paragraph cannot
    // reach it. Wrapping it again would nest the marks and move the line.
    final Match? m = depth == 0 ? _numberRun.matchAsPrefix(text, i) : null;
    if (m != null && m.end > i) {
      out.write('\u2066${m[0]}\u2069');
      i = m.end;
      continue;
    }
    out.write(ch);
    i++;
  }
  return out.toString();
}

/// Two or more numbers joined by a dash: a clause, a table, a page, a range.
final RegExp _numberRun = RegExp(r'[0-9]+(?:-[0-9]+)+');
