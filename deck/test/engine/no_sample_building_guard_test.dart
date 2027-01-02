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

/// A project object parked on a class: `static CombinedFootingProject shared`.
///
/// It is the same defect as a sample building and it lasts longer: a static
/// outlives the project the reader has open, so a screen that touches it edits
/// a footing that belongs to nobody. The type has to be a project - a `static
/// const String` that mentions one is not state.
///
/// It is a FIELD that parks the object, so the declaration has to end where a
/// field ends: `;`, `=`, or `,`. The guard read `static CombinedFootingProject
/// read(Project? project)` as a parked footing and went red on the reader that
/// builds one from the open project - a method holds nothing, and the footing it
/// returns is as long-lived as its caller. What the regex has to see is the
/// field; a name followed by `(` is a method and a name followed by ` get ` is a
/// getter, and neither is a place for an object to live.
final RegExp _staticProject = RegExp(
  r'\bstatic\s+(?:final\s+|const\s+|late\s+)*([A-Z][A-Za-z0-9_]*Project[A-Za-z0-9_]*)\s+'
  r'[a-zA-Z_][A-Za-z0-9_]*\s*(?:[;=,]|$)',
);

/// The source with its comments removed, line for line.
///
/// A guard that reads comments fails on the note that explains it: the comment
/// in `combined_footing_project.dart` says which static was deleted, and the
/// string it names is exactly what this file forbids. Code is what is being
/// guarded.
///
/// A comment line becomes an empty string rather than disappearing, so the
/// index in this list is the line number in the file. It used to be a filtered
/// list, and the messages said `:37` for a declaration on line 80: a guard that
/// names the wrong line sends the reader to code that is not the defect, and the
/// number was never the file's.
List<String> _codeLines(String source) => <String>[
  for (final String raw in source.split('\n'))
    (!raw.trimLeft().startsWith('//') && !raw.trimLeft().startsWith('*'))
        ? raw.split('//').first
        : '',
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
      final List<String> lines = _codeLines(f.value);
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

  test('no project object is parked on a class', () {
    final List<String> found = <String>[];
    for (final MapEntry<String, String> f in _libSources().entries) {
      final List<String> lines = _codeLines(f.value);
      for (int i = 0; i < lines.length; i++) {
        if (_staticProject.hasMatch(lines[i])) {
          found.add('${f.key}:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(
      found,
      isEmpty,
      reason: 'project state that outlives the open project:\n'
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
      final List<String> lines = _codeLines(f.value);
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
