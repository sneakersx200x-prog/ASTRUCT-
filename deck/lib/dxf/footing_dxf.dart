import 'dart:math' as math;

import '../engine/input/project/project.dart';
import '../report/doc_l10n.dart' show docTr, docTrf;
import 'dxf_document.dart';
import 'plate_paper.dart';
import 'sheet_pen.dart';

/// One footing as a shop drawing: the plan, the two sections, and the numbers
/// the pad was designed to.
///
/// Every number is a field of the engine's own `FootingResult` - the size, the
/// thickness, the cover the depth was worked out from, the bar diameter, the
/// spacings, the bar counts, the steel, and the dowel the column's bars carry
/// into the pad. Nothing here is worked out a second time: a drawing that
/// computes its own cover is a second author for one number, and the day the
/// design changes the sheet prints a pad that was never designed.
class FootingDxf {
  const FootingDxf._();

  static const String outline = 'A-FOOTING-OUTLINE';
  static const String bars = 'A-FOOTING-BARS';
  static const String column = 'A-FOOTING-COLUMN';
  static const String dims = 'A-FOOTING-DIM';
  static const String notes = 'A-FOOTING-NOTES';
  static const String title = 'A-SHEET-TITLE';

  static DxfDocument document({
    required Project project,
    /// The sheet's language.
    String lang = 'en',
    required String name,
    required double sizeBM,
    required double sizeLM,
    required double cantileverBM,
    required double cantileverLM,
    required double thicknessMm,
    required double coverMm,
    required double barDiaMm,
    required int barsB,
    required int barsL,
    required double spacingBMm,
    required double spacingLMm,
    required double asBMm2,
    required double asLMm2,
    required double asMinMm2,
    required double dActualMm,
    required int dowelCount,
    required double dowelDiaMm,
    required double dowelLengthMm,
    String revision = 'A',
    double plotScale = 20,
    DateTime? date,
  }) {
    final doc = DxfDocument(
      title: 'Footing $name — ${project.name}',
      // The paper is the register's, not this file's: a writer that carries
      // its own size puts one A3 in a set of A1s.
      paperWidthMm: paperForSheet('S-02').widthMm,
      paperHeightMm: paperForSheet('S-02').heightMm,
      plotScale: plotScale,
    );
    doc.layer(outline, 7, lineWeightMm: SheetPen.outline);
    doc.layer(bars, 1, lineWeightMm: SheetPen.bar);
    doc.layer(column, 5, lineWeightMm: SheetPen.outline);
    doc.layer(dims, 7, lineWeightMm: SheetPen.dim);
    doc.layer(notes, 30, lineWeightMm: SheetPen.dim);
    doc.layer(title, 7, lineWeightMm: SheetPen.link);

    final b = sizeBM * 1000;
    final l = sizeLM * 1000;
    // The column stands in the middle of the pad: the plan's own geometry, from
    // the cantilevers the design gives on each side.
    final colB = b - 2 * cantileverBM * 1000;
    final colL = l - 2 * cantileverLM * 1000;

    _plan(
      doc,
      name: name,
      b: b,
      l: l,
      colB: colB,
      colL: colL,
      cover: coverMm,
      barDia: barDiaMm,
      barsB: barsB,
      barsL: barsL,
      dowelDia: dowelDiaMm,
      dowelCount: dowelCount,
    );

    final sectionY = -l - 1200;
    _section(
      doc,
      x: 0,
      y: sectionY,
      span: b,
      thickness: thicknessMm,
      cover: coverMm,
      barDia: barDiaMm,
      count: barsB,
      spacing: spacingBMm,
      lang: lang,
      label: docTrf(lang, 'SECTION {0}', ['B']),
    );
    _section(
      doc,
      x: b + 1400,
      y: sectionY,
      span: l,
      thickness: thicknessMm,
      cover: coverMm,
      barDia: barDiaMm,
      count: barsL,
      spacing: spacingLMm,
      lang: lang,
      label: docTrf(lang, 'SECTION {0}', ['L']),
    );

    _labels(
      doc,
      lang: lang,
      x: b + 1400,
      y: sectionY - 700,
      thickness: thicknessMm,
      cover: coverMm,
      barDia: barDiaMm,
      barsB: barsB,
      barsL: barsL,
      spacingB: spacingBMm,
      spacingL: spacingLMm,
      asB: asBMm2,
      asL: asLMm2,
      asMin: asMinMm2,
      dActual: dActualMm,
      dowelCount: dowelCount,
      dowelDia: dowelDiaMm,
      dowelLength: dowelLengthMm,
      sizeB: sizeBM,
      sizeL: sizeLM,
    );
    _titleStrip(
      doc,
      width: b + 1400 + l + 600,
      y: sectionY - 2400,
      name: name,
      projectName: project.name,
      revision: revision,
      date: date,
      plotScale: plotScale,
      sizeB: sizeBM,
      sizeL: sizeLM,
      thickness: thicknessMm,
    );
    return doc;
  }

