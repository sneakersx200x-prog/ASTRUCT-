// The slab's section, as marks in paper millimetres.
//
// The concrete strip with its two breaks, the two layers of steel, the cover,
// the thickness and the length of strip the detail shows. Built once, drawn by
// the page through the one drawing backend - the section used to be a second
// renderer inside the report, and two renderers of one drawing drift the first
// time one of them changes a number.
import 'dart:math' as math;

import 'sheet_marks.dart';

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

  /// The room the cover's leader needs on the left.
  static const double gutterLeftMm = 28;

  /// The room the thickness dimension and its number need on the right.
  static const double gutterRightMm = 24;
  static const double padTopMm = 5;

  /// The room the strip's dimension takes under the section.
  static const double underMm = 12;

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
      marks.add(SheetLine(x, y0, x + 5 * dir, y0 - 4, ink: SheetInk.outline));
      marks.add(SheetLine(x + 5 * dir, y0 - 4, x + 5 * dir, soffit + 4,
          ink: SheetInk.outline));
      marks.add(SheetLine(x + 5 * dir, soffit + 4, x, soffit,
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

    // The strip's length, under the section. Drawn here rather than through
    // addDimH: the number sits centred on the dimension line, and a label
    // whose box is the whole span is a box the page places by its left edge.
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
    addDimV(marks, labels, y0, soffit, x1, 't = ${t.round()}');

    // The cover is a small dimension - 25 mm at 1:10 is 2.5 mm of paper - and
    // an arrowed dimension that short is two arrowheads on top of each other.
    // It is drawn as a leader from the soffit to the number, which is where a
    // detail puts a dimension too small to arrow. A bracket standing away from
    // the section says nothing about what it measures.
    final double ly = soffit;
    marks.add(SheetLine(x0 - 1.5, ly, x0 - 9, ly + 5, ink: SheetInk.outline));
    marks.add(SheetLine(x0 - 9, ly + 5, x0 - 15, ly + 5, ink: SheetInk.outline));
    marks.add(SheetCircle(x0 - 1.5, ly, 0.45, ink: SheetInk.outline,
        filled: true));
    labels.add(SheetLabel(
      'c = ${coverMm.round()}',
      x: x0 - 17,
      y: ly + 5,
      sizeMm: 2.4,
      align: SheetLabelAlign.centre,
      maxWidthMm: 18,
    ));

    // The bar marks, inside the section, on the side of the bars they name.
    // The call and the word that says which face are two labels, not one: the
    // call is Latin and the face word is Arabic, and a label is set in one
    // face. Put together they print the Arabic as boxes.
    void mark(double y, String call, String face) {
      labels.add(SheetLabel(
        call,
        x: x0 + 2,
        y: y,
        sizeMm: 2.5,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: x1 - x0 - 4,
      ));
      labels.add(SheetLabel(
        face,
        x: x0 + 2,
        y: y + 3,
        sizeMm: 2.5,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: x1 - x0 - 4,
      ));
    }

    mark(yBottomBars - 4.6, barCallBottom, barFaceBottom);
    mark(yTopBars + 1.4, barCallTop, barFaceTop);

    return SlabSectionGeometry._(marks, labels, 1 / den, soffit);
  }
}
