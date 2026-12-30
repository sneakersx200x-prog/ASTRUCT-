// The units on the drawing come from the dictionary, not from the painter.
//
// A unit typed into a painter is a second place for one quantity's unit to be
// written, and the second place is the one that goes wrong: the plan wrote
// `kN/m` beside a number a reader took for a moment, and a moment is `kN·m`.
// This test walks the painter's own source, so a hand-written unit added later
// fails here rather than on a sheet.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/l10n/l10n.dart';

void main() {
  test('no unit is typed into the drawing by hand', () {
    final File f = File('lib/plan_editor/plan_canvas.dart');
    expect(f.existsSync(), isTrue, reason: 'the painter is the file under guard');
    final List<String> lines = f.readAsLinesSync();
    final RegExp unit = RegExp(r"""['"][^'"]*\b(kN/m|kN·m|kNm|kN|mm²|m²|m³)\b[^'"]*['"]|['"][^'"]*\d\s?m['"]""");
    final List<String> found = <String>[];
    for (int i = 0; i < lines.length; i++) {
      final String line = lines[i];
      if (line.trimLeft().startsWith('//')) continue;
      if (line.contains('unitOf(')) continue;
      final RegExpMatch? m = unit.firstMatch(line);
      if (m != null) found.add('${i + 1}: ${line.trim()}');
    }
    expect(
      found,
      isEmpty,
      reason: 'a unit written into the drawing instead of read from the '
          'dictionary:\n${found.join('\n')}',
    );
  });

  test('a unit is Latin: no Arabic letter inside a symbol', () {
    // A unit is a symbol, not a word. «kN/م» printed as «kN/p» at 9 px, which is
    // not a unit in any language: the Arabic letter is read as the Latin one it
    // looks like. The drawing's units are Latin in both languages.
    final RegExp arabic = RegExp('[\u0600-\u06FF]');
    for (final String u in <String>['m', 'kN', 'kN/m', 'kN·m']) {
      final String printed = unitOf(u);
      expect(
        arabic.hasMatch(printed),
        isFalse,
        reason: 'the unit $u prints as "$printed", which carries an Arabic '
            'letter where a symbol belongs',
      );
    }
  });

  test('the units a member is written in are in the dictionary', () {
    // kN and kN/m are the two the plan writes beside a member. The dictionary
    // is where they live, so a reader in either language gets the one the rest
    // of the app prints.
    expect(unitKeys(), containsAll(<String>['kN', 'kN/m', 'kN·m']));
  });
}
