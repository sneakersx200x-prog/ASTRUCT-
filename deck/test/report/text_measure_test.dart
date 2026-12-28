import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/report/report_fonts.dart';
import 'package:astruct/report/text_measure.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('loading the fonts installs the measure, so no plate is laid out on a '
      'guess', () async {
    await ReportFonts.load();
    expect(DxfDocument.measureText, isNotNull,
        reason: 'the plate path loaded its fonts and left the layout measuring '
            'by a coefficient');
    expect(TextMeasure.installed, isTrue);
    expect(DxfDocument.usingEstimate, isFalse,
        reason: 'the extent fell back to its estimate');
  });

  test('the measure is the font\'s, not an advance a letter', () {
    // 0.7 em a letter is what the extent guessed; the same words measured in
    // the face print near 0.33 em, and a measure that returns the old number
    // is the old number wearing a function's name.
    const s = 'مرسومة مش متكوّمة';
    final w = TextMeasure.widthOf(s, 100);
    final perLetter = w / (s.runes.length * 100);
    expect(perLetter, lessThan(0.6),
        reason: 'the measure is still the 0.7 em estimate');
    expect(perLetter, greaterThan(0.2), reason: 'the measure is too narrow');

    // And it is linear in the size, because a layout scales the height.
    expect(TextMeasure.widthOf(s, 200), closeTo(w * 2, 0.01));
  });

  test('no layout guesses a letter\'s width any more', () {
    // The guard that stops the fourth coefficient. Three stood in the tree:
    // 0.7 in the extent, 0.62 and 1.0 in the index, 0.55 and 0.52 in the page.
    final pattern = RegExp(r'0\.(52|55|62|7)\s*\*\s*(size|h|height|textHeight|'
        r'heightMm|textHeightMm|s\.length|text\.length)');
    final hits = <String>[];
    for (final f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (pattern.hasMatch(lines[i])) hits.add('${f.path}:${i + 1}');
      }
    }
    expect(hits, isEmpty,
        reason: 'a layout is guessing a letter\'s width again: $hits');
  });
}
