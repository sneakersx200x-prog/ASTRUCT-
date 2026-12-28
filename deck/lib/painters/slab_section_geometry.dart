// The slab's section, as marks in paper millimetres.
//
// The concrete strip with its two breaks, the two layers of steel, the cover,
// the thickness and the length of strip the detail shows. Built once, drawn by
// the page through the one drawing backend - the section used to be a second
// renderer inside the report, and two renderers of one drawing drift the first
// time one of them changes a number.
import 'dart:math' as math;

import 'sheet_marks.dart';
import 'sheet_text_widths.dart';

export 'sheet_marks.dart';

/// The section, laid out on a page of [paperW] x [paperH] millimetres.
class SlabSectionGeometry {
  SlabSectionGeometry._(this.marks, this.labels, this.scale, this.soffitMm);

  final List<SheetMark> marks;
  final List<SheetLabel> labels;

  /// Paper millimetres per real millimetre: the drafting scale, 1:10 unless
  /// the caller says otherwise. A scale chosen to fill the box changes with
  /// every panel and cannot be measured against with a rule.
  final double scale;

  /// Where the soffit sits on the paper, for a caller that has to place the
  /// bar marks against the face they name.
  final double soffitMm;

  /// The room the marks and their leaders need on the left: the calls are set
  /// in a column outside the strip, never inside it. A section 18 mm deep has
  /// no room for four lines of text between its faces, and text laid over the
  /// bars is text a reader cannot use.
  static const double gutterLeftMm = 38;

  /// The room the thickness dimension and its number need on the right.
  static const double gutterRightMm = 24;
  static const double padTopMm = 5;

  /// The room the strip's dimension takes under the section.
  static const double underMm = 14;

  /// Where a leader starts on the left, past the end of the text.
  static const double leaderStartMm = 31;

  static SlabSectionGeometry build({
    required double paperW,
    required double paperH,
    required double thicknessMm,
    required double coverMm,
    required double barDiaMm,
    required double spacingPosMm,
    required double spacingNegMm,
    required bool hasTopSteel,
    required double shownMm,
    required double scaleDenominator,
    required String barCallBottom,
    required String barCallTop,
    required String barFaceBottom,
    required String barFaceTop,
  }) {
    final List<SheetMark> marks = <SheetMark>[];
    final List<SheetLabel> labels = <SheetLabel>[];
    final double den = scaleDenominator <= 0 ? 10 : scaleDenominator;
    final double t = thicknessMm <= 0 ? 1 : thicknessMm;
    final double h = t / den;
    final double w = shownMm / den;
    final double boxW = paperW - gutterLeftMm - gutterRightMm;
    final double boxH = paperH - padTopMm - underMm;
    if (w <= 0 || h <= 0 || boxW <= 0 || boxH <= 0) {
      return SlabSectionGeometry._(marks, labels, 1 / den, padTopMm);
    }
    final double x0 = gutterLeftMm;
    final double x1 = math.min(x0 + w, paperW - gutterRightMm);
    final double y0 = padTopMm; // the top surface
    final double soffit = y0 + h;

    // The concrete, open at both ends: a section through a continuous panel is
    // not a closed box. The break at each end says the panel carries on.
    marks.add(SheetLine(x0, y0, x1, y0, ink: SheetInk.outline));
    marks.add(SheetLine(x0, soffit, x1, soffit, ink: SheetInk.outline));
    for (final double x in <double>[x0, x1]) {
      final double dir = x == x0 ? -1 : 1;
      marks.add(SheetLine(x, y0, x + 4 * dir, y0 - 3, ink: SheetInk.outline));
      marks.add(SheetLine(x + 4 * dir, y0 - 3, x + 4 * dir, soffit + 3,
          ink: SheetInk.outline));
      marks.add(SheetLine(x + 4 * dir, soffit + 3, x, soffit,
          ink: SheetInk.outline));
    }

    // The steel, each layer at its own cover from the face it sits on: the
    // bottom layer at the soffit, the top layer over the support. A section
    // that draws the bottom steel at the top face is a section a fixer sets
    // the wrong way up.
    final double r = math.max(0.9, barDiaMm / 2 / den);
    final double yBottomBars = soffit - coverMm / den - r;
    final double yTopBars = y0 + coverMm / den + r;
    void layer(double y, double spacingMm) {
      final double step = math.max(4, spacingMm / den);
      for (double x = x0 + step / 2; x < x1; x += step) {
        marks.add(SheetCircle(x, y, r, ink: SheetInk.bar, filled: true));
      }
    }

    layer(yBottomBars, spacingPosMm);
    if (hasTopSteel) layer(yTopBars, spacingNegMm);

    // The strip's length, under the section, centred on its dimension line.
    final double dimY = soffit + 1.6;
    marks.add(SheetLine(x0, soffit + 0.4, x0, dimY + 2, ink: SheetInk.outline));
    marks.add(SheetLine(x1, soffit + 0.4, x1, dimY + 2, ink: SheetInk.outline));
    marks.add(SheetLine(x0, dimY, x1, dimY, ink: SheetInk.outline));
    marks.addAll(arrowHead(x0, dimY, 1, true));
    marks.addAll(arrowHead(x1, dimY, -1, true));
    labels.add(SheetLabel(
      '${shownMm.round()}',
      x: (x0 + x1) / 2,
      y: dimY + 2.4,
      sizeMm: 2.6,
      align: SheetLabelAlign.centre,
      maxWidthMm: 26,
    ));

    // The thickness, at the right break.
    addDimV(marks, labels, y0, soffit, x1, 't = ${t.round()}',
        paperW: paperW);

    // The bar marks: one line per layer, in a column outside the strip, each
    // on a leader that ends at the layer it names. Inside the strip there is
    // no room for them, and a mark laid over the bars is a mark a fixer reads
    // on the wrong layer.
    void mark(double y, String call, String face) {
      marks.add(SheetLine(leaderStartMm, y, x0 - 1.5, y, ink: SheetInk.thin));
      marks.add(SheetCircle(x0 - 1.5, y, 0.4, ink: SheetInk.thin,
          filled: true));
      labels.add(SheetLabel(
        call,
        x: 4.5,
        y: y,
        sizeMm: 2.5,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: labelTextWidthMm(call, 2.5),
      ));
      labels.add(SheetLabel(
        face,
        x: 4.5,
        y: y + 4.6,
        sizeMm: 2.5,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: labelTextWidthMm(face, 2.5),
      ));
    }

    // The top layer's mark sits above the bottom layer's, and both stay inside
    // the sheet: a label past the paper edge prints as a cut word.
    mark(yTopBars - 0.6, barCallTop, barFaceTop);
    mark(yBottomBars + 2.6, barCallBottom, barFaceBottom);

    // The cover: a dimension too short to arrow at this scale - 25 mm is
    // 2.5 mm of paper - so it is a leader from the soffit to its number, and
    // the number sits in the same left column as the bar marks.
    final double coverY = math.min(soffit + 12.0, paperH - 4);
    marks.add(SheetLine(leaderStartMm, coverY, x0 - 1.5, soffit + 0.8,
        ink: SheetInk.thin));
    marks.add(SheetCircle(x0 - 1.5, soffit + 0.8, 0.4, ink: SheetInk.thin,
        filled: true));
    labels.add(SheetLabel(
      'c = ${coverMm.round()}',
      x: 4.5,
      y: coverY,
      sizeMm: 2.5,
      align: SheetLabelAlign.centreLeft,
      maxWidthMm: labelTextWidthMm('c = ${coverMm.round()}', 2.5),
    ));

    return SlabSectionGeometry._(marks, labels, 1 / den, soffit);
  }
}
