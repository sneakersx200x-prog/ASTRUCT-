import 'dart:math' as math;

import 'sheet_marks.dart';

/// The water section's drawing, in paper millimetres, before anything draws it.
///
/// The numbers the section stands on and the layout of the page are one object:
/// a canvas cannot be read back, so what the picture is made of is decided here
/// and the painter only puts it on paper. Every mark and every label is a
/// [SheetMark] and a [SheetLabel], which is what the sheet guard reads, so a
/// drawing whose margins break is caught by a test and not by a reader.
///
/// The section is drawn as a section, not an elevation: b is the strip's width,
/// t the wall's thickness, and the stress diagram beside it is drawn across t.
class WaterSectionGeometry {
  const WaterSectionGeometry({
    required this.bMm,
    required this.tMm,
    required this.axialStress,
    required this.bendingStress,
    required this.limitStress,
    required this.rhoMinPercent,
    required this.coverMm,
    this.paperW = 180,
    this.paperH = 70,
    this.marks = const <SheetMark>[],
    this.labels = const <SheetLabel>[],
  });

  /// The strip's width, mm.
  final double bMm;

  /// The wall's thickness, mm.
  final double tMm;

  /// f_ct(N), N/mm2: uniform over the section.
  final double axialStress;

  /// f_ct(M), N/mm2: the bending stress at the tension face.
  final double bendingStress;

  /// f_ctr / (eta1 eta), N/mm2 - the limit of Eq [4-88].
  final double limitStress;

  /// The minimum steel of 4-3-2-7 item هـ, per cent, per face and direction.
  final double rhoMinPercent;

  /// The cover of table (4-13) p.4-72, in mm, from the walls and solid slabs
  /// column. Drawn to scale and dimensioned: a cover that is drawn and not
  /// written is a cover the reader measures off the page.
  final double coverMm;

  /// The paper the drawing is laid out on, in millimetres.
  final double paperW;
  final double paperH;

  final List<SheetMark> marks;
  final List<SheetLabel> labels;

  /// The stress at the tension face: the two added, Eq [4-88].
  double get tensionFiber => axialStress + bendingStress;

  /// The stress at the opposite face: the axial part in compression there and
  /// the bending part too, so the diagram closes on both faces.
  double get otherFiber => axialStress - bendingStress;

  /// How much of the limit the demand uses: 1.0 is exactly at it.
  double get limitRatio => limitStress <= 0 ? 0 : tensionFiber / limitStress;

  /// As_min for the strip: rho_min per cent of b x t, in mm2, per face and
  /// direction. The clause states the ratio and the engineer turns it into
  /// bars; this is the area that ratio means on this section.
  double get minSteelAreaMm2 => rhoMinPercent / 100 * bMm * tMm;

  /// The largest absolute stress the diagram has to hold, so both faces and the
  /// limit line fit on one scale.
  double get scaleMax =>
      math.max(limitStress.abs(), math.max(tensionFiber.abs(), otherFiber.abs()));

  /// True when the section is drawn nearly square rather than as a thin strip:
  /// b of 1000 against t of 850 is nearly square, and a drawing that always
  /// drew a wide slab would be drawing a different wall.
  bool get isNearlySquare => (bMm / (tMm <= 0 ? 1 : tMm)) < 1.6;

