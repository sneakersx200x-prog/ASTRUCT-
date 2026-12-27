// The building's elevation: the storeys, their heights, the slabs between them
// and the ground the frame stands on.
//
// One painter for every card that shows it. It was drawn inside the results
// page first; the dashboard's elevation card draws the same building, and two
// painters of one elevation are two drawings that drift. What the painter reads
// is the model's own floor count, storey height, slab thickness and the pad the
// footing design sized - nothing here is typed at the call site.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class StoreyElevationPainter extends CustomPainter {
  StoreyElevationPainter({
    required this.floors,
    required this.storeyM,
    required this.slabM,
    required this.padWidthM,
    required this.padThicknessM,
    required this.line,
    required this.faint,
    required this.ink,
    required this.accent,
    required this.surfaceTone,
  });

  final int floors;
  final double storeyM, slabM;

  /// The pad under the column, from the footing design. Null when no footing
  /// has been designed: the painter then draws no pad at all, because a pad
  /// drawn at a size nobody designed is a picture of a design that did not run.
  final double? padWidthM, padThicknessM;

  final Color line, faint, ink, accent, surfaceTone;

  @override
  void paint(Canvas canvas, Size size) {
    final int n = floors < 1 ? 1 : floors;
    final ground = size.height - 26;
    final top = 18.0;
    final bodyH = ground - top;
    final storeyPx = bodyH / n;
    // The section's scale: the frame takes what the card gives it.
    final frameW = size.width * 0.40;
    final left = size.width * 0.24;
    final right = left + frameW;

    final blue = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = accent;
    final inkFill = Paint()..color = ink.withValues(alpha: 0.82);
    final groundPaint = Paint()
      ..strokeWidth = 0.9
      ..color = faint.withValues(alpha: 0.75);

    void text(
      String t,
      Offset at,
      double px,
      Color c, {
      bool centre = false,
      FontWeight fw = FontWeight.w500,
    }) {
      final tp = TextPainter(
        text: TextSpan(
          text: t,
          style: TextStyle(
            fontFamily: 'Manrope',
            fontFamilyFallback: const ['NotoSansArabic'],
            fontSize: px,
            fontWeight: fw,
            color: c,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, centre ? at - Offset(tp.width / 2, tp.height / 2) : at);
    }

    // The storeys: a slab band at every floor and two columns of the frame
    // between them, each storey's height written beside it on its own line.
    final slabPx = math.max(3.0, slabM / storeyM * storeyPx);
    for (var i = 0; i < n; i++) {
      final yBottom = ground - storeyPx * i;
      final yTop = yBottom - storeyPx;
      canvas.drawLine(Offset(left + 4, yBottom), Offset(left + 4, yTop), blue);
      canvas.drawLine(Offset(right - 4, yBottom), Offset(right - 4, yTop), blue);
      canvas.drawRect(
        Rect.fromLTWH(left, yTop, frameW, slabPx),
        Paint()..color = accent.withValues(alpha: 0.30),
      );
      canvas.drawRect(Rect.fromLTWH(left, yTop, frameW, slabPx), blue);
      if (slabPx >= 6) {
        text(
          (slabM * 1000).round().toString(),
          Offset(left + frameW / 2, yTop + slabPx / 2),
          5.5,
          ink.withValues(alpha: 0.85),
          centre: true,
        );
      }
      text(
        'h ${storeyM.toStringAsFixed(2)}',
        Offset(left + frameW / 2, (yTop + yBottom) / 2),
        6.5,
        accent,
        centre: true,
      );
      final dimX = left - 16;
      canvas.drawLine(Offset(dimX, yTop), Offset(dimX, yBottom), blue);
      canvas.drawLine(Offset(dimX - 3, yTop), Offset(dimX + 3, yTop), blue);
      canvas.drawLine(Offset(dimX - 3, yBottom), Offset(dimX + 3, yBottom), blue);
      text(
        storeyM.toStringAsFixed(2),
        Offset(dimX - 19, (yTop + yBottom) / 2 - 3),
        6.5,
        accent,
      );
    }

    // The ground the section stands on.
    canvas.drawLine(Offset(left - 22, ground), Offset(right + 30, ground), groundPaint);

    // The pad under each column. With a designed pad it is drawn at its own
    // size and the size is written under it; with no design behind it the
    // drawing keeps the schematic pad it always drew and writes no size, so a
    // shape is never a claimed dimension.
    final bool sized = padWidthM != null && padThicknessM != null;
    final padW = sized
        ? (padWidthM! / 12.0 * frameW).clamp(frameW * 0.18, frameW * 0.55)
        : frameW * 0.26;
    final padH = sized
        ? (padThicknessM! / storeyM * storeyPx).clamp(7.0, storeyPx * 0.5)
        : 9.0;
    var wroteSize = false;
    for (final cx in <double>[left + 4.0, right - 4.0]) {
      final r = Rect.fromCenter(
        center: Offset(cx, ground + padH / 2),
        width: padW,
        height: padH,
      );
      canvas.drawRect(r, inkFill);
      canvas.drawRect(r, blue);
      if (sized && !wroteSize) {
        wroteSize = true;
        text(
          '${padWidthM!.toStringAsFixed(2)} × ${padThicknessM!.toStringAsFixed(2)}',
          Offset(cx, ground + padH + 3),
          6,
          faint,
          centre: true,
        );
      }
    }

    // The level of every floor, on the drawing's right.
    for (var i = 0; i <= n; i++) {
      final y = ground - storeyPx * i;
      text((i * storeyM).toStringAsFixed(2), Offset(right + 10, y + 1), 7, faint);
    }
    canvas.drawLine(Offset(left - 22, top), Offset(right + 30, top), blue);
    text(
      'FL ${(n * storeyM).toStringAsFixed(2)}',
      Offset(left - 22, top - 10),
      7.5,
      accent,
      fw: FontWeight.w700,
    );
  }

  @override
  bool shouldRepaint(StoreyElevationPainter old) =>
      old.floors != floors ||
      old.storeyM != storeyM ||
      old.slabM != slabM ||
      old.padWidthM != padWidthM ||
      old.padThicknessM != padThicknessM;
}
