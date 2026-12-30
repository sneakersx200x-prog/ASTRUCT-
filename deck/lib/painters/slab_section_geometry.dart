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
import '../report/sheet_steps.dart';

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

  /// The pitch of the mark column: the type's own size plus air. A fixed
  /// pitch is what puts one layer's face on the next layer's call when the
  /// two layers are a cover apart.
  /// The pitch of the mark column: the type's own size plus air, measured on
  /// the box a reader sees rather than on the type size.
  ///
  /// The Arabic face of a layer - «علوي» - sets a box about 5.5 mm tall at this
  /// size, against 3.5 mm for the Latin call beside it: a pitch of 4.6 mm put
  /// the bottom layer's call 2.5 pt inside the top layer's face. The number is
  /// the taller of the two boxes, and the column grows with it.
  static double markPitchMm(double textSizeMm) => math.max(6.0, textSizeMm * 1.9);

  /// The paper height the mark column needs - two calls, two faces, the cover
  /// and the air under them - so a caller sizes the page to its own type
  /// instead of printing the last line off the sheet.
  static double markColumnHeightMm(double textSizeMm) =>
      4 * markPitchMm(textSizeMm) + textSizeMm + 6;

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
    double textSizeMm = 2.6,
    /// How much taller the section is drawn than it is wide, in millimetres of
    /// paper per real millimetre. A 140 mm slab at 1:34 is four millimetres of
    /// paper: the cover, the two layers and the thickness all land on top of
    /// each other. The width keeps the true scale and the depth is enlarged -
    /// the note under the detail says so - so the drawing reads without
    /// lying about the span.
    double verticalExaggeration = 1,
    /// Says so on the sheet when the depth is enlarged: a drawing that
    /// enlarges one axis and keeps quiet is a drawing that lies about its
    /// dimensions.
    String? depthNote,
  }) {
    final List<SheetMark> marks = <SheetMark>[];
    final List<SheetLabel> labels = <SheetLabel>[];
    final double den = scaleDenominator <= 0 ? 10 : scaleDenominator;
    final double t = thicknessMm <= 0 ? 1 : thicknessMm;
    final double vex = verticalExaggeration <= 0 ? 1 : verticalExaggeration;
    final double h = t / den * vex;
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
    // The bar's own diameter at this page's scale: a Ø12 bar is a 0.35 mm
    // circle at 1:34, which prints as a speck. It is drawn at the enlarged
    // depth, with a floor a printer can hold, and ringed so it reads as a cut
    // bar and not a stray dot.
    final double r = math.max(0.9, barDiaMm / 2 / den * vex);
    final double yBottomBars = soffit - coverMm / den * vex - r;
    final double yTopBars = y0 + coverMm / den * vex + r;
    void layer(double y, double spacingMm) {
      final double step = math.max(4, spacingMm / den);
      for (final double x in stepsAcrossOrNone(from: x0 + step / 2, to: x1, step: step)) {
        marks.add(SheetCircle(x, y, r, ink: SheetInk.bar, filled: true));
        marks.add(SheetCircle(x, y, r, ink: SheetInk.outline));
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

    if (depthNote != null && depthNote.isNotEmpty) {
      labels.add(SheetLabel(
        depthNote,
        x: (x0 + x1) / 2,
        y: dimY + 6.4,
        sizeMm: math.max(2.2, textSizeMm * 0.8),
        align: SheetLabelAlign.centre,
        maxWidthMm: x1 - x0,
      ));
    }

    // The thickness, at the right break.
    addDimV(marks, labels, y0, soffit, x1, 't = ${t.round()}',
        paperW: paperW, textSizeMm: textSizeMm);

    // The bar marks: one line per layer, in a column outside the strip, each
    // on a leader that ends at the layer it names. Inside the strip there is
    // no room for them, and a mark laid over the bars is a mark a fixer reads
    // on the wrong layer.
    //
    // The two layers sit a cover apart, which at this scale is under a
    // millimetre of paper: a column that hangs every line off its own layer
    // prints the top layer's face on the bottom layer's call. The lines are
    // set on a pitch of the type's own size and the leaders step down to the
    // layer each one names.
    final double pitch = markPitchMm(textSizeMm);
    double columnY = math.max(
      2.0,
      math.min(yTopBars - 0.6, paperH - (4 * pitch + textSizeMm + 2)),
    );

    void mark(double layerY, String call, String face) {
      final double callY = columnY;
      final double faceY = columnY + pitch;
      columnY += 2 * pitch;
      // A stepped leader: along the label's own line, across to the strip, and
      // onto the layer, so the text stays beside its mark and the mark still
      // ends on the bar it names.
      final double jogX = math.max(leaderStartMm - 4, x0 - 9);
      marks.add(
          SheetLine(leaderStartMm, callY, jogX, callY, ink: SheetInk.thin));
      if ((layerY - callY).abs() > 0.2) {
        marks.add(SheetLine(jogX, callY, jogX, layerY, ink: SheetInk.thin));
      }
      marks
          .add(SheetLine(jogX, layerY, x0 - 1.5, layerY, ink: SheetInk.thin));
      marks.add(SheetCircle(x0 - 1.5, layerY, 0.4,
          ink: SheetInk.thin, filled: true));
      labels.add(SheetLabel(
        call,
        x: 4.5,
        y: callY,
        sizeMm: textSizeMm,
        align: SheetLabelAlign.centreLeft,
        // One line, wide enough for the call: 'Ø12 @ 280 c/c' is longer than
        // the column's own pitch, and a call that wrapped grew downward and
        // printed itself over the face of its own layer.
        maxWidthMm: math.max(
            labelTextWidthMm(call, textSizeMm), jogX - 4.5 - 1.0),
      ));
      labels.add(SheetLabel(
        face,
        x: 4.5,
        y: faceY,
        sizeMm: textSizeMm,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: labelTextWidthMm(face, textSizeMm),
      ));
    }

    mark(yTopBars, barCallTop, barFaceTop);
    mark(yBottomBars, barCallBottom, barFaceBottom);

    // The cover: a dimension too short to arrow at this scale - 25 mm is
    // 2.5 mm of paper - so it is a leader from the soffit to its number, and
    // the number sits in the same left column as the bar marks, below them.
    final double coverY = math.min(columnY, paperH - textSizeMm / 2 - 1);
    marks.add(SheetLine(leaderStartMm, coverY, x0 - 1.5, soffit + 0.8,
        ink: SheetInk.thin));
    marks.add(SheetCircle(x0 - 1.5, soffit + 0.8, 0.4, ink: SheetInk.thin,
        filled: true));
    labels.add(SheetLabel(
      'c = ${coverMm.round()}',
      x: 4.5,
      y: coverY,
      sizeMm: textSizeMm,
      align: SheetLabelAlign.centreLeft,
      maxWidthMm: labelTextWidthMm('c = ${coverMm.round()}', textSizeMm),
    ));

    return SlabSectionGeometry._(marks, labels, 1 / den, soffit);
  }
}
