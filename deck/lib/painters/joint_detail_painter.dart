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
import '../theme/tokens.dart';
import '../report/sheet_steps.dart';

class JointDetailPainter extends CustomPainter {
  JointDetailPainter({
    required this.t,
    required this.design,
    required this.labelStyle,
  });

  final AppTokens t;
  final JointDesign design;
  final TextStyle labelStyle;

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
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: labelStyle.copyWith(color: color ?? dim, fontSize: size ?? 9.5),
      ),
      textDirection: TextDirection.ltr,
      textAlign: align,
    )..layout();
    final dx = switch (align) {
      TextAlign.right => at.dx - tp.width,
      TextAlign.left => at.dx,
      _ => at.dx - tp.width / 2,
    };
    tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
  }

  static String _n(double v) {
    final r = v.roundToDouble();
    return (v - r).abs() < 0.05 ? r.toStringAsFixed(0) : v.toStringAsFixed(1);
  }

  @override
  void paint(Canvas canvas, Size size) {
    // The drawing is in millimetres, scaled to fit with room for the numbers
    // under it and the notes at the foot.
    const padTop = 18.0, padBottom = 52.0, padLeft = 54.0, padRight = 26.0;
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

    // The beam's bars: top and bottom, running into the column and hooking
    // down its face for the anchorage the code asks for.
    final barPaint = Paint()
      ..color = steel
      ..strokeWidth = math.max(1.4, design.phiBeamMm * scale)
      ..style = PaintingStyle.stroke;
    final ldh = design.ldhMm * scale;
    for (final y in [beamTop + cover, beamTop + beamH - cover]) {
      // Into the column, then down.
      final xEnd = ox + cover + barR;
      canvas.drawLine(Offset(beamRect.right - cover, y), Offset(xEnd, y), barPaint);
      final down = y < beamTop + beamH / 2 ? 1.0 : -1.0;
      final yHook = (y + down * ldh).clamp(oy + 2, oy + colD - 2);
      canvas.drawLine(Offset(xEnd, y), Offset(xEnd, yHook), barPaint);
      // The bar's own mark, on the beam side.
      _text(
        canvas,
        'Ø${_n(design.phiBeamMm)}',
        Offset(beamRect.right - cover - 16, y - 9),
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
    // The first tie sits at the design's own first spacing and the rest at the
    // tie spacing; either can be zero on a member whose ties are not set out,
    // and a zero step never ends. The walk is on the first step, and the ties
    // that follow are counted out on the same walk.
    final double firstStep = design.tieFirstMm * scale;
    final double runStep = firstStep > 0 ? firstStep : tieStep;
    for (final double y in stepsAcrossOrNone(
        from: oy + cover,
        to: oy + colD - cover,
        step: runStep,
    )) {
      canvas.drawLine(
        Offset(ox + cover, y),
        Offset(ox + colW - cover, y),
        tiePaint,
      );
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
    // The hook's length, inside the column.
    _text(
      canvas,
      'l_dh ${_n(design.ldhMm)}',
      Offset(ox + colW - 4, oy + colD - 8),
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
    _text(
      canvas,
      'governed by: ${design.governs.label} — ${design.governsBecause}',
      Offset(size.width - 8, size.height - 30),
      align: TextAlign.right,
      color: accent,
      size: 9,
    );
    _text(
      canvas,
      'q_uj ${_n(design.qjuKN)} kN · capacity ${_n(design.capacityKN)} kN · '
      'A_j ${_n(design.ajMm2)} mm² · ties A_st ${_n(design.tieRequiredMm2)} mm²',
      Offset(size.width - 8, size.height - 14),
      align: TextAlign.right,
      size: 8.5,
    );
  }

  @override
  bool shouldRepaint(covariant JointDetailPainter old) =>
      old.design != design || old.t != t;
}
