// A count is the language's, not the counter's.
//
// The bill's line counter applied the Arabic rule - three to ten plural,
// eleven and up singular - to both languages, so an English report said
// "22 line counted" and "1 lines". The rule lives in arCount now and the
// counter asks it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';

void main() {
  test('English counts one line and twenty-two lines', () {
    useLanguageForSession('en');
    expect(
      arCount(1, en: 'line', one: 'بند', two: 'بندان', few: 'بنود', many: 'بندًا'),
      '1 line',
    );
    expect(
      arCount(22, en: 'line', one: 'بند', two: 'بندان', few: 'بنود', many: 'بندًا'),
      '22 lines',
    );
    expect(
      arCount(3, en: 'line', one: 'بند', two: 'بندان', few: 'بنود', many: 'بندًا'),
      '3 lines',
    );
  });

  test('Arabic counts with its own four cases', () {
    useLanguageForSession('ar');
    // ٣ بنود · ٢٢ بندًا · ١١ بندًا · ٢ بندان
    expect(
      arCount(3, en: 'line', one: 'بند', two: 'بندان', few: 'بنود', many: 'بندًا'),
      contains('بنود'),
    );
    expect(
      arCount(22, en: 'line', one: 'بند', two: 'بندان', few: 'بنود', many: 'بندًا'),
      contains('بندًا'),
    );
  });

  test('no screen decides a plural by hand', () {
    // The rule belongs to the language and lives in one function. A counter
    // that picks its own key applies one language's grammar to both - which is
    // exactly how "22 line counted" reached an English report.
    final List<String> offenders = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('l10n/l10n.dart')) continue;
      if (e.path.endsWith('report/doc_l10n.dart')) continue;
      final String s = e.readAsStringSync();
      if (RegExp(r'>=\s*3\s*&&[^;]*<=\s*10').hasMatch(s)) offenders.add(e.path);
    }
    expect(offenders, isEmpty,
        reason: 'a hand-rolled plural rule outside the one function: '
            '${offenders.join(' · ')}');
  });
}
