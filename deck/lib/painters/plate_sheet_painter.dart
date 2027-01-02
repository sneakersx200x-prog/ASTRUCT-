// A composed plate drawn on the screen.
//
// The plate set is written as primitives in paper millimetres by the same
// emitter the PDF and the DXF are written from, so the picture on the screen is
// the sheet that gets exported and not a second drawing of it. A page that
// shows a summary table of plates and never the plate itself leaves the reader
// to take the set on faith; this paints the sheet.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../plate_kernel/plate_kernel.dart';
import 'drawing_words.dart';

/// One composed sheet, scaled to fit the space it is given.
class PlateSheetPainter extends CustomPainter {
  PlateSheetPainter({
    required this.prims,
    required this.paperWidthMm,
    required this.paperHeightMm,
    required this.ink,
    required this.paperColor,
    this.fontFamily,
  });

  /// The face the sheet's words print in. Null is the harness's own, which has
  /// no glyphs at all: a page that paints boxes is not a page that prints.
  final String? fontFamily;

  /// The sheet's primitives, in paper millimetres with the origin at the
  /// bottom left corner.
  final List<Prim> prims;
  final double paperWidthMm;
  final double paperHeightMm;
  final Color ink;
  final Color paperColor;

  /// The scale the sheet is drawn at for a widget of [size]: millimetres of
  /// paper per pixel of screen, and the offset that centres the sheet.
  ({double scale, Offset origin}) fit(Size size) {
    if (paperWidthMm <= 0 || paperHeightMm <= 0) {
      return (scale: 1, origin: Offset.zero);
    }
    final double scale = math.min(
      size.width / paperWidthMm,
      size.height / paperHeightMm,
    );
    final double w = paperWidthMm * scale;
    final double h = paperHeightMm * scale;
    return (
      scale: scale,
      origin: Offset((size.width - w) / 2, (size.height - h) / 2),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ({double scale, Offset origin}) f = fit(size);
    if (f.scale <= 0) return;
    canvas.drawRect(Offset.zero & size, Paint()..color = paperColor);
    canvas.save();
    canvas.translate(f.origin.dx, f.origin.dy);
    canvas.scale(f.scale, f.scale);
    // The paper's own origin is its bottom left corner; the canvas counts from
    // the top, so every y is mirrored about the sheet's height.
    canvas.translate(0, paperHeightMm);
    canvas.scale(1, -1);

    final Paint stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final Paint fill = Paint()..color = ink;

    for (final Prim p in prims) {
      switch (p.kind) {
        case PrimKind.line:
          if (p.pts.length < 2) break;
          stroke.strokeWidth = math.max(p.weightMm, 0.08);
          if (p.lineType.dashPatternMm.isEmpty) {
            final Path path = Path()
              ..moveTo(p.pts.first.x, p.pts.first.y);
            for (final Pt q in p.pts.skip(1)) {
              path.lineTo(q.x, q.y);
            }
            canvas.drawPath(path, stroke);
          } else {
            final List<double> dash = p.lineType.dashPatternMm;
            for (var i = 0; i + 1 < p.pts.length; i++) {
              _dashed(canvas, p.pts[i], p.pts[i + 1], dash, stroke);
            }
          }
        case PrimKind.fill:
          if (p.pts.length < 3) break;
          final Path path = Path()..moveTo(p.pts.first.x, p.pts.first.y);
          for (final Pt q in p.pts.skip(1)) {
            path.lineTo(q.x, q.y);
          }
          path.close();
          canvas.drawPath(path, fill);
        case PrimKind.circle:
          if (p.center == null) break;
          stroke.strokeWidth = math.max(p.weightMm, 0.08);
          canvas.drawCircle(
            Offset(p.center!.x, p.center!.y),
            p.radiusMm,
            stroke,
          );
        case PrimKind.arc:
          if (p.center == null) break;
          stroke.strokeWidth = math.max(p.weightMm, 0.08);
          canvas.drawArc(
            Rect.fromCircle(
              center: Offset(p.center!.x, p.center!.y),
              radius: p.radiusMm,
            ),
            -p.startDeg * math.pi / 180,
            -p.sweepDeg * math.pi / 180,
            false,
            stroke,
          );
        case PrimKind.text:
          _text(canvas, p);
      }
    }
    canvas.restore();
  }

  /// A word at its printed height, in paper millimetres: the canvas is already
  /// scaled, so the size here is the size on the paper.
  void _text(Canvas canvas, Prim p) {
    final String? s = p.text;
    if (s == null || s.isEmpty || p.at == null) return;
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: ink,
          fontSize: p.heightMm,
          height: 1,
          fontFamily: fontFamily,
          fontFamilyFallback: kArabicFallback,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final double x = switch (p.align) {
      HAlign.left => 0,
      HAlign.center => -tp.width / 2,
      HAlign.right => -tp.width,
    };
    final double y = switch (p.valign) {
      VAlign.baseline => -tp.height,
      VAlign.bottom => -tp.height,
      VAlign.middle => -tp.height / 2,
      VAlign.top => 0,
    };
    canvas.save();
    canvas.translate(p.at!.x, p.at!.y);
    // The sheet's y is mirrored; a word is not. Flip it back so it reads.
    canvas.scale(1, -1);
    canvas.translate(x, -y - tp.height);
    tp.paint(canvas, Offset.zero);
    canvas.restore();
  }

  void _dashed(Canvas canvas, Pt a, Pt b, List<double> pattern, Paint paint) {
    final double dx = b.x - a.x;
    final double dy = b.y - a.y;
    final double length = math.sqrt(dx * dx + dy * dy);
    if (length <= 0) return;
    final double ux = dx / length;
    final double uy = dy / length;
    var t = 0.0;
    var i = 0;
    // A pattern entry of zero does not move the walk, so it ends it: a line
    // drawn forever is worse than a line that stops where its pattern does.
    var guard = 0;
    while (t < length && guard++ < 4096) {
      final double step = pattern[i % pattern.length];
      if (!(step > 0)) break;
      final double end = math.min(t + step, length);
      if (i.isEven) {
        canvas.drawLine(
          Offset(a.x + ux * t, a.y + uy * t),
          Offset(a.x + ux * end, a.y + uy * end),
          paint,
        );
      }
      t = end;
      i++;
    }
  }

  @override
  bool shouldRepaint(PlateSheetPainter old) =>
      old.prims != prims ||
      old.paperWidthMm != paperWidthMm ||
      old.paperHeightMm != paperHeightMm ||
      old.ink != ink;
}
