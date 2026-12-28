import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'sheet_marks.dart';
import 'water_section_geometry.dart';

/// The water section, drawn: the marks and the labels the geometry built, put
/// on paper.
///
/// Nothing is laid out here. [WaterSectionGeometry] holds the page in
/// millimetres - the rectangle, the dimension lines, the stress diagram, every
/// label with its size and its width - and this class scales the paper to the
/// canvas and draws what it is given. A painter that decided its own layout
/// would be a second drawing of the same section, and the first time one of them
/// moved, the two would disagree.
class WaterSectionPainter extends CustomPainter {
  WaterSectionPainter({
    required this.g,
    required this.t,
    this.ar = false,
    this.fontFamily = 'Inter',
  });

  final WaterSectionGeometry g;
  final AppTokens t;

  /// The page's language: the words are the reader's, the dimensions and the
  /// units stay Latin, because b, t, mm and N/mm2 are not words.
  final bool ar;
  final String fontFamily;

  Color _ink(SheetInk ink) => switch (ink) {
    SheetInk.outline => t.text,
    SheetInk.thin => t.muted,
    SheetInk.band => t.teal.withValues(alpha: 0.35),
    SheetInk.mesh || SheetInk.hatch || SheetInk.bar => t.text,
  };

  double _weight(SheetInk ink) => switch (ink) {
    SheetInk.outline => 0.35,
    SheetInk.band => 0.25,
    _ => 0.2,
  };

  @override
  void paint(Canvas canvas, Size size) {
    if (g.paperW <= 0 || g.paperH <= 0) return;
    final double k = math.min(size.width / g.paperW, size.height / g.paperH);
    if (k <= 0) return;

    canvas.save();
    // The paper's origin at the middle of the canvas, so a drawing that is not
    // the canvas's shape sits in the middle instead of in a corner.
    canvas.translate(
      (size.width - g.paperW * k) / 2,
      (size.height - g.paperH * k) / 2,
    );
    canvas.scale(k);

    for (final SheetMark m in g.marks) {
      final Paint p = Paint()
        ..color = _ink(m.ink)
        ..strokeWidth = _weight(m.ink)
        ..style = m is SheetRect && m.ink == SheetInk.band
            ? PaintingStyle.fill
            : PaintingStyle.stroke;
      switch (m) {
        case SheetLine():
          canvas.drawLine(Offset(m.x1, m.y1), Offset(m.x2, m.y2), p);
        case SheetRect():
          canvas.drawRect(Rect.fromLTWH(m.x, m.y, m.w, m.h), p);
        case SheetCircle():
          canvas.drawCircle(
            Offset(m.cx, m.cy),
            m.r,
            m.filled ? (Paint()..color = _ink(m.ink)) : p,
          );
      }
    }

    for (final SheetLabel l in g.labels) {
      final ({double left, double top, double width, double height}) box =
          labelBoxMm(l, paperW: g.paperW);
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: l.text,
          style: TextStyle(
            color: t.text,
            fontSize: l.sizeMm,
            fontFamily: fontFamily,
            height: 1.0,
          ),
        ),
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        textAlign: switch (l.align) {
          SheetLabelAlign.bottomCentre || SheetLabelAlign.topCentre =>
            TextAlign.center,
          SheetLabelAlign.centreLeft => TextAlign.left,
          SheetLabelAlign.centreRight => TextAlign.right,
          SheetLabelAlign.centre => TextAlign.center,
        },
      )..layout(maxWidth: l.maxWidthMm);
      tp.paint(canvas, Offset(box.left, box.top));
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(WaterSectionPainter old) =>
      old.g.bMm != g.bMm ||
      old.g.tMm != g.tMm ||
      old.g.coverMm != g.coverMm ||
      old.g.axialStress != g.axialStress ||
      old.g.bendingStress != g.bendingStress ||
      old.g.limitStress != g.limitStress ||
      old.g.rhoMinPercent != g.rhoMinPercent ||
      old.ar != ar;
}
