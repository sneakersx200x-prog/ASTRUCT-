// The slab, as the page holds it: one strip of the panel, its thickness, and
// the two spans it covers.
//
// A sketch, and it says so. It draws the numbers the engineer typed and the
// spans the building gives; it draws no bar, no spacing and no depth, because
// those are the engine's answer and the engine has not run. A section drawn on
// a default is a picture of the app's guess, which is the defect this drawing
// exists to avoid.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'drawing_words.dart';

import '../theme/tokens.dart';

class SlabSketchPainter extends CustomPainter {
  SlabSketchPainter({
    required this.thicknessMm,
    required this.shortSpanM,
    required this.longSpanM,
    required this.t,
    this.labelStyle,
  });

  /// Null while the field is empty: the dimension is then drawn open with a
  /// dash, because a number nobody typed is not a dimension.
  final double? thicknessMm;
  final double? shortSpanM;
  final double? longSpanM;

  final AppTokens t;
  final TextStyle? labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final TextStyle style = arabicReady(labelStyle)
        .copyWith(fontSize: 11, color: t.muted);
    final double padX = 26, padTop = 34, padBottom = 30;
    final double availW = math.max(size.width - padX * 2, 10);
    final double availH = math.max(size.height - padTop - padBottom, 10);

    // The strip is the panel's short span long, and as deep as its thickness
    // is thick. Drawn to its own proportions, never to a paper scale: a strip
    // 5 m long and 200 mm deep is a line, and a line states nothing.
    final double tMm = (thicknessMm ?? 0) > 0 ? thicknessMm! : 1;
    final double spanMm = (shortSpanM ?? 0) > 0 ? shortSpanM! * 1000 : 1;
    final double ratio = spanMm / tMm;
    double w = availW;
    double d = w / ratio;
    final double maxDepth = availH * 0.6;
    if (d > maxDepth) {
      d = maxDepth;
      w = d * ratio;
      if (w > availW) {
        w = availW;
        d = w / ratio;
      }
    }
    final Rect strip = Rect.fromCenter(
      center: Offset(size.width / 2, size.height / 2 + 4),
      width: w,
      height: d,
    );

    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = t.text.op(0.85);
    canvas.drawRect(strip, line);
    // The panel's edges above the strip: two short walls, so the picture reads
    // as a slab between supports and not as a box.
    final Paint support = Paint()
      ..color = t.text.op(0.35)
      ..strokeWidth = 1.0;
    for (final double x in <double>[strip.left, strip.right]) {
      canvas.drawLine(Offset(x, strip.top), Offset(x, strip.top - 12), support);
    }

    final Paint dim = Paint()
      ..color = t.blue.op(0.9)
      ..strokeWidth = 0.9;

    void label(String text, Offset at) {
      final TextPainter tp = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }

    // Thickness, at the right end.
    final double xr = strip.right + 14;
    canvas.drawLine(Offset(xr, strip.top), Offset(xr, strip.bottom), dim);
    canvas.drawLine(Offset(xr - 4, strip.top), Offset(xr + 4, strip.top), dim);
    canvas.drawLine(Offset(xr - 4, strip.bottom), Offset(xr + 4, strip.bottom), dim);
    // Above the strip's right end, clear of both the line and the card's edge:
    // a dimension cut by an edge, or printed on the line it measures, is a
    // dimension the reader finishes from memory.
    label(thicknessMm == null ? 't —' : 't ${thicknessMm!.round()}',
        Offset(math.min(strip.right - 6, size.width - 34), strip.top - 13));

    // The short span along the strip.
    final double yb = strip.bottom + 18;
    canvas.drawLine(Offset(strip.left, yb), Offset(strip.right, yb), dim);
    canvas.drawLine(Offset(strip.left, yb - 4), Offset(strip.left, yb + 4), dim);
    canvas.drawLine(Offset(strip.right, yb - 4), Offset(strip.right, yb + 4), dim);
    label(shortSpanM == null ? 'Lx —' : 'Lx ${shortSpanM!.toStringAsFixed(2)} m',
        Offset(strip.center.dx, yb + 10));

    // The other span, named beside the strip: it is a direction, not a length
    // on this cut.
    label(longSpanM == null ? 'Ly —' : 'Ly ${longSpanM!.toStringAsFixed(2)} m',
        Offset(size.width / 2, 14));
  }

  @override
  bool shouldRepaint(SlabSketchPainter old) =>
      old.thicknessMm != thicknessMm ||
      old.shortSpanM != shortSpanM ||
      old.longSpanM != longSpanM ||
      old.t != t;
}
