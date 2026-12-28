// The plan's marks, before anything draws them.
//
// The plan is drawn twice - a picture for the report, and the page's own
// elements - so the marks are built once. This holds that list: the pad is the
// pad's size at the drawing's scale, the mesh is the engine's two counts, the
// hatch stays inside the column, and every number lands on the paper.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/painters/footing_plan_geometry.dart';
import 'package:astruct/painters/footing_plan_painter.dart';
import 'package:astruct/theme/tokens.dart';

void main() {
  FootingPlanPainter plan({
    double sizeB = 2650,
    double sizeL = 2700,
    int barsB = 16,
    int barsL = 16,
    double band = 900,
  }) =>
      FootingPlanPainter(
        sizeBM: sizeB,
        sizeLM: sizeL,
        columnBMm: 400,
        columnHMm: 400,
        barsB: barsB,
        barsL: barsL,
        spacingBMm: 170,
        spacingLMm: 160,
        coverMm: 50,
        barDiaMm: 16,
        bandWidthMm: band,
        t: AppTokens.light,
      );

  test('the pad is the pad at the drawing\'s own scale', () {
    final FootingPlanGeometry g = plan().geometry(60, 56);
    final PlanRect pad = g.pad;
    expect(g.scale, greaterThan(0));
    expect(pad.w, closeTo(2650 * g.scale, 1e-6));
    expect(pad.h, closeTo(2700 * g.scale, 1e-6));
    // It sits inside the paper, with the dimension beside it given its room.
    expect(pad.x, greaterThanOrEqualTo(0));
    expect(pad.x + pad.w, lessThanOrEqualTo(60));
    expect(pad.y + pad.h, lessThanOrEqualTo(56));
  });

  test('the mesh is the engine\'s two counts, not a number of lines', () {
    final FootingPlanGeometry g = plan(barsB: 16, barsL: 21).geometry(60, 56);
    final List<PlanLine> mesh =
        g.marks.whereType<PlanLine>().where((l) => l.ink == PlanInk.mesh).toList();
    expect(mesh.length, 16 + 21);
    // A row is not a mat: the B bars all run one way and are spread the other.
    final List<PlanLine> alongB = mesh.take(16).toList();
    expect(alongB.map((l) => l.y1).toSet().length, 16);
    expect(alongB.map((l) => l.x1).toSet().length, 1);
  });

  test('the hatch stays inside the column, and the band is two lines', () {
    final FootingPlanGeometry g = plan().geometry(60, 56);
    final PlanRect column =
        g.marks.whereType<PlanRect>().last;
    final List<PlanLine> hatch =
        g.marks.whereType<PlanLine>().where((l) => l.ink == PlanInk.hatch).toList();
    expect(hatch, isNotEmpty);
    for (final PlanLine l in hatch) {
      for (final double x in <double>[l.x1, l.x2]) {
        expect(x, greaterThanOrEqualTo(column.x - 1e-6));
        expect(x, lessThanOrEqualTo(column.x + column.w + 1e-6));
      }
      for (final double y in <double>[l.y1, l.y2]) {
        expect(y, greaterThanOrEqualTo(column.y - 1e-6));
        expect(y, lessThanOrEqualTo(column.y + column.h + 1e-6));
      }
    }
    expect(
        g.marks.whereType<PlanLine>().where((l) => l.ink == PlanInk.band).length,
        2);
  });

  test('every number is on the paper, and there are three', () {
    final FootingPlanGeometry g = plan().geometry(60, 56);
    expect(g.labels.map((l) => l.text).toSet(),
        <String>{'2650', '2700', '400 × 400'});
    expect(g.labels, hasLength(3), reason: 'no number is printed twice');
    for (final PlanLabel l in g.labels) {
      expect(l.y, greaterThanOrEqualTo(0));
      expect(l.y, lessThanOrEqualTo(56));
      expect(l.sizeMm, greaterThan(2));
    }
  });
}
