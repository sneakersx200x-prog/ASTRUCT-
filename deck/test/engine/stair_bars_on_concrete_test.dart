// The bars on the sheet, checked as geometry rather than by eye.
//
// He circled three defects on one sheet: two bars drawn through each other at
// the top of the stair, a piece of steel hanging in the air, and a bar that
// stopped short of the landing's end. None of them is a matter of taste, and
// all three are readable from the geometry the view already carries - so they
// are tests here, not a note in a review.
//
// Three rules:
//   1. every point of every bar is inside the concrete;
//   2. no two bars cross (two bars in one plane that cross were drawn through
//      each other, not detailed);
//   3. a bar's shape in the schedule and its lines on the sheet agree: a
//      straight bar is one line, a cranked bar has a bend.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/stair/stair_detailing.dart';
import 'package:astruct/engine/design/stair/stair_drawings.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';
import 'package:astruct/engine/design/stair/stair_space.dart';
import 'stair_project_test_support.dart';

StairDetail _detail([StairInput? base]) {
  const space = StairSpaceInput(
    openingLengthMm: 4900,
    openingWidthMm: 2300,
    stairWidthMm: 1100,
  );
  // The sample is a 3.00 m storey. Without it the solver refuses and the detail
  // comes back zeroed, which is how a geometry test ends up checking bars at
  // (0, 0) and calling it a pass.
  final solved = StairSpaceSolver.solve(
    space,
    project: stairProjectAtStoreyHeightMm(3000),
  );
  return StairDetailer.detail(
    spaceInput: space,
    base: base ?? const StairInput(fy: 400, fcu: 25, coverMm: 20),
    space: solved,
  );
}

void main() {
  final detail = _detail();
  test('the detail is a solved stair, not a refusal', () {
    expect(detail.refused, isFalse, reason: detail.refusal ?? '');
    expect(detail.space.flights, greaterThan(0));
  });
  final view = StairDrawing.sideView(detail);
  final bars = view.segs.where((s) => s.layer == SheetLayer.rebar).toList();
  final concrete =
      view.segs.where((s) => s.layer != SheetLayer.rebar).toList();

  // The concrete the view DRAWS, not a formula for one flight. A dog-leg's
  // soffit steps down at each landing, so `tan(theta) * x - drop` is the soffit
  // of a stair the view did not draw: it returns NaN past the first flight and
  // a comparison against NaN is always false, which means the check passes
  // without checking. The bounds come from the drawn lines, and a point that
  // falls outside them is a failure, not a number.
  final soffitSegs = concrete.where((s) => s.strong).toList();

  /// The lowest concrete at [x], interpolated along the drawn soffit, or null
  /// when [x] is outside the drawing.
  double? soffitAt(double x) {
    double? best;
    for (final s in soffitSegs) {
      final lo = math.min(s.a.x, s.b.x), hi = math.max(s.a.x, s.b.x);
      if (x < lo - 0.5 || x > hi + 0.5) continue;
      final t = hi - lo < 1e-9 ? 0.0 : (x - lo) / (hi - lo);
      final y = s.a.y + (s.b.y - s.a.y) * t;
      if (!y.isFinite) continue;
      if (best == null || y < best) best = y;
    }
    return best;
  }

  /// The highest concrete at [x]: the top of the drawn outline.
  double? topAt(double x) {
    double? best;
    for (final s in concrete) {
      final lo = math.min(s.a.x, s.b.x), hi = math.max(s.a.x, s.b.x);
      if (x < lo - 0.5 || x > hi + 0.5) continue;
      final t = hi - lo < 1e-9 ? 0.0 : (x - lo) / (hi - lo);
      final y = s.a.y + (s.b.y - s.a.y) * t;
      if (!y.isFinite) continue;
      if (best == null || y > best) best = y;
    }
    return best;
  }

  final maxX =
      concrete.fold<double>(0, (m, s) => math.max(m, math.max(s.a.x, s.b.x)));

  test('the concrete the bars are checked against is a real outline', () {
    expect(soffitSegs, isNotEmpty, reason: 'the view draws no soffit');
    // If any of these is not a number, every check below it is vacuous.
    for (final x in [0.0, maxX / 2, maxX]) {
      final so = soffitAt(x), to = topAt(x);
      expect(so, isNotNull, reason: 'no soffit at x=$x');
      expect(so!.isFinite, isTrue, reason: 'the soffit at x=$x is not a number');
      expect(to, isNotNull, reason: 'no top at x=$x');
      expect(to!.isFinite, isTrue, reason: 'the top at x=$x is not a number');
      expect(to, greaterThan(so),
          reason: 'the concrete at x=$x is inside out: top $to, soffit $so');
    }
  });

  test('every point of every bar is inside the concrete', () {
    for (final s in bars) {
      for (final p in [s.a, s.b]) {
        expect(p.x.isFinite && p.y.isFinite, isTrue,
            reason: '${s.mark} has a point that is not a number: '
                '(${p.x}, ${p.y})');
        final so = soffitAt(p.x);
        final to = topAt(p.x);
        expect(so, isNotNull,
            reason: '${s.mark} at (${p.x}, ${p.y}) is outside the concrete '
                'the view draws');
        expect(to, isNotNull,
            reason: '${s.mark} at (${p.x}, ${p.y}) is outside the concrete '
                'the view draws');
        expect(p.y, greaterThanOrEqualTo(so! - 0.5),
            reason: '${s.mark} is below the soffit at (${p.x}, ${p.y}): '
                'soffit $so');
        expect(p.y, lessThanOrEqualTo(to! + 0.5),
            reason: '${s.mark} is above the concrete at (${p.x}, ${p.y}): '
                'top $to');
      }
    }
  });

  test('no two bars cross', () {
    double cr(SheetPoint o, SheetPoint p, SheetPoint q) =>
        (p.x - o.x) * (q.y - o.y) - (p.y - o.y) * (q.x - o.x);
    for (var i = 0; i < bars.length; i++) {
      for (var j = i + 1; j < bars.length; j++) {
        final a = bars[i], b = bars[j];
        var shared = false;
        for (final p in [a.a, a.b]) {
          for (final q in [b.a, b.b]) {
            if ((p - q).length < 1.0) shared = true;
          }
        }
        if (shared) continue;
        final d1 = cr(b.a, b.b, a.a), d2 = cr(b.a, b.b, a.b);
        final d3 = cr(a.a, a.b, b.a), d4 = cr(a.a, a.b, b.b);
        expect((d1 > 0) != (d2 > 0) && (d3 > 0) != (d4 > 0), isFalse,
            reason: '${a.mark} crosses ${b.mark}');
      }
    }
  });

  test('a straight bar is one line and a cranked bar has a bend', () {
    for (final m in detail.marks) {
      final lines = bars.where((s) => s.mark == m.mark).length;
      if (lines == 0) continue;
      if (m.shape.contains('crank')) {
        expect(lines, greaterThan(1),
            reason: '${m.mark} is ${m.shape} but drawn as one line');
      } else {
        expect(lines, 1,
            reason: '${m.mark} is ${m.shape} but drawn as $lines lines');
      }
    }
  });
}
