// No sample building is reachable from lib.
//
// `BuildingModel`'s constructor fills what it is not given: `xSpans ?? [5, 5,
// 5]`, `ySpans ?? [6, 6]`, five floors, 3.1 m storeys, a 0.50 m column, a 0.25 m
// beam, a 0.14 m slab, and `loads ?? LoadModel.reference()`. A `BuildingModel()`
// with no arguments is therefore a complete, plausible building that nobody
// entered - and every number designed off it is a number about that building.
//
// `lib` has two callers, both fed by the open project. This guard is what keeps
// it at two: a screen that reaches for the constructor gets a red here before it
// gets a number on a page.
//
// What this does NOT hold, written down so a green is read for what it is: the
// defaults are still on the constructor, so a `BuildingModel(floors: 3)` that
// passes one field and defaults the rest is legal today. Closing that means
// making the geometry required and giving the tests a `BuildingModel.forTests()`
// - 28 constructions in `test/` and 157 `Project(` fixtures, recorded in
// `docs/debt-sample-building.md`. The guard comes first so the door cannot be
// walked back through while that is done.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The calls that build a whole building out of nothing.
final List<RegExp> _forbidden = <RegExp>[
  // `BuildingModel()` with nothing in it, however it is spaced.
  RegExp(r'(?<![A-Za-z0-9_])BuildingModel\(\s*\)'),
  // The same for a project: no name, no modules, nothing to report on.
  RegExp(r'(?<![A-Za-z0-9_])Project\(\s*\)'),
];

/// Every `.dart` file under `lib/`, as path and source.
Map<String, String> _libSources() {
  final Map<String, String> out = <String, String>{};
  for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
    if (e is! File || !e.path.endsWith('.dart')) continue;
    out[e.path] = e.readAsStringSync();
  }
  return out;
}

void main() {
  test('lib never builds a building out of nothing', () {
    final List<String> found = <String>[];
    for (final MapEntry<String, String> f in _libSources().entries) {
      final List<String> lines = f.value.split('\n');
      for (int i = 0; i < lines.length; i++) {
        for (final RegExp r in _forbidden) {
          if (r.hasMatch(lines[i])) {
            found.add('${f.key}:${i + 1}: ${lines[i].trim()}');
          }
        }
      }
    }
    expect(
      found,
      isEmpty,
      reason: 'a building nobody entered is reachable from lib:\n'
          '${found.join('\n')}',
    );
  });

  test('the reference loads are used by the model constructor and nobody else',
      () {
    // `LoadModel.reference()` is the sample load set. It belongs to the
    // constructor's default while that default exists, and to nothing else: a
    // screen that reaches for it designs on loads the project never held.
    final List<String> outside = <String>[];
    for (final MapEntry<String, String> f in _libSources().entries) {
      if (f.key.endsWith('building_model.dart')) continue;
      final List<String> lines = f.value.split('\n');
      for (int i = 0; i < lines.length; i++) {
        if (lines[i].contains('LoadModel.reference()')) {
          outside.add('${f.key}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(
      outside,
      isEmpty,
      reason: 'the sample loads are reached outside the model constructor:\n'
          '${outside.join('\n')}',
    );
  });
}
