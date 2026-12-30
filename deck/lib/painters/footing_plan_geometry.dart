// The footing plan's marks, in paper millimetres, before anything draws them.
//
// The marks themselves are the deck's own ([SheetMark]): the plan is one of the
// drawings that are authored twice, so it builds its list once and both the
// picture and the page read it.
import 'dart:math' as math;

import 'sheet_marks.dart';

export 'sheet_marks.dart';

/// The plan, laid out on a page of [paperW] x [paperH] millimetres.
class FootingPlanGeometry {
  FootingPlanGeometry._(this.marks, this.labels, this.scale);

  final List<SheetMark> marks;
  final List<SheetLabel> labels;

  /// Paper millimetres per real millimetre: the drawing's own scale.
  final double scale;

  /// The pad's box on the paper, for a caller that has to place something
  /// beside it.
  SheetRect get pad => marks.whereType<SheetRect>().first;

  static const double padMm = 3;
  static const double underMm = 8;
  static const double sideMm = 12;

  static FootingPlanGeometry build({
    required double paperW,
    required double paperH,
    required double sizeBM,
    required double sizeLM,
    required double columnBMm,
    required double columnHMm,
    required int barsB,
    required int barsL,
    required double coverMm,
    required double barDiaMm,
    required double bandWidthMm,
    required String labelB,
    required String labelL,
    required String labelColumn,
    required List<(double, double, double, double)> meshB,
    required List<(double, double, double, double)> meshL,
    String callLabel = '',
  }) {
    final List<SheetMark> marks = <SheetMark>[];
    final List<SheetLabel> labels = <SheetLabel>[];

    final double boxW = paperW - 2 * padMm - sideMm;
    final double boxH = paperH - 2 * padMm - underMm;
    if (boxW <= 0 || boxH <= 0 || sizeBM <= 0 || sizeLM <= 0) {
      return FootingPlanGeometry._(marks, labels, 0);
    }
    final double scale = math.min(boxW / sizeBM, boxH / sizeLM);
    final double w = sizeBM * scale;
    final double h = sizeLM * scale;
    final double ox = padMm + (boxW - w) / 2;
    final double oy = padMm;

    // The pad, then the mesh over it.
    marks.add(SheetRect(ox, oy, w, h, ink: SheetInk.outline));
    for (final (double x1, double y1, double x2, double y2) in meshB) {
      marks.add(SheetLine(ox + x1 * scale, oy + y1 * scale, ox + x2 * scale,
          oy + y2 * scale,
          ink: SheetInk.mesh));
    }
    for (final (double x1, double y1, double x2, double y2) in meshL) {
      marks.add(SheetLine(ox + x1 * scale, oy + y1 * scale, ox + x2 * scale,
          oy + y2 * scale,
          ink: SheetInk.mesh));
    }

    // The band the short-direction steel is densified in.
    if (bandWidthMm > 0 && bandWidthMm < sizeLM) {
      final double y0 = oy + (sizeLM - bandWidthMm) / 2 * scale;
      final double y1 = oy + (sizeLM + bandWidthMm) / 2 * scale;
      marks.add(SheetLine(ox, y0, ox + w, y0, ink: SheetInk.band));
      marks.add(SheetLine(ox, y1, ox + w, y1, ink: SheetInk.band));
    }

    // The column on the pad, hatched so it reads as a column and not a hole.
    final double cw = columnBMm * scale;
    final double ch = columnHMm * scale;
    final double cx = ox + (w - cw) / 2;
    final double cy = oy + (h - ch) / 2;
    marks.add(SheetRect(cx, cy, cw, ch, ink: SheetInk.outline));
    // The hatch is clipped to the column here, in the geometry, and not by a
    // clip in a renderer: a hatch line that runs out of its own rectangle is a
    // line the reader takes for a bar, and a page backend has no clip to give.
    marks.addAll(hatchRect(cx, cy, cw, ch));

    // The column's own size, on its top edge: the line, a tick at each end and
    // the number above it.
    marks.add(SheetLine(cx, cy, cx + cw, cy, ink: SheetInk.outline));
    for (final double x in <double>[cx, cx + cw]) {
      marks.add(SheetLine(x, cy - 1.2, x, cy + 1.2, ink: SheetInk.outline));
    }
    labels.add(SheetLabel(
      labelColumn,
      x: cx + cw / 2,
      y: cy - 1.4,
      sizeMm: 3.0,
      align: SheetLabelAlign.bottomCentre,
      maxWidthMm: cw + 20,
      clearBehind: true,
    ));

    // The pad's two sides.
    addDimH(marks, labels, ox, ox + w, oy + h, labelB,
        paperW: paperW, paperH: paperH);
    addDimV(marks, labels, oy, oy + h, ox + w, labelL, paperW: paperW);

    // The call: the cover, the bar and its spacing, the depth. The two
    // dimensions are the pad's size; this line is what the steel in it is.
    // A plan that draws the mesh and prints no call is a picture of a footing,
    // not a drawing a fixer can set out from - he knows there is a grid and
    // not what is in it.
    if (callLabel.trim().isNotEmpty) {
      labels.add(SheetLabel(
        callLabel,
        x: paperW / 2,
        y: paperH - 1.2,
        sizeMm: 2.6,
        align: SheetLabelAlign.bottomCentre,
        maxWidthMm: paperW - 4,
        clearBehind: true,
      ));
    }

    return FootingPlanGeometry._(marks, labels, scale);
  }
}
