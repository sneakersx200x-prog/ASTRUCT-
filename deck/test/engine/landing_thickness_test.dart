// The landing's thickness is the engineer's, and the drawing follows it.
//
// `landingThicknessMm` was an input that never reached the result, so the
// drawing took the waist instead: a landing set to 200 mm came out at 150 and
// nothing said so. An input that does not reach the result is an input the app
// ignores, and a drawing that does not follow it is a drawing of a stair nobody
// designed.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_drawings.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'package:astruct/engine/input/project/project.dart';

Project _project() => Project(
  name: 'sample',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{'storeyHeightM': 3.0},
  },
);

StairView _side(double landingThicknessMm) {
  final StairSpaceInput space =
      StairSpaceInput(landingThicknessMm: landingThicknessMm);
  final StairSpaceResult r = StairSpaceSolver.solve(space, project: _project());
  final StairDetail d = StairDetailer.detail(
    spaceInput: space,
    base: const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 25, coverMm: 20),
    space: r,
  );
  return StairDrawing.sheets(d).side;
}

/// The landing's soffit: the horizontal line inside the landing's width.
double _landingSoffit(StairView v, double flightRunMm, double landingMm) {
  final List<double> ys = <double>[
    for (final SheetSeg s in v.segs)
      if ((s.a.y - s.b.y).abs() < 1 &&
          (s.a.x - flightRunMm).abs() < 1 &&
          (s.b.x - (flightRunMm + landingMm)).abs() < 1)
        s.a.y,
  ];
  // Three lines cross the landing: the walking surface, the bar at its cover,
  // and the soffit. The soffit is the lowest of them.
  expect(ys.length, greaterThanOrEqualTo(2), reason: 'the landing has a soffit');
  return ys.reduce((double a, double b) => a < b ? a : b);
}

void main() {
  test('the landing thickness the input states is the one the result carries',
      () {
    final StairSpaceResult r =
        StairSpaceSolver.solve(const StairSpaceInput(), project: _project());
    expect(r.landingThicknessMm, 150); // the default, when nothing is entered
    final StairSpaceResult thick = StairSpaceSolver.solve(
      const StairSpaceInput(landingThicknessMm: 200),
      project: _project(),
    );
    expect(thick.landingThicknessMm, 200);
  });

  test('a thicker landing drops its soffit by exactly that much', () {
    final StairSpaceResult r =
        StairSpaceSolver.solve(const StairSpaceInput(), project: _project());
    final double fr = r.flightRunMm;
    final StairDetail d = StairDetailer.detail(
      spaceInput: const StairSpaceInput(),
      base: const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 25, coverMm: 20),
      space: r,
    );
    final double landing = d.landingMm;
    final double shallow = _landingSoffit(_side(150), fr, landing);
    final double deep = _landingSoffit(_side(200), fr, landing);
    // Fifty millimetres thicker is fifty millimetres lower, measured off the
    // drawing. A drawing that ignores the input gives the same number twice,
    // which is what this test fails on.
    expect(shallow - deep, closeTo(50, 1e-6));
    // And the level is the model's: the landing's top - one flight of risers
    // above the floor - less its own thickness.
    final double landingTop = r.riserMm * r.risersPerFlight.first;
    expect(shallow, closeTo(landingTop - 150, 1e-6));
    expect(deep, closeTo(landingTop - 200, 1e-6));
  });

  test('the opening the stair was checked against reaches the result', () {
    // The result says what the stair needs; without what the building gives, a
    // report cannot write the sentence an engineer acts on.
    final StairSpaceResult r = StairSpaceSolver.solve(
      const StairSpaceInput(openingLengthMm: 4000, openingWidthMm: 2800),
      project: _project(),
    );
    expect(r.openingLengthMm, 4000);
    expect(r.openingWidthMm, 2800);
    // And the need is beside it, so the two can be printed as one sentence.
    expect(r.requiredLengthMm, greaterThan(0));
    expect(r.requiredWidthMm, greaterThan(0));
  });

  test('the flight gap the solver used is on the result, and the drawing reads '
      'it there', () {
    // The drawing read `StairRules.flightGap` directly. A rule the project
    // overrides would then have been drawn at the table's number, and the sheet
    // and the report would have disagreed about the same stair. One writer.
    final StairSpaceResult r =
        StairSpaceSolver.solve(const StairSpaceInput(), project: _project());
    expect(r.flightGapMm, StairRules.flightGap.value);
    final StairDetail d = StairDetailer.detail(
      spaceInput: const StairSpaceInput(),
      base: const StairInput(landingSupport: LandingSupport.beam, fy: 400, fcu: 25, coverMm: 20),
      space: r,
    );
    final StairView plan = StairDrawing.sheets(d).plan;
    // The two flights of the plan are the gap apart: the drawing's own geometry
    // is the number the result carries.
    final double width = r.widthMm;
    final List<double> ys = <double>[
      for (final SheetSeg s in plan.segs)
        if ((s.a.y - s.b.y).abs() < 1 && (s.a.x - s.b.x).abs() > width * 0.5)
          s.a.y,
    ];
    expect(ys, contains(closeTo(width + r.flightGapMm, 1)));
  });
}