  /// The page, worked out once.
  ///
  /// The paper is laid out before anything is drawn: the b dimension and its
  /// number above, the captions below, the section takes what is left, and the
  /// stress diagram sits on the same band as the section so the two line up.
  /// Nothing is measured against the canvas, so the same drawing prints at any
  /// size.
  factory WaterSectionGeometry.build({
    required double bMm,
    required double tMm,
    required double axialStress,
    required double bendingStress,
    required double limitStress,
    required double rhoMinPercent,
    required double coverMm,
    bool ar = false,
    double paperW = 180,
    double paperH = 70,
  }) {
    const double pad = 4;
    const double topSpace = 8;
    const double bottomSpace = 20;
    const double label = 2.2;

    final double column = (paperW - pad * 3) / 2;
    final double drawH = math.max(10, paperH - topSpace - bottomSpace);
    final double s = math.min((column - 14) / bMm, drawH / tMm);
    final double bw = bMm * s;
    final double th = tMm * s;
    final double left = pad + (column - bw) / 2;
    final double top = topSpace;
    final double bottom = top + th;

    final List<SheetMark> marks = <SheetMark>[];
    final List<SheetLabel> labels = <SheetLabel>[];

    // The concrete.
    marks.add(SheetRect(left, top, bw, th, ink: SheetInk.outline));

    // The steel the clause asks for: a band inside the tension face, at the
    // cover. Not a bar call - the engine has no bar design for a tank wall.
    final double coverPx = math.min(coverMm * s, th * 0.2);
    marks.add(SheetRect(left + 1.5, bottom - coverPx, bw - 3,
        math.max(0.8, th * 0.02), ink: SheetInk.band));

    // b along the top, t down the right, the cover inside the section.
    marks.add(SheetLine(left, top - 2, left + bw, top - 2, ink: SheetInk.thin));
    marks.add(SheetLine(left, top - 3, left, top - 1, ink: SheetInk.thin));
    marks.add(
        SheetLine(left + bw, top - 3, left + bw, top - 1, ink: SheetInk.thin));
    labels.add(SheetLabel('b = ${bMm.toStringAsFixed(0)}',
        x: left + bw / 2,
        y: top - 2,
        sizeMm: label,
        align: SheetLabelAlign.bottomCentre,
        maxWidthMm: 26));

    marks.add(SheetLine(left + bw + 3, top, left + bw + 3, bottom,
        ink: SheetInk.thin));
    marks.add(SheetLine(
        left + bw + 2, top, left + bw + 4, top, ink: SheetInk.thin));
    marks.add(SheetLine(
        left + bw + 2, bottom, left + bw + 4, bottom, ink: SheetInk.thin));
    labels.add(SheetLabel('t = ${tMm.toStringAsFixed(0)}',
        x: left + bw + 4,
        y: (top + bottom) / 2,
        sizeMm: label,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: 20));

    marks.add(SheetLine(left + 3, bottom - coverPx, left + 3, bottom,
        ink: SheetInk.thin));
    labels.add(SheetLabel('c = ${coverMm.toStringAsFixed(0)}',
        x: left + 4,
        y: bottom - coverPx - 1,
        sizeMm: label,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: 20));

    labels.add(SheetLabel(ar ? 'وش الشد' : 'tension face',
        x: left,
        y: bottom + 1.5,
        sizeMm: label,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: 30));
    labels.add(SheetLabel(
        'As,min = ${(rhoMinPercent / 100 * bMm * tMm).toStringAsFixed(0)} mm\u00b2 '
        '(${rhoMinPercent.toStringAsFixed(2)}%)',
        x: left,
        y: bottom + 5.5,
        sizeMm: label,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: 70));

    // ---- The stress diagram, read from zero -------------------------------
    final double axisX = pad * 2 + column + column / 4;
    final double scaleMax = math.max(
        limitStress.abs(), math.max((axialStress + bendingStress).abs(),
            (axialStress - bendingStress).abs()));
    final double scaleX = (column / 2 - 10) / (scaleMax <= 0 ? 1 : scaleMax);
    final double limitX = axisX + limitStress * scaleX;

    marks.add(SheetLine(axisX, top - 2, axisX, bottom + 1, ink: SheetInk.thin));
    labels.add(SheetLabel('0',
        x: axisX - 2,
        y: top - 2,
        sizeMm: label,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: 6));
    labels.add(SheetLabel('0',
        x: axisX - 2,
        y: bottom - 2,
        sizeMm: label,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: 6));

    for (double y = top - 2; y < bottom + 1; y += 2) {
      marks.add(SheetLine(
          limitX, y, limitX, math.min(y + 1, bottom + 1),
          ink: SheetInk.thin));
    }

    final double topX = axisX + (axialStress - bendingStress) * scaleX;
    final double bottomX = axisX + (axialStress + bendingStress) * scaleX;
    marks.add(SheetLine(topX, top, bottomX, bottom, ink: SheetInk.outline));
    marks.add(SheetCircle(topX, top, 0.5, ink: SheetInk.bar, filled: true));
    marks.add(SheetCircle(bottomX, bottom, 0.5, ink: SheetInk.bar, filled: true));

    String signed(double v) =>
        '${v >= 0 ? '+' : '\u2212'}${v.abs().toStringAsFixed(2)}';
    labels.add(SheetLabel(signed(axialStress - bendingStress),
        x: topX + 1.5,
        y: top,
        sizeMm: label,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: 14));
    labels.add(SheetLabel(signed(axialStress + bendingStress),
        x: bottomX + 1.5,
        y: bottom - 1.5,
        sizeMm: label,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: 14));

    // The limit as a distance from zero, under the diagram, where its number
    // has room: a dimension on the top edge prints its label off the paper.
    final double dimY = paperH - 9;
    marks.add(SheetLine(axisX, dimY, limitX, dimY, ink: SheetInk.thin));
    marks.add(SheetLine(axisX, dimY - 1, axisX, dimY + 1, ink: SheetInk.thin));
    marks.add(SheetLine(limitX, dimY - 1, limitX, dimY + 1, ink: SheetInk.thin));
    labels.add(SheetLabel('limit ${limitStress.toStringAsFixed(2)}',
        x: (axisX + limitX) / 2,
        y: dimY,
        sizeMm: label,
        align: SheetLabelAlign.bottomCentre,
        maxWidthMm: 26));

    final int pct = (limitStress <= 0
        ? 0
        : ((axialStress + bendingStress) / limitStress * 100).round());
    labels.add(SheetLabel(ar ? '$pct٪ من الحد' : '$pct% of the limit',
        x: axisX + 2,
        y: bottom + 1.5,
        sizeMm: label,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: 34));
    labels.add(SheetLabel('f_ct of Eq [4-88]',
        x: axisX + 2,
        y: bottom + 5.5,
        sizeMm: label,
        align: SheetLabelAlign.centreLeft,
        maxWidthMm: 34));

    return WaterSectionGeometry(
      bMm: bMm,
      tMm: tMm,
      axialStress: axialStress,
      bendingStress: bendingStress,
      limitStress: limitStress,
      rhoMinPercent: rhoMinPercent,
      coverMm: coverMm,
      paperW: paperW,
      paperH: paperH,
      marks: marks,
      labels: labels,
    );
  }
}
