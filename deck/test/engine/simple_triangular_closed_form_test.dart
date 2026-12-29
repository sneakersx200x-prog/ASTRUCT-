// The simple beam with a triangular load: the commonest case on a slab edge,
// and the one the screen accepted while the closed form answered null.
//
// The formulas are the standard ones, and the numbers below are computed by
// hand, not read back from the engine: for w = 10 kN/m on L = 6 m the total is
// 30 kN, the reactions are 5 and 10 kN, and the largest moment is
// wL^2/(9 sqrt 3) = 360/15.588457 = 23.094 kNm at x = L/sqrt 3 = 3.464 m from
// the zero end. Both orientations are held, because a triangle with its peak at
// the other end is a different load and a formula that ignores which end is
// which would pass one and quietly be wrong on the other.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/analysis/closed_form.dart';
import 'package:astruct/engine/design/analysis/line_shapes.dart';
import 'package:astruct/engine/design/analysis/line_solver.dart';

const double _l = 6;
const double _w = 10;

LineSolution _solved(LineShape shape, List<MemberLoad> loads) =>
    solveLineModel(shape.model.withLoads(loads));

/// The engine's model of the same triangle the shape declares.
List<MemberLoad> _triangular({required bool peakAtStart}) => <MemberLoad>[
      TriangularLoad(
        member: 0,
        fromM: 0,
        toM: _l,
        kNPerMStart: peakAtStart ? _w : 0,
        kNPerMEnd: peakAtStart ? 0 : _w,
      ),
    ];

void main() {
  final LineShape simple = buildShape(LineShapeKind.simple, spanM: _l);

  for (final bool peakAtStart in <bool>[false, true]) {
    final String at = peakAtStart ? 'A' : 'B';
    test('a triangular load peaking at $at: offered, and the engine agrees',
        () {
      final ShapeLoad load =
          ShapeLoad(kind: LoadKind.triangular, kN: _w, peakAtStart: peakAtStart);
      final LineSolution s = _solved(simple, _triangular(peakAtStart: peakAtStart));
      final ClosedFormCheck? check = closedFormCheck(simple, load, s);
      expect(check, isNotNull,
          reason: 'the screen accepts this load, so the check has to answer');
      expect(
        check!.agrees,
        isTrue,
        reason: check.rows
            .map((CheckRow r) =>
                '${r.label}: ref ${r.reference} engine ${r.engine}')
            .join('\n'),
      );

      final Map<String, CheckRow> byLabel = <String, CheckRow>{
        for (final CheckRow r in check.rows) r.label: r,
      };
      // The numbers worked out above, by hand.
      expect(
        byLabel['M at the largest']!.reference,
        closeTo(_w * _l * _l / (9 * math.sqrt(3)), 1e-9),
      );
      expect(byLabel['M at the largest']!.reference, closeTo(23.0940, 1e-4));
      expect(
        byLabel['Reaction A']!.reference,
        closeTo(peakAtStart ? _w * _l / 3 : _w * _l / 6, 1e-9),
      );
      expect(
        byLabel['Reaction B']!.reference,
        closeTo(peakAtStart ? _w * _l / 6 : _w * _l / 3, 1e-9),
      );
      // And statics: the two reactions carry the whole load, wL/2 = 30.
      expect(
        byLabel['Reaction A']!.reference + byLabel['Reaction B']!.reference,
        closeTo(_w * _l / 2, 1e-9),
      );
    });
  }

  test('the two orientations are different loads, and the check says so', () {
    final ShapeLoad atB = const ShapeLoad(kind: LoadKind.triangular, kN: _w);
    final ShapeLoad atA =
        const ShapeLoad(kind: LoadKind.triangular, kN: _w, peakAtStart: true);
    final ClosedFormCheck b = closedFormCheck(
        simple, atB, _solved(simple, _triangular(peakAtStart: false)))!;
    final ClosedFormCheck a = closedFormCheck(
        simple, atA, _solved(simple, _triangular(peakAtStart: true)))!;
    expect(a.caseKey, isNot(b.caseKey));
    final double ra = a.rows.firstWhere((CheckRow r) => r.label == 'Reaction A').reference;
    final double rb = b.rows.firstWhere((CheckRow r) => r.label == 'Reaction A').reference;
    expect(ra, greaterThan(rb),
        reason: 'with the peak at A the near reaction carries two thirds');
  });
}
