// The column's M-N diagram against numbers that do not come from the diagram.
//
// This file had no test at all on `deck-main` at `30c6355`, and it is the curve
// every column check leans on: the walls' moment route, the biaxial
// cross-check, the section a screen draws. A curve checked against itself is a
// shape, not a section.
//
// No workbook cell holds this curve - `column_engine.dart` carries the sheet's
// forces (Calc!B51+Calc!B401 and the rest), but not the interaction points - so
// the anchors here are the code's own equations, computed by hand:
//
//   section 600 deep (the direction of bending) x 400 wide, d' = 45 mm,
//   3 bars on each face and 2 on each side, 16 mm, f_cu 30, f_y 400.
//
//   bars      = 2 x 3 + 2 x 2 - 4            = 6
//   A_s       = 6 x pi x 16^2 / 4            = 1206.371579 mm2
//   A         = 600 x 400                    = 240000 mm2
//   P_u       = 0.35 f_cu (A - A_s) + 0.67 f_y A_s        Eq. 4-12-a
//             = (0.35 x 30 x 238793.628421 + 0.67 x 400 x 1206.371579) / 1000
//             = 2830.640682 kN
//   balanced  c = d x 0.003 / (0.003 + f_yd / E_s)
//               = 600 x 0.003 / (0.003 + 347.826087 / 200000)
//               = 379.816514 mm
//
// Eq. 4-12-a is cl. 4-2-1-3, printed p.4-11 (ECP 203/2025), for a section with
// separated ties. The crushing strain 0.003 is cl. 4-1-1-1, p.4-3, and the
// balanced section is 4-2-1-2-ب, p.4-5.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/misc/column_interaction.dart';

/// Pins one number and, when it moves, prints where it came from, what it was,
/// what the engine now returns and by how much.
void _pin(
  String what,
  String source,
  double expected,
  double actual, {
  double tolerance = 1e-6,
}) {
  final delta = actual - expected;
  final pct = expected == 0 ? double.infinity : delta / expected * 100;
  expect(
    actual,
    closeTo(expected, tolerance),
    reason:
        '$what\n'
        '  source    : $source\n'
        '  old value : $expected\n'
        '  new value : $actual\n'
        '  difference: $delta (${pct.toStringAsFixed(3)}%)',
  );
}

const ColumnSectionInput _section = ColumnSectionInput(
  depthMm: 600,
  widthMm: 400,
  dPrimeMm: 45,
  faceBars: 3,
  sideBars: 2,
  barDiaMm: 16,
  fcu: 30,
  fy: 400,
);

void main() {
  test('the section\'s steel and concrete are the ones entered', () {
    _pin(
      'the steel area',
      '6 bars of 16 mm: 2 x 3 + 2 x 2 - 4, corners counted once',
      1206.371579,
      _section.steelAreaMm2,
      tolerance: 1e-5,
    );
    _pin(
      'the gross area',
      '600 x 400 mm',
      240000,
      _section.grossAreaMm2,
    );
  });

  test('the axial capacity is Eq. 4-12-a of cl. 4-2-1-3, p.4-11', () {
    _pin(
      'P_u',
      'ECP 203/2025 Eq. 4-12-a, cl. 4-2-1-3, p.4-11: '
          '0.35 f_cu (A - A_s) + 0.67 f_y A_s',
      2830.640682,
      _section.axialCapacityKN,
      tolerance: 1e-5,
    );
  });

  test('the balanced point is the section\'s own, not a fixed fraction', () {
    final curve = ColumnInteractionCurve.of(_section);
    final b = curve.balanced;
    _pin(
      'the balanced neutral axis',
      'ECP cl. 4-1-1-1 p.4-3 (0.003) and 4-2-1-2-ب p.4-5: '
          'c = d x 0.003 / (0.003 + f_yd/E_s)',
      379.816514,
      b.cMm,
      tolerance: 1e-4,
    );
    _pin(
      'the steel strain at the balanced point',
      'f_yd / E_s = (400 / 1.15) / 200000',
      0.001739130435,
      b.steelStrain,
      tolerance: 1e-9,
    );
    // The same section bent the other way has the same areas, so the same cap.
    _pin(
      'the axial capacity of the transposed section',
      'Eq. 4-12-a does not know which way the section is bent',
      2830.640682,
      _section.transposed.axialCapacityKN,
      tolerance: 1e-5,
    );
  });

  test('the diagram closes on the axial capacity, not on the sweep', () {
    final curve = ColumnInteractionCurve.of(_section);
    _pin(
      'the top of the diagram',
      'the cap the design path prints, Eq. 4-12-a',
      2830.640682,
      curve.maxAxialKN,
      tolerance: 1e-5,
    );
    expect(
      curve.points.last.nKN,
      closeTo(curve.axialCapacityKN, 1e-6),
      reason:
          'the last point is the axial axis: a curve that ends anywhere else '
          'is a sweep, and the screen draws a capacity it does not check',
    );
    // The moment where the sweep meets the cap is the sweep's own reading at
    // the solved depth: the point before the axial axis closes the polyline.
    final atCap = curve.points.lastWhere(
      (p) => (p.nKN - curve.axialCapacityKN).abs() < 1e-6 && p.mKNm > 0,
    );
    _pin(
      'the moment where the sweep meets the cap',
      'momentAtAxialCapacityKNm is the sweep at the solved depth, so it is '
          'not a second number beside the curve',
      curve.momentAtAxialCapacityKNm,
      atCap.mKNm,
      tolerance: 1e-6,
    );
  });

  test('a demand at the axial capacity is exactly 100% of it', () {
    final curve = ColumnInteractionCurve.of(_section);
    final d = curve.demandAt(0, _section.axialCapacityKN);
    _pin(
      'the utilisation at P_u with no moment',
      'N / P_u = 1 by construction, and the diagram may not disagree',
      1.0,
      d.utilisation,
      tolerance: 1e-9,
    );
    expect(
      d.inside,
      isTrue,
      reason: 'a section at exactly its capacity is not over it',
    );
  });

  test('the peak moment is a moment, and it is not at the cap', () {
    final curve = ColumnInteractionCurve.of(_section);
    expect(
      curve.peakMomentKNm,
      greaterThan(0),
      reason: 'a 600 x 400 section with 6 phi 16 carries a moment',
    );
    expect(
      curve.peakAxialKN,
      lessThan(curve.axialCapacityKN),
      reason:
          'the largest moment is below the axial capacity: at the cap the '
          'section carries no moment at all',
    );
    // The moment falls to nothing as the axial reaches the cap, which is the
    // shape the code's own diagram has.
    expect(
      curve.momentCapacityAt(curve.axialCapacityKN),
      lessThan(curve.peakMomentKNm),
    );
  });

  test('the steel is the section: more of it carries more, and less carries less', () {
    final base = ColumnInteractionCurve.of(_section);
    final more = ColumnInteractionCurve.of(
      const ColumnSectionInput(
        depthMm: 600,
        widthMm: 400,
        dPrimeMm: 45,
        faceBars: 4,
        sideBars: 2,
        barDiaMm: 16,
        fcu: 30,
        fy: 400,
      ),
    );
    expect(
      more.peakMomentKNm,
      greaterThan(base.peakMomentKNm),
      reason: 'eight bars carry more moment than six at the same section',
    );
    expect(
      more.axialCapacityKN,
      greaterThan(base.axialCapacityKN),
      reason: 'and more axial, by Eq. 4-12-a',
    );
  });
}
