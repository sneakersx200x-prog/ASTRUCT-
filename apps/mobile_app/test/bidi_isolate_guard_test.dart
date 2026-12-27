import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/l10n.dart';

/// No bidi isolate in the text a reader sees.
///
/// U+2066..U+2069 hold a run together and they are the app's older answer to
/// Arabic reversing a number. This font draws a visible glyph for them: the
/// beam checks note read «على عمق 0.638 mm» for 638 mm, and every reader took
/// the mark for a decimal point - a wrong number that looks right. A sentence
/// that needs the direction carries it in layout (`arabicRun`, the line's own
/// `Directionality`), not in the characters it is made of.
///
/// **The scope is the dictionary's values, and only those.** The code that
/// builds direction - `ltrRefs`, `ltrIsolate`, `expr` - holds the characters on
/// purpose, and a sweep that deleted them from `lib/` took the protection out
/// of 24 files while every test stayed green. That is what this guard is for,
/// and it is not what it measures: what a reader is shown must not carry them.
void main() {
  test('no bidi isolate in a sentence the reader sees', () {
    final bad = <String>[];
    translations.forEach((en, ar) {
      if (RegExp('[\u2066\u2067\u2068\u2069]').hasMatch(ar) ||
          RegExp(r'\\u206[6789]').hasMatch(ar)) {
        bad.add(ar);
      }
    });
    expect(bad, isEmpty,
        reason: 'a bidi isolate prints a visible mark in this font: '
            '${bad.take(10).join(' | ')}');
  });
}
