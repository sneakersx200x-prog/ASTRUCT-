// A pile cap's plan: the pad, the piles under it, the column on it, and the
// three numbers a reader takes off it.
//
// The cap page printed a table of checks and no drawing, so the one member whose
// whole job is a shape - a pad over a group of piles - was read as a list of
// numbers. The plan is not the footing's plan with different words: a footing
// carries a mesh of bars across its whole area and a cap carries a group of
// piles at stated positions, so the drawing that shows a cap has to place piles
// and not a grid.
//
// Every number here is the engine's. The pile positions are `pileLayout` of the
// count the engineer entered, the diameter is his pile, the pad is the pad the
// design sized, and the cover is the cover the design ran on - a plan drawn on
// the app's own idea of where piles stand is a picture of a cap nobody designs.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// One pile: where it stands on the pad, as a fraction of each side, and its
/// diameter in millimetres.
class CapPile {
  const CapPile(this.fx, this.fy, this.diameterMm);

  final double fx, fy;
  final double diameterMm;
}

class PileCapPlanPainter extends CustomPainter {
  const PileCapPlanPainter({
    required this.lengthMm,
    required this.widthMm,
    required this.columnXMm,
    required this.columnYMm,
    required this.piles,
    required this.callLabel,
    required this.tokens,
    this.fontFamily = 'Inter',
  });

  final double lengthMm;
  final double widthMm;
  final double columnXMm;
  final double columnYMm;
  final List<CapPile> piles;

  /// The line under the plan: the piles, their diameter and the cover. Empty
  /// draws nothing, and the plan is the two dimensions alone.
  final String callLabel;
  final AppTokens tokens;
  final String fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    if (lengthMm <= 0 || widthMm <= 0) return;

    final Paint outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = tokens.borderStrong;
    final Paint fill = Paint()..color = tokens.surfaceAlt;
    final Paint pileInk = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = tokens.steel;

    // The paper the plan has to fit in: the pad, a dimension lane under it and
    // one on its right, and the call line at the bottom.
    const double left = 14;
    const double top = 10;
    const double right = 46;
    const double under = 26;
    const double call = 16;
    final double boxW = math.max(size.width - left - right, 40);
    final double boxH = math.max(size.height - top - under - call, 40);
    final double scale = math.min(boxW / lengthMm, boxH / widthMm);
    final double w = lengthMm * scale;
    final double h = widthMm * scale;
    final double ox = left + (boxW - w) / 2;
    final double oy = top + (boxH - h) / 2;

    // The pad.
    final Rect pad = Rect.fromLTWH(ox, oy, w, h);
    canvas.drawRect(pad, fill);
    canvas.drawRect(pad, outline);

    // The piles, at the engine's own positions.
    for (final CapPile p in piles) {
      final Offset c = Offset(ox + p.fx * w, oy + p.fy * h);
      final double r = math.max(p.diameterMm * scale / 2, 4.5);
      canvas.drawCircle(c, r, pileInk);
    }

    // The column, hatched so it reads as a column and not as a pile.
    final double cw = math.min(columnXMm * scale, w);
    final double ch = math.min(columnYMm * scale, h);
    final Rect column = Rect.fromCenter(
      center: pad.center,
      width: cw,
      height: ch,
    );
    // The column: a filled box with its outline. The hatch a sheet uses is a
    // pattern of lines; on a card four piles wide it is ink noise over the one
    // rectangle a reader has to find first.
    canvas.drawRect(column, Paint()..color = tokens.borderStrong.withValues(alpha: 0.18));
    canvas.drawRect(column, outline);

    // The pad's two dimensions, with the numbers on them.
    final double dimY = pad.bottom + 12;
    canvas.drawLine(Offset(pad.left, dimY), Offset(pad.right, dimY), outline);
    for (final double x in <double>[pad.left, pad.right]) {
      canvas.drawLine(Offset(x, dimY - 3), Offset(x, dimY + 3), outline);
    }
    _text('${lengthMm.round()}', 10, tokens.text, w + 8).paint(
      canvas,
      Offset(pad.center.dx - 20, dimY + 3),
    );

    final double dimX = pad.right + 14;
    canvas.drawLine(Offset(dimX, pad.top), Offset(dimX, pad.bottom), outline);
    for (final double y in <double>[pad.top, pad.bottom]) {
      canvas.drawLine(Offset(dimX - 3, y), Offset(dimX + 3, y), outline);
    }
    _text('${widthMm.round()}', 10, tokens.text, 60).paint(
      canvas,
      Offset(dimX + 5, pad.center.dy - 7),
    );

    // The column's own size, on its top edge.
    _text(
      '${columnXMm.round()} × ${columnYMm.round()}',
      9,
      tokens.muted,
      cw + 30,
    ).paint(canvas, Offset(column.center.dx - 24, column.top - 13));

    if (callLabel.trim().isNotEmpty) {
      // Directly under the dimension line, not at the bottom of the box: the
      // box is taller than the plan, so the line sat far below it, above the
      // page's first row of fields, and read as a field whose value had
      // escaped its box.
      _text(callLabel, 9.5, tokens.muted, size.width - 8)
          .paint(canvas, Offset(6, dimY + 18));
    }
  }

  TextPainter _text(String s, double size, Color color, double maxWidth) =>
      TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontSize: size,
            color: color,
            fontFamily: fontFamily,
            fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
          ),
        ),
        textDirection: TextDirection.rtl,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth);

  @override
  bool shouldRepaint(PileCapPlanPainter old) =>
      old.lengthMm != lengthMm ||
      old.widthMm != widthMm ||
      old.columnXMm != columnXMm ||
      old.columnYMm != columnYMm ||
      old.piles.length != piles.length ||
      old.callLabel != callLabel ||
      old.tokens != tokens;
}
