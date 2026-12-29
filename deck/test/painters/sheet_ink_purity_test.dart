// A file that holds rules and numbers must not grow a Flutter import.
//
// `sheet_ink_tones.dart` carried the inks' meanings, the paper's colours and the
// contrast arithmetic while it was part of `sheet_marks.dart`. A later commit
// added `import 'dart:ui'` there for a `Color`, and the contrast guard stopped
// loading in every runner without Flutter - a guard that is still written and no
// longer run. This test reads the file and refuses the import, so the next
// `Color` has to go somewhere that does not take the numbers with it.
import 'dart:io';

import 'package:astruct/painters/sheet_ink_tones.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the tones file imports no Flutter and no dart:ui', () {
    final String source =
        File('lib/painters/sheet_ink_tones.dart').readAsStringSync();
    // Line by line, because an import can carry `as math` or `show Color` after
    // the quote and a pattern that stops at the semicolon misses it.
    final List<String> imports = source
        .split('\n')
        .where((String l) => l.trimLeft().startsWith('import '))
        .toList();
    expect(imports, isNotEmpty, reason: 'the file was found and it has imports');
    for (final String i in imports) {
      expect(i.contains('dart:ui'), isFalse,
          reason: 'dart:ui belongs in sheet_marks.dart, with the Color');
      expect(i.contains('package:flutter'), isFalse,
          reason: 'Flutter belongs in sheet_marks.dart, with the tokens');
    }
  });

  test('the paper ink and the dark card are the contrast this file exists for',
      () {
    // The number the whole finding came from: the paper ink left on the dark
    // card. It is below the 3.0 a graphical object needs.
    expect(contrastRatio(sheetPaperInkArgb(SheetInk.outline), 0xFF111113),
        lessThan(3.0));
    // And the ink a screen uses instead, against the same card.
    expect(contrastRatio(0xFFFAFAFA, 0xFF111113), greaterThanOrEqualTo(4.5));
  });
}
