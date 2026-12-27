/// The beam-column joint as a detail: the beam running into the column, its
/// bars hooked down the column's face, the ties in the joint zone, the
/// dimensions, and the sentence that says what governs the joint.
///
/// Carried onto the deck from the old app's influence/joint_detail_painter.dart.
/// The numbers are a JointDesign from engine/design/frame/joint_design.dart;
/// this painter computes none of them, and it prints the governing check
/// because that is the first thing an engineer asks about a joint.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/design/frame/joint_design.dart';
import '../report/arabic_shape.dart';
import '../theme/tokens.dart';

class JointDetailPainter extends CustomPainter {
  JointDetailPainter({
    required this.t,
    required this.design,
    required this.labelStyle,
    this.arabicStyle,
    this.governingText,
    this.notesText,
  });

  final AppTokens t;
  final JointDesign design;
  final TextStyle labelStyle;

  /// The face Arabic is set in, when the sheet is Arabic. A canvas carries no
  /// theme, and the Latin face has no Arabic glyph: a sentence drawn in it is a
  /// row of boxes.
  final TextStyle? arabicStyle;

  /// The two sentences at the foot, prepared by the caller in the sheet's own
  /// language. Null falls back to English built from the design, which is what
  /// a test or a quick look uses.
  final String? governingText;
  final String? notesText;

  Color get ink => t.text;
  Color get dim => t.muted;
  Color get steel => t.blue;
  Color get tie => t.violet;
  Color get accent => t.rose;

  void _text(
    Canvas canvas,
    String text,
    Offset at, {
    TextAlign align = TextAlign.center,
    Color? color,
    double? size,
  }) {
    // A sentence in Arabic is shaped and laid out right to left: the pdf
    // writer's problem is not this one - Flutter lays Arabic out correctly -
    // but the glyphs still have to come from the Arabic face, and the anchor
    // has to be the right edge, because the line reads from there.
    final arabic = RegExp(r'[\u0600-\u06FF]').hasMatch(text);
    final style = arabic
        ? (arabicStyle ?? labelStyle).copyWith(
            color: color ?? dim,
            fontSize: size ?? 9.5,
          )
        : labelStyle.copyWith(color: color ?? dim, fontSize: size ?? 9.5);
    final tp = TextPainter(
      text: TextSpan(text: arabic ? shapeArabic(text) : text, style: style),
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      textAlign: arabic ? TextAlign.right : align,
    )..layout();
    final dx = arabic || align == TextAlign.right
        ? at.dx - tp.width
        : (align == TextAlign.left ? at.dx : at.dx - tp.width / 2);
    tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
  }

  /// A line that fits the sheet: set at its own size when it fits, and scaled
  /// down to the width when it does not. A governing sentence is as long as the
  /// numbers in it, and a sentence that runs off the page says nothing.
  void _fitText(
    Canvas canvas,
    String text,
    Offset at, {
    required double maxWidth,
    required Color color,
    required double size,
  }) {
    final arabic = RegExp(r'[\u0600-\u06FF]').hasMatch(text);
    final style = arabic
        ? (arabicStyle ?? labelStyle).copyWith(color: color, fontSize: size)
        : labelStyle.copyWith(color: color, fontSize: size);
    var tp = TextPainter(
      text: TextSpan(text: arabic ? shapeArabic(text) : text, style: style),
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      textAlign: arabic ? TextAlign.right : TextAlign.left,
    )..layout();
    if (tp.width > maxWidth && tp.width > 0) {
      final k = maxWidth / tp.width;
      final smaller = style.copyWith(fontSize: size * k);
      tp = TextPainter(
        text: TextSpan(text: arabic ? shapeArabic(text) : text, style: smaller),
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
        textAlign: arabic ? TextAlign.right : TextAlign.left,
      )..layout();
    }
    tp.paint(canvas, Offset(at.dx - tp.width, at.dy - tp.height / 2));
  }

