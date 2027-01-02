// A wall's face and its thickness, with the bars the design put in it.
//
// The walls page printed rows of numbers and no drawing, so the member the
// engineer details by hand - a wall with a bar each way and a bundle at its
// ends - was read as a list. A wall is not a column section rotated: its steel
// is a mesh over a face with concentrated bars at the ends, and a section
// through it shows a thickness and two bars, not what the fixer builds.
//
// Every number is the engine's: the thickness and the height the model holds,
// the cover, the bar diameters and spacings the design chose, and the end bars
// it counted. A drawing on the app's own idea of a wall is a picture of a wall
// nobody designs.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'drawing_words.dart';

class WallSectionPainter extends CustomPainter {
  const WallSectionPainter({
    required this.thicknessMm,
    required this.heightMm,
    required this.lengthMm,
    required this.coverMm,
    required this.verticalDiaMm,
    required this.verticalSpacingMm,
    required this.horizontalDiaMm,
    required this.horizontalSpacingMm,
    required this.endBarDiaMm,
    required this.endBarCount,
    required this.callLabel,
    required this.tokens,
    this.fontFamily = 'Inter',
  });

  final double thicknessMm;
  final double heightMm;
  final double lengthMm;
  final double coverMm;
  final double verticalDiaMm;
  final double verticalSpacingMm;
  final double horizontalDiaMm;
  final double horizontalSpacingMm;
  final double endBarDiaMm;
  final int endBarCount;

  /// The line under the drawing: thickness, cover, both bars and the ends.
  final String callLabel;
  final AppTokens tokens;
  final String fontFamily;

  void _text(Canvas canvas, String s, Offset at, double size, Color color,
      {bool right = false, bool centre = false}) {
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
      textDirection: TextDirection.ltr,
      textAlign: TextAlign.center,
    )..layout();
    double dx = at.dx;
    if (right) dx -= tp.width;
    if (centre) dx -= tp.width / 2;
    tp.paint(canvas, Offset(dx, at.dy - tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (thicknessMm <= 0 || heightMm <= 0) return;

    final Paint outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = tokens.borderStrong;
    final Paint face = Paint()..color = tokens.surfaceAlt;
    final Paint steel = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1
      ..color = tokens.steel;
    final Paint ends = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..color = tokens.steel;
    final Paint dim = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = tokens.muted;
    final Color ink = tokens.muted;

    const double lane = 30; // the height dimension on the left
    const double plan = 40; // the thickness strip under the face
    final double callH = callLabel.isEmpty ? 0 : 26;

    final double top = 12;
    final double bottom = size.height - callH - plan - 8;
    final Rect box = Rect.fromLTRB(lane, top, size.width - 10, bottom);
    if (box.width < 30 || box.height < 30) return;

    // The face keeps the wall's own proportion, so a long wall reads as long.
    final double mmW = math.min(lengthMm, 4000);
    final double scale = math.min(box.width / mmW, box.height / heightMm);
    final double w = mmW * scale;
    final double h = heightMm * scale;
    // Centred on the paper it was given: a face parked against one edge leaves
    // the card's own width looking like an accident.
    final Rect wall = Rect.fromLTWH(
      box.left + (box.width - w) / 2,
      box.top,
      w,
      h,
    );
    canvas.drawRect(wall, face);
    canvas.drawRect(wall, outline);

    // The mesh: vertical bars across the face, horizontal bars up it. Only the
    // bars that fall on the face are drawn, so a spacing finer than the paper
    // does not turn the wall into a block of ink.
    final double inner = math.max(1.0, coverMm * scale);
    final Rect inner_ = wall.deflate(inner);
    if (inner_.width > 4 && inner_.height > 4) {
      final int nV = math.min(
          40, math.max(1, ((mmW - 2 * coverMm) / math.max(1, verticalSpacingMm)).floor()));
      for (int i = 1; i < nV; i++) {
        final double x = inner_.right -
            (inner_.width) * i / nV;
        canvas.drawLine(
            Offset(x, inner_.top), Offset(x, inner_.bottom), steel);
      }
      final int nH = math.min(
          60,
          math.max(
              1,
              ((heightMm - 2 * coverMm) / math.max(1, horizontalSpacingMm))
                  .floor()));
      for (int i = 1; i < nH; i++) {
        final double y = inner_.top + inner_.height * i / nH;
        canvas.drawLine(
            Offset(inner_.left, y), Offset(inner_.right, y), steel);
      }
    }

    // The ends: the concentrated bars the design counted, drawn thick because
    // they are a different bar from the mesh, not a denser part of it.
    if (endBarCount > 0 && inner_.width > 8) {
      final double span = math.min(inner_.width * 0.16, 26);
      for (int e = 0; e < 2; e++) {
        for (int i = 0; i < endBarCount; i++) {
          final double x = e == 0
              ? inner_.right - span + span * i / math.max(1, endBarCount)
              : inner_.left + span - span * i / math.max(1, endBarCount);
          canvas.drawLine(
              Offset(x, inner_.top), Offset(x, inner_.bottom), ends);
        }
      }
    }

    // The height, on the left, with its number.
    final double dx = wall.left - 14;
    canvas.drawLine(Offset(dx, wall.top), Offset(dx, wall.bottom), dim);
    canvas.drawLine(Offset(dx - 4, wall.top), Offset(wall.left - 2, wall.top), dim);
    canvas.drawLine(
        Offset(dx - 4, wall.bottom), Offset(wall.left - 2, wall.bottom), dim);
    _text(canvas, '${heightMm.toStringAsFixed(0)}', Offset(dx - 6, wall.center.dy),
        10, ink,
        right: true);

    // The thickness, as a strip of the wall seen from above: the one dimension
    // a face cannot show.
    final double stripW = math.min(120.0, wall.width);
    final Rect strip = Rect.fromLTWH(
      wall.center.dx - stripW / 2,
      wall.bottom + 16,
      stripW,
      math.max(10.0, math.min(plan - 18, thicknessMm * 0.06)),
    );
    canvas.drawRect(strip, face);
    canvas.drawRect(strip, outline);
    canvas.drawLine(
        Offset(strip.left + 3, strip.top + 3),
        Offset(strip.right - 3, strip.top + 3),
        steel);
    canvas.drawLine(
        Offset(strip.left + 3, strip.bottom - 3),
        Offset(strip.right - 3, strip.bottom - 3),
        steel);
    _text(
        canvas,
        't ${thicknessMm.toStringAsFixed(0)}',
        Offset(strip.left - 6, strip.center.dy),
        10,
        ink,
        right: true);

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
      tp.paint(canvas, Offset((size.width - tp.width) / 2, size.height - tp.height - 4));
    }
  }

  @override
  bool shouldRepaint(WallSectionPainter old) =>
      old.thicknessMm != thicknessMm ||
      old.heightMm != heightMm ||
      old.lengthMm != lengthMm ||
      old.coverMm != coverMm ||
      old.verticalDiaMm != verticalDiaMm ||
      old.verticalSpacingMm != verticalSpacingMm ||
      old.horizontalDiaMm != horizontalDiaMm ||
      old.horizontalSpacingMm != horizontalSpacingMm ||
      old.endBarDiaMm != endBarDiaMm ||
      old.endBarCount != endBarCount ||
      old.callLabel != callLabel;
}
