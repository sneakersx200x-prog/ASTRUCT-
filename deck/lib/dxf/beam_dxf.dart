import 'dart:math' as math;

import '../engine/input/project/project.dart';
import '../report/doc_l10n.dart' show docTr;
import '../engine/input/tools/bar_schedule.dart';
import 'dxf_document.dart';
import 'plate_paper.dart';
import 'sheet_pen.dart';
import '../report/sheet_steps.dart';

/// One beam line as a shop drawing: the elevation above, the section beside it,
/// and the member's own numbers under it.
///
/// The drawing is authored in millimetres at 1:1, which is what a DXF is: the
/// sheet's plot scale is the document's, so the file opens at the size it was
/// drawn. Every entity sits on a named layer with the colour the printed set
/// uses.
///
/// The bars are the bars the engine chose, not a layout this file invents: the
/// count, the diameter and the rows come from [BeamBarLayout], so a section
/// that draws three bars under a call that says seven cannot happen. A drawing
/// that shows a shape with no numbers is not a shop drawing, so the span, the
/// width, the depth, the cover, the link spacing and the steel areas are all on
/// it.
class BeamDxf {
  const BeamDxf._();

  static const String outline = 'A-BEAM-OUTLINE';
  static const String bars = 'A-BEAM-BARS';
  static const String links = 'A-BEAM-LINKS';
  static const String dims = 'A-BEAM-DIM';
  static const String notes = 'A-BEAM-NOTES';
  static const String title = 'A-SHEET-TITLE';

  /// The gap the drawing leaves between the elevation and the section.
  static const double gapMm = 1400;

  static DxfDocument document({
    required Project project,
    /// The sheet's language.
    String lang = 'en',
    required String name,
    required double spanM,
    required double widthMm,
    required double depthMm,
    required double coverMm,
    required double stirrupMm,
    required double stirrupSpacingMm,
    required double asPosMm2,
    required double asNegMm2,
    required double asMinMm2,
    required BeamBarLayout bottom,
    required BeamBarLayout top,
    String revision = 'A',
    double plotScale = 20,
    DateTime? date,
  }) {
    final doc = DxfDocument(
      title: 'Beam $name — ${project.name}',
      // The paper is the register's, not this file's: a writer that carries
      // its own size puts one A3 in a set of A1s.
      paperWidthMm: paperForSheet('S-08').widthMm,
      paperHeightMm: paperForSheet('S-08').heightMm,
      plotScale: plotScale,
    );
    doc.layer(outline, 7, lineWeightMm: SheetPen.outline);
    doc.layer(bars, 1, lineWeightMm: SheetPen.bar);
    doc.layer(links, 3, lineWeightMm: SheetPen.link);
    doc.layer(dims, 7, lineWeightMm: SheetPen.dim);
    doc.layer(notes, 30, lineWeightMm: SheetPen.dim);
    doc.layer(title, 7, lineWeightMm: SheetPen.link);

    final length = spanM * 1000;
    final b = widthMm;
    final h = depthMm;

    _elevation(
      doc,
      length: length,
      depth: h,
      cover: coverMm,
      stirrup: stirrupMm,
      spacing: stirrupSpacingMm,
      bottom: bottom,
      top: top,
      name: name,
    );

    final sectionX = length + gapMm;
    _section(
      doc,
      x: sectionX,
      y: 0,
      b: b,
      h: h,
      cover: coverMm,
      stirrup: stirrupMm,
      bottom: bottom,
      top: top,
    );
    _labels(
      doc,
      lang: lang,
      x: sectionX,
      y: 0,
      b: b,
      h: h,
      cover: coverMm,
      stirrup: stirrupMm,
      spacing: stirrupSpacingMm,
      asPos: asPosMm2,
      asNeg: asNegMm2,
      asMin: asMinMm2,
      bottom: bottom,
      top: top,
    );
    _titleStrip(
      doc,
      width: sectionX + b + 900,
      name: name,
      projectName: project.name,
      revision: revision,
      date: date,
      plotScale: plotScale,
      spanM: spanM,
      b: b,
      h: h,
    );
    return doc;
  }

  /// The beam seen from the side: its two faces, the two rows of bars, the links
  /// across the span, and the span dimension.
  static void _elevation(
    DxfDocument doc, {
    required double length,
    required double depth,
    required double cover,
    required double stirrup,
    required double spacing,
    required BeamBarLayout bottom,
    required BeamBarLayout top,
    required String name,
  }) {
    doc.text(
      'ELEVATION  $name',
      x: 0,
      y: depth + 420,
      heightMm: 120,
      layer: notes,
    );
    doc
      ..line(0, 0, length, 0, layer: outline)
      ..line(0, depth, length, depth, layer: outline)
      ..line(0, 0, 0, depth, layer: outline)
      ..line(length, 0, length, depth, layer: outline);

    // The bars, at the centres the section uses, carried along the span: one
    // line per row, at the row's own height, so the elevation and the section
    // say the same thing about how many rows there are.
    final inset = cover + stirrup;
    for (var r = 0; r < bottom.rows; r++) {
      final y = inset + bottom.diameterMm / 2 + r * (bottom.diameterMm + 25);
      doc.line(0, y, length, y, layer: bars);
    }
    for (var r = 0; r < top.rows; r++) {
      final y =
          depth - inset - top.diameterMm / 2 - r * (top.diameterMm + 25);
      doc.line(0, y, length, y, layer: bars);
    }

    // The links: a vertical line at every spacing across the span, and the
    // first and the last at the ends.
    if (spacing > 0) {
      doc.line(inset, 0, inset, depth, layer: links);
      for (final double at in stepsAcrossOrNone(from: spacing, to: length - inset, step: spacing)) {
        doc.line(at, 0, at, depth, layer: links);
      }
      doc.line(length - inset, 0, length - inset, depth, layer: links);
    }

    // The span, under the beam; the depth, at its left.
    doc
      ..dimension(
        a: DxfPoint(0, 0),
        b: DxfPoint(length, 0),
        axis: DxfDimAxis.x,
        lineAtMm: -420,
        layer: dims,
        textHeightMm: 75,
        arrowMm: 35,
      )
      ..dimension(
        a: DxfPoint(0, 0),
        b: DxfPoint(0, depth),
        axis: DxfDimAxis.y,
        lineAtMm: -320,
        layer: dims,
        textHeightMm: 75,
        arrowMm: 35,
      );
  }

