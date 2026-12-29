import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The register is a generated file, and this is what keeps it one.
///
/// `docs/clause-readings.md` is produced from three sources: the clause text in
/// `docs/references/contents-ch6.tsv`, the hand-read rows in
/// `docs/references/readings-hand.tsv`, and the state and page in
/// `docs/references/clause-state.tsv`. An edit made in the markdown itself is
/// lost the next time it is generated - and worse, until then the file says one
/// thing and its sources say another.
///
/// The generator already refuses to write when `--check` finds a difference; the
/// reason this test exists is that nobody runs a script they have to remember.
/// CI runs the tests.
void main() {
  test('the register is what its sources produce', () {
    final r = Process.runSync('python3', <String>['tool/gen_clause_readings.py', '--check']);
    final out = '${r.stdout}${r.stderr}'.trim();
    expect(r.exitCode, 0,
        reason: 'the register and its sources disagree:\n$out\n\n'
            'A row edited in docs/clause-readings.md is lost on the next run: put the '
            'text in contents-ch6.tsv or readings-hand.tsv, and the state and page in '
            'clause-state.tsv, then run the generator.');
    expect(out, contains('committed copy matches'),
        reason: 'the generator did not report a match, so this test cannot tell a '
            'passing run from one that did nothing:\n$out');
  });
}
