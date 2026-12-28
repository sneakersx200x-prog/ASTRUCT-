// The footing plan's marks, in paper millimetres, before anything draws them.
//
// The plan is drawn twice: as a picture for the report, and as the page's own
// elements where it prints larger. A second drawing of the same footing is two
// drawings that drift the first time one of them changes a number, so the marks
// are built once here and both backends read them.
//
// Everything is in millimetres of paper. The picture multiplies by its own
// pixels-per-millimetre; the page takes them as points through its own factor.
// Neither one computes a position of its own.
import 'dart:math' as math;

/// What a mark is made of. The colour and the pen belong to the meaning, not to
/// the mark: the mesh is green because it is steel, the band is grey because it
/// is a rule about spacing, the outline is black because it is concrete.
enum PlanInk { outline, mesh, band, hatch }

/// Where a label sits relative to the point it is given.
enum PlanLabelAlign { bottomCentre, topCentre, centreLeft }

/// One mark on the plan.
sealed class PlanMark {
  const PlanMark(this.ink);
  final PlanInk ink;
}

class PlanLine extends PlanMark {
  const PlanLine(
    this.x1,
    this.y1,
    this.x2,
    this.y2, {
    required PlanInk ink,
  }) : super(ink);
  final double x1, y1, x2, y2;
}

class PlanRect extends PlanMark {
  const PlanRect(
    this.x,
    this.y,
    this.w,
    this.h, {
    required PlanInk ink,
  }) : super(ink);
  final double x, y, w, h;
}

/// One number on the plan, and where it goes.
class PlanLabel {
  const PlanLabel(
    this.text, {
    required this.x,
    required this.y,
    required this.sizeMm,
    required this.align,
    required this.maxWidthMm,
    this.clearBehind = false,
  });
  final String text;
  final double x, y, sizeMm, maxWidthMm;
  final PlanLabelAlign align;

  /// True when the label must clear what is under it: a number with a green
  /// mesh line through it reads as two numbers.
  final bool clearBehind;
}

/// The pen weight of each ink, in paper millimetres. One table, so a picture and
/// a page cannot print the same line at two weights.
double planWeightMm(PlanInk ink) => switch (ink) {
      PlanInk.outline => 0.5,
      PlanInk.mesh => 0.30,
      PlanInk.band => 0.35,
      PlanInk.hatch => 0.20,
    };

/// The plan, laid out on a page of [paperW] x [paperH] millimetres.
class FootingPlanGeometry {
  FootingPlanGeometry._(this.marks, this.labels, this.scale);

  final List<PlanMark> marks;
  final List<PlanLabel> labels;

  /// Paper millimetres per real millimetre: the drawing's own scale.
  final double scale;

