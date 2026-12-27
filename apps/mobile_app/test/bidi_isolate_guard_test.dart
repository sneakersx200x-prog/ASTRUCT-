import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// No bidi isolate anywhere in `lib/`.
///
/// U+2066..U+2069 hold a run together and they are the app's older answer to
/// Arabic reversing a number. This font draws a visible glyph for them: the
/// beam checks note read «على عمق 0.638 mm» for 638 mm, and every reader took
/// the mark for a decimal point - a wrong number that looks right. The answer
/// is U+200E on both sides of the run, which is invisible, or the line's own
/// `Directionality`.
///
/// The sweep is done and this is what keeps it done: a file that reintroduces
/// one fails here, and the failure names the file and the line.
void main() {
  test('no bidi isolate in lib', () {
    final bad = <String>[];
    for (final e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final lines = e.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        // Both forms: the character itself, and the escape that writes it.
        // The first sweep missed the second and left a hundred and seventy-six
        // of them in twenty-two files.
        if (RegExp('[\u2066\u2067\u2068\u2069]').hasMatch(lines[i]) ||
            RegExp(r'\\u206[6789]').hasMatch(lines[i])) {
          bad.add('${e.path}:${i + 1}');
        }
      }
    }
    expect(bad, isEmpty,
        reason: 'a bidi isolate prints a visible mark in this font: '
            '${bad.take(10).join(', ')}');
  });
}
