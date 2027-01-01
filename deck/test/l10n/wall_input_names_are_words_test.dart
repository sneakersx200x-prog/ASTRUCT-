// The names a wall refusal prints are a list built at run time, not literals
// in a sentence: `WallInputsOfProject.missing` returns them and
// `walls_for_model.dart` maps each through `tr` before it joins them. `tr`
// answers `_ar[en] ?? en`, so a name with no entry prints as the field name -
// `dc`, `ka`, `cbd` are the project's own storage keys, and an Arabic page
// reading `dc` is a page reading the code.
//
// This test walks the list the function actually returns, so a field added
// tomorrow fails here without anybody remembering to add it to a list.
import 'dart:io';

import 'package:astruct/engine/design/walls/walls_inputs_of.dart';
import 'package:flutter_test/flutter_test.dart';

/// The dictionary's own keys, read from the file the app ships.
Set<String> dictionaryKeys() {
  final String src = File('lib/l10n/l10n.dart').readAsStringSync();
  final Set<String> keys = <String>{};
  for (final RegExpMatch m
      in RegExp(r"^\s*'((?:[^'\\]|\\.)*)'\s*:", multiLine: true)
          .allMatches(src)) {
    keys.add(m.group(1)!);
  }
  return keys;
}

void main() {
  test('every name a wall refusal can print is in the dictionary', () {
    // Nothing entered: the design's own list of what it is waiting for.
    const WallInputsOfProject none = WallInputsOfProject(
      fcu: null,
      fy: null,
      fcd: null,
      dc: null,
      dcs: null,
      ka: null,
      cbd: null,
      coverMm: null,
      verticalBarMm: null,
      verticalSpacingMm: null,
      horizontalBarMm: null,
      horizontalSpacingMm: null,
      rhoPct: null,
      exposureSection: null,
    );
    final List<String> names = none.missing;
    expect(names, isNotEmpty, reason: 'the list is read at all');
    final Set<String> keys = dictionaryKeys();
    expect(keys.length, greaterThan(5000), reason: 'the dictionary was parsed');
    final List<String> missing =
        names.where((String n) => !keys.contains(n)).toList();
    expect(
      missing,
      isEmpty,
      reason: '${missing.length} name(s) the wall refusal prints have no entry '
          'in lib/l10n/l10n.dart, so the Arabic page shows the field name:\n'
          '${missing.map((String n) => '  · $n').join('\n')}',
    );
  });
}