  static String _n(double v) {
    final r = v.roundToDouble();
    return (v - r).abs() < 0.05 ? r.toStringAsFixed(0) : v.toStringAsFixed(1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // The drawing is in millimetres, scaled to fit with room for the numbers
    // under it and the notes at the foot.
    // Room at the foot for two lines of writing under the drawing: the
    // numbers line and the governing line are the sheet's, not the drawing's,
    // and printed inside the frame they landed on the bars.
    const padTop = 18.0, padBottom = 78.0, padLeft = 54.0, padRight = 26.0;
    // The drawing's own extent: the column, plus the beam entering from the
    // right; the depth is the deeper of the two members. The hook is inside the
    // column, so it adds nothing to the height - an earlier fit added it and
    // halved the scale, leaving the detail in a corner of the frame.
    final modelW = design.columnWidthMm + design.beamDepthMm * 0.9;
    final modelH = math.max(design.columnDepthMm, design.beamDepthMm);
    final scale = math.min(
      (size.width - padLeft - padRight) / modelW,
      (size.height - padTop - padBottom) / modelH,
    );

    // Origin: the column's top-left corner, so the beam hangs off its right.
    final colW = design.columnWidthMm * scale;
    final colD = design.columnDepthMm * scale;
    final beamH = design.beamDepthMm * scale;
    final ox = padLeft;
    final oy = padTop + (size.height - padTop - padBottom - colD) / 2;

    final cover = 40 * scale;
    final barR = math.max(1.6, design.phiBeamMm / 2 * scale);

    // The beam is drawn first and the column over it: the beam runs into the
    // column, and a joint drawn the other way round is a beam passing in front
    // of it.
    final beamTop = oy + (colD - beamH) / 2;
    final beamRect = Rect.fromLTWH(
      ox + colW,
      beamTop,
      design.beamDepthMm * 0.9 * scale,
      beamH,
    );
    final columnRect = Rect.fromLTWH(ox, oy, colW, colD);
    for (final r in [beamRect, columnRect]) {
      canvas.drawRect(r, Paint()..color = ink.op(0.10));
      canvas.drawRect(
        r,
        Paint()
          ..color = ink
          ..strokeWidth = 1.2
          ..style = PaintingStyle.stroke,
      );
    }

    // The beam's bars: top and bottom, set in from the beam's face by the
    // cover measured to the bar's own surface, running into the column and
    // bending down it for the anchorage the code asks for.
    final barPaint = Paint()
      ..color = steel
      ..strokeWidth = math.max(1.4, design.phiBeamMm * scale)
      ..style = PaintingStyle.stroke;
    final ldh = design.ldhMm * scale;
    // The bend's radius: four diameters, which is what a bar bender sets.
    final bend = math.max(4 * barR, 3.0);
    for (final top in [true, false]) {
      final y = top
          ? beamTop + cover + barR
          : beamTop + beamH - cover - barR;
      // The bar starts inside the beam's own end, not at its face.
      final xStart = beamRect.right - cover - barR;
      final xEnd = ox + cover + barR;
      canvas.drawLine(Offset(xStart, y), Offset(xEnd, y), barPaint);
      // The knee: a quarter turn, then the vertical leg. A straight line down
      // is a bar cut off, not a hook.
      final down = top ? 1.0 : -1.0;
      final yHook = (y + down * ldh).clamp(oy + 2, oy + colD - 2);
      final yArc = down > 0 ? y + bend : y - bend;
      final arc = Rect.fromCircle(
        center: Offset(xEnd, yArc),
        radius: bend,
      );
      canvas.drawArc(
        arc,
        down > 0 ? math.pi : 0,
        down > 0 ? math.pi / 2 : -math.pi / 2,
        false,
        barPaint,
      );
      canvas.drawLine(
        Offset(xEnd - bend, yArc),
        Offset(xEnd - bend, yHook),
        barPaint,
      );
      // The bar's own mark, on the beam side, clear of the steel.
      _text(
        canvas,
        'Ø${_n(design.phiBeamMm)}',
        Offset(xStart - 4, y - 12),
        align: TextAlign.right,
        color: steel,
        size: 8.5,
      );
    }

    // The ties in the joint zone, at the spacing the clause allows: the first
    // at s/2 from the beam's face, then at s.
    final tiePaint = Paint()
      ..color = tie
      ..strokeWidth = math.max(1.0, design.phiTieMm * scale * 0.8);
    final tieStep = design.tieSpacingMm * scale;
    canvas.save();
    canvas.clipRect(columnRect.deflate(1));
    var y = oy + cover;
    var first = true;
    while (y < oy + colD - cover) {
      canvas.drawLine(
        Offset(ox + cover, y),
        Offset(ox + colW - cover, y),
        tiePaint,
      );
      y += first ? design.tieFirstMm * scale : tieStep;
      first = false;
    }
    canvas.restore();

    // The dimensions: the column's width, the beam's depth, the hook's length
    // and the tie spacing.
    final dimPaint = Paint()
      ..color = dim
      ..strokeWidth = 0.7;
    // Column width, under it.
    final dimY = oy + colD + 18;
    canvas.drawLine(Offset(ox, dimY), Offset(ox + colW, dimY), dimPaint);
    for (final x in [ox, ox + colW]) {
      canvas.drawLine(Offset(x, dimY - 4), Offset(x, dimY + 4), dimPaint);
    }
    _text(
      canvas,
      _n(design.columnWidthMm),
      Offset(ox + colW / 2, dimY + 10),
    );
    // Beam depth, on the beam's right.
    final bx = beamRect.right + 14;
    canvas.drawLine(Offset(bx, beamTop), Offset(bx, beamTop + beamH), dimPaint);
    for (final y2 in [beamTop, beamTop + beamH]) {
      canvas.drawLine(Offset(bx - 4, y2), Offset(bx + 4, y2), dimPaint);
    }
    _text(
      canvas,
      _n(design.beamDepthMm),
      Offset(bx + 14, beamTop + beamH / 2),
      align: TextAlign.left,
    );
    // The hook's length, outside the column on a leader: printed over the bars
    // it measures it read as a label on the steel, not on the dimension.
    final hookX = ox + cover + barR - bend;
    final hookTop = beamTop + cover + barR;
    final hookBottom = math.min(
      hookTop + design.ldhMm * scale,
      oy + colD - 2,
    );
    final leadX = ox - 12;
    final lead = Paint()
      ..color = accent
      ..strokeWidth = 0.7;
    canvas.drawLine(
      Offset(leadX, (hookTop + hookBottom) / 2),
      Offset(hookX, (hookTop + hookBottom) / 2),
      lead,
    );
    _text(
      canvas,
      'l_dh ${_n(design.ldhMm)}',
      Offset(leadX - 2, (hookTop + hookBottom) / 2),
      align: TextAlign.right,
      color: accent,
      size: 8.5,
    );
    // The tie spacing, above the column.
    _text(
      canvas,
      'ties Ø${_n(design.tiePhiMm)}×${design.tieLegs} @ ${_n(design.tieSpacingMm)}',
      Offset(ox + colW / 2, oy + colD + 46),
      color: tie,
      size: 8.5,
    );

    // What governs, at the foot: the sentence an engineer asks for first.
    _fitText(
      canvas,
      governingText ??
          'governed by: ${design.governs.label} — ${design.governsBecause}',
      Offset(size.width - 8, size.height - 40),
      maxWidth: size.width - 16,
      color: accent,
      size: 9,
    );
    _fitText(
      canvas,
      notesText ??
          'q_uj ${_n(design.qjuKN)} kN · capacity ${_n(design.capacityKN)} kN · '
              'A_j ${_n(design.ajMm2)} mm² · ties A_st ${_n(design.tieRequiredMm2)} mm²',
      Offset(size.width - 8, size.height - 18),
      maxWidth: size.width - 16,
      color: dim,
      size: 8.5,
    );
  }

  @override
  bool shouldRepaint(covariant JointDetailPainter old) =>
      old.design != design || old.t != t;
}
