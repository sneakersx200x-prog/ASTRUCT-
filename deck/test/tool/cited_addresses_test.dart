import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// `tool/gen_cited_addresses.py` reads every clause address `lib/**/*.dart`
/// cites and looks for a *near miss* against `docs/references/clause-state.tsv`:
/// an address the code cites that is a digit-permutation of an address the
/// register holds. When one exists, one of the two spellings is wrong and
/// neither file says which.
///
/// The pair `8-6-2-2-2` in the register against forty-two citations of
/// `6-8-2-2-2` in lib is the case that made this: both files looked populated
/// and nothing joined them, because no guard compared a string in one file with
/// a string in the other.
///
/// A pair that is not written down in `docs/references/citation-waivers.tsv`
/// fails this test, and so does a waiver whose pair has gone. A `suspect`
/// verdict is debt, not a failure, and it is printed on every run.
void main() {
  test('every near miss between lib and the register is written down', () {
    final ProcessResult r = Process.runSync(
      'python3',
      <String>['tool/gen_cited_addresses.py', '--check'],
    );
    expect(
      r.exitCode,
      0,
      reason: 'a clause address the code cites is a permutation of one the '
          'register holds, and the pair is not in citation-waivers.tsv: either '
          'fix the wrong spelling or record why the pair is harmless.\n'
          '${r.stdout}\n${r.stderr}',
    );
  });
}
