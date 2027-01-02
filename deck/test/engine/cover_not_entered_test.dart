// A cover the project does not hold, and the design that refuses instead of
// designing on the card's placeholder.
//
// The cover card keeps 20 / 25 / 25 / 50 in its fields so the card can print
// something. A column designed on that 25 is a column designed and drawn to a
// number nobody entered - the table may want 40 for the section - and nothing
// on the page said so. The design now reads the project, and a cover it does
// not hold is the same refusal as a missing exposure section: zero, and a gap
// that names the field.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/covers/cover_inputs.dart';
import 'package:astruct/engine/input/covers/durability_table.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/state/app_state.dart';

Project _project({required bool withCover}) {
  final Project p = referenceProject();
  // The exposure section the cover table is read through, so the only thing
  // under test is the cover itself.
  p.setValue('cover', 'exposure', 'carbonation');
  if (withCover) {
    p.setValue('cover', 'column', 25.0);
    p.setValue('cover', 'beam', 25.0);
  } else {
    // The reference building holds both; this fixture is the one that does not.
    p.setValue('cover', 'column', null);
    p.setValue('cover', 'beam', null);
  }
  return p;
}

void main() {
  test('a column with no cover entered refuses and names the cover', () {
    final Project p = _project(withCover: false);
    final AppState app = AppState(webFonts: false)..openProject(p);
    addTearDown(app.dispose);
    final ColumnsConfig c = columnsConfigOf(
      model: app.model,
      project: p,
      fcu: 30,
      fy: 420,
    );

    expect(c.coverMm, 0,
        reason: 'the design must not read the card\'s 25 when the project '
            'holds no cover');
    expect(c.coverNotEntered, isTrue);
    // The sentence, not the noun: it has to name the field he has to fill and
    // the page it is on, and an exact match on a phrase is what pinned the old
    // one-word gap in place.
    final String gap = c.missing.join(' · ');
    expect(gap, contains('concrete cover'),
        reason: 'the gap has to name the field he has to fill: ${c.missing}');
    expect(gap, contains('cover card'),
        reason: 'the gap has to say which page the field is on: ${c.missing}');
  });

  test('a column with a cover entered designs on it', () {
    final Project p = _project(withCover: true);
    final AppState app = AppState(webFonts: false)..openProject(p);
    addTearDown(app.dispose);
    final ColumnsConfig c = columnsConfigOf(
      model: app.model,
      project: p,
      fcu: 30,
      fy: 420,
    );

    expect(c.coverNotEntered, isFalse);
    expect(c.coverMm, greaterThan(0),
        reason: 'the cover the project holds, raised to its table entry');
    expect(c.missing.any((String m) => m.contains('concrete cover')), isFalse);
  });

  test('a beam line with no cover entered refuses by key', () {
    final Project p = _project(withCover: false);
    final AppState app = AppState(webFonts: false)..openProject(p);
    addTearDown(app.dispose);
    final BuildingModel model = app.model!;

    expect(beamLineRefusalKey(model, model.beamLines.first, fcu: 30, fy: 420),
        'beam.refusal.cover',
        reason: 'the line must not be designed on a cover nobody entered');
  });

  // The case the first fixture does not cover: the durability table IS chosen,
  // so the code holds a number for the environment, and the cover is still not
  // entered. A table entry is not the engineer's cover, and the design must not
  // let it stand in for one.
  test('a durability condition chosen does not stand in for a cover', () {
    final Project p = _project(withCover: false);
    p.setValue('cover', kDurabilityConditionKey, kDurabilityConditions.first.id);
    final AppState app = AppState(webFonts: false)..openProject(p);
    addTearDown(app.dispose);

    // The table does answer: this is not a case of nothing being known.
    final CoverInputs c = coverInputs(ProjectInputs(project: p));
    expect(c.durabilityFromTableMm, isNotNull,
        reason: 'the condition chosen is one the table prints a cover for');
    expect(c.durabilityFromTableMm, greaterThan(0));

    // And the cover the design reads is still the project's, which it does not
    // hold: the column refuses and names it.
    final ColumnsConfig col = columnsConfigOf(
      model: app.model,
      project: p,
      fcu: 30,
      fy: 420,
    );
    expect(col.coverNotEntered, isTrue);
    expect(col.coverMm, 0,
        reason: 'the table entry is not the cover the engineer enters');
    expect(col.missing.any((String m) => m.contains('concrete cover')), isTrue,
        reason: 'the column has to name the cover: ${col.missing}');

    // The beam refuses by the same rule.
    expect(
      beamLineRefusalKey(app.model!, app.model!.beamLines.first, fcu: 30, fy: 420),
      'beam.refusal.cover',
    );
  });
}
