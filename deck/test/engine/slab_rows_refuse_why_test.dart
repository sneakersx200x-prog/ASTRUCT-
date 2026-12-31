// A slab design with nothing entered is not a slab with no rows: it is a
// refusal, and the refusal carries the reason.
//
// `slabRowsFromModel` now folds `panels.missing` and `panels.refused` into the
// caller's refusals list. Before that it returned zero rows and an empty list
// of reasons, which reads as "this building has no slabs" - the same shape as
// an empty design that names nothing, one level up. The positive path was
// covered by slab_shrinkage_single_source_test; nothing held the empty path,
// so the fix could quietly come undone.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/bridge/model_rows.dart';
import 'package:astruct/state/app_state.dart';

/// The reference building with one number taken out of the slab design: the
/// model still builds, and the panel has to refuse on the number that is gone
/// instead of designing on the app's own default.
Project _undesigned() {
  final Project base = referenceProject();
  final Map<String, Map<String, dynamic>> modules =
      <String, Map<String, dynamic>>{
    for (final MapEntry<String, Map<String, dynamic>> e in base.modules.entries)
      e.key: Map<String, dynamic>.of(e.value),
  };
  modules['slab']?.remove('fcu');
  return Project(name: 'the reference building, no concrete grade', modules: modules);
}

void main() {
  test('an undesigned project returns no slab row, and names what is missing', () {
    final AppState state = AppState(isAr: false, webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_undesigned());

    final List<String> why = <String>[];
    final rows = slabRowsFromModel(state.model!, refusals: why);

    expect(rows, isEmpty,
        reason: 'a project with no slab design produced rows, so this test is '
            'measuring a design it did not set up');
    expect(why, isNotEmpty,
        reason: 'no row and no reason: this is the empty design that names '
            'nothing, which is the defect this test exists for');
    expect(why.join(' | '),
        contains('The slab design is missing the concrete grade f_cu'),
        reason: 'the reason the panel gave: ${why.join(' | ')}');
  });
}
