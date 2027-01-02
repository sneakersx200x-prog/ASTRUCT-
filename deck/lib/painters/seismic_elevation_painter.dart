// The building the base shear is for: its storeys, and the force on each.
//
// The seismic page printed the forces as rows of numbers, so the one thing the
// chapter is about - a force that grows with height and is summed into a base
// shear - was read as arithmetic in a table. A reader who sees the stack sees
// why the top storey's force is the smallest share of a big weight and why the
// base carries the sum.
//
// Every number is the engine's: the storey heights and the force at each level
// come from the run, and the base shear is the sum it computed, not one added
// up here.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'drawing_words.dart';

/// One level of the building: its height and the force the run put on it.
class SeismicLevel {
  const SeismicLevel({
    required this.level,
    required this.heightM,
    required this.forceKN,
    required this.shearKN,
  });

  final int level;
  final double heightM;
  final double forceKN;
  final double shearKN;
}

class SeismicElevationPainter extends CustomPainter {
  const SeismicElevationPainter({
    required this.levels,
    required this.baseShearKN,
    required this.callLabel,
    required this.tokens,
    this.fontFamily = 'Inter',
  });

  final List<SeismicLevel> levels;
  final double baseShearKN;

  /// The line under the drawing: the base shear, the weight and the period.
  final String callLabel;
  final AppTokens tokens;
  final String fontFamily;

  void _text(Canvas canvas, String s, Offset at, double size, Color color,
      {bool right = false, bool rtl = false}) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontFamily: fontFamily,
          fontFamilyFallback: kArabicFallback,
          height: 1.1,
        ),
      ),
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(right ? at.dx - tp.width : at.dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (levels.isEmpty || size.width < 60) return;

    final Paint outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = tokens.borderStrong;
    final Paint fill = Paint()..color = tokens.surfaceAlt;
    final Paint arrow = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = tokens.steel;
    final Paint ground = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = tokens.muted;
    final Color ink = tokens.muted;

    const double callH = 26;
    const double labelLane = 96; // the force arrows and their numbers
    final double bottom = size.height - (callLabel.isEmpty ? 6 : callH) - 22;
    final double top = 10;
    final double groundY = bottom;

    // The building stands at the right of the paper; the arrows point left,
    // which is where the numbers are read from.
    final double bW = math.min(78.0, size.width * 0.26);
    final double bx = size.width - bW - 8;
    final double totalH = levels.fold<double>(0, (double a, SeismicLevel l) => a + l.heightM);
    if (totalH <= 0) return;
    final double avail = groundY - top;
    final double scale = avail / totalH;

    final double maxForce = levels
        .map((SeismicLevel l) => l.forceKN)
        .fold<double>(0, math.max);

    double y = groundY;
    for (final SeismicLevel l in levels) {
      final double h = l.heightM * scale;
      final Rect r = Rect.fromLTWH(bx, y - h, bW, h);
      canvas.drawRect(r, fill);
      canvas.drawRect(r, outline);

      // The force at this level, drawn to its share of the largest one, with
      // its number: an arrow with no number is a picture of a direction.
      final double len = maxForce <= 0
          ? 0
          : (l.forceKN / maxForce) * (labelLane - 34);
      final double ay = r.top;
      canvas.drawLine(Offset(bx, ay), Offset(bx - 6 - len, ay), arrow);
      canvas.drawLine(
          Offset(bx - 6 - len, ay), Offset(bx - 12 - len, ay - 3), arrow);
      canvas.drawLine(
          Offset(bx - 6 - len, ay), Offset(bx - 12 - len, ay + 3), arrow);
      _text(
        canvas,
        'F${l.level} ${l.forceKN.toStringAsFixed(0)} kN',
        Offset(bx - 14 - len, ay - 8),
        9,
        ink,
        right: true,
      );
      y -= h;
    }

    // The ground the base shear is measured at.
    canvas.drawLine(Offset(bx - 16, groundY), Offset(bx + bW + 10, groundY), ground);
    // Under the ground line, inside the paper: printed to the right of the
    // building it ran off the canvas and read «V 1091» with the kN cut off.
    _text(canvas, 'V ${baseShearKN.toStringAsFixed(0)} kN',
        Offset(bx + bW, groundY + 10), 10.5, tokens.text, right: true);

    if (callLabel.isNotEmpty) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: callLabel,
          style: TextStyle(
            color: tokens.text,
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

  @override
  bool shouldRepaint(SeismicElevationPainter old) =>
      old.baseShearKN != baseShearKN ||
      old.callLabel != callLabel ||
      old.levels.length != levels.length ||
      (old.levels.isNotEmpty &&
          levels.isNotEmpty &&
          (old.levels.first.forceKN != levels.first.forceKN ||
              old.levels.last.forceKN != levels.last.forceKN));
}
