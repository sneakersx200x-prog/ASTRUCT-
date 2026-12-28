import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'water_section_geometry.dart';

/// The water section, drawn: the concrete rectangle with its dimensions, the
/// cover the table asks for, the steel of 4-3-2-7 as the area its ratio means
/// on this section, and the stress of Eq [4-88] across the thickness against
/// the limit.
///
/// The section is what a bar-bender reads, so it is dimensioned and not
/// sketched: b, t and the cover are printed on dimension lines. The band on the
/// tension face is not a bar call - the engine has no bar design for a tank
/// wall, and a count invented here would be a design the app never made. It is
/// the area the clause's ratio means, and the caption says so.
///
/// The diagram is read from a zero line: the axis is stress, the vertical is
/// the thickness, the two ends of the line carry their own numbers with their
/// signs, and the limit is a distance from zero rather than a stray dashed line
/// at the edge of the page.
class WaterSectionPainter extends CustomPainter {
  WaterSectionPainter({
    required this.g,
    required this.t,
    required this.ar,
    this.fontFamily = 'Inter',
  });

  final WaterSectionGeometry g;
  final AppTokens t;

  /// The page's language: the labels are the reader's, the dimensions and the
  /// units stay Latin, because b, t, mm and N/mm2 are not words.
  final bool ar;
  final String fontFamily;

  String _t(String en, String arabic) => ar ? arabic : en;

  String _signed(double v) =>
      '${v >= 0 ? '+' : '\u2212'}${v.abs().toStringAsFixed(2)}';

  @override
  void paint(Canvas canvas, Size size) {
    if (g.bMm <= 0 || g.tMm <= 0) return;

    final Paint line = Paint()
      ..color = t.text
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final Paint thin = Paint()
      ..color = t.muted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8;
    final Paint dash = Paint()
      ..color = t.muted
      ..strokeWidth = 0.9;

    final double w = size.width;
    final double h = size.height;
    const double pad = 18;
    // The page is laid out before anything is drawn: the b dimension and its
    // number above, the captions and the limit dimension below, and the section
    // takes what is left. A drawing that scales to the whole page and then
    // writes its numbers off the edge is a drawing with numbers missing.
    const double topSpace = 30;
    const double bottomSpace = 64;
    final double column = (w - pad * 3) / 2;
    final double sectionCx = pad + column / 2;
    final double diagramCx = pad * 2 + column + column / 2;
    final double drawH = math.max(40, h - topSpace - bottomSpace);

    final double s = math.min((column - 52) / g.bMm, drawH / g.tMm);
    final double bw = g.bMm * s;
    final double th = g.tMm * s;
    final Rect rect = Rect.fromCenter(
      center: Offset(sectionCx, topSpace + drawH / 2),
      width: bw,
      height: th,
    );
    canvas.drawRect(rect, Paint()..color = t.surface);
    canvas.drawRect(rect, line);

    // The cover, drawn to scale and dimensioned inside the section: a cover
    // that is drawn and not written is a cover the reader measures.
    final double coverPx = math.min(g.coverMm * s, th * 0.2);
    final Rect band = Rect.fromLTRB(
      rect.left + 6,
      rect.bottom - coverPx,
      rect.right - 6,
      rect.bottom - coverPx + math.max(3, th * 0.02),
    );
    canvas.drawRect(band, Paint()..color = t.teal.withValues(alpha: 0.35));
    canvas.drawRect(band, thin);
    // The number sits above the band, not on it: a dimension written through
    // the steel it measures is a number nobody reads.
    _dimensionV(canvas, rect.left + 14, rect.bottom - coverPx, rect.bottom,
        'c = ${g.coverMm.toStringAsFixed(0)}', thin,
        labelDy: rect.bottom - coverPx - 13);

    // b along the top, t down the right.
    _dimensionH(canvas, rect.left, rect.right, rect.top - 10,
        'b = ${g.bMm.toStringAsFixed(0)}', thin);
    _dimensionV(canvas, rect.right + 14, rect.top, rect.bottom,
        't = ${g.tMm.toStringAsFixed(0)}', thin);

    _text(canvas, _t('tension face', 'وش الشد'),
        Offset(rect.left, rect.bottom + 8), t.muted, 9);
    _text(
      canvas,
      'As,min = ${g.minSteelAreaMm2.toStringAsFixed(0)} mm2 '
      '(${g.rhoMinPercent.toStringAsFixed(2)}%)',
      Offset(rect.left, rect.bottom + 20),
      t.text,
      9,
    );

    // ---- The stress diagram, read from zero -------------------------------
    //
    // Horizontal is stress, vertical is the thickness with the tension face at
    // the bottom, on the same band as the section so the two line up.
    final double axisX = diagramCx - column / 4;
    final double scale = (column / 2 - 40) / (g.scaleMax <= 0 ? 1 : g.scaleMax);
    final double limitX = axisX + g.limitStress * scale;

    // The zero line, named at both ends: a stress diagram without its zero is a
    // slope with no origin.
    canvas.drawLine(
        Offset(axisX, rect.top - 8), Offset(axisX, rect.bottom + 8), line);
    _text(canvas, '0', Offset(axisX - 15, rect.top - 10), t.muted, 9);
    _text(canvas, '0', Offset(axisX - 15, rect.bottom - 2), t.muted, 9);

    // The limit: a line and a distance from zero, not a stray dash.
    for (double y = rect.top - 8; y < rect.bottom + 8; y += 6) {
      canvas.drawLine(Offset(limitX, y),
          Offset(limitX, math.min(y + 3, rect.bottom + 8)), dash);
    }
    _dimensionH(canvas, axisX, limitX, rect.bottom + 48,
        'limit ${g.limitStress.toStringAsFixed(2)}', thin);

    // The demand across the thickness: the axial part plus the linear bending
    // part, so it is a straight line from one face to the other.
    final Offset topPoint = Offset(axisX + g.otherFiber * scale, rect.top);
    final Offset bottomPoint =
        Offset(axisX + g.tensionFiber * scale, rect.bottom);
    canvas.drawLine(
      topPoint,
      bottomPoint,
      Paint()
        ..color = t.text
        ..strokeWidth = 1.8,
    );
    canvas.drawCircle(topPoint, 2.4, Paint()..color = t.text);
    canvas.drawCircle(bottomPoint, 2.4, Paint()..color = t.text);

    // Each end carries its own number, with its sign: the top of the line is
    // compression and the bottom is tension, and a reader should not have to
    // know which end of a section is which to read a stress.
    _text(canvas, _signed(g.otherFiber),
        Offset(topPoint.dx + 6, topPoint.dy - 4), t.text, 9);
    _text(canvas, _signed(g.tensionFiber),
        Offset(bottomPoint.dx + 6, bottomPoint.dy - 12), t.text, 9);

    _text(
      canvas,
      _t('${(g.limitRatio * 100).toStringAsFixed(0)} % of the limit',
          '${(g.limitRatio * 100).toStringAsFixed(0)}٪ من الحد'),
      Offset(axisX - 15, rect.bottom + 8),
      t.muted,
      9,
    );
    _text(canvas, 'f_ct of Eq [4-88]', Offset(axisX - 15, rect.bottom + 20),
        t.muted, 9);
  }

