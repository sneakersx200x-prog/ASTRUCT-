import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Every ceiling in `test/l10n/engine_language_guard_test.dart` is measured
/// against its file by the same counter the guard uses, and none of them may
/// allow more Arabic than the file holds.
///
/// A wide ceiling is not margin, it is a permitted leak: `slab_clause_checks`
/// carried 62 against 45 for long enough that 17 lines of Arabic could print on
/// an English screen with the guard green. The number is checked here so nobody
/// has to remember to look.
void main() {
  test('no ceiling allows more Arabic than its file holds', () {
    final ProcessResult r = Process.runSync(
      'dart',
      <String>['run', 'tool/arabic_ceiling_report.dart', '--fail-on-wide'],
    );
    expect(
      r.exitCode,
      0,
      reason: 'a ceiling allows more Arabic than its file holds: tighten it to '
          'the measured count in a commit that says where the number came '
          'from.\n${r.stdout}\n${r.stderr}',
    );
  });
}
