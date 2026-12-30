// Which isolation survives, and why.
//
// The rule used to be unwritten: a dictionary entry written with a left-to-right
// isolate had it stripped and rebuilt from the characters, while the same entry
// written with a right-to-left isolate kept it. Two invisible marks, opposite
// outcomes, nothing saying so. Three agents write dictionary entries, so the
// rule is here, in one test, and the function is idempotent: an isolate that is
// already there is carried across, and a string with none gets one built.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/l10n/l10n.dart';

const String _lri = '\u2066';
const String _pdi = '\u2069';

void main() {
  test('an LRI a dictionary entry wrote reaches the page intact', () {
    const String written = 'البند \u20668-7-3-2-3\u2069 من 0.30';
    final String out = isolateLtrRuns(written);
    expect(out, contains(_lri + '8-7-3-2-3' + _pdi));
    expect(out.split(_lri).length, 3, reason: 'the clause and the number, one each');
  });

  test('a run with no isolate gets one built', () {
    const String bare = 'البند 8-7-3-2-3 من 0.30';
    final String out = isolateLtrRuns(bare);
    expect(out, contains(_lri + '8-7-3-2-3' + _pdi));
  });

  test('a second pass changes nothing', () {
    const String bare = 'البند 8-7-3-2-3 فقرة (5) ص.137';
    final String once = isolateLtrRuns(bare);
    expect(isolateLtrRuns(once), once);
  });

  test('an RLI still carries across as it stands', () {
    const String written = 'البند \u2067نص عربي داخل عزل\u2069 من 0.30';
    expect(isolateLtrRuns(written), contains('\u2067نص عربي داخل عزل\u2069'));
  });
}