  /// The plan: the pad, the column standing on it, the mesh in both directions
  /// at the spacing the design chose, and the dowels at the column's corners.
  static void _plan(
    DxfDocument doc, {
    required String name,
    required double b,
    required double l,
    required double colB,
    required double colL,
    required double cover,
    required double barDia,
    required int barsB,
    required int barsL,
    required double dowelDia,
    required int dowelCount,
  }) {
    doc.text('PLAN  $name', x: 0, y: l + 500, heightMm: 120, layer: notes);
    doc.rect(0, 0, b, l, layer: outline);

    // The column, in the middle of the pad.
    final cx = b / 2 - colB / 2;
    final cy = l / 2 - colL / 2;
    doc.rect(cx, cy, colB, colL, layer: column);

    // The mesh: one line per bar, at its own cover, in each direction. The
    // count is the design's - the bar spacing the engine chose is what decided
    // it, and the drawing does not divide the pad again for itself.
    final inset = cover + barDia / 2;
    for (var i = 0; i < barsL; i++) {
      final y = barsL == 1 ? l / 2 : inset + (l - 2 * inset) * i / (barsL - 1);
      doc.line(inset, y, b - inset, y, layer: bars);
    }
    for (var i = 0; i < barsB; i++) {
      final x = barsB == 1 ? b / 2 : inset + (b - 2 * inset) * i / (barsB - 1);
      doc.line(x, inset, x, l - inset, layer: bars);
    }

    // The dowels: the column's own bars carried into the pad, one circle per
    // dowel the design counts - the four corners once each, and the rest spread
    // along the faces. A corner drawn by two faces is a dowel counted twice,
    // and the drawing would then show more bars than the pad carries.
    if (dowelCount > 0) {
      final insetD = dowelDia / 2 + 10;
      final x0 = cx + insetD, x1 = cx + colB - insetD;
      final y0 = cy + insetD, y1 = cy + colL - insetD;
      final corners = [
        (x0, y0),
        (x1, y0),
        (x1, y1),
        (x0, y1),
      ];
      for (final c in corners) {
        doc.circle(c.$1, c.$2, dowelDia / 2, layer: column);
      }
      final rest = math.max(0, dowelCount - 4);
      final perSide = rest ~/ 4;
      final extra = rest % 4;
      for (var side = 0; side < 4; side++) {
        final n = perSide + (side < extra ? 1 : 0);
        for (var i = 0; i < n; i++) {
          final t = (i + 1) / (n + 1);
          final (px, py) = switch (side) {
            0 => (x0 + (x1 - x0) * t, y0),
            1 => (x1, y0 + (y1 - y0) * t),
            2 => (x1 - (x1 - x0) * t, y1),
            _ => (x0, y1 - (y1 - y0) * t),
          };
          doc.circle(px, py, dowelDia / 2, layer: column);
        }
      }
    }

    doc
      ..dimension(
        a: DxfPoint(0, 0),
        b: DxfPoint(b, 0),
        axis: DxfDimAxis.x,
        lineAtMm: -320,
        layer: dims,
        textHeightMm: 75,
        arrowMm: 35,
      )
      ..dimension(
        a: DxfPoint(0, 0),
        b: DxfPoint(0, l),
        axis: DxfDimAxis.y,
        lineAtMm: -320,
        layer: dims,
        textHeightMm: 75,
        arrowMm: 35,
      );
  }

