/// The beam-column joint as a detail: the joint at a standard scale, the
/// anchorage zone enlarged beside it, and the sentence that says what governs
/// the joint.
///
/// Carried onto the deck from the old app's influence/joint_detail_painter.dart.
/// The numbers are a JointDesign from engine/design/frame/joint_design.dart;
/// this painter computes none of them.
///
/// Two views, because one cannot do both jobs: the whole joint at 1:20 shows
/// where the beam sits in the column and where the slab line runs, and the
/// anchorage at 1:10 shows the cover, the bend and the leg at a size a reader
/// can measure. Drawing one view at whatever scale fills the frame is how a
/// 40 mm cover came to look like 3 mm.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/design/frame/joint_design.dart';
import '../report/arabic_shape.dart';
import '../theme/tokens.dart';

/// The smallest a number is set at, in points. A line that has to shrink below
/// this to fit is a line that has to wrap instead.
const double kJointMinTextPt = 7;

class JointDetailPainter extends CustomPainter {
  JointDetailPainter({
    required this.t,
    required this.design,
    required this.labelStyle,
    this.arabicStyle,
    this.governingText,
    this.notesText,
    this.warningText,
  });

  final AppTokens t;
  final JointDesign design;
  final TextStyle labelStyle;

  /// The face Arabic is set in. A canvas carries no theme, and the Latin face
  /// has no Arabic glyph.
  final TextStyle? arabicStyle;

  /// The sentences at the foot, prepared by the caller in the sheet's own
  /// language. Null falls back to English built from the design.
  final String? governingText;
  final String? notesText;
  final String? warningText;

  Color get ink => t.text;
  Color get dim => t.muted;
  Color get steel => t.blue;
  Color get tie => t.violet;
  Color get warn => t.amber;

  static bool _isArabic(String s) =>
      RegExp(r'[\u0600-\u06FF]').hasMatch(s);

  TextStyle _styleFor(String text, Color color, double size) {
    final base = _isArabic(text)
        ? (arabicStyle ?? labelStyle)
        : labelStyle;
    return base.copyWith(color: color, fontSize: math.max(size, kJointMinTextPt));
  }

  TextPainter _lay(String text, TextStyle style, {double? maxWidth}) {
    final arabic = _isArabic(text);
    final tp = TextPainter(
      text: TextSpan(text: arabic ? shapeArabic(text) : text, style: style),
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      textAlign: arabic ? TextAlign.right : TextAlign.left,
    )..layout(maxWidth: maxWidth ?? double.infinity);
    return tp;
  }

  /// One line, drawn from [anchor] (its right edge when the text is Arabic).
  void _text(
    Canvas canvas,
    String text,
    Offset anchor, {
    TextAlign align = TextAlign.center,
    Color? color,
    double? size,
  }) {
    final style = _styleFor(text, color ?? dim, size ?? 9.5);
    final tp = _lay(text, style);
    final dx = _isArabic(text) || align == TextAlign.right
        ? anchor.dx - tp.width
        : (align == TextAlign.left ? anchor.dx : anchor.dx - tp.width / 2);
    tp.paint(canvas, Offset(dx, anchor.dy - tp.height / 2));
  }

