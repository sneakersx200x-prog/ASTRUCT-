// The column as the inputs describe it, before any design has run.
//
// The page drew nothing until the design existed: a reader who opened the
// columns page on a project with a grid and no materials got a card saying
// «not computed» and no shape at all, so he could not tell a page that was
// waiting for him from a page that had nothing to show. The section here is the
// size the model holds and the cover the project states - no bars, because no
// bar has been chosen yet - and it says so under itself.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'drawing_words.dart';

class ColumnSketchPainter extends CustomPainter {
  const ColumnSketchPainter({
    required this.bMm,
    required this.hMm,
    required this.coverMm,
    required this.callLabel,
    required this.tokens,
    this.fontFamily = 'Inter',
  });

  final double bMm;
  final double hMm;
  final double? coverMm;

  /// The line under the section: the size, the cover, and what is still to
  /// come. A sketch that does not say it is a sketch is read as a design.
  final String callLabel;
  final AppTokens tokens;
  final String fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    if (bMm <= 0 || hMm <= 0 || size.width < 40 || size.height < 40) return;

    // The outline is the drawing, not a card edge: it is drawn in the text
    // colour and a weight heavier than a divider, because a reader takes the
    // column's shape off this line.
    final Paint outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = tokens.text;
    final Paint fill = Paint()..color = tokens.surfaceAlt;
    final Paint dashed = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = tokens.muted;

    const double lane = 30;
    final double callH = callLabel.isEmpty ? 0 : 24;
    final Rect box = Rect.fromLTRB(
      lane,
      10,
      size.width - 10,
      math.max(40, size.height - callH - 18),
    );
    final double scale = math.min(box.width / bMm, box.height / hMm);
    final double w = bMm * scale;
    final double h = hMm * scale;
    final Rect col = Rect.fromLTWH(
      box.left + (box.width - w) / 2,
      box.top + (box.height - h) / 2,
      w,
      h,
    );
    canvas.drawRect(col, fill);
    canvas.drawRect(col, outline);

    // The two centre lines, dash-dot across the face. A square with nothing in
    // it reads as a placeholder; a section with its axes reads as a column.
    final Paint axis = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = tokens.muted;
    final double dash = math.max(3.0, col.width / 22);
    for (double x = col.left; x < col.right; x += dash * 3) {
      canvas.drawLine(Offset(x, col.center.dy),
          Offset(math.min(x + dash, col.right), col.center.dy), axis);
    }
    for (double y = col.top; y < col.bottom; y += dash * 3) {
      canvas.drawLine(Offset(col.center.dx, y),
          Offset(col.center.dx, math.min(y + dash, col.bottom)), axis);
    }

    // The cover, as a line inside the face on the bars' centre line: the one
    // dimension a reader takes off a section before the bars are chosen.
    if (coverMm != null && coverMm! > 0 && coverMm! * scale < w / 2) {
      final double c = coverMm! * scale;
      final Rect inner = col.deflate(c);
      canvas.drawRect(inner, dashed);
    }

    // The two dimensions, with their numbers.
    final double dimY = col.bottom + 12;
    canvas.drawLine(Offset(col.left, dimY), Offset(col.right, dimY), outline);
    for (final double x in <double>[col.left, col.right]) {
      canvas.drawLine(Offset(x, dimY - 3), Offset(x, dimY + 3), outline);
    }
    // Above its own line: under it, the number landed on the call line below
    // the drawing and the two read as one garbled sentence.
    _text(canvas, '${bMm.round()}', Offset(col.center.dx, dimY - 8), 11.5,
        tokens.text, weight: FontWeight.w600);

    final double dimX = col.left - 14;
    canvas.drawLine(Offset(dimX, col.top), Offset(dimX, col.bottom), outline);
    for (final double y in <double>[col.top, col.bottom]) {
      canvas.drawLine(Offset(dimX - 3, y), Offset(dimX + 3, y), outline);
    }
    _text(canvas, '${hMm.round()}', Offset(dimX - 6, col.center.dy), 11.5,
        tokens.text, right: true, weight: FontWeight.w600);

    if (callLabel.isNotEmpty) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: callLabel,
          style: TextStyle(
            color: tokens.muted,
            fontSize: 10.5,
            fontFamily: fontFamily,
            fontFamilyFallback: kArabicFallback,
            height: 1.25,
          ),
        ),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
      )..layout(maxWidth: size.width - 8);
      tp.paint(canvas,
          Offset((size.width - tp.width) / 2, size.height - tp.height - 4));
    }
  }

  void _text(Canvas canvas, String s, Offset at, double size, Color color,
      {bool right = false, FontWeight? weight}) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
            color: color,
            fontSize: size,
            fontFamily: fontFamily,
            fontFamilyFallback: kArabicFallback,
            fontWeight: weight),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas,
        Offset(right ? at.dx - tp.width : at.dx - tp.width / 2, at.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(ColumnSketchPainter old) =>
      old.bMm != bMm || old.hMm != hMm || old.coverMm != coverMm ||
      old.callLabel != callLabel;
}
