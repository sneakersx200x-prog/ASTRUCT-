// The reference building has a horizontal case, so its footings can slide and
// overturn.
//
// `footingsForModel` writes the horizontal force and the overturning moment at
// each base from the lateral case that puts the most horizontal force on that
// column (`lateralByLoc`, footing_engine.dart), and the sliding and overturning
// rows compare them. What the rows need is a case: the engine does not invent
// one, and a project with no wind page and no seismic run has none.
//
// The reference building is the project the app opens to be designed, and it
// had neither - so its twelve footings printed "not computed" on twenty-four
// rows, in the same shape as an input the engineer had not entered. This holds
// the building to having a case, and the rows to being a verdict with a number.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/wind_project.dart'
    show kWindModule, kWindInputKey;
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/design/foundation/footing_seismic.dart' show FootingEquilibrium;
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/plate_kernel/bridge/footing_rows.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';

void main() {
  test('the reference building states a lateral case', () {
    final Project p = referenceProject();
    final BuildingModel m = referenceBuilding(p);
    final LateralCases cases = lateralCasesOf(p, model: m);
    expect(cases.cases, isNotEmpty,
        reason: 'no wind and no seismic run: the footings have no horizontal '
            'force to be checked against, and say so in the same words as a '
            'missing input');
    expect(cases.reason, isNull);
  });

  test('every footing carries the shear and the moment of its own column', () {
    final Project p = referenceProject();
    final BuildingModel m = referenceBuilding(p);
    final FootingsDesign design = footingsDesignForModel(m, p);
    expect(design.inputs, hasLength(12));
    expect(
      design.inputs.where((FootingInput f) => f.horizontalKN == null),
      isEmpty,
      reason: 'a footing with no horizontal force prints "not computed" on its '
          'sliding row',
    );
    expect(
      design.inputs.where((FootingInput f) => f.overturningMomentKNm == null),
      isEmpty,
      reason: 'a footing with no overturning moment prints "not computed" on '
          'its overturning row',
    );
    // The case that governs is named, so the row can say which one it was.
    expect(design.inputs.first.lateralCaseName, isNotNull);
    expect(design.inputs.first.horizontalKN, greaterThan(0));
  });

  test('a footing with a shear gets a verdict with a number', () {
    // The row this item is about: a footing that carries a horizontal force
    // and has the coefficient and the factor stated is compared and reported.
    // Before the case existed it printed "not computed" for twelve footings,
    // in the same words as an input nobody entered.
    final Project p = referenceProject();
    final BuildingModel m = referenceBuilding(p);
    final FootingsDesign design = footingsDesignForModel(m, p);
    expect(design.results, hasLength(12));
    for (final FootingResult r in design.results) {
      final FootingEquilibrium e = r.equilibrium!;
      for (final (String name, Check? check) in <(String, Check?)>[
        ('sliding', e.sliding),
        ('overturning', e.overturning),
      ]) {
        expect(check, isNotNull, reason: '${r.code} $name row is missing');
        expect(check!.verdict, isNot(CheckVerdict.notComputed),
            reason: '${r.code} $name is still not computed: ${check.noteEn}');
        expect(check.value, isNotNull, reason: '${r.code} $name has no value');
        expect(check.value, greaterThan(0), reason: '${r.code} $name value');
        // The limit is the number the verdict was read against, and it is
        // signed: a footing whose friction is under the demand carries a
        // negative one. Null would be a row with no comparison at all.
        expect(check.limit, isNotNull, reason: '${r.code} $name has no limit');
      }
    }
  });

  test('a project with no lateral case says so, and not "an input is missing"', () {
    // Two different instructions: "enter a number" sends the reader to a
    // field, "there is no case" sends him to a run. A row that says the first
    // when it means the second sends him to a page that cannot help.
    final Project p = referenceProject();
    p.setValue(kWindModule, kWindInputKey, '');
    final BuildingModel m = referenceBuilding(p);
    final FootingsDesign design = footingsDesignForModel(m, p);
    final FootingEquilibrium e = design.results.first.equilibrium!;
    final Check sliding = e.sliding!;
    expect(sliding.verdict, CheckVerdict.notComputed);
    expect(sliding.noteEn.toLowerCase(), contains('no lateral case'),
        reason: 'the row must say the case is absent, not that an input is: '
            '${sliding.noteEn}');
    expect(sliding.noteAr, contains('حالة أفقية'));
  });
}
