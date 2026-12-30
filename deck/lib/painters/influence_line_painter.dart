/// An influence line, drawn as a drawing and not as a chart.
///
/// The engine (`engine/design/frame/influence_line.dart`) produces the numbers:
/// one unit load travelling the span, and the reaction / shear / moment it
/// produces at one place. This painter draws one of those lines over the beam
/// that produced it - the supports where they are, the span dimensioned, the
/// ordinates written on the peaks - so a reader can measure it with a rule.
///
/// It computes none of the values. It does decide what a drawing needs beyond a
/// polyline: the beam it belongs to, the zero axis it is measured from, and the
/// two numbers that matter, each written where it happens.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/design/frame/beam_model.dart';
import '../engine/design/frame/influence_line.dart';
import '../report/arabic_shape.dart';
import '../theme/tokens.dart';
import 'drawing_words.dart';

/// The smallest a number is set at, in points on the sheet.
const double kInfluenceMinTextPt = 7;

class InfluenceLinePainter extends CustomPainter {
  InfluenceLinePainter({
    required this.t,
    required this.model,
    required this.line,
    this.title,
    this.labelStyle,
    this.arabicStyle,
    this.ordinateUnit = '',
    this.sectionX,
  });

  final AppTokens t;
  final BeamModel model;
  final InfluenceLine line;

  /// The view's heading, in the sheet's language, from the dictionary.
  final String? title;
  final TextStyle? labelStyle;
  final TextStyle? arabicStyle;

  /// What the ordinates are counted in - 'm' for a moment per unit load, ''
  /// for a bare ratio.
  final String ordinateUnit;

  /// Where the section sits, in metres from the left end, when the line is the
  /// influence on a section. It is marked on the beam and dimensioned from the
  /// left support: a label in the corner does not put the section anywhere.
  final double? sectionX;

  Color get ink => t.text;
  Color get dim => t.muted;

  static bool _isArabic(String s) => RegExp(r'[\u0600-\u06FF]').hasMatch(s);

  static String _n(double v) {
    final a = v.abs();
    if (a < 1e-9) return '0';
    if (a >= 100) return v.toStringAsFixed(0);
    if (a >= 1) return v.toStringAsFixed(2);
    return v.toStringAsFixed(3);
  }

  /// The two points a reader needs: where the line peaks, and where it bottoms.
  /// Exposed so a test can hold the drawn numbers against the engine's.
  List<(double, double)> ordinates() {
    if (line.values.isEmpty) return const [];
    var iMax = 0, iMin = 0;
    for (var i = 1; i < line.values.length; i++) {
      if (line.values[i] > line.values[iMax]) iMax = i;
      if (line.values[i] < line.values[iMin]) iMin = i;
    }
    final out = <(double, double)>[(line.positions[iMax], line.values[iMax])];
    // A zero at the far end is where the line meets the axis; writing '0' there
    // is noise. The other end of the range is written only when it is a real
    // value - a shear line's -0.5 - and not the same point twice.
    final lo = line.values[iMin];
    if (lo.abs() > 1e-9 && (lo - line.values[iMax]).abs() > 1e-9) {
      out.add((line.positions[iMin], lo));
    }
    // The ends are part of the shape: a moment line starts and finishes at
    // zero, and writing the zero closes the question of where it starts.
    for (final end in [0, line.values.length - 1]) {
      final v = line.values[end];
      if (v.abs() < 1e-9 &&
          out.every((o) => (o.$1 - line.positions[end]).abs() > 1e-9)) {
        out.add((line.positions[end], 0));
      }
    }
    return out;
  }

  /// The number written beside an ordinate, as it appears on the sheet.
  String ordinateText(double v) =>
      '${_n(v)}${ordinateUnit.isEmpty ? '' : ' $ordinateUnit'}';

  TextStyle _style(Color color, double size, {bool arabic = false}) =>
      arabicReady((arabic ? (arabicStyle ?? labelStyle) : labelStyle) ??
              const TextStyle(fontFamily: 'Inter', fontSize: 9))
          .copyWith(color: color, fontSize: math.max(size, kInfluenceMinTextPt));

