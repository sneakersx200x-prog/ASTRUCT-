// The tie beam's section, as the page holds it: the rectangle and its two
// dimensions, and nothing else.
//
// This is a sketch and it says so. A tie beam has no clause of its own in the
// index this app carries (see the tie beam page), so there is no design to
// draw: no bars, no cover, no spacing. What is drawn here is what the engineer
// typed - b and h - and a section drawn from the numbers he entered is a
// picture of his input, not a result. The moment it printed a bar it would be
// a design drawn on a default, which is the defect this drawing exists to
// avoid.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'drawing_words.dart';

import '../theme/tokens.dart';

class TieBeamSketchPainter extends CustomPainter {
  TieBeamSketchPainter({
    required this.bMm,
    required this.hMm,
    required this.t,
    this.labelStyle,
  });

  /// The width and the depth as the page holds them. Null while a field is
  /// empty: the dimension is then drawn open, with no number, because a number
  /// nobody typed is not a dimension.
  final double? bMm;
  final double? hMm;

  final AppTokens t;
  final TextStyle? labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final TextStyle style = arabicReady(labelStyle).copyWith(
      fontSize: 11,
      color: t.muted,
    );
    final double pad = 34;
    final double availW = math.max(size.width - pad * 2, 10);
    final double availH = math.max(size.height - pad * 2, 10);
    final double b = (bMm ?? 0) > 0 ? bMm! : 1;
    final double h = (hMm ?? 0) > 0 ? hMm! : 1;
    // The section is drawn to its own proportions, never to a scale that would
    // only hold on paper.
    final double ratio = b / h;
    double w = availW, d = w / ratio;
    if (d > availH) {
      d = availH;
      w = d * ratio;
    }
    final Rect rect = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2),
      width: w,
      height: d,
    );

    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = t.text.op(0.85);
    canvas.drawRect(rect, line);
    canvas.drawRect(
      rect.deflate(math.min(6, math.min(w, d) / 4)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = t.text.op(0.25),
    );

    void label(String text, Offset at, {bool center = true}) {
      final TextPainter tp = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      tp.paint(
        canvas,
        center ? at - Offset(tp.width / 2, tp.height / 2) : at,
      );
    }

    // b across the top, h down the left, with the ticks a dimension carries.
    final Paint dim = Paint()
      ..color = t.blue.op(0.9)
      ..strokeWidth = 0.9;
    final double top = rect.top - 14;
    canvas.drawLine(Offset(rect.left, top), Offset(rect.right, top), dim);
    canvas.drawLine(Offset(rect.left, top - 4), Offset(rect.left, top + 4), dim);
    canvas.drawLine(Offset(rect.right, top - 4), Offset(rect.right, top + 4), dim);
    label(bMm == null ? 'b —' : 'b ${bMm!.round()}', Offset(rect.center.dx, top - 9));

    final double left = rect.left - 16;
    canvas.drawLine(Offset(left, rect.top), Offset(left, rect.bottom), dim);
    canvas.drawLine(Offset(left - 4, rect.top), Offset(left + 4, rect.top), dim);
    canvas.drawLine(Offset(left - 4, rect.bottom), Offset(left + 4, rect.bottom), dim);
    final TextPainter hTp = TextPainter(
      text: TextSpan(text: hMm == null ? 'h —' : 'h ${hMm!.round()}', style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    canvas.save();
    canvas.translate(left - 10, rect.center.dy);
    canvas.rotate(-math.pi / 2);
    hTp.paint(canvas, Offset(-hTp.width / 2, -hTp.height / 2));
    canvas.restore();
  }

  @override
  bool shouldRepaint(TieBeamSketchPainter old) =>
      old.bMm != bMm || old.hMm != hMm || old.t != t;
}
