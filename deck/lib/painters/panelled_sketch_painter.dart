// The panelled floor as the page holds it: one panel, two spans, and the two
// beams that cross it. The share each beam takes comes from the ratio of the
// two spans, so the picture draws the spans and the beams and nothing the
// engine has not computed.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'drawing_words.dart';

import '../theme/tokens.dart';

class PanelledSketchPainter extends CustomPainter {
  PanelledSketchPainter({
    required this.shortSpanM,
    required this.longSpanM,
    required this.beamWidthMm,
    required this.t,
    this.labelStyle,
  });

  /// Null while the field is empty: the dimension is drawn open with a dash,
  /// because a number nobody typed is not a dimension.
  final double? shortSpanM;
  final double? longSpanM;
  final double? beamWidthMm;

  final AppTokens t;
  final TextStyle? labelStyle;

  /// The rectangle the panel was drawn in, on the last paint: the guard that
  /// asks whether a drawing is big enough has to ask the painter.
  Rect? drawnPlan;

  @override
  void paint(Canvas canvas, Size size) {
    final TextStyle style = arabicReady(labelStyle)
        .copyWith(fontSize: 11, color: t.muted);
    const double padL = 34, padR = 34, padT = 26, padB = 30;
    final double availW = math.max(size.width - padL - padR, 10);
    final double availH = math.max(size.height - padT - padB, 10);

    void label(String text, Offset at) {
      final TextPainter tp = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }

    final double s = (shortSpanM ?? 0) > 0 ? shortSpanM! : 1;
    final double l = (longSpanM ?? 0) > 0 ? longSpanM! : 1;
    final double k = math.min(availW / s, availH / l);
    final double w = s * k;
    final double h = l * k;
    final Rect plan = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2 + 2),
      width: w,
      height: h,
    );
    drawnPlan = plan;

    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = t.text.op(0.85);
    final Paint band = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = t.text.op(0.55);
    final Paint dim = Paint()
      ..color = t.blue.op(0.9)
      ..strokeWidth = 0.9;

    canvas.drawRect(plan, line);

    // The two beams, crossing at the middle of the panel. Their width is the
    // field's; a beam with no width typed is a line, and the card says so.
    // The width is in mm and the scale is pixels per metre: a band 250 mm wide
    // drawn with 250 times the scale is a band 6 m wide, which is the whole
    // card. The picture caught it; the arithmetic did not.
    final double bw = (beamWidthMm ?? 0) > 0 ? beamWidthMm! / 1000 * k : 0;
    if (bw > 0.5) {
      // The beam on the short span runs along the long one, and the other
      // crosses it: drawn as the two bands a reader sees in plan.
      canvas.drawRect(
        Rect.fromCenter(
            center: plan.center, width: bw, height: plan.height),
        band,
      );
      canvas.drawRect(
        Rect.fromCenter(center: plan.center, width: plan.width, height: bw),
        band,
      );
    } else {
      canvas.drawLine(plan.topCenter, plan.bottomCenter, band);
      canvas.drawLine(plan.centerLeft, plan.centerRight, band);
    }

    // The short span below, the long span at the right.
    final double yb = plan.bottom + 14;
    canvas.drawLine(Offset(plan.left, yb), Offset(plan.right, yb), dim);
    for (final double x in <double>[plan.left, plan.right]) {
      canvas.drawLine(Offset(x, yb - 4), Offset(x, yb + 4), dim);
    }
    label(shortSpanM == null ? 'Lx —' : 'Lx ${shortSpanM!.toStringAsFixed(2)} m',
        Offset(plan.center.dx, yb + 10));

    final double xr = plan.right + 16;
    canvas.drawLine(Offset(xr, plan.top), Offset(xr, plan.bottom), dim);
    for (final double y in <double>[plan.top, plan.bottom]) {
      canvas.drawLine(Offset(xr - 4, y), Offset(xr + 4, y), dim);
    }
    label(longSpanM == null ? 'Ly —' : 'Ly ${longSpanM!.toStringAsFixed(2)} m',
        Offset(xr, plan.center.dy - 8));

    // The beam width, at the top: the one number the two beams share.
    label(beamWidthMm == null ? 'b —' : 'b ${beamWidthMm!.round()}',
        Offset(plan.center.dx, plan.top - 10));
  }

  @override
  bool shouldRepaint(PanelledSketchPainter old) =>
      old.shortSpanM != shortSpanM ||
      old.longSpanM != longSpanM ||
      old.beamWidthMm != beamWidthMm ||
      old.t != t;
}