  /// The section: the outline, the link, the bars at the count and diameter the
  /// engine chose, the two dimensions and the cover.
  static void _section(
    DxfDocument doc, {
    required double x,
    required double y,
    required double b,
    required double h,
    required double cover,
    required double stirrup,
    required BeamBarLayout bottom,
    required BeamBarLayout top,
  }) {
    doc.text('SECTION', x: x, y: y + h + 420, heightMm: 120, layer: notes);
    doc.rect(x, y, b, h, layer: outline);

    final inset = cover + stirrup / 2;
    doc.rect(
      x + inset,
      y + inset,
      b - 2 * inset,
      h - 2 * inset,
      layer: links,
    );

    // Every bar the call names is a bar on the drawing, at the diameter the
    // call names, in the rows the call says it takes.
    void rows(BeamBarLayout layout, {required bool isTop}) {
      if (!layout.counted) return;
      final barInset = cover + stirrup + layout.diameterMm / 2;
      final room = b - 2 * barInset;
      var left = layout.count;
      for (var r = 0; r < layout.rows && left > 0; r++) {
        final n = math.min(layout.perRow, left);
        left -= n;
        final cy = isTop
            ? y + h - barInset - r * (layout.diameterMm + 25)
            : y + barInset + r * (layout.diameterMm + 25);
        for (var k = 0; k < n; k++) {
          final at = n == 1 ? room / 2 : room * k / (n - 1);
          doc.circle(x + barInset + at, cy, layout.diameterMm / 2,
              layer: bars);
        }
      }
    }

    rows(bottom, isTop: false);
    rows(top, isTop: true);

    doc
      ..dimension(
        a: DxfPoint(x, y),
        b: DxfPoint(x + b, y),
        axis: DxfDimAxis.x,
        lineAtMm: y - 420,
        layer: dims,
        textHeightMm: 75,
        arrowMm: 35,
      )
      ..dimension(
        a: DxfPoint(x, y),
        b: DxfPoint(x, y + h),
        axis: DxfDimAxis.y,
        lineAtMm: x - 320,
        layer: dims,
        textHeightMm: 75,
        arrowMm: 35,
      );
  }

  /// What the member is: its size, its bars, its cover and the steel the design
  /// asked for. The numbers are the engine's, printed, not re-derived here.
  static void _labels(
    DxfDocument doc, {
    required String lang,
    required double x,
    required double y,
    required double b,
    required double h,
    required double cover,
    required double stirrup,
    required double spacing,
    required double asPos,
    required double asNeg,
    required double asMin,
    required BeamBarLayout bottom,
    required BeamBarLayout top,
  }) {
    var at = y - 900;
    void row(String s, {double size = 80}) {
      doc.text(s, x: x, y: at, heightMm: size, layer: notes);
      at -= size * 1.9;
    }

    row('${_whole(b)} x ${_whole(h)} mm   COVER ${_whole(cover)} mm');
    row('BOTTOM: ${bottom.label}  As ${_whole(asPos)} mm2');
    row('TOP: ${top.label}  As ${_whole(asNeg)} mm2');
    row('As min = ${_whole(asMin)} mm2');
    row('LINKS Ø${_whole(stirrup)} @ ${_whole(spacing)} c/c');
    // Two lines, not one: the sentence ran off the sheet at the section's own
    // width, and a note that ends where the paper ends is a note with its last
    // words missing.
    row(docTr(lang, 'ECP 203-2025 · dimensions in mm'), size: 60);
    row(docTr(lang, 'bar call from the schedule'), size: 60);
  }

  static void _titleStrip(
    DxfDocument doc, {
    required double width,
    required String name,
    required String projectName,
    required String revision,
    required DateTime? date,
    required double plotScale,
    required double spanM,
    required double b,
    required double h,
  }) {
    final y = -2400.0;
    doc.line(0, y, width, y, layer: title);
    doc.text(
      'BEAM $name   ${_whole(b)} x ${_whole(h)}   SPAN '
      '${spanM.toStringAsFixed(2)} m   (mm)',
      x: 0,
      y: y - 300,
      heightMm: 150,
      layer: title,
    );
    doc.text(
      'Project: $projectName',
      x: 0,
      y: y - 500,
      heightMm: 90,
      layer: title,
    );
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