  void _text(
    Canvas canvas,
    String text,
    Offset anchor, {
    TextAlign align = TextAlign.center,
    Color? color,
    double size = 9,
    bool halo = false,
  }) {
    final arabic = _isArabic(text);
    final style = _style(color ?? dim, size, arabic: arabic);
    final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
    )..layout();
    final dx = arabic || align == TextAlign.right
        ? anchor.dx - tp.width
        : (align == TextAlign.left ? anchor.dx : anchor.dx - tp.width / 2);
    final at = Offset(dx, anchor.dy - tp.height / 2);
    if (halo) {
      // A number written on a drawing sits over the line it belongs to. The
      // box is the line's own background, not a new colour on the sheet.
      canvas.drawRect(
        Rect.fromLTWH(at.dx - 2, at.dy - 1, tp.width + 4, tp.height + 2),
        Paint()..color = t.surface,
      );
    }
    tp.paint(canvas, at);
  }

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 12.0;
    final plot = Rect.fromLTRB(
      pad + 30,
      pad + 22,
      size.width - pad - 30,
      size.height - 34,
    );

    if (title != null) {
      _text(canvas, title!, Offset(plot.right, pad + 4),
          align: TextAlign.right, color: ink, size: 10);
    }

    final span = model.length;
    if (span <= 0 || line.positions.isEmpty) return;

    var peak = 0.0;
    for (final v in line.values) {
      peak = math.max(peak, v.abs());
    }
    if (peak < 1e-12) peak = 1;

    final zeroY = plot.center.dy;
    final half = (plot.height / 2) - 8;
    double xPix(double x) => plot.left + (x / span) * plot.width;
    double yPix(double v) => zeroY - (v / peak) * half;

    // The beam itself: the axis is the member, the supports sit on it.
    final axis = Paint()
      ..color = ink
      ..strokeWidth = 1.1;
    canvas.drawLine(Offset(plot.left, zeroY), Offset(plot.right, zeroY), axis);
    for (final x in model.supportPositions) {
      final px = xPix(x);
      canvas.drawPath(
        Path()
          ..moveTo(px, zeroY)
          ..lineTo(px - 5, zeroY + 9)
          ..lineTo(px + 5, zeroY + 9)
          ..close(),
        Paint()
          ..color = ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
    }

    // The line, in the steel colour: it is the subject of the drawing.
    final linePaint = Paint()
      ..color = t.blue
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;
    final path = Path();
    for (var i = 0; i < line.positions.length; i++) {
      final p = Offset(xPix(line.positions[i]), yPix(line.values[i]));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    canvas.drawPath(path, linePaint);

    // The ordinates: a line from the axis to the peak, and the number on it.
    final ordPaint = Paint()
      ..color = dim
      ..strokeWidth = 0.7;
    final ords = ordinates();
    for (var oi = 0; oi < ords.length; oi++) {
      final (x, v) = ords[oi];
      final px = xPix(x), py = yPix(v);
      canvas.drawLine(Offset(px, zeroY), Offset(px, py), ordPaint);
      canvas.drawCircle(Offset(px, py), 1.6, Paint()..color = t.blue);
      final above = v >= 0;
      // The number is kept inside the frame and clear of the line's own name:
      // a peak at the very end of the beam writes its value at the edge, where
      // it used to land on the label.
      _text(
        canvas,
        // The unit is written once, on the first value of the drawing.
        oi == 0 ? ordinateText(v) : ordinateText(v).replaceAll(' $ordinateUnit', ''),
        Offset(
          px.clamp(plot.left + 20, plot.right - 20),
          above
              ? math.max(py - 9, plot.top + 12)
              : math.min(py + 9, plot.bottom - 4),
        ),
        color: ink,
        size: 8.5,
        halo: true,
      );
    }

    // The span, dimensioned under the beam: a drawing without the length on it
    // is a shape.
    final dimY = plot.bottom + 14;
    canvas.drawLine(Offset(plot.left, dimY), Offset(plot.right, dimY), ordPaint);
    for (final x in [plot.left, plot.right]) {
      canvas.drawLine(Offset(x, dimY - 3), Offset(x, dimY + 3), ordPaint);
    }
    _text(canvas, '${_n(span)} m', Offset(plot.center.dx, dimY + 8),
        color: ink, size: 8.5);

    // Where the section is, on the beam and dimensioned from the left support.
    final sx = sectionX;
    if (sx != null && sx > 0 && sx < span) {
      final px = xPix(sx);
      canvas.drawLine(
        Offset(px, zeroY - 6),
        Offset(px, zeroY + 6),
        Paint()
          ..color = ink
          ..strokeWidth = 1.2,
      );
      final sy = dimY - 12;
      canvas.drawLine(Offset(plot.left, sy), Offset(px, sy), ordPaint);
      for (final x in [plot.left, px]) {
        canvas.drawLine(Offset(x, sy - 3), Offset(x, sy + 3), ordPaint);
      }
      _text(
        canvas,
        '${_n(sx)} m',
        Offset((plot.left + px) / 2, sy + 7),
        color: ink,
        size: 8.5,
        halo: true,
      );
    }

    // The line's own name, at the start of the axis where it cannot sit on the
    // curve.
    _text(canvas, line.label, Offset(plot.left, plot.top - 4),
        align: TextAlign.left, color: ink, size: 9);
  }

  @override
  bool shouldRepaint(covariant InfluenceLinePainter old) =>
      old.line != line || old.model != model || old.t != t || old.title != title;
}
