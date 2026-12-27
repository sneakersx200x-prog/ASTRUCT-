import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/footings_project.dart';
import 'package:astruct/building_chain.dart';
import 'package:astruct/load_chain.dart';
import 'package:astruct/loads_engine.dart';

import 'full_project_fixture.dart';

// The footings screen starts from the model's own columns.
//
// It used to start from four example rows with typed loads: C1 carried 1500 kN
// and was called interior, on a grid where C1 is a corner column that the load
// chain says carries 481.99. The test below is the number main asked for.
void main() {
  // One shared footing project: a value left behind is a footing
  // the next test did not enter.
  setUp(() {
    FootingsProject.resetShared();
  });

  // The design and the screens read the project: with no grades, cover, loads
  // or building they refuse, and a refusal is not what these tests check.
  setUp(installFullProject);
  tearDown(clearFullProject);
  test('every column gets a row, on the chain load, with no moment claimed', () {
    final model = BuildingModel(
      xSpans: const [5, 5, 5],
      ySpans: const [6, 6],
      floors: 5,
    );
    final chain = BuildingChain.build(model);
    final project = FootingsProject.fromModel(model, chain);

    expect(project.seededFromModel, isTrue);
    expect(project.columns.length, model.columns.length); // 12
    // C1 is an end support of two continuous beam lines, so its load is the
    // reactions, not its 7.5 m2 tributary.
    //
    // The number changed on 23 December 2026, when the chain started carrying
    // the beams' own weight. Before that it was 74.30640625 kN a floor and
    // 371.53203125 at the base, which was the panels alone - a footing sized on
    // less than the building weighs. Now, by hand, per floor:
    //
    //   X1 line (Y line 1, the edge, 450 mm deep): the three 5 m segments carry
    //   one 45 degree triangle each, 6.25 m2, so 18.75 m2 x 12.853 = 240.99375
    //   kN over 15 m, which is 16.06625 kN/m; plus its own weight,
    //   0.25 x (0.450 - 0.140) x 25 = 1.9375 kN/m, which is dead load and
    //   enters at the dead factor: 1.4 x 1.9375 = 2.7125. 18.77875 kN/m on
    //   three equal spans gives an end reaction of 0.4 w L = 37.5575 kN.
    //   It was 500 mm here until the moment redistribution lowered the line's
    //   design moment and the card designed it at 450: the web is 60 mm
    //   shallower, 0.3125 kN/m lighter, 0.625 kN off the end reaction a floor,
    //   3.125 kN at the base over five - which is exactly the difference this
    //   expectation showed.
    //
    //   Y1 line (X line 1, 650 mm deep): two 6 m segments, one 45 degree
    //   trapezoid each, 8.75 m2, so 17.5 m2 x 12.853 = 224.9275 kN over 12 m,
    //   which is 18.74395833 kN/m; plus 0.25 x (0.650 - 0.140) x 25 = 3.1875
    //   of dead weight, at 1.4: 4.4625. 23.20645833 kN/m on two equal spans
    //   gives 0.375 w L = 52.21453125 kN.
    //
    //   37.5575 + 52.21453125 = 89.77203125 kN a floor, 448.86015625 at the
    //   base over five. Before the weights entered at the dead factor this was
    //   426.76640625: the difference, 22.09375, is 0.4 of the two lines' own
    //   weight in those reactions (11.046875 a floor, 55.234375 over five).
    //
    // No wall is in this number: the wall is a parameter the chain is given,
    // and this test builds the chain without one.
    final c1 = project.columns.firstWhere((c) => c.code == 'C1');
    expect(c1.puKN, closeTo(448.86015625, 1e-9));
    expect(c1.type.name, 'corner');
    // An interior column takes more than a corner does: C5 is an interior
    // support of two lines, and the chain's own edges give its load.
    final c5 = project.columns.firstWhere((c) => c.code == 'C5');
    final chainBase = chain.baseLoadOf('C5');
    expect(c5.puKN, closeTo(chainBase, 1e-9));
    expect(c5.puKN, greaterThan(c1.puKN));
    // No row claims a moment it was not given.
    expect(project.columns.every((c) => !c.momentsEntered), isTrue);
  });

  test('the footings the model gives close the chain', () {
    final model = BuildingModel(
      xSpans: const [5, 5, 5],
      ySpans: const [6, 6],
      floors: 5,
    );
    final project = FootingsProject.fromModel(
      model,
      BuildingChain.build(model),
    );
    // The allowable bearing pressure from his soil report: without it the
    // design has no results, so there is no footing to close the chain with.
    project
      ..setAllowableBearing(250)
      ..setFoundingDepth(1.5);
    // The grades and the ratio as well: the design refuses on a project with no
    // f_cu, no f_y or no dead/live split, and these are the numbers the sample
    // config carries.
    project.setMaterials(fcu: 30, fy: 400);
    project.setServiceRatio(
      const ServiceRatio(
        ratio: 1.44496908375492,
        raw: 1.44496908375492,
        capped: false,
      ),
    );
    final design = project.design();
    expect(design.results, isNotEmpty);
    final footings = [
      for (final r in design.results)
        ChainFooting(
          code: r.code,
          columnId: r.code,
          sizeBM: r.sizeBM,
          sizeLM: r.sizeLM,
          designedPuKN: r.puKN,
        ),
    ];
    final chain = LoadChain.build(model, footings: footings);
    expect(chain.noPathKN, closeTo(0, 1e-9));
    expect(chain.differenceKN, closeTo(0, 1e-6));
    // And the load each footing was designed on is the chain's own.
    for (final c in model.columns) {
      final base =
          chain.arrivingAt(c.id).fold(0.0, (a, l) => a + l.loadKN) *
          model.floors;
      expect(chain.designedPuFor(c.id), closeTo(base, 1e-9));
    }
  });

  test('the app seeds the footings from the open project, once', () {
    FootingsProject.shared = FootingsProject(columns: []);
    // A project of this test's own: startProjectIfNone returns the open one,
    // and the seeding this test is about happens when the project opens.
    AppState.instance.project = null;
    AppState.instance.startProjectIfNone('seed test');
    // A project opens before its loads are entered, and a footing seeded from a
    // chain with no loads carries Pu = 0 and comes out at the 0.50 m minimum
    // looking like a design. So the seed waits for the loads.
    expect(FootingsProject.shared.seededFromModel, isFalse);
    // Enter the loads, then the seed runs and the rows are the model's own.
    AppState.instance.seedFootingsFromModel();
    final seeded = FootingsProject.shared;
    // A second call does not overwrite what he may have edited.
    seeded.columns.first.puKN = 1234;
    AppState.instance.seedFootingsFromModel();
    expect(FootingsProject.shared.columns.first.puKN, 1234);
  });

  // The column design's own numbers, on the footing under it.
  //
  // The rows used to carry the model's one 500 mm section and a zero moment,
  // which is a footing designed concentric on a column that is not the one the
  // columns screen designed. The comparison below is on his default building
  // (5 + 5 + 5 m by 6 + 6 m, five storeys, his seven loads).
  //
  // Both sides are designed on the app's own chain, `buildingChain`, which is
  // the chain the seed itself reads. The baseline used to be
  // `BuildingChain.build(model)` with no wall, and on this building the wall is
  // the whole of the difference: the app's chain carries his 11.024 kN/m wall
  // (3.724 kN/m2 over 2.96 m) on the 54 m exterior perimeter, 595.30 kN a
  // storey, and the bare chain carries none, so C1's base load was 426.77 kN
  // there against 776.82 kN here - +350.05 kN - of which 234.26 is the wall and
  // the rest is the beams' and the column's own weight at the dead factor.
  // Sizing the same footing on the two chains moves its plan from 1.20 x 1.25
  // to 1.70 x 1.70, which is a wall's weight and not a column design, so a test
  // about the column design cannot use the bare chain as its baseline. Load
  // held equal, the design's own effect is: every one of the twelve plans gets
  // wider (the section the dowels anchor into shrank to 450 on ten of them and
  // the moment it now carries reaches all twelve), none gets narrower, and the
  // depth falls on ten and rises on the two interior columns whose plan barely
  // moved. Footing concrete 29.18 -> 28.73 m3, down 1.6%.
  void configure(FootingsProject p) {
    p
      ..setAllowableBearing(250)
      ..setFoundingDepth(1.5)
      ..setMaterials(fcu: 30, fy: 400)
      ..setServiceRatio(
        const ServiceRatio(
          ratio: 1.44496908375492,
          raw: 1.44496908375492,
          capped: false,
        ),
      );
  }

  test('the footing takes the column design\'s section and base moment', () {
    installFullFixtureProject(fullFixtureProject(fy: 400));
    addTearDown(clearFullFixtureProject);
    FootingsProject.shared = FootingsProject(columns: []);
    AppState.instance.seedFootingsFromModel();

    final design = AppState.instance.settledColumns;
    expect(
      design,
      isNotNull,
      reason: 'the project has the grades, the cover and the loads',
    );
    final group = design!.groups.firstWhere((g) => g.code == 'C1-G1');
    final row = FootingsProject.shared.columns.firstWhere(
      (c) => c.code == 'C1',
    );

    // The section is the one the columns screen adopted, not the model's 500.
    expect(row.columnBMm, closeTo(group.bMm, 1e-9));
    expect(row.columnHMm, closeTo(group.hMm, 1e-9));
    expect(
      row.columnBMm,
      lessThan(500),
      reason: 'this column is designed smaller',
    );
    // The moments are the frame's at the foundation, and they are not his.
    expect(row.mxKNm, closeTo(group.mxBaseKNm, 1e-9));
    expect(row.myKNm, closeTo(group.myBaseKNm, 1e-9));
    expect(row.mxKNm, greaterThan(0));
    expect(row.momentsEntered, isFalse);
    expect(row.momentsFromFrame, isTrue);
    expect(
      row.hasMoments,
      isTrue,
      reason: 'the row is not axial-only any more',
    );
  });

  test('every footing gets wider and none gets narrower', () {
    installFullFixtureProject(fullFixtureProject(fy: 400));
    addTearDown(clearFullFixtureProject);
    final model = AppState.instance.model;

    // The chain the seed reads, built before the seed replaces the project, so
    // both sides are the same building and the only thing that differs between
    // them is the column design.
    final chain = AppState.instance.buildingChain;
    final before = FootingsProject.fromModel(model, chain);
    configure(before);

    FootingsProject.shared = FootingsProject(columns: []);
    AppState.instance.seedFootingsFromModel();
    final after = FootingsProject.shared;
    configure(after);

    final b = before.design().results;
    final a = after.design().results;
    var wider = 0, narrower = 0;
    var concreteBefore = 0.0, concreteAfter = 0.0;
    for (var i = 0; i < b.length; i++) {
      final areaBefore = b[i].sizeBM * b[i].sizeLM;
      final areaAfter = a[i].sizeBM * a[i].sizeLM;
      if (areaAfter > areaBefore + 1e-9) wider++;
      if (areaAfter < areaBefore - 1e-9) narrower++;
      concreteBefore += areaBefore * b[i].thicknessMm / 1000;
      concreteAfter += areaAfter * a[i].thicknessMm / 1000;
    }
    expect(wider, 12);
    expect(narrower, 0);

    final c1 = a.firstWhere((r) => r.code == 'C1');
    final c5 = a.firstWhere((r) => r.code == 'C5');
    // The corner grows most: its section falls to 450 and the moment it now
    // carries is not zero, so 1.60 x 1.60 becomes 1.70 x 1.70.
    expect(c1.sizeBM, closeTo(1.70, 1e-9));
    expect(c1.sizeLM, closeTo(1.70, 1e-9));
    expect(c1.thicknessMm, closeTo(450, 1e-9));
    // The interior column keeps its 500 mm section, so its plan moves by the
    // 50 mm step the moment costs it, and its depth rises a step: 550.
    expect(c5.sizeBM, closeTo(2.90, 1e-9));
    expect(c5.sizeLM, closeTo(2.95, 1e-9));
    expect(c5.thicknessMm, closeTo(550, 1e-9));
    // Wider plans against thinner sections on ten of the twelve, and the two
    // interior columns deeper: the concrete falls 1.6%.
    expect(concreteBefore, closeTo(29.18, 0.05));
    expect(concreteAfter, closeTo(28.73, 0.05));
  });
}
