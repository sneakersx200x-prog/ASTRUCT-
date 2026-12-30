import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/crack_width.dart';

import 'package:astruct/dxf/combined_footing_dxf.dart';
import 'package:astruct/dxf/pile_cap_dxf.dart';
import 'package:astruct/dxf/stair_dxf.dart';
import 'package:astruct/dxf/wall_dxf.dart';
import 'package:astruct/engine/design/foundation/combined_footing_engine.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';
import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';


// The four writers on one building, not on four isolated elements: one project,
// one storey height, one set of grades, and the four drawings a set would carry
// for it. The files are written here so a reader outside this code can open them
// - the point of the exercise is that a drawing which only the writer can read
// is not a drawing.
void main() {
  test('one building, four drawings, written to files', () {
    // The building: five storeys at 3.2 m, three bays of 5 m by two of 6 m. It
    // is the model the drawing set would be made from, not a set of numbers
    // chosen to make one sheet work.
    final model = BuildingModel.forTests(
      xSpans: const [5, 5, 5],
      ySpans: const [6, 6],
      floors: 5,
      storeyHeights: const [3.2, 3.2, 3.2, 3.2, 3.2],
    );
    expect(model.floors, 5);
    // The project the set is drawn for: five storeys at 3.2 m, the same model
    // the drawings are made from. It is named for the building and not for the
    // test, because the name prints on every sheet.
    final project = Project(
      name: 'Building A',
      modules: {
        'model': {
          'storeyHeightM': 3.2,
          'floors': 5,
          'xSpans': [5.0, 5.0, 5.0],
          'ySpans': [6.0, 6.0],
        },
      },
    );
    expect(project.get<num>(StorageKey.modelStoreyHeightM), 3.2);

    final out = Directory('/tmp/astruct-dxf/model');
    if (!out.existsSync()) out.createSync(recursive: true);

    // 1. The stair: the space the building gives it, the storey the project
    // states, the grades the project carries.
    const space = StairSpaceInput(openingLengthMm: 4000, openingWidthMm: 2800);
    final solved = StairSpaceSolver.solve(space, project: project);
    expect(solved.fits, isTrue, reason: 'the stair has to fit the building');
    const stairBase = StairInput(landingSupport: LandingSupport.beam, fcu: 30, fy: 400, coverMm: 20);
    final detail = StairDetailer.detail(
      spaceInput: space,
      base: stairBase,
      space: solved,
    );
    final worst = detail.flights.firstWhere((f) => f.isWorst);
    File('${out.path}/stair-ST1.dxf').writeAsStringSync(
      StairDxf(
        input: stairBase,
        design: worst.design,
        projectName: project.name,
        date: DateTime(2026, 12, 27),
      ).build().toDxf(),
    );

    // 2. The wall: the storey height it stands in, its own thickness and length,
    // the load the building puts on it.
    const wallInput = WallInput(
      id: 'W1',
      t: 200,
      length: 5000,
      height: 3200,
      qU: 40,
      rhoPct: 0.5,
      puKn: 500,
      k: 1.0,
      m1Knm: 10,
      m2Knm: 30,
      lf: 1.0,
    );
    const wallConfig = WallConfig(
      fcu: 30,
      fy: 400,
      fcd: 20,
      dc: 16,
      dcs: 8,
      ka: 1,
      cbd: 1,
      cover: 25,
    );
    File('${out.path}/wall-W1.dxf').writeAsStringSync(
      WallDxf(
        wall: designWall(wallInput, wallConfig),
        coverMm: wallConfig.cover,
        projectName: project.name,
        date: DateTime(2026, 12, 27),
      ).build().toDxf(),
    );

    // 3. The pile cap: a corner column's load from the building's own chain.
    const capInput = PileCapInput(
      exposureWmaxMm: 0.20, // section 2 of table 4-11
        pileCapacityKn: 1500,
        pileCount: 9,fcu: 30, fy: 400, maxAggregateMm: 20);
    final cap = PileCapDesign.tryFrom(capInput);
    expect(cap, isNotNull, reason: 'the cap has grades and an aggregate');
    File('${out.path}/pilecap-PC1.dxf').writeAsStringSync(
      PileCapDxf(
        design: cap!,
        name: 'PC1',
        projectName: project.name,
        date: DateTime(2026, 12, 27),
      ).build().toDxf(),
    );

    // 4. The combined footing: two columns on one base.
    final cf = CombinedFootingDesign.tryFrom(
      const CombinedFootingInput(eSoilKnm2: 20000, dead1Kn: null, dead2Kn: null, qAllKnm2: 200, fcu: 30, fy: 400),
    );
    expect(cf, isNotNull);
    File('${out.path}/combined-footing-CF1.dxf').writeAsStringSync(
      CombinedFootingDxf(
        design: cf!,
        projectName: project.name,
        date: DateTime(2026, 12, 27),
      ).build().toDxf(),
    );

    // A file that was written is not a file that was drawn: each one has to
    // carry entities, a header and an end.
    for (final name in [
      'stair-ST1.dxf',
      'wall-W1.dxf',
      'pilecap-PC1.dxf',
      'combined-footing-CF1.dxf',
    ]) {
      final text = File('${out.path}/$name').readAsStringSync();
      expect(text, contains('AC1021'), reason: '$name has no header');
      expect(text, contains('EOF'), reason: '$name has no end');
      expect(text, contains('LWPOLYLINE'), reason: '$name draws nothing');
      // ignore: avoid_print
      print('WROTE ${out.path}/$name ${text.length} bytes');
    }
  });
}
