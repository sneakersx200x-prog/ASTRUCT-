import 'dart:math' as math;

import '../engine/input/project/project.dart';
import '../report/doc_l10n.dart' show docTr, docTrf;
import 'dxf_document.dart';
import 'plate_paper.dart';
import 'sheet_pen.dart';
import '../report/sheet_steps.dart';

/// One column as a shop drawing: the elevation and the section, in millimetres,
/// from the numbers the column engine designed it to.
///
/// Every number on it is a field of the engine's own group result - the size,
/// the count and diameter of the bars, the two tie spacings and the length the
/// tight spacing runs over - so the drawing and the sheet cannot show different
/// steel for the same column. A drawing that shows a shape with no numbers is
/// not a shop drawing.
///
/// The elevation is broken: a nine-metre column drawn whole is a hair on an A3
/// sheet. Two shown lengths with break lines between them is what a column
/// sheet looks like on site, and the full height is still dimensioned across the
/// break with its real number on it, so the break costs no information.
class ColumnDxf {
  const ColumnDxf._();

  static const String outline = 'A-COLUMN-OUTLINE';
  static const String bars = 'A-COLUMN-BARS';
  static const String ties = 'A-COLUMN-TIES';
  static const String dims = 'A-COLUMN-DIM';
  static const String notes = 'A-COLUMN-NOTES';
  static const String title = 'A-SHEET-TITLE';

  /// The height each of the two shown lengths takes, in millimetres of drawing.
  static const double shownMm = 1200;

  /// The gap the break leaves between the two shown lengths.
  static const double breakMm = 260;

  static DxfDocument document({
    required Project project,
    /// The sheet's language. The plate is drawn in it: a shop drawing in
    /// Arabic is read by a bar-bender who reads Arabic.
    String lang = 'en',
    required String name,
    required double bMm,
    required double hMm,
    required double heightM,
    required double coverMm,
    required int barCount,
    required int barsPerFaceB,
    required int barsPerFaceH,
    required double barDiaMm,
    required double stirrupDiaMm,
    required double stirrupEndMm,
    required double stirrupMidMm,
    required double confineLengthMm,
    required double asProvidedMm2,
    required double asMinMm2,

    /// The magnified axial the minimum steel was worked out from, and the
    /// ratio it was worked out at. A minimum printed without the load that
    /// produced it is a number a reader cannot check: this column's floor comes
    /// from 8,376.8 kN, not from the 1,500 kN on the card.
    String revision = 'A',
    double plotScale = 20,
    DateTime? date,
  }) {
    final doc = DxfDocument(
      title: 'Column $name — ${project.name}',
      // The paper is the register's, not this file's: a writer that carries
      // its own size puts one A3 in a set of A1s.
      paperWidthMm: paperForSheet('S-06').widthMm,
      paperHeightMm: paperForSheet('S-06').heightMm,
      plotScale: plotScale,
    );
    doc.layer(outline, 7, lineWeightMm: SheetPen.outline);
    doc.layer(bars, 1, lineWeightMm: SheetPen.bar);
    doc.layer(ties, 3, lineWeightMm: SheetPen.link);
    doc.layer(dims, 7, lineWeightMm: SheetPen.dim);
    doc.layer(notes, 30, lineWeightMm: SheetPen.dim);
    doc.layer(title, 7, lineWeightMm: SheetPen.link);

    final heightMm = heightM * 1000;
    _elevation(
      doc,
      lang: lang,
      name: name,
      b: bMm,
      cover: coverMm,
      heightMm: heightMm,
      tieDia: stirrupDiaMm,
      endSpacing: stirrupEndMm,
      midSpacing: stirrupMidMm,
      confineLengthMm: confineLengthMm,
      barDia: barDiaMm,
    );

    final sectionX = bMm + 1600;
    _section(
      doc,
      lang: lang,
      x: sectionX,
      b: bMm,
      h: hMm,
      cover: coverMm,
      barCount: barCount,
      perFaceB: barsPerFaceB,
      perFaceH: barsPerFaceH,
      barDia: barDiaMm,
      tieDia: stirrupDiaMm,
    );
    _labels(
      doc,
      lang: lang,
      x: sectionX,
      y: -300,
      b: bMm,
      h: hMm,
      cover: coverMm,
      barCount: barCount,
      barDia: barDiaMm,
      tieDia: stirrupDiaMm,
      endSpacing: stirrupEndMm,
      midSpacing: stirrupMidMm,
      confineLengthMm: confineLengthMm,
      asProvided: asProvidedMm2,
      asMin: asMinMm2,
      heightM: heightM,
    );
    _titleStrip(
      doc,
      lang: lang,
      width: sectionX + bMm + 900,
      name: name,
      projectName: project.name,
      revision: revision,
      date: date,
      plotScale: plotScale,
      b: bMm,
      h: hMm,
    );
    return doc;
  }

