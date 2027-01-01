// Every row the verification tab prints, in both languages, says no storage key.
//
// `slab.tensionZoneEnd` reached the tab from the engine and not from a page:
// the bar-extension row's `fillIn` named the project input the way the code
// names it. That row was fixed, and the test beside it
// (`checks_speak_no_storage_keys_test.dart`) holds one design's slab rows.
//
// One design is not the tab. The tab is `checksForModel`: slabs, beams,
// columns, footings, caps, the frame, the seismic gates and the shrinkage row,
// each carrying a `name()`, a `note()` and a `fillIn()` that the page prints
// word for word. A guard that reads one element kind is a guard that covers the
// place somebody already looked.
//
// So this walks every row the reference project produces, in Arabic and in
// English, and reads the three strings a reader can see.
//
// It also proves it measured something. A walk that reaches no row is green and
// worthless: the design refuses, `checksForModel` returns what it can, and a
// guard over nothing passes. The floor is not a number written here - it is the
// slab's own clause rows, called from the same engine on the same project, so
// the walk has to reach more than the one kind that already had a guard.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/project_reading.dart';
import 'package:astruct/state/app_state.dart';

/// A lowercase word, a dot, and another word: `slab.tensionZoneEnd`.
///
/// The capital in front is what tells a storage key from a row's provenance
/// line, `footing_engine.dart: FootingEquilibrium.axialKN`, which names the code
/// that computed the number on purpose.
final RegExp _dotted =
    RegExp(r'(?<![A-Za-z0-9_])[a-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+');

/// The tails that make a dotted token a file name rather than an address.
const Set<String> _fileTails = <String>{
  'dart', 'yaml', 'json', 'png', 'pdf', 'ttf', 'otf', 'svg', 'csv', 'md', 'txt',
  'jpg', 'jpeg', 'webp', 'lock', 'gradle', 'kt', 'swift', 'sh', 'py',
};

/// The dotted tokens that are notation, not names.
const Set<String> _notation = <String>{'kN.m', 'kN.m/m', 'N.mm', 'kNm.m'};

/// Whether a dotted token is a storage key.
bool isStorageKey(String token) {
  final List<String> parts = token.split('.');
  if (parts.length < 2) return false;
  if (parts.first.length < 2 || parts.last.length < 2) return false;
  if (_fileTails.contains(parts.last)) return false;
  if (_notation.contains(token)) return false;
  return true;
}

/// The storage keys in one piece of text a reader sees.
List<String> keysIn(String text) => <String>[
      for (final Match m in _dotted.allMatches(text))
        if (isStorageKey(m.group(0)!)) m.group(0)!,
    ];

void main() {
  test('the scanner sees a key and not a provenance line', () {
    expect(keysIn('the end of the tension zone (slab.tensionZoneEnd from the '
        'support face)'), <String>['slab.tensionZoneEnd']);
    expect(keysIn('footing_engine.dart: FootingEquilibrium.axialKN'), isEmpty);
    expect(keysIn('cl 4-3-2 p.4-66 · 83.04 kNm · kN.m/m'), isEmpty);
  });

  for (final bool arabic in <bool>[true, false]) {
    test('every row the tab prints says no storage key '
        '(${arabic ? 'ar' : 'en'})', () {
      final AppState state = AppState(webFonts: false, isAr: arabic);
      addTearDown(state.dispose);
      state.openProject(referenceProject(name: 'reference'));
      expect(state.project, isNotNull,
          reason: 'the reference project did not open, so there is no tab to '
              'walk');
      expect(state.model, isNotNull,
          reason: 'the reference project holds no geometry, so the design '
              'never ran and the walk below measures nothing');
      final ProjectReading reading = ProjectReading.read(
        project: state.project!,
        model: state.model!,
      );
      useLanguageForSession(arabic ? 'ar' : 'en');
      addTearDown(clearLanguageOverride);

      // The floor: the slab's clause rows on this same project. If the design
      // refused, the slab is absent and the floor cannot be met - which is the
      // point, because a walk over nothing proves nothing.
      final SlabPanels? slabs = reading.slabs;
      expect(slabs, isNotNull,
          reason: 'the reference project designs no slab, so the floor below '
              'is a number nobody measured');
      final int slabFloor = slabClauseChecks(
        slabs!.panels.first.design,
        elementId: slabs.panels.first.id,
        tensionZoneEndMm: reading.tensionZoneEndMm,
      ).length;
      expect(slabFloor, greaterThan(3),
          reason: 'the slab row count is the floor, and a floor of $slabFloor '
              'rows is not a measurement');

      final List<ElementCheck> rows = checksForModel(reading);
      final Set<String> elements = <String>{};
      final List<String> found = <String>[];
      var walked = 0;
      for (final ElementCheck row in rows) {
        elements.add(row.elementId);
        for (final String text in <String>[
          row.check.name(),
          row.check.note(),
          row.check.fillIn(),
        ]) {
          if (text.isEmpty) continue;
          walked++;
          for (final String key in keysIn(text)) {
            found.add('${row.elementId} · $key · "$text"');
          }
        }
      }

      expect(found, isEmpty,
          reason: 'a storage key is an address in the project, not a word the '
              'engineer reads:\n${found.join('\n')}');
      // The walk reached the tab and not only the element kind that already had
      // a guard: more rows than the slab's own, and more than one element.
      expect(walked, greaterThan(slabFloor),
          reason: 'the walk read $walked strings over ${elements.length} '
              'elements, and the slab alone holds $slabFloor rows: this is not '
              'the whole tab');
      expect(elements.length, greaterThan(1),
          reason: 'one element is not the tab: ${elements.join(", ")}');
      // The count the walk reached, so the next run can raise the floor from a
      // measurement instead of a guess.
      printOnFailure('rows=${rows.length} walked=$walked '
          'elements=${elements.length}');
    });
  }
}
