// The propped cantilever: the shape the screen offers and nothing compared.
//
// It returned null from closed_form for every load - one of the eight shapes a
// reader can pick, and the one whose answer nobody was checking. The formulas
// are the standard ones and they were checked against the reference file before
// they were written (C07: 3wL/8 = 22.5, -wL^2/8 = -45 on L = 6, w = 10).
//
// The shear rows are here for the same reason: shear is what the links are
// designed on, and a closed form that compares only moments checks half of what
// the engine is used for. At a point load the step is two rows - just left and
// just right - because one value at a step is neither side of it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/closed_form.dart';
import 'package:astruct/engine/design/analysis/line_shapes.dart';
import 'package:astruct/engine/design/analysis/line_solver.dart';

const double _l = 6;
const double _w = 10;
const double _p = 20;
const double _a = 4;

LineSolution _solved(LineShape shape, List<MemberLoad> loads) =>
    solveLineModel(shape.model.withLoads(loads));

void main() {
  final LineShape propped = buildShape(LineShapeKind.propped, spanM: _l);

  test('a uniform load: the closed form is offered and the engine agrees', () {
    final ShapeLoad load = ShapeLoad(kind: LoadKind.uniform, kN: _w);
    final LineSolution s = _solved(propped, <MemberLoad>[
      const UniformLoad(member: 0, fromM: 0, toM: _l, kNPerM: _w),
    ]);
    final ClosedFormCheck? check = closedFormCheck(propped, load, s);
    expect(check, isNotNull,
        reason: 'the shape the screen offers has a closed form now');
    expect(check!.agrees, isTrue, reason: check.rows
        .map((CheckRow r) =>
            '${r.label}: ref ${r.reference} engine ${r.engine}')
        .join('\n'));

    // The reference's own numbers, not the formulas again.
    final Map<String, CheckRow> byLabel = <String, CheckRow>{
      for (final CheckRow r in check.rows) r.label: r,
    };
    expect(byLabel['Reaction at the prop']!.reference, closeTo(22.5, 1e-9));
    expect(byLabel['M at the fixed end']!.reference, closeTo(-45.0, 1e-9));
    expect(byLabel['Reaction at the fixed end']!.reference, closeTo(37.5, 1e-9));
  });

  test('the shear rows are the two ends of the diagram', () {
    final ShapeLoad load = ShapeLoad(kind: LoadKind.uniform, kN: _w);
    final LineSolution s = _solved(propped, <MemberLoad>[
      const UniformLoad(member: 0, fromM: 0, toM: _l, kNPerM: _w),
    ]);
    final ClosedFormCheck check = closedFormCheck(propped, load, s)!;
    final Map<String, CheckRow> byLabel = <String, CheckRow>{
      for (final CheckRow r in check.rows) r.label: r,
    };
    expect(byLabel['Shear at the fixed end']!.reference, closeTo(37.5, 1e-9));
    expect(byLabel['Shear at the prop']!.reference, closeTo(-22.5, 1e-9));
    // And the engine's own diagram agrees at both ends.
    expect(s.shear[0].maxValue, closeTo(37.5, 1e-6));
    expect(s.shear[0].minValue, closeTo(-22.5, 1e-6));
  });

  test('a point load: two shear rows, one on each side of the step', () {
    final ShapeLoad load = ShapeLoad(kind: LoadKind.point, kN: _p, atM: _a);
    final LineSolution s = _solved(propped, <MemberLoad>[
      const PointLoad(member: 0, atM: _a, kN: _p),
    ]);
    final ClosedFormCheck? check = closedFormCheck(propped, load, s);
    expect(check, isNotNull);
    final Map<String, CheckRow> byLabel = <String, CheckRow>{
      for (final CheckRow r in check!.rows) r.label: r,
    };
    // R_B = P a^2 (3L - a) / 2L^3 and M_A = -P a b (L + b) / 2L^2, both from the
    // reference (C18: 10.370370376088598 and -17.777777743468413).
    expect(byLabel['Reaction at the prop']!.reference,
        closeTo(10.37037037037037, 1e-9));
    expect(byLabel['M at the fixed end']!.reference,
        closeTo(-17.77777777777778, 1e-9));
    final CheckRow left = byLabel['Shear just left of the load']!;
    final CheckRow right = byLabel['Shear just right of the load']!;
    expect(left.reference - right.reference, closeTo(_p, 1e-9),
        reason: 'the step is the load itself, and a single row would hide it');
  });

  test('a partial uniform load, against the reference\'s exact row', () {
    final ShapeLoad load = ShapeLoad(
      kind: LoadKind.partial,
      kN: _w,
      atM: 2,
      lengthM: 2,
    );
    final LineSolution s = _solved(propped, <MemberLoad>[
      const UniformLoad(member: 0, fromM: 2, toM: 4, kNPerM: _w),
    ]);
    final ClosedFormCheck? check = closedFormCheck(propped, load, s);
    expect(check, isNotNull);
    final Map<String, CheckRow> byLabel = <String, CheckRow>{
      for (final CheckRow r in check!.rows) r.label: r,
    };
    // C18: partial_R_B = 6.388888888888889, partial_M_A = -21.666666666666668
    expect(byLabel['Reaction at the prop']!.reference,
        closeTo(6.388888888888889, 1e-12));
    expect(byLabel['M at the fixed end']!.reference,
        closeTo(-21.666666666666668, 1e-12));
    expect(check.agrees, isTrue, reason: check.rows
        .map((CheckRow r) => '${r.label}: ${r.reference} vs ${r.engine}')
        .join('\n'));
  });

  test('an applied moment: the closed form and the engine, against C18', () {
    final ShapeLoad load = ShapeLoad(kind: LoadKind.moment, kN: 40, atM: _a);
    final LineSolution s = _solved(propped, <MemberLoad>[
      const PointMoment(member: 0, atM: _a, kNm: 40),
    ]);
    final ClosedFormCheck? check = closedFormCheck(propped, load, s);
    expect(check, isNotNull);
    final Map<String, CheckRow> byLabel = <String, CheckRow>{
      for (final CheckRow r in check!.rows) r.label: r,
    };
    // C18 exact: moment_R_B = -8.88888888888889, moment_M_A = -13.333333333333334
    // The couple is counter-clockwise positive, the convention PointMoment
    // declares and the engine applies. C18's moment rows are the same case at
    // -M0, so the reference's magnitude is what this compares, with the sign
    // named rather than copied.
    expect(byLabel['Reaction at the prop']!.reference,
        closeTo(8.88888888888889, 1e-12));
    expect(byLabel['M at the fixed end']!.reference,
        closeTo(13.333333333333334, 1e-12));
    expect(check.agrees, isTrue, reason: check.rows
        .map((CheckRow r) => '${r.label}: ${r.reference} vs ${r.engine}')
        .join('\n'));
  });

  test('a triangular load: 11wL/40 and -7wL²/120, against C18', () {
    final ShapeLoad load = ShapeLoad(kind: LoadKind.triangular, kN: _w);
    final LineSolution s = _solved(propped, <MemberLoad>[
      // Peak at the prop, zero at the fixed end: the orientation the reference's
      // tri case uses, and the one memberLoadFor builds.
      const TriangularLoad(
        member: 0,
        fromM: 0,
        toM: _l,
        kNPerMStart: 0,
        kNPerMEnd: _w,
      ),
    ]);
    final ClosedFormCheck? check = closedFormCheck(propped, load, s);
    expect(check, isNotNull,
        reason: 'the engine could apply this load and the screen could not ask '
            'for it: LoadKind had no triangular');
    final Map<String, CheckRow> byLabel = <String, CheckRow>{
      for (final CheckRow r in check!.rows) r.label: r,
    };
    expect(byLabel['Reaction at the prop']!.reference, closeTo(16.5, 1e-12));
    expect(byLabel['M at the fixed end']!.reference, closeTo(-21.0, 1e-12));
    // And now the engine agrees: two defects stood between them. The triangle's
    // peak is at the prop, not the fixed end, and the solver integrated a
    // quartic with a two-point Gauss rule that is exact only to a cubic.
    expect(check.agrees, isTrue, reason: check.rows
        .map((CheckRow r) => '${r.label}: ${r.reference} vs ${r.engine}')
        .join('\n'));
  });

  test('the propped shape still refuses a load it has no formula for', () {
    // The overhang has no closed form here, so it still says so: a null is
    // said out loud rather than filled with the number from a case that is not
    // this one.
    final LineShape overhang = buildShape(LineShapeKind.overhang, spanM: _l);
    final ShapeLoad load = ShapeLoad(kind: LoadKind.uniform, kN: _w);
    final LineSolution s = _solved(overhang, <MemberLoad>[
      UniformLoad(member: 0, fromM: 0, toM: overhang.model.memberLength(0),
          kNPerM: _w),
    ]);
    expect(closedFormCheck(overhang, load, s), isNull,
        reason: 'the overhang has no formula yet, and a case that is not this '
            'one is worse than no case');
  });
}