  /// A section through the pad: the thickness, the mesh at its cover, the
  /// column standing on it, and the thickness dimensioned.
  static void _section(
    DxfDocument doc, {
    required String lang,
    required double x,
    required double y,
    required double span,
    required double thickness,
    required double cover,
    required double barDia,
    required int count,
    required double spacing,
    required String label,
  }) {
    doc.text(label, x: x, y: y + thickness + 420, heightMm: 110, layer: notes);
    doc.rect(x, y, span, thickness, layer: outline);

    // The bars along the section: the bottom row at its cover, and a top row
    // only where the design put steel at the top - the pad's mesh is bottom
    // steel, and a top row drawn for a design that has none is a bar nobody
    // will fix.
    final inset = cover + barDia / 2;
    for (var i = 0; i < count; i++) {
      final at = count == 1 ? span / 2 : inset + (span - 2 * inset) * i / (count - 1);
      doc.circle(x + at, y + inset, barDia / 2, layer: bars);
    }

    doc.dimension(
      a: DxfPoint(x, y),
      b: DxfPoint(x, y + thickness),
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
    required double thickness,
    required double cover,
    required double barDia,
    required int barsB,
    required int barsL,
    required double spacingB,
    required double spacingL,
    required double asB,
    required double asL,
    required double asMin,
    required double dActual,
    required int dowelCount,
    required double dowelDia,
    required double dowelLength,
    required double sizeB,
    required double sizeL,
  }) {
    var at = y;
    void row(String s, {double size = 80}) {
      doc.text(s, x: x, y: at, heightMm: size, layer: notes);
      at -= size * 1.9;
    }

    row('${sizeB.toStringAsFixed(2)} x ${sizeL.toStringAsFixed(2)} m   '
        't = ${_whole(thickness)} mm   COVER ${_whole(cover)} mm');
    row('BOTTOM BOTH WAYS Ø${_whole(barDia)}');
    // Required and provided, each named. A line that prints the count and the
    // required steel side by side reads as if the count produced that steel:
    // nine 16 mm bars are 1809 mm2 over the pad, which is not the 701 the
    // design asked for, and a reader comparing the two finds a factor of 2.6
    // that is not there.
    row('B: $barsB Ø${_whole(barDia)} @ ${_whole(spacingB)} c/c — '
        'As req ${_whole(asB)}, prov ${_whole(_provided(spacingB, barDia))} mm2/m');
    row('L: $barsL Ø${_whole(barDia)} @ ${_whole(spacingL)} c/c — '
        'As req ${_whole(asL)}, prov ${_whole(_provided(spacingL, barDia))} mm2/m');
    row('As min ${_whole(asMin)} mm2   d = ${_whole(dActual)} mm');
    row('DOWELS $dowelCount Ø${_whole(dowelDia)} x ${_whole(dowelLength)} mm');
    row(docTr(lang, 'ECP 203-2025 · dimensions in mm'), size: 60);
    row(docTr(lang, 'bar call from the schedule'), size: 60);
  }

  static void _titleStrip(
    DxfDocument doc, {
    required double width,
    required double y,
    required String name,
    required String projectName,
    required String revision,
    required DateTime? date,
    required double plotScale,
    required double sizeB,
    required double sizeL,
    required double thickness,
  }) {
    doc.line(0, y, width, y, layer: title);
    doc.text(
      'FOOTING $name   ${sizeB.toStringAsFixed(2)} x '
      '${sizeL.toStringAsFixed(2)} x ${_whole(thickness)}   (mm)',
      x: 0,
      y: y - 300,
      heightMm: 150,
      layer: title,
    );
    doc.text('Project: $projectName', x: 0, y: y - 500, heightMm: 90,
        layer: title);
    final d = date;
    final stamp = d == null
        ? ''
        : '${d.year}-${d.month.toString().padLeft(2, '0')}-'
              '${d.day.toString().padLeft(2, '0')}';
    doc.text(
      'Rev $revision   $stamp   plot 1:${_whole(plotScale)}',
      x: 0,
      y: y - 650,
      heightMm: 75,
      layer: title,
    );
  }
}

String _whole(double v) => v.toStringAsFixed(0);

/// The steel a bar at [spacing] puts in a metre, mm2/m: the design's own bar
/// and spacing, not a second choice of either.
double _provided(double spacing, double barDia) {
  if (spacing <= 0) return 0;
  return 1000 / spacing * math.pi * barDia * barDia / 4;
}