  void _dimensionH(
      Canvas canvas, double x1, double x2, double y, String label, Paint p) {
    canvas.drawLine(Offset(x1, y), Offset(x2, y), p);
    canvas.drawLine(Offset(x1, y - 4), Offset(x1, y + 4), p);
    canvas.drawLine(Offset(x2, y - 4), Offset(x2, y + 4), p);
    final double mid = (x1 + x2) / 2;
    _text(canvas, label, Offset(mid - 30, y - 13), t.muted, 9,
        align: TextAlign.center, width: 60);
  }

  void _dimensionV(
    Canvas canvas,
    double x,
    double y1,
    double y2,
    String label,
    Paint p, {
    double? labelDy,
  }) {
    canvas.drawLine(Offset(x, y1), Offset(x, y2), p);
    canvas.drawLine(Offset(x - 4, y1), Offset(x + 4, y1), p);
    canvas.drawLine(Offset(x - 4, y2), Offset(x + 4, y2), p);
    _text(canvas, label, Offset(x + 5, labelDy ?? (y1 + y2) / 2 - 5), t.muted, 9);
  }

  void _text(
    Canvas canvas,
    String s,
    Offset at,
    Color color,
    double size, {
    TextAlign align = TextAlign.left,
    double? width,
  }) {
    final TextPainter tp = TextPainter(
      text: TextSpan(
        text: s,
        style: TextStyle(
          color: color,
          fontSize: size,
          fontFamily: fontFamily,
          height: 1.1,
        ),
      ),
      textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
      textAlign: align,
    )..layout(maxWidth: width ?? 220);
    tp.paint(canvas, at);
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
