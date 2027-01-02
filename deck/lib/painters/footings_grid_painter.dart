// The footings as the grid describes them, when there is no pad to draw yet.
//
// The page opened on nothing for a project whose footing design produced no
// pads: the soil card, the checks, and no shape at all, so a reader could not
// tell a page waiting for him from a page with nothing on it. This is the one
// drawing that exists before any design - the plan of the columns the footings
// will stand under, with the bay lengths a reader takes off it.
//
// It draws no pad, because no pad has been sized: a footing drawn at a size
// nobody computed is a picture of a footing that is not on this project.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'drawing_words.dart';

class FootingsGridPainter extends CustomPainter {
  const FootingsGridPainter({
    required this.xSpansM,
    required this.ySpansM,
    required this.columnMm,
    required this.callLabel,
    required this.tokens,
    this.fontFamily = 'Inter',
  });

  final List<double> xSpansM;
  final List<double> ySpansM;

  /// The column's side, in millimetres: the square drawn at each intersection.
  final double columnMm;

  /// The line under the plan, saying which inputs drew it.
  final String callLabel;
  final AppTokens tokens;
  final String fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    final double totalX = xSpansM.fold(0.0, (double a, double b) => a + b);
    final double totalY = ySpansM.fold(0.0, (double a, double b) => a + b);
    if (totalX <= 0 || totalY <= 0 || size.width < 80 || size.height < 80) {
      return;
    }

    final Paint outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = tokens.text;
    final Paint faint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = tokens.muted;
    final Paint columnFill = Paint()..color = tokens.surfaceAlt;

    const double lane = 30;
    final double callH = callLabel.isEmpty ? 0 : 24;
    final Rect box = Rect.fromLTRB(
      lane,
      12,
      size.width - 12,
      math.max(60, size.height - callH - 16),
    );
    final double scale = math.min(box.width / totalX, box.height / totalY);
    final double w = totalX * scale;
    final double h = totalY * scale;
    final Rect plan = Rect.fromLTWH(
      box.left + (box.width - w) / 2,
      box.top + (box.height - h) / 2,
      w,
      h,
    );

    canvas.drawRect(plan, outline);

    // The grid lines, so the bays read as bays and not as one open floor.
    double x = plan.left;
    for (final double s in xSpansM) {
      x += s * scale;
      canvas.drawLine(Offset(x, plan.top), Offset(x, plan.bottom), faint);
    }
    double y = plan.top;
    for (final double s in ySpansM) {
      y += s * scale;
      canvas.drawLine(Offset(plan.left, y), Offset(plan.right, y), faint);
    }

    // The columns, at the intersections: the squares the footings stand under.
    final double c = (columnMm / 1000) * scale;
    for (int i = 0; i <= xSpansM.length; i++) {
      final double cx = plan.left + (i == 0
          ? 0
          : xSpansM.take(i).fold(0.0, (double a, double b) => a + b) * scale);
      for (int j = 0; j <= ySpansM.length; j++) {
        final double cy = plan.top + (j == 0
            ? 0
            : ySpansM.take(j).fold(0.0, (double a, double b) => a + b) * scale);
        final Rect sq = Rect.fromCenter(
          center: Offset(cx, cy),
          width: c.clamp(4.0, 1e6),
          height: c.clamp(4.0, 1e6),
        );
        canvas.drawRect(sq, columnFill);
        canvas.drawRect(sq, outline);
      }
    }

    // The two overall dimensions, with their numbers: the plan says how big the
    // building is even before it says how big a pad is.
    final double dimY = plan.bottom + 12;
    canvas.drawLine(Offset(plan.left, dimY), Offset(plan.right, dimY), outline);
    for (final double x0 in <double>[plan.left, plan.right]) {
      canvas.drawLine(Offset(x0, dimY - 3), Offset(x0, dimY + 3), outline);
    }
    _text(canvas, _num(totalX), Offset(plan.center.dx, dimY - 9), 11.5,
        tokens.text, weight: FontWeight.w600);

    final double dimX = plan.left - 14;
    canvas.drawLine(Offset(dimX, plan.top), Offset(dimX, plan.bottom), outline);
    for (final double y0 in <double>[plan.top, plan.bottom]) {
      canvas.drawLine(Offset(dimX - 3, y0), Offset(dimX + 3, y0), outline);
    }
    _text(canvas, _num(totalY), Offset(dimX - 6, plan.center.dy), 11.5,
        tokens.text, right: true, weight: FontWeight.w600);

    if (callLabel.isNotEmpty) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: callLabel,
          style: TextStyle(
            color: tokens.muted,
            fontSize: 12,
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

  static String _num(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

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
    tp.paint(
        canvas,
        Offset(
            right ? at.dx - tp.width : at.dx - tp.width / 2, at.dy - tp.height / 2));
  }

  @override
  bool shouldRepaint(FootingsGridPainter old) =>
      old.columnMm != columnMm ||
      old.callLabel != callLabel ||
      old.xSpansM.join(',') != xSpansM.join(',') ||
      old.ySpansM.join(',') != ySpansM.join(',');
}
