import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../l10n/l10n.dart';
import 'drawing_words.dart';
import '../theme/tokens.dart';
import 'water_section_geometry.dart';

/// The water section, drawn: the concrete rectangle with its two dimensions and
/// its cover, the steel the clause asks for as a band on the tension face, and
/// the stress across the thickness against the limit of Eq [4-88].
///
/// The section is the thing a bar-bender reads, so it is drawn to scale and
/// dimensioned rather than sketched: b and t are printed on dimension lines and
/// the tension face is named. The band on the tension face is not a bar call -
/// the engine has no bar design for a tank wall, and a bar count invented here
/// would be a design the app never made. It is the area the code's ratio means
/// on this section, and the caption says so.
class WaterSectionPainter extends CustomPainter {
  WaterSectionPainter({
    required this.g,
    required this.t,
    this.fontFamily = 'Inter',
  });

  final WaterSectionGeometry g;
  final AppTokens t;

  final String fontFamily;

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
    final Paint fill = Paint()..color = t.surface;

    // The page is two columns: the section on the reading side, the stress
    // diagram beside it. Both share the vertical centre line, so the tension
    // face of the section is the same height as the tension end of the diagram.
    final double w = size.width;
    final double h = size.height;
    final double pad = 26;
    final double column = (w - pad * 3) / 2;
    final double sectionCx = pad + column / 2;
    final double diagramCx = pad * 2 + column + column / 2;

    // The section, to scale, inside its column.
    final double s = math.min(
      (column - 44) / g.bMm,
      (h - pad * 2 - 26) / g.tMm,
    );
    final double bw = g.bMm * s;
    final double th = g.tMm * s;
    final Rect rect = Rect.fromCenter(
      center: Offset(sectionCx, h / 2),
      width: bw,
      height: th,
    );
    canvas.drawRect(rect, fill);
    canvas.drawRect(rect, line);

    // The steel the clause asks for: a band inside the tension face, at the
    // cover the drawing prints. The band is the ratio's area, not bars.
    final double cover = math.min(40, th * 0.08);
    final Rect band = Rect.fromLTRB(
      rect.left + 6,
      rect.bottom - cover,
      rect.right - 6,
      rect.bottom - cover + math.max(4, th * 0.03),
    );
    canvas.drawRect(
      band,
      Paint()..color = t.teal.withValues(alpha: 0.35),
    );
    canvas.drawRect(band, thin);

    // b along the top, t down the right: dimension lines, so the numbers on the
    // drawing are the numbers of the section and not a caption somewhere else.
    _dimensionH(canvas, rect.left, rect.right, rect.top - 14,
        'b = ${g.bMm.toStringAsFixed(0)}', thin);
    _dimensionV(canvas, rect.right + 14, rect.top, rect.bottom,
        't = ${g.tMm.toStringAsFixed(0)}', thin);

    // The tension face, named, because which face the steel goes on is the
    // whole point of the section.
    _text(
      canvas,
      drawingText('tension face'),
      Offset(rect.left, rect.bottom + 4),
      t.muted,
      9,
      align: TextAlign.left,
    );
    _text(
      canvas,
      'As,min = ${g.minSteelAreaMm2.toStringAsFixed(0)} mm2 '
      '(${g.rhoMinPercent.toStringAsFixed(2)}%)',
      Offset(rect.left, rect.bottom + 17),
      t.text,
      9,
      align: TextAlign.left,
    );

    // The stress diagram: a vertical axis of thickness, and the stress across
    // it. The tension face is at the bottom on both columns.
    final double dx0 = diagramCx - 6;
    final double scaleX = (column / 2 - 26) / (g.scaleMax <= 0 ? 1 : g.scaleMax);
    canvas.drawLine(Offset(dx0, rect.top), Offset(dx0, rect.bottom), thin);

    // The limit: a vertical line the demand must not cross.
    final double limitX = dx0 + g.limitStress * scaleX;
    final Paint dash = Paint()
      ..color = t.muted
      ..strokeWidth = 0.9;
    for (double y = rect.top; y < rect.bottom; y += 6) {
      canvas.drawLine(Offset(limitX, y), Offset(limitX, math.min(y + 3, rect.bottom)), dash);
    }

    // The limit line, named: a line without its number is a line the reader
    // has to guess at, and the guess is what the drawing exists to remove.
    _text(
      canvas,
      'limit ${g.limitStress.toStringAsFixed(2)}',
      Offset(limitX - 18, rect.top - 14),
      t.muted,
      8,
      align: TextAlign.center,
      width: 40,
    );

    // The demand across the thickness: axial plus the linear bending part, so
    // the diagram is a straight line from one face to the other.
    final Path demand = Path()
      ..moveTo(dx0 + g.otherFiber * scaleX, rect.top)
      ..lineTo(dx0 + g.tensionFiber * scaleX, rect.bottom);
    canvas.drawPath(
      demand,
      Paint()
        ..color = t.text
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    _text(
      canvas,
      '${g.tensionFiber.toStringAsFixed(2)} / ${g.limitStress.toStringAsFixed(2)} N/mm2',
      Offset(dx0 + 4, rect.bottom + 4),
      t.text,
      9,
      align: TextAlign.left,
    );
    _text(
      canvas,
      drawingText('f_ct of Eq [4-88]'),
      Offset(dx0 + 4, rect.bottom + 17),
      t.muted,
      9,
      align: TextAlign.left,
    );
  }

  void _dimensionH(
      Canvas canvas, double x1, double x2, double y, String label, Paint p) {
    canvas.drawLine(Offset(x1, y), Offset(x2, y), p);
    canvas.drawLine(Offset(x1, y - 4), Offset(x1, y + 4), p);
    canvas.drawLine(Offset(x2, y - 4), Offset(x2, y + 4), p);
    _text(canvas, label, Offset((x1 + x2) / 2 - 22, y - 13), t.muted, 9,
        align: TextAlign.center, width: 44);
  }

  void _dimensionV(
      Canvas canvas, double x, double y1, double y2, String label, Paint p) {
    canvas.drawLine(Offset(x, y1), Offset(x, y2), p);
    canvas.drawLine(Offset(x - 4, y1), Offset(x + 4, y1), p);
    canvas.drawLine(Offset(x - 4, y2), Offset(x + 4, y2), p);
    _text(canvas, label, Offset(x + 4, (y1 + y2) / 2 - 6), t.muted, 9,
        align: TextAlign.left);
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
          // The Arabic labels are Arabic: Inter has no Arabic glyphs, and a
          // label handed to a font that cannot draw it prints a row of boxes -
          // the drawing was already in Arabic and read as empty squares.
          fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
          height: 1.1,
        ),
      ),
      textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
      textAlign: align,
    )..layout(maxWidth: width ?? 200);
    tp.paint(canvas, at);
  }

  @override
  bool shouldRepaint(WaterSectionPainter old) =>
      old.g.bMm != g.bMm ||
      old.g.tMm != g.tMm ||
      old.g.axialStress != g.axialStress ||
      old.g.bendingStress != g.bendingStress ||
      old.g.limitStress != g.limitStress ||
      old.g.rhoMinPercent != g.rhoMinPercent;
}
