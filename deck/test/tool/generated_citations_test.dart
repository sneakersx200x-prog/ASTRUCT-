import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `docs/clause-readings.md` and `lib/engine/references/clause_addresses.g.dart`
/// are generated from `tool/citations.txt` by `tool/gen_clause_readings.py`.
///
/// Editing a generated file by hand is undone by the next run, so a wrong
/// clause number has to be fixed at the source and regenerated. This test is
/// the thing that says whether that happened: without it, an edit to
/// `citations.txt` lands with the derived files stale and nothing notices.
void main() {
  test('the generated citation files match citations.txt', () {
    final ProcessResult r = Process.runSync(
      'python3',
      <String>['tool/gen_clause_readings.py', '--check'],
    );
    expect(
      r.exitCode,
      0,
      reason: 'the generated copy is stale: run '
          '`python3 tool/gen_clause_readings.py` and commit the result.\n'
          '${r.stdout}\n${r.stderr}',
    );
  });
}