  static String _n(double v) {
    final r = v.roundToDouble();
    return (v - r).abs() < 0.05 ? r.toStringAsFixed(0) : v.toStringAsFixed(1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // The foot is laid out first: the sentences decide how much room the
    // drawing has, not the other way round.
    final footWidth = size.width - 16;
    var footY = size.height - 8.0;
    final governing = governingText ??
        'governed by: ${design.governs.label} — ${design.governsBecause}';
    final notes = notesText ??
        'q_uj ${_n(design.qjuKN)} kN · capacity ${_n(design.capacityKN)} kN · '
            'A_j ${_n(design.ajMm2)} mm² · ties A_st ${_n(design.tieRequiredMm2)} mm²';
    final warning = warningText ??
        (design.warningKey == null
            ? null
            : 'warning: ${design.warningKey}'
                .replaceAll('{0}', design.warningArgs.first)
                .replaceAll('{1}', design.warningArgs.last));

    // Measure the foot from the bottom up, then give the drawing what is left.
    final notesStyle = _styleFor(notes, dim, 8.5);
    final notesTp = _lay(notes, notesStyle, maxWidth: footWidth);
    final notesTop = footY - notesTp.height;
    final govStyle = _styleFor(governing, ink, 9);
    final govTp = _lay(governing, govStyle, maxWidth: footWidth);
    final govTop = notesTop - 6 - govTp.height;
    var warnTop = govTop;
    TextPainter? warnTp;
    if (warning != null) {
      final warnStyle = _styleFor(warning, warn, 8.5);
      warnTp = _lay(warning, warnStyle, maxWidth: footWidth);
      warnTop = govTop - 6 - warnTp.height;
    }

    final drawingBottom = (warnTop - 10).clamp(60.0, size.height);

    // Two views side by side: the joint at 1:20, the anchorage at 1:10. The
    // split is by width, with the detail taking the larger share because it is
    // the one that carries the numbers a reader measures.
    const gutter = 26.0;
    final leftW = (size.width - gutter) * 0.46;
    final rightRect = Rect.fromLTWH(
      leftW + gutter,
      10,
      size.width - leftW - gutter - 4,
      drawingBottom - 10,
    );
    final leftRect = Rect.fromLTWH(4, 10, leftW - 4, drawingBottom - 10);

    _drawJoint(canvas, leftRect, 20);
    _drawAnchorage(canvas, rightRect, 10);

    // The foot: the sentence that governs, black on the sheet, wrapped.
    govTp.paint(canvas, Offset(size.width - 8 - govTp.width, govTop));
    notesTp.paint(canvas, Offset(size.width - 8 - notesTp.width, notesTop));
    warnTp?.paint(canvas, Offset(size.width - 8 - warnTp.width, warnTop));
  }

  /// The whole joint at [scaleDenominator]: the column, the beam into it, the
  /// slab line over the beam, the beam's first stirrup and the joint's ties
  /// closed inside the column.
  void _drawJoint(Canvas canvas, Rect box, double scaleDenominator) {
    // Points per millimetre on the sheet at this scale.
    final k = 72 / 25.4 / scaleDenominator;
    final colW = design.columnWidthMm * k;
    final colD = design.columnDepthMm * k;
    final beamH = design.beamDepthMm * k;
    final beamL = design.beamDepthMm * 0.85 * k;
    final slabT = math.max(3.0, 160 * k);

    // The view is centred in its box, with the column's top-left as the origin.
    final ox = box.left + (box.width - (colW + beamL)) / 2;
    // Both views start at the same line: one centred in a tall band and one at
    // the top read as two drawings that do not belong together.
    final oy = box.top + 30;

    final beamTop = oy + (colD - beamH) / 2;
    final columnRect = Rect.fromLTWH(ox, oy, colW, colD);
    final beamRect = Rect.fromLTWH(ox + colW, beamTop, beamL, beamH);

    // The beam first, the column over it: the beam runs into the column.
    for (final r in [beamRect, columnRect]) {
      canvas.drawRect(r, Paint()..color = ink.op(0.08));
      canvas.drawRect(
        r,
        Paint()
          ..color = ink
          ..strokeWidth = 1.1
          ..style = PaintingStyle.stroke,
      );
    }

    // The slab line over the beam: a 600 beam on a 500 column stands above the
    // joint, and without the line the beam reads as hanging in the air.
    canvas.drawRect(
      Rect.fromLTRB(beamRect.left, beamRect.top - slabT, beamRect.right,
          beamRect.top),
      Paint()..color = dim.op(0.14),
    );
    canvas.drawLine(
      Offset(beamRect.left, beamRect.top - slabT),
      Offset(beamRect.right, beamRect.top - slabT),
      Paint()
        ..color = ink
        ..strokeWidth = 0.9,
    );

    final cover = 40 * k;
    final barR = math.max(1.4, design.phiBeamMm / 2 * k);
    final barPaint = Paint()
      ..color = steel
      ..strokeWidth = math.max(1.4, design.phiBeamMm * k)
      ..style = PaintingStyle.stroke;

    // The beam's two bars, in their cover, running into the column.
    for (final top in [true, false]) {
      final y = top
          ? beamRect.top + cover + barR
          : beamRect.bottom - cover - barR;
      canvas.drawLine(
        Offset(beamRect.right - cover - barR, y),
        Offset(ox + cover + barR, y),
        barPaint,
      );
    }

    // The column's own bars, vertical, in their cover: the ties are closed
    // round them.
    final colBar = math.max(1.4, 16 / 2 * k);
    for (final x in [ox + cover + colBar, ox + colW - cover - colBar]) {
      canvas.drawLine(
        Offset(x, oy + cover + colBar),
        Offset(x, oy + colD - cover - colBar),
        Paint()
          ..color = steel
          ..strokeWidth = math.max(1.2, 16 * k),
      );
    }

    // The joint's ties: closed rectangles inside the column, at s/2 then s.
    final tiePaint = Paint()
      ..color = tie
      ..strokeWidth = math.max(1.0, design.phiTieMm * k * 0.9)
      ..style = PaintingStyle.stroke;
    var y = oy + cover;
    var first = true;
    while (y < oy + colD - cover) {
      canvas.drawRect(
        Rect.fromLTRB(ox + cover, y - 2, ox + colW - cover, y + 2),
        tiePaint,
      );
      y += first ? design.tieFirstMm * k : design.tieSpacingMm * k;
      first = false;
    }

    // The beam's first stirrup, at the spacing from the column's face.
    final s1 = ox + colW + design.tieSpacingMm * k;
    if (s1 < beamRect.right - cover) {
      canvas.drawRect(
        Rect.fromLTRB(
          s1 - 1.5,
          beamRect.top + cover,
          s1 + 1.5,
          beamRect.bottom - cover,
        ),
        Paint()
          ..color = tie
          ..strokeWidth = 1.4
          ..style = PaintingStyle.stroke,
      );
      _text(
        canvas,
        'stirrup @ ${_n(design.tieSpacingMm)}',
        Offset(s1 + 4, beamRect.bottom + 10),
        align: TextAlign.left,
        color: tie,
        size: 8,
      );
    }

    // The dimensions, inside the box: the column's width and depth.
    final dimPaint = Paint()
      ..color = dim
      ..strokeWidth = 0.7;
    final dimY = math.min(oy + colD + 16, box.bottom - 6);
    canvas.drawLine(Offset(ox, dimY), Offset(ox + colW, dimY), dimPaint);
    for (final x in [ox, ox + colW]) {
      canvas.drawLine(Offset(x, dimY - 3), Offset(x, dimY + 3), dimPaint);
    }
    _text(canvas, _n(design.columnWidthMm), Offset(ox + colW / 2, dimY + 8),
        size: 8.5);
    final dimX = math.max(ox - 14, box.left + 10);
    canvas.drawLine(Offset(dimX, oy), Offset(dimX, oy + colD), dimPaint);
    for (final y2 in [oy, oy + colD]) {
      canvas.drawLine(Offset(dimX - 3, y2), Offset(dimX + 3, y2), dimPaint);
    }
    _text(canvas, _n(design.columnDepthMm), Offset(dimX - 4, oy + colD / 2),
        align: TextAlign.right, size: 8.5);

    _text(canvas, '1:${_n(scaleDenominator)}', Offset(box.right - 4, box.top + 6),
        align: TextAlign.right, size: 8);
  }

  /// The anchorage at [scaleDenominator]: the column's face, the beam's bars in
  /// their cover, the bend and the leg at l_dh, dimensioned.
  void _drawAnchorage(Canvas canvas, Rect box, double scaleDenominator) {
    final k = 72 / 25.4 / scaleDenominator;
    final faceW = design.columnWidthMm * k;
    final depth = math.max(design.ldhMm, design.columnDepthMm * 0.9) * k;
    final beamDepth = design.beamDepthMm * k;

    final ox = box.left + (box.width - faceW) / 2;
    final oy = box.top + 30;

    // The column's face and the beam's end, hatched as a broken edge.
    final colRect = Rect.fromLTWH(ox, oy, faceW, math.min(depth, box.height - 60));
    canvas.drawRect(colRect, Paint()..color = ink.op(0.08));
    canvas.drawRect(
      colRect,
      Paint()
        ..color = ink
        ..strokeWidth = 1.0
        ..style = PaintingStyle.stroke,
    );

    final cover = 40 * k;
    final barR = math.max(1.6, design.phiBeamMm / 2 * k);
    final bend = math.max(4 * barR, 4.0);
    final bar = Paint()
      ..color = steel
      ..strokeWidth = math.max(1.6, design.phiBeamMm * k)
      ..style = PaintingStyle.stroke;

    // The top bar: in from the beam, across the column, bending down.
    final yTop = oy + cover + barR;
    final xEntry = colRect.right + 6;
    final xBend = ox + cover + barR + bend;
    // One path: the horizontal run, the quarter bend, the vertical leg. Drawn
    // as two lines it printed as a bar cut in half with a block beside it.
    final legBottom = math.min(yTop + design.ldhMm * k, colRect.bottom - 2);
    final path = Path()
      ..moveTo(xEntry, yTop)
      ..lineTo(xBend, yTop)
      ..arcToPoint(
        Offset(xBend - bend, yTop + bend),
        radius: Radius.circular(bend),
        clockwise: true,
      )
      ..lineTo(xBend - bend, legBottom);
    canvas.drawPath(path, bar);

    // The bottom bar, hooked up: the same detail, mirrored, because both faces
    // are read.
    final yBot = math.min(yTop + beamDepth - 2 * cover - 2 * barR, colRect.bottom - 20);
    final path2 = Path()
      ..moveTo(xEntry, yBot)
      ..lineTo(xBend, yBot)
      ..arcToPoint(
        Offset(xBend - bend, yBot - bend),
        radius: Radius.circular(bend),
        clockwise: false,
      )
      ..lineTo(xBend - bend, math.max(yBot - design.ldhMm * k, colRect.top + 2));
    canvas.drawPath(path2, bar);

    // The dimensions: the cover to the bar's surface, and the leg.
    final dimPaint = Paint()
      ..color = dim
      ..strokeWidth = 0.7;
    final cx = colRect.right + 14;
    canvas.drawLine(Offset(cx, oy), Offset(cx, yTop), dimPaint);
    for (final y2 in [oy, yTop]) {
      canvas.drawLine(Offset(cx - 3, y2), Offset(cx + 3, y2), dimPaint);
    }
    _text(canvas, 'c ${_n(40)}', Offset(cx + 6, (oy + yTop) / 2),
        align: TextAlign.left, size: 8);

    // The leg, on a leader outside the steel.
    final legX = xBend - bend - 8;
    canvas.drawLine(
      Offset(legX, yTop + bend),
      Offset(legX, legBottom),
      Paint()
        ..color = ink
        ..strokeWidth = 0.7,
    );
    _text(canvas, 'l_dh ${_n(design.ldhMm)}', Offset(legX - 4, (yTop + bend + legBottom) / 2),
        align: TextAlign.right, color: ink, size: 8.5);

    _text(canvas, '1:${_n(scaleDenominator)}', Offset(box.right - 4, box.top + 6),
        align: TextAlign.right, size: 8);
  }

  @override
  bool shouldRepaint(covariant JointDetailPainter old) =>
      old.design != design || old.t != t || old.governingText != governingText;
}
