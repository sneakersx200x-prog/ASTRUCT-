import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/l10n.dart';

/// The dashboard is the first screen the man opens, so its two defects are the
/// first two he meets: a sentence half in each language, and a number printed
/// in the wrong order because its line was assembled from mixed fragments.
///
/// Two guards, both on the source, because both are invisible in a diff and
/// visible on his screen.
void main() {
  setUp(() => AppState.instance.setLanguage('ar'));
  tearDown(() => AppState.instance.setLanguage('en'));

  final source = File('lib/design/dashboard_screen.dart').readAsStringSync();

  test('every string the dashboard translates has an Arabic entry', () {
    final keys = <String>{
      for (final m in RegExp(r"tr\('((?:[^'\\]|\\.)*)'\)").allMatches(source))
        m.group(1)!.replaceAll(r"\'", "'"),
      for (final m in RegExp(r"trf\('((?:[^'\\]|\\.)*)'").allMatches(source))
        m.group(1)!.replaceAll(r"\'", "'"),
    };
    final missing = [
      for (final k in keys)
        if (!translations.containsKey(k)) k,
    ];
    // A key with no Arabic is a sentence that stays English on an Arabic
    // screen, and the dictionary cannot see it.
    expect(missing, isEmpty, reason: 'no Arabic for: $missing');
  });

  test('no line is assembled by joining fragments with a separator', () {
    // `[...].join(' · ')` over a mixed Arabic/English list prints its numbers
    // in the wrong order in a right-to-left line: "utilisation 0.93 1022" where
    // the load was 1022 kN. Each fact goes in its own element instead.
    // A join is allowed only inside an isolate: one run of text with its own
    // direction, which is what keeps a list of codes in order.
    final offenders = [
      for (final line in source.split('\n'))
        if (line.contains(".join(' · ')") && !line.contains('ltrIsolate('))
          line.trim(),
    ];
    expect(offenders, isEmpty, reason: 'un-isolated join: $offenders');
  });
}
