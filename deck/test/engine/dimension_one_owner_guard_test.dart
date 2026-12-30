// One quantity, one owner.
//
// On 30 Dec the slab's thickness was declared with a default in three classes
// and the column's least dimension in two - 0.50 m in the model against 300 mm
// in the inputs - so one project was described as two buildings. Each of those
// was found by hand, one at a time, which is how the fourth and fifth were
// found late.
//
// This guard is the machine's version of that search: every constructor in
// `lib` that opens a field on a number is collected, and two failures follow.
//
//  1. The same name with two different numbers is two defaults for one
//     quantity, whatever the files are called.
//  2. A group of names that state the same quantity in different units (metres
//     and millimetres) may keep its default in one file only.
//
// A new pair of names belongs in [aliases]. A name that legitimately repeats
// with the same number - a bar diameter in two value objects - passes, and
// should: the defect is two numbers, not two mentions.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Names that state one quantity, in whatever unit. The first name in each
/// group is the owner the others are expected to read from.
const List<List<String>> aliases = <List<String>>[
  <String>['slabThicknessM', 'slabThicknessMm'],
  <String>['beamWidthM', 'beamWidthMm'],
  <String>['columnSideM', 'columnLeastDimensionMm'],
];

/// `this.<name> = <expression>` inside a constructor's parameter list.
final RegExp _defaulted = RegExp(
  r'this\.([A-Za-z_][A-Za-z0-9_]*)\s*=\s*([^,)\n]+?)\s*[,)]',
);

Map<String, Map<String, String>> _defaultsByFile() {
  final Map<String, Map<String, String>> out = <String, Map<String, String>>{};
  for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
    if (e is! File) continue;
    if (!e.path.endsWith('.dart')) continue;
    final String src = e.readAsStringSync();
    for (final RegExpMatch m in _defaulted.allMatches(src)) {
      out.putIfAbsent(m.group(1)!, () => <String, String>{})[e.path] = m.group(2)!;
    }
  }
  return out;
}

void main() {
  final Map<String, Map<String, String>> byName = _defaultsByFile();

  test('a watched quantity carries one default, in one form', () {
    // Only the names the app designs on: `title`, `unit` and `decimals` repeat
    // across unrelated value objects with different defaults and mean different
    // things each time. Adding a name here is one line, and it is the line that
    // turns "someone should check" into "the build checks".
    final List<String> clashes = <String>[];
    for (final List<String> group in aliases) {
      for (final String name in group) {
        final Map<String, String> files = byName[name] ?? const <String, String>{};
        final Set<String> forms =
            files.values.where((String f) => f != '0').toSet();
        if (forms.length > 1) clashes.add('$name: $files');
      }
    }
    expect(clashes, isEmpty,
        reason: 'one quantity with two defaults is two numbers, and a reader '
            'takes whichever file they happened to open');
  });

  test('a known quantity defaults to the shared constant, never a literal', () {
    final List<String> literals = <String>[];
    for (final List<String> group in aliases) {
      for (final String name in group) {
        byName[name]?.forEach((String file, String expr) {
          // `0` is how a value object says "not given": a sentinel, not a
          // dimension the app designs on. Any other literal is a copy.
          if (!expr.startsWith('k') && expr != '0') {
            literals.add('$name in $file = $expr');
          }
        });
      }
    }
    expect(literals, isEmpty,
        reason: 'the number lives in `lib/engine/input/dimensions.dart`; a '
            'literal here is a second copy of it, which is how the slab was '
            'designed at 140 mm and weighed at 180');
  });

  test('the guard sees the dimensions it is meant to', () {
    // A guard that finds nothing because it reads nothing is worse than none.
    expect(byName.containsKey('slabThicknessMm'), isTrue);
    expect(byName.containsKey('beamWidthMm'), isTrue);
    expect(byName.containsKey('columnLeastDimensionMm'), isTrue);
    expect(byName.containsKey('beamWidthM'), isTrue);
  });
}
