// The cover the column engine reads, and the one place it is written.
//
// Every column and footing design was refused with "the concrete cover" on a
// project that had chosen its exposure section but never held `cover/column`:
// the key was **absent**, not zero, and the engine refused rather than design
// on the 25 mm placeholder. The refusal was right; what was missing was the
// write. This holds the wiring that closes it, and it fails when the wiring is
// removed - the last case clears the four keys and expects the design to go
// with them.
//
// The fixture is the app's reference building, and the state under test is made
// by clearing, never by writing a key: a new fixture that writes storage keys
// by hand pins the shape of storage, and `dead_storage_key_test` says so.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart'
    show LateralCase;
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/crack_section.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

const List<String> _members = <String>['slab', 'beam', 'column', 'footing'];

BuildingModel _model(Project p) => BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: 5,
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );

ColumnsConfig _config(Project p) =>
    columnsConfigOf(model: _model(p), project: p, fcu: 30, fy: 400);

void main() {
  test('a project with a section and no cover holds no key at all', () {
    final Project p = referenceProject();
    for (final String m in _members) {
      p.clear('cover', m);
    }
    for (final String m in _members) {
      expect(p.value<num>('cover', m), isNull,
          reason: '$m: the fixture has to start with the key absent, or this '
              'test measures a state the app never produces');
    }
  });

  test('the four covers are written once, from the table', () {
    final Project p = referenceProject();
    for (final String m in _members) {
      p.clear('cover', m);
    }
    expect(ensureProjectCover(p), isTrue);
    for (final String m in _members) {
      final num? v = p.value<num>('cover', m);
      expect(v, isNotNull, reason: '$m is still absent after the wiring');
      expect(v! > 0, isTrue, reason: '$m is not a cover: $v');
    }
    // A second pass writes nothing: the number the project holds is the
    // project's.
    expect(ensureProjectCover(p), isFalse);
  });

  test('with no exposure section nothing is written, and the refusal says '
      'which field and where it is', () {
    final Project p = referenceProject();
    p.clear('cover', kCrackSectionKey);
    for (final String m in _members) {
      p.clear('cover', m);
    }
    expect(ensureProjectCover(p), isFalse);
    for (final String m in _members) {
      expect(p.value<num>('cover', m), isNull,
          reason: '$m: a cover the table cannot give is not the app\'s to pick');
    }
    final ColumnsConfig c = _config(p);
    expect(c.coverMm, 0, reason: 'the design took a number it was not given');
    final String said = c.missing.join(' · ');
    expect(said, contains('concrete cover'));
    expect(said, contains('cover card'),
        reason: 'the refusal names the field and not the page it is on');
  });

  test('the wiring is what makes the column design: clear the four keys and '
      'the design goes with them', () {
    final Project p = referenceProject();
    for (final String m in _members) {
      p.clear('cover', m);
    }
    expect(_config(p).coverMm, 0);
    expect(modelColumnDesign(_model(p), const <LateralCase>[], _config(p)).groups,
        isEmpty,
        reason: 'the design ran on a cover nobody entered');

    ensureProjectCover(p);
    final ColumnsConfig withCover = _config(p);
    expect(withCover.coverMm, greaterThan(0));
    final ColumnsDesign d =
        modelColumnDesign(_model(p), const <LateralCase>[], withCover);
    // ignore: avoid_print
    print('COVER WIRING designed_columns=${d.groups.length}');
    expect(d.groups, isNotEmpty,
        reason: 'a project with a section and a cover designs no column');
  });
}
