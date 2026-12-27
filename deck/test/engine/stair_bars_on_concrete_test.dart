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
import 'package:astruct/engine/input/project/project.dart';

StairDetail _detail([StairInput? base]) {
  const space = StairSpaceInput(
    openingLengthMm: 4900,
    openingWidthMm: 2300,
    stairWidthMm: 1100,
  );
  final project = Project(name: 'ASTRUCT - SAMPLE STAIR');
  final solved = StairSpaceSolver.solve(space, project: project);
  return StairDetailer.detail(
    spaceInput: space,
    base: base ?? const StairInput(fy: 400, fcu: 25, coverMm: 20),
    space: solved,
  );
}

void main() {
  final detail = _detail();
  final view = StairDrawing.sideView(detail);
  final bars = view.segs.where((s) => s.layer == SheetLayer.rebar).toList();
  final concrete =
      view.segs.where((s) => s.layer != SheetLayer.rebar).toList();

  final tread = detail.space.treadMm, riser = detail.space.riserMm;
  final waist = detail.waistMm;
  final landing = detail.landingMm;
  final tanT = riser / tread;
  final theta = math.atan2(riser, tread);
  final drop = waist / math.cos(theta);
  // The concrete the side view draws: the run it drew, not the run one flight
  // of a dog-leg has. A test that read the flight's run would measure a stair
  // the view did not draw.
  final maxX = concrete.fold<double>(0, (m, s) => math.max(m, math.max(s.a.x, s.b.x)));
  final runEnd = maxX - landing;
  double soffitAt(double x) =>
      tanT * x.clamp(0.0, runEnd) - riser - drop;
  double topAt(double x) => x <= 0 ? 0 : tanT * math.min(x, runEnd);

  test('every point of every bar is inside the concrete', () {
    for (final s in bars) {
      for (final p in [s.a, s.b]) {
        expect(p.y, greaterThanOrEqualTo(soffitAt(p.x) - 0.5),
            reason: '${s.mark} is below the soffit at (${p.x}, ${p.y})');
        expect(p.y, lessThanOrEqualTo(topAt(p.x) + 0.5),
            reason: '${s.mark} is above the concrete at (${p.x}, ${p.y})');
        expect(p.x, greaterThanOrEqualTo(-landing - 0.5));
        expect(p.x, lessThanOrEqualTo(maxX + 0.5));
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
