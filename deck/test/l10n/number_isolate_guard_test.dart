// A number inside an Arabic line needs its own direction, and the fix is one
// call, not a reordering.
//
// '482.0 kN' printed in a right-to-left paragraph came out 'kN 482.0': the two
// Latin runs were isolated separately and the space between them took the
// paragraph's direction. Wrapping the whole run - number and unit together -
// keeps them in order, and that is what ltrIsolate does.
//
// The guard is a source scan: a string a screen builds with an interpolation and
// carries a unit must sit inside an isolating call. It cannot see what a string
// looks like at run time, and it does not need to: the defect is in the literal,
// and a literal is where it is fixed.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// A unit or a dimension sign, the things that must keep their order.
final RegExp _unit = RegExp(r'm²|mm|kN·m|kN|kg|MPa|%|×|\bm\b');

/// An interpolated literal: it has a ${...} in it.
final RegExp _literal = RegExp(r"'((?:[^'\\\n]|\\.)*\$\{[^}]*\}(?:[^'\\\n]|\\.)*)'");

/// The calls that put a run in its own direction.
final RegExp _isolating = RegExp(r'(ltrIsolate|ltrRefs|\biso|trf|trKey|tpl)\(');

void main() {
  test('a screen string with a number and a unit is isolated', () {
    final List<String> hits = <String>[];
    for (final String root in <String>['lib/screens', 'lib/widgets']) {
      for (final FileSystemEntity e in Directory(root).listSync(recursive: true)) {
        if (e is! File || !e.path.endsWith('.dart')) continue;
        final String src = e.readAsStringSync();
        for (final RegExpMatch m in _literal.allMatches(src)) {
          if (!_unit.hasMatch(m.group(0)!)) continue;
          // The call this literal sits in, by looking a short way back: a
          // multi-line call puts the name of the function above the argument.
          final String around = src.substring(m.start < 120 ? 0 : m.start - 120, m.end);
          if (_isolating.hasMatch(around)) continue;
          hits.add('${e.path}:${src.substring(0, m.start).split('\n').length}  ${m.group(0)}');
        }
      }
    }
    expect(hits, isEmpty, reason: 'these print a number and its unit without an isolate');
  });
}
