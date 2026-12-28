// Every ScreenEntry's label is a dictionary key, not a sentence.
//
// The dashboard builds each row with `tr(e.labelEn)`, and `tr` asserts that it
// was handed a key. A label written as a sentence — 'Columns (the old id)' was
// one — passes analyze, passes every widget test that never opens the
// dashboard, and throws at run time the first time the page is drawn. This
// reads the source and fails on the line instead of on a phone.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/l10n/l10n.dart' show translations;

void main() {
  test('every ScreenEntry label is a key in the dictionary', () {
    final File file = File('lib/screens/dashboard_screen.dart');
    expect(file.existsSync(), isTrue, reason: 'the dashboard moved; point this test at it');
    final RegExp entry = RegExp(r"ScreenEntry\(\s*'([^']*)'\s*,\s*'([^']*)'");
    final List<String> missing = <String>[];
    for (final RegExpMatch m in entry.allMatches(file.readAsStringSync())) {
      final String label = m.group(2)!;
      if (!translations.containsKey(label)) missing.add("${m.group(1)}: '$label'");
    }
    expect(missing, isEmpty,
        reason: 'labels that are not dictionary keys, so tr() will throw: $missing');
  });
}
