// The beam's section, as marks in paper millimetres.
//
// The concrete, the stirrup at the cover, one dot per bar the design's steel
// needs, the two dimensions a man sets the formwork by, and the bar call under
// them. Built once, drawn by the picture and by the page.
import 'dart:math' as math;

import '../engine/design/beam/beam_design.dart';
import 'beam_section_painter.dart';
import 'sheet_marks.dart';

export 'sheet_marks.dart';

/// The section, laid out on a page of [paperW] x [paperH] millimetres.
class BeamSectionGeometry {
  BeamSectionGeometry._(this.marks, this.labels, this.scale);

  final List<SheetMark> marks;
  final List<SheetLabel> labels;
  final double scale;

  static const double padMm = 3;
  static const double sideMm = 12;

  static BeamSectionGeometry build({
    required double paperW,
    required double paperH,
    required BeamDesign design,
    required BeamDesignInputs inputs,
    required String barCall,
    bool withBarCall = true,
  }) {
    final List<SheetMark> marks = <SheetMark>[];
    final List<SheetLabel> labels = <SheetLabel>[];
    final double widthMm = inputs.widthMm;
    final double depthMm = design.depthMm;
    if (widthMm <= 0 || depthMm <= 0) {
      return BeamSectionGeometry._(marks, labels, 0);
    }
    final double underMm = withBarCall ? 15 : 5;
    final double boxW = paperW - 2 * padMm - sideMm;
    final double boxH = paperH - 2 * padMm - underMm;
    if (boxW <= 0 || boxH <= 0) {
      return BeamSectionGeometry._(marks, labels, 0);
    }
    final double scale = math.min(boxW / widthMm, boxH / depthMm);
    final double w = widthMm * scale;
    final double h = depthMm * scale;
    final double ox = padMm + (boxW - w) / 2;
    final double oy = padMm;

    // The concrete, and the stirrup at the cover.
    marks.add(SheetRect(ox, oy, w, h, ink: SheetInk.outline));
    final double c = inputs.coverMm * scale;
    marks.add(SheetRect(ox + c, oy + c, w - 2 * c, h - 2 * c,
        ink: SheetInk.thin));

    // The bars: one dot per bar the design's steel needs, spread across the
    // width inside the stirrup.
    void row(int count, double diaMm, double yMm) {
      final double r = math.max(diaMm * scale / 2, 0.9);
      final double left = ox + c + r + 0.6;
      final double right = ox + w - c - r - 0.6;
      final double y = oy + yMm * scale;
      for (var i = 0; i < count; i++) {
        final double x = count == 1
            ? (left + right) / 2
            : left + (right - left) * i / (count - 1);
        marks.add(SheetCircle(x, y, r, ink: SheetInk.bar, filled: true));
      }
    }

    final double bottomY =
        depthMm - inputs.coverMm - inputs.stirrupMm - inputs.bottomBarMm / 2;
    final double topY = inputs.coverMm + inputs.stirrupMm + inputs.topBarMm / 2;
    row(BeamSectionPainter.barCount(design.asPosMm2, inputs.bottomBarMm),
        inputs.bottomBarMm, bottomY);
    row(BeamSectionPainter.barCount(design.asNegMm2, inputs.topBarMm),
        inputs.topBarMm, topY);

    // The cover, measured where it is: from the face to the stirrup, at the
    // left of the section, with the two leader lines that say what the short
    // distance is between. A sheet that prints the bar call and the two
    // dimensions and not the cover leaves the steel set in by eye.
    final double coverX = math.max(1.5, ox - 5);
    marks.add(SheetLine(ox, oy, coverX, oy, ink: SheetInk.thin));
    marks.add(SheetLine(ox, oy + c, coverX, oy + c, ink: SheetInk.thin));
    marks.add(SheetLine(coverX, oy, coverX, oy + c, ink: SheetInk.thin));
    marks.add(SheetLine(coverX - 0.8, oy, coverX + 0.8, oy, ink: SheetInk.thin));
    marks.add(SheetLine(coverX - 0.8, oy + c, coverX + 0.8, oy + c,
        ink: SheetInk.thin));
    labels.add(SheetLabel(
      '${inputs.coverMm.round()}',
      x: coverX - 1.4,
      y: oy + c / 2,
      sizeMm: 2.2,
      align: SheetLabelAlign.centreRight,
      maxWidthMm: 8,
    ));

    addDimH(marks, labels, ox, ox + w, oy + h, '${widthMm.round()}',
        paperW: paperW, paperH: paperH);
    addDimV(marks, labels, oy, oy + h, ox + w, '${depthMm.round()}',
        paperW: paperW);

    if (withBarCall) {
      labels.add(SheetLabel(
        barCall,
        x: paperW / 2,
        y: oy + h + 8.5,
        sizeMm: 2.6,
        align: SheetLabelAlign.topCentre,
        maxWidthMm: paperW - 2 * padMm,
      ));
    }
    return BeamSectionGeometry._(marks, labels, scale);
  }
}
