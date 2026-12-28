// The cap and the combined footing, read back from the project.
//
// The cap's screen wrote its numbers to the project as they were typed and
// nothing read them back, so the drawing set could not draw a cap the engineer
// had entered. One writer, one reader: the test writes the keys the screen
// writes, reads them with the reader the set uses, designs, and holds the plate
// to it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_set.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/input/project/combined_footing_from_project.dart';
import 'package:astruct/engine/input/project/pile_cap_from_project.dart';
import 'package:astruct/engine/input/project/project.dart';

/// The keys the cap screen writes, typed as it types them.
Project _capProject() {
  final Project p = Project(name: 'Nile building');
  const Map<String, double> typed = <String, double>{
    'length': 5200,
    'width': 5200,
    'thickness': 1500,
    'cover': 75,
    'column': 600,
    'pu': 6000,
    'ps': 4200,
    'pileDia': 600,
    'pileCount': 9,
    'pileCapacity': 1500,
    'bottomBar': 20,
    'fcu': 30,
    'fy': 420,
    'aggregate': 20,
    kPileCapExposureKey: 0.2,
  };
  for (final MapEntry<String, double> e in typed.entries) {
    p.setValue(pileCapModule, e.key, e.value);
  }
  return p;
}

void main() {
  test('the cap the screen wrote is the cap the project reads', () {
    final Project p = _capProject();
    final PileCapInput input = pileCapFromProject(p);
    // Not a copy of the defaults: the numbers are the typed ones.
    expect(input.lengthMm, 5200);
    expect(input.pileCount, 9);
    expect(input.pileCapacityKn, 1500);
    expect(input.fcu, 30);
    expect(input.fy, 420);
    expect(input.maxAggregateMm, 20);
    // And a cap the engine will design, not a cap with a list of gaps.
    expect(input.missing, isEmpty);
    expect(PileCapDesign.tryFrom(input), isNotNull);
  });

  test('a project that holds no cap says what it is missing, not zero', () {
    final PileCapInput input = pileCapFromProject(Project(name: 'Empty'));
    // The two grades and the site's two decisions are named, and none of them
    // is a zero standing in for a number nobody entered.
    expect(input.missing, contains('the concrete grade f_cu'));
    expect(input.missing,
        contains('the allowable pile capacity in kN, from the soil report'));
    expect(input.missing, contains('the pile count'));
    expect(PileCapDesign.tryFrom(input), isNull);
  });

  test('the plate is written from the project, with nothing refused on it', () {
    final PlateSetResult set = DxfSet.plateSet(project: _capProject(), lang: 'en');
    final List<String> built = <String>[
      for (final DxfSheet s in set.sheets) s.title,
    ];
    // The cap's plate is in the set now, and the plate before it in the
    // register is not: the export walked past a closed plate to write this one.
    expect(built, contains('Pile cap details'));
    // And the pile layout, from the same reader: one cap, two sheets.
    expect(built, contains('Pile layout'));
    final DxfSheet plan =
        set.sheets.firstWhere((DxfSheet s) => s.title == 'Pile layout');
    // Nine piles at the diameter the project entered, each at its own place.
    expect('CIRCLE'.allMatches(plan.dxf).length, 9);
    expect(plan.dxf.contains('9 piles'), isTrue);
    expect(plan.dxf.contains('600'), isTrue);
    expect(plan.problems, isEmpty);
    for (final DxfSheet s in set.sheets) {
      expect(s.problems, isEmpty, reason: '${s.title}: ${s.problems}');
    }
  });

  test('the combined footing reader finds nothing where nothing is written', () {
    expect(combinedFootingFromProject(Project(name: 'Empty')), isNull);
    // And finds the footing when the four numbers a design cannot run without
    // are there, taken from the keys and not from a default.
    final Project p = Project(name: 'Nile building');
    p.setValue(combinedFootingModule, 'dead1', 900.0);
    p.setValue(combinedFootingModule, 'dead2', 1100.0);
    p.setValue(combinedFootingModule, 'qAll', 200.0);
    p.setValue(combinedFootingModule, 'eSoil', 20000.0);
    p.setValue(combinedFootingModule, 'fcu', 30.0);
    p.setValue(combinedFootingModule, 'fy', 400.0);
    final input = combinedFootingFromProject(p);
    expect(input, isNotNull);
    expect(input!.dead1Kn, 900);
    expect(input.dead2Kn, 1100);
    expect(input.qAllKnm2, 200);
    expect(input.eSoilKnm2, 20000);
  });
}
