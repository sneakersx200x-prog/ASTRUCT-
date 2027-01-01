// A digit he types must reach the field.
//
// Six numeric fields filtered their keystrokes to `[0-9.,\-]`. His keyboard
// offers ٠١٢٣٤٥٦٧٨٩, so the character was dropped as it was typed: the box
// stayed empty and the screen looked frozen. This holds the filter's own
// pattern, not a copy of it: the test reads the pattern out of the source.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every numeric field filter lets the Arabic-Indic digits through', () {
    final List<String> bad = <String>[];
    for (final File f in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((File f) => f.path.endsWith('.dart'))) {
      final String src = f.readAsStringSync();
      for (final RegExpMatch m in RegExp(r"FilteringTextInputFormatter\.allow\(RegExp\(r'([^']*)'\)\)")
          .allMatches(src)) {
        final RegExp filter = RegExp(m.group(1)!);
        for (final String digit in <String>['٠', '١', '٤', '٩']) {
          if (!filter.hasMatch(digit)) {
            bad.add('${f.path}: the filter "${m.group(1)}" drops $digit');
          }
        }
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });
}
