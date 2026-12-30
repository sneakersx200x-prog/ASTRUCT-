// The column's section, as marks in paper millimetres.
//
// The concrete, the tie at the cover, one dot per bar the design placed, and
// the two dimensions a man sets the formwork by. Built once, drawn by the
// picture and by the page, so the two cannot disagree about where a bar sits.
import 'dart:math' as math;

import 'column_section_painter.dart';
import 'sheet_marks.dart';

export 'sheet_marks.dart';

/// The section, laid out on a page of [paperW] x [paperH] millimetres.
class ColumnSectionGeometry {
  ColumnSectionGeometry._(this.marks, this.labels, this.scale);

  final List<SheetMark> marks;
  final List<SheetLabel> labels;

  /// Paper millimetres per real millimetre: the drawing's own scale.
  final double scale;

  static const double padMm = 3;

  /// The room the dimension beside the section needs.
  static const double sideMm = 12;
  static const double sideRoundMm = 10;

  /// The room the bar call under the section needs, when it is set inside the
  /// drawing. The sheets set it below the drawing instead, so the page gives
  /// this to nobody and the section keeps the height.
  static const double underMm = 8;

  static double sideFor(ColumnShape shape) =>
      shape == ColumnShape.circular ? sideRoundMm : sideMm;

  /// The paper width a section of this proportion takes when it is [paperH]
  /// tall: the section keeps its own proportions, so a 300 x 900 column is
  /// three times as tall as it is wide, and the box is never squashed to fill.
  static double widthMmFor({
    required double paperH,
    required double bMm,
    required double hMm,
    required ColumnShape shape,
  }) {
    final double side = sideFor(shape);
    if (bMm <= 0 || hMm <= 0) return 2 * padMm + side;
    final double sectionH = paperH - 2 * padMm - underMm;
    if (sectionH <= 0) return 2 * padMm + side;
    return sectionH * bMm / hMm + 2 * padMm + side;
  }

  static ColumnSectionGeometry build({
    required double paperW,
    required double paperH,
    required double bMm,
    required double hMm,
    required int barCount,
    required double coverMm,
    required double barDiaMm,
    required double tieDiaMm,
    ColumnShape shape = ColumnShape.rectangular,
  }) {
    final List<SheetMark> marks = <SheetMark>[];
    final List<SheetLabel> labels = <SheetLabel>[];
    final double side = sideFor(shape);
    final double boxW = paperW - 2 * padMm - side;
    final double boxH = paperH - 2 * padMm - underMm;
    if (bMm <= 0 || hMm <= 0 || barCount <= 0 || boxW <= 0 || boxH <= 0) {
      return ColumnSectionGeometry._(marks, labels, 0);
    }
    final double scale = math.min(boxW / bMm, boxH / hMm);
    final double w = bMm * scale;
    final double h = hMm * scale;
    final double ox = padMm + (boxW - w) / 2;
    final double oy = padMm;

    // The concrete, and the tie at the cover. The tie is a link, and the
    // page's palette says a link is blue; the mark only says it is a line
    // inside the drawing.
    final double c = (coverMm + tieDiaMm) * scale;
    if (shape == ColumnShape.circular) {
      final double cx = ox + w / 2;
      final double cy = oy + h / 2;
      marks.add(SheetCircle(cx, cy, w / 2, ink: SheetInk.outline));
      marks.add(SheetCircle(cx, cy, math.max(w / 2 - c, 0),
          ink: SheetInk.thin));
    } else {
      marks.add(SheetRect(ox, oy, w, h, ink: SheetInk.outline));
      marks.add(SheetRect(ox + c, oy + c, w - 2 * c, h - 2 * c,
          ink: SheetInk.thin));
    }

    // The bars, at the places the tie puts them: the count is the design's.
    final double r = math.max(barDiaMm * scale / 2, 0.9);
    for (final (double x, double y) in ColumnSectionPainter.positionsFor(
      shape: shape,
      bMm: bMm,
      hMm: hMm,
      barCount: barCount,
      coverMm: coverMm,
      tieDiaMm: tieDiaMm,
      barDiaMm: barDiaMm,
    )) {
      marks.add(SheetCircle(ox + x * scale, oy + y * scale, r,
          ink: SheetInk.bar, filled: true));
    }

    // The cover, measured where it is: from the concrete face to the tie, at
    // the left of the section with its own leader lines. A sheet that prints
    // 450 and 25 without drawing the 25 leaves the bar-bender setting the
    // steel in by eye, and the page is what he builds from.
    final double coverX = math.max(1.5, ox - 5);
    // Leader lines from the face and from the tie out to the measure, then the
    // measure as two ticks on a line: the cover is a short distance, and a
    // pair of arrowheads at 1.6 mm each fill it and print as a black bar.
    marks.add(SheetLine(ox, oy, coverX, oy, ink: SheetInk.thin));
    marks.add(SheetLine(ox, oy + c, coverX, oy + c, ink: SheetInk.thin));
    marks.add(SheetLine(coverX, oy, coverX, oy + c, ink: SheetInk.thin));
    marks.add(SheetLine(coverX - 0.8, oy, coverX + 0.8, oy, ink: SheetInk.thin));
    marks.add(SheetLine(coverX - 0.8, oy + c, coverX + 0.8, oy + c,
        ink: SheetInk.thin));
    labels.add(SheetLabel(
      '${coverMm.round()}',
      x: coverX - 1.4,
      y: oy + c / 2,
      sizeMm: 2.2,
      align: SheetLabelAlign.centreRight,
      maxWidthMm: 8,
    ));

    if (shape == ColumnShape.circular) {
      // One diameter, under the circle: a line through the section crosses the
      // bars and reads as geometry that is not there.
      addDimH(marks, labels, ox, ox + w, oy + h, 'Ø${bMm.round()}',
          paperW: paperW, paperH: paperH);
    } else {
      addDimH(marks, labels, ox, ox + w, oy + h, '${bMm.round()}',
          paperW: paperW, paperH: paperH);
      addDimV(marks, labels, oy, oy + h, ox + w, '${hMm.round()}',
          paperW: paperW);
    }
    return ColumnSectionGeometry._(marks, labels, scale);
  }
}