  /// The column seen from the side: the two shown lengths, the bars through
  /// them, the ties in their zones, and the height dimensioned across the break.
  static void _elevation(
    DxfDocument doc, {
    required String lang,
    required String name,
    required double b,
    required double cover,
    required double heightMm,
    required double tieDia,
    required double endSpacing,
    required double midSpacing,
    required double confineLengthMm,
    required double barDia,
  }) {
    // Above the column, not across it. The label sat at the break's own height
    // (1200 + 260 + 500) while the elevation runs to 2660, so 'ELEVATION C1-G1'
    // was printed across the column's outline and its bars - three crossings on
    // every one of the twenty-four column plates.
    doc.text(docTrf(lang, 'ELEVATION  {0}', [name]),
        x: 0, y: shownMm * 2 + breakMm + 300,
        heightMm: 120, layer: notes);

    // Two shown lengths: the bottom one from the foundation up, the top one
    // ending at the top of the column, and the break between them.
    final lowerTop = shownMm;
    final upperBottom = lowerTop + breakMm;
    final upperTop = upperBottom + shownMm;
    doc
      ..line(0, 0, b, 0, layer: outline)
      ..line(0, 0, 0, lowerTop, layer: outline)
      ..line(b, 0, b, lowerTop, layer: outline)
      ..line(0, upperBottom, 0, upperTop, layer: outline)
      ..line(b, upperBottom, b, upperTop, layer: outline)
      ..line(0, upperTop, b, upperTop, layer: outline);

    // The break: two slanted lines across the column, the drawing's own way of
    // saying the length between them is not to scale.
    for (final y in [lowerTop, upperBottom]) {
      doc
        ..line(0, y, b, y + 60, layer: outline)
        ..line(0, y + 60, b, y, layer: outline);
    }

    // The bars, on the face the section shows, through both lengths.
    final inset = cover + tieDia + barDia / 2;
    for (final x in [inset, b - inset]) {
      doc
        ..line(x, 0, x, lowerTop, layer: bars)
        ..line(x, upperBottom, x, upperTop, layer: bars);
    }

    // The ties: tight over the confinement length at each end of the member,
    // at the design's mid spacing between them. The spacings are the engine's,
    // not a number chosen by the drawing.
    void tieRun(double from, double to, double spacing) {
      if (spacing <= 0) return;
      for (final double y in stepsAcrossOrNone(from: from + spacing, to: to, step: spacing)) {
        doc.line(0, y, b, y, layer: ties);
      }
    }

    final confine = math.min(confineLengthMm, lowerTop);
    tieRun(0, confine, endSpacing);
    tieRun(confine, lowerTop, midSpacing);
    tieRun(upperBottom, upperTop, endSpacing);

    // The full height, dimensioned across the break with the real number on it.
    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(0, upperTop),
      axis: DxfDimAxis.y,
      lineAtMm: -420,
      layer: dims,
      textHeightMm: 75,
      arrowMm: 35,
      textOverride: (heightMm / 1000).toStringAsFixed(2),
    );
    doc.dimension(
      a: DxfPoint(0, 0),
      b: DxfPoint(b, 0),
      axis: DxfDimAxis.x,
      lineAtMm: -260,
      layer: dims,
      textHeightMm: 75,
      arrowMm: 35,
    );
  }

  /// The section: the outline, the tie, and the bars at the count and diameter
  /// the engine designed - the corner bars counted once, the bars per face
  /// standing between them.
  static void _section(
    DxfDocument doc, {
    required String lang,
    required double x,
    required double b,
    required double h,
    required double cover,
    required int barCount,
    required int perFaceB,
    required int perFaceH,
    required double barDia,
    required double tieDia,
  }) {
    doc.text(docTr(lang, 'SECTION'), x: x, y: h + 500, heightMm: 120,
        layer: notes);
    doc.rect(x, 0, b, h, layer: outline);
    final inset = cover + tieDia / 2;
    doc.rect(x + inset, inset, b - 2 * inset, h - 2 * inset, layer: ties);

    // The bars on the perimeter, at their own cover: the four corners, then the
    // bars the design puts on each face between them. A face that carries no
    // bar between its corners is drawn with its corners only.
    final barInset = cover + tieDia + barDia / 2;
    // The bars between the corners: n of them spread evenly, so the first and
    // the last do not land on the corners and print a bar that is not there.
    void along(double fromX, double fromY, double toX, double toY, int n) {
      for (var i = 0; i < n; i++) {
        final t = (i + 1) / (n + 1);
        doc.circle(
          x + fromX + (toX - fromX) * t,
          fromY + (toY - fromY) * t,
          barDia / 2,
          layer: bars,
        );
      }
    }

    // The four corners once each, then the bars between them on each face:
    // the count on the drawing is the count the engine designed, and a corner
    // drawn by two faces is a bar counted twice.
    for (final cx in [barInset, b - barInset]) {
      for (final cy in [barInset, h - barInset]) {
        doc.circle(x + cx, cy, barDia / 2, layer: bars);
      }
    }
    along(barInset, barInset, b - barInset, barInset, perFaceB - 2);
    along(barInset, h - barInset, b - barInset, h - barInset, perFaceB - 2);
    along(barInset, barInset, barInset, h - barInset, perFaceH - 2);
    along(b - barInset, barInset, b - barInset, h - barInset, perFaceH - 2);

    doc
      ..dimension(
        a: DxfPoint(x, 0),
        b: DxfPoint(x + b, 0),
        axis: DxfDimAxis.x,
        lineAtMm: -260,
        layer: dims,
        textHeightMm: 75,
        arrowMm: 35,
      )
      ..dimension(
        a: DxfPoint(x, 0),
        b: DxfPoint(x, h),
        axis: DxfDimAxis.y,
        lineAtMm: x - 320,
        layer: dims,
        textHeightMm: 75,
        arrowMm: 35,
      );
  }

  static void _labels(
    DxfDocument doc, {
    required String lang,
    required double x,
    required double y,
    required double b,
    required double h,
    required double cover,
    required int barCount,
    required double barDia,
    required double tieDia,
    required double endSpacing,
    required double midSpacing,
    required double confineLengthMm,
    required double asProvided,
    required double asMin,
    required double heightM,
  }) {
    var at = y;
    void row(String s, {double size = 80}) {
      doc.text(s, x: x, y: at, heightMm: size, layer: notes);
      at -= size * 1.9;
    }

    row(docTrf(lang, '{0} x {1} mm   COVER {2} mm',
        [_whole(b), _whole(h), _whole(cover)]));
    row(docTrf(lang, '{0} Ø{1} main bars', [barCount.toString(), _whole(barDia)]));
    row(docTrf(lang, 'TIES Ø{0} @ {1} c/c over {2} mm',
        [_whole(tieDia), _whole(endSpacing), _whole(confineLengthMm)]));
    row(docTrf(lang, 'TIES Ø{0} @ {1} c/c elsewhere',
        [_whole(tieDia), _whole(midSpacing)]));
    row(docTrf(lang, 'As {0} mm2 provided, min {1} mm2',
        [_whole(asProvided), _whole(asMin)]));
    // The load and the reinforcement ratio are not printed here on purpose: a
    // shop drawing tells the site the section, the bars, the ties, the cover and
    // the lap, and the engineer reads the load and the ratio in the report. A
    // ratio here would also be one number for two limbs - the strength minimum,
    // which is not a ratio of the section, and the 0.6 % floor, which is.
    // The clause is not in the engine yet, and a clause guessed from memory on
    // a shop drawing is worse than a gap that shows.
    row(docTr(lang, '[clause - pending]'), size: 60);
    row(docTrf(lang, 'HEIGHT {0} m', [heightM.toStringAsFixed(2)]));
    row(docTr(lang, 'ECP 203-2025 · dimensions in mm'), size: 60);
    row(docTr(lang, 'bar call from the schedule'), size: 60);
  }

  static void _titleStrip(
    DxfDocument doc, {
    required String lang,
    required double width,
    required String name,
    required String projectName,
    required String revision,
    required DateTime? date,
    required double plotScale,
    required double b,
    required double h,
  }) {
    final y = -1700.0;
    doc.line(0, y, width, y, layer: title);
    doc.text(
      docTrf(lang, 'COLUMN {0}   {1} x {2}   (mm)',
          [name, _whole(b), _whole(h)]),
      x: 0,
      y: y - 300,
      heightMm: 150,
      layer: title,
    );
    doc.text(docTrf(lang, 'Project: {0}', [projectName]), x: 0, y: y - 500,
        heightMm: 90, layer: title);
    final d = date;
    final stamp = d == null
        ? ''
        : '${d.year}-${d.month.toString().padLeft(2, '0')}-'
              '${d.day.toString().padLeft(2, '0')}';
    doc.text(
      docTrf(lang, 'Rev {0}   {1}   plot 1:{2}',
          [revision, stamp, _whole(plotScale)]),
      x: 0,
      y: y - 650,
      heightMm: 75,
      layer: title,
    );
  }
}

String _whole(double v) => v.toStringAsFixed(0);