  /// The pad's box on the paper, for a caller that has to place something
  /// beside it.
  PlanRect get pad => marks.whereType<PlanRect>().first;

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
  }) {
    final List<PlanMark> marks = <PlanMark>[];
    final List<PlanLabel> labels = <PlanLabel>[];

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
    marks.add(PlanRect(ox, oy, w, h, ink: PlanInk.outline));
    for (final (double x1, double y1, double x2, double y2) in meshB) {
      marks.add(PlanLine(ox + x1 * scale, oy + y1 * scale, ox + x2 * scale,
          oy + y2 * scale,
          ink: PlanInk.mesh));
    }
    for (final (double x1, double y1, double x2, double y2) in meshL) {
      marks.add(PlanLine(ox + x1 * scale, oy + y1 * scale, ox + x2 * scale,
          oy + y2 * scale,
          ink: PlanInk.mesh));
    }

    // The band the short-direction steel is densified in.
    if (bandWidthMm > 0 && bandWidthMm < sizeLM) {
      final double y0 = oy + (sizeLM - bandWidthMm) / 2 * scale;
      final double y1 = oy + (sizeLM + bandWidthMm) / 2 * scale;
      marks.add(PlanLine(ox, y0, ox + w, y0, ink: PlanInk.band));
      marks.add(PlanLine(ox, y1, ox + w, y1, ink: PlanInk.band));
    }

    // The column on the pad, hatched so it reads as a column and not a hole.
    final double cw = columnBMm * scale;
    final double ch = columnHMm * scale;
    final double cx = ox + (w - cw) / 2;
    final double cy = oy + (h - ch) / 2;
    marks.add(PlanRect(cx, cy, cw, ch, ink: PlanInk.outline));
    // The hatch is clipped to the column here, in the geometry, and not by a
    // clip in a renderer: a hatch line that runs out of its own rectangle is a
    // line the reader takes for a bar, and a page backend has no clip to give.
    for (double x = -ch; x < cw + ch; x += 3.0) {
      final (double ax, double ay, double bx, double by) =
          _clipToRect(x, 0, x - ch, ch, cw, ch);
      if (ax == bx && ay == by) continue;
      marks.add(PlanLine(cx + ax, cy + ay, cx + bx, cy + by,
          ink: PlanInk.hatch));
    }

    // The column's own size, on its top edge: the line, a tick at each end and
    // the number above it.
    marks.add(PlanLine(cx, cy, cx + cw, cy, ink: PlanInk.outline));
    for (final double x in <double>[cx, cx + cw]) {
      marks.add(PlanLine(x, cy - 1.2, x, cy + 1.2, ink: PlanInk.outline));
    }
    labels.add(PlanLabel(
      labelColumn,
      x: cx + cw / 2,
      y: cy - 1.4,
      sizeMm: 3.0,
      align: PlanLabelAlign.bottomCentre,
      maxWidthMm: cw + 20,
      clearBehind: true,
    ));

    // The pad's two sides.
    _dimH(marks, labels, ox, ox + w, oy + h, labelB);
    _dimV(marks, labels, oy, oy + h, ox + w, labelL);

    return FootingPlanGeometry._(marks, labels, scale);
  }

  /// A horizontal dimension under the drawing: the extension lines, the
  /// dimension line, an arrow at each end and the number under it.
  static void _dimH(
    List<PlanMark> marks,
    List<PlanLabel> labels,
    double x1,
    double x2,
    double atY,
    String text,
  ) {
    const double gap = 1.2;
    const double ext = 2.0;
    const double arrow = 1.6;
    const double half = 0.45;
    final double y = atY + gap;
    for (final double x in <double>[x1, x2]) {
      marks.add(PlanLine(x, atY + 0.4, x, y + ext, ink: PlanInk.outline));
    }
    marks.add(PlanLine(x1, y, x2, y, ink: PlanInk.outline));
    for (final double x in <double>[x1, x2]) {
      final double dir = x == x1 ? 1 : -1;
      // An arrow as two lines: a page backend has no filled path here, and a
      // filled head drawn as a stroke is a triangle with a hole.
      marks.add(PlanLine(x, y, x + dir * arrow, y - half, ink: PlanInk.outline));
      marks.add(PlanLine(x, y, x + dir * arrow, y + half, ink: PlanInk.outline));
    }
    labels.add(PlanLabel(
      text,
      x: (x1 + x2) / 2,
      y: y + 0.8,
      sizeMm: 2.6,
      align: PlanLabelAlign.topCentre,
      maxWidthMm: x2 - x1,
    ));
  }

  /// A vertical dimension beside the drawing.
  static void _dimV(
    List<PlanMark> marks,
    List<PlanLabel> labels,
    double y1,
    double y2,
    double atX,
    String text,
  ) {
    const double gap = 1.2;
    const double ext = 2.0;
    const double arrow = 1.6;
    const double half = 0.45;
    final double x = atX + gap;
    for (final double y in <double>[y1, y2]) {
      marks.add(PlanLine(atX + 0.4, y, x + ext, y, ink: PlanInk.outline));
    }
    marks.add(PlanLine(x, y1, x, y2, ink: PlanInk.outline));
    for (final double y in <double>[y1, y2]) {
      final double dir = y == y1 ? 1 : -1;
      marks.add(PlanLine(x, y, x - half, y + dir * arrow, ink: PlanInk.outline));
      marks.add(PlanLine(x, y, x + half, y + dir * arrow, ink: PlanInk.outline));
    }
    labels.add(PlanLabel(
      text,
      x: x + 0.8,
      y: (y1 + y2) / 2,
      sizeMm: 2.6,
      align: PlanLabelAlign.centreLeft,
      maxWidthMm: 30,
    ));
  }

  /// The part of the segment (ax, ay) -> (bx, by) that lies inside the
  /// rectangle (0, 0, w, h). Liang-Barsky, in four lines of arithmetic, because
  /// the alternative is a clip a page cannot do.
  static (double, double, double, double) _clipToRect(
    double ax,
    double ay,
    double bx,
    double by,
    double w,
    double h,
  ) {
    double t0 = 0, t1 = 1;
    final double dx = bx - ax;
    final double dy = by - ay;
    for (final (double p, double q) in <(double, double)>[
      (-dx, ax),
      (dx, w - ax),
      (-dy, ay),
      (dy, h - ay),
    ]) {
      if (p == 0) {
        if (q < 0) return (0, 0, 0, 0);
      } else {
        final double r = q / p;
        if (p < 0) {
          if (r > t1) return (0, 0, 0, 0);
          if (r > t0) t0 = r;
        } else {
          if (r < t0) return (0, 0, 0, 0);
          if (r < t1) t1 = r;
        }
      }
    }
    return (ax + t0 * dx, ay + t0 * dy, ax + t1 * dx, ay + t1 * dy);
  }
}
