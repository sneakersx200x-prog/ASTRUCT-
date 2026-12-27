// A beam section, drawn to a printed scale, with its bars and its numbers.
//
// The drawing exists to answer one question the table cannot: does the steel the
// engine chose actually fit in this section? So it carries the depth, the cover,
// the bar diameter and the count, and it prints the scale it was drawn at - a
// box that stretches its content and prints nothing tells the reader nothing.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../state/app_state.dart';
import '../theme/tokens.dart';

class BeamSectionDrawing extends StatelessWidget {
  const BeamSectionDrawing({
    super.key,
    required this.widthMm,
    required this.depthMm,
    required this.coverMm,
    required this.barDiaMm,
    required this.barCount,
    this.topBarCount = 2,
    this.maxHeightDp = 170,
    this.maxWidthDp = 300,
  });

  final double widthMm;
  final double depthMm;
  final double coverMm;
  final double barDiaMm;
  final int barCount;
  final int topBarCount;
  final double maxHeightDp;
  final double maxWidthDp;

  /// The largest scale from 1:1, 1:2, 1:5, 1:10, 1:20 that fits the box. The
  /// printed caption says which one was used, so the reader knows the drawing is
  /// not life size.
  int get scaleDenominator {
    for (final int d in <int>[1, 2, 5, 10, 20]) {
      if (depthMm / d <= maxHeightDp && widthMm / d <= maxWidthDp) return d;
    }
    return 20;
  }

  @override
  Widget build(BuildContext context) {
    final AppTokens t = context.tokens;
    final int d = scaleDenominator;
    return CustomPaint(
      size: Size(widthMm / d, depthMm / d),
      painter: _SectionPainter(
        widthMm: widthMm,
        depthMm: depthMm,
        coverMm: coverMm,
        barDiaMm: barDiaMm,
        barCount: barCount,
        topBarCount: topBarCount,
        scale: d.toDouble(),
        outline: t.muted,
        steel: t.blue,
      ),
    );
  }
}

/// The caption a screen prints under [BeamSectionDrawing]: the numbers the
/// drawing was made from, and the scale.
String beamSectionCaption({
  required double widthMm,
  required double depthMm,
  required double coverMm,
  required double barDiaMm,
  required int barCount,
  required int topBarCount,
  required int scaleDenominator,
}) {
  String n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';
  return '\u2066'
      '${n(widthMm)} × ${n(depthMm)} · '
      'cover ${n(coverMm)} · '
      '$barCount Ø${n(barDiaMm)} bottom · '
      '$topBarCount Ø${n(barDiaMm)} top · '
      '1:$scaleDenominator'
      '\u2069';
}

class _SectionPainter extends CustomPainter {
  _SectionPainter({
    required this.widthMm,
    required this.depthMm,
    required this.coverMm,
    required this.barDiaMm,
    required this.barCount,
    required this.topBarCount,
    required this.scale,
    required this.outline,
    required this.steel,
  });

  final double widthMm, depthMm, coverMm, barDiaMm, scale;
  final int barCount, topBarCount;
  final Color outline, steel;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint line = Paint()
      ..color = outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final Rect r = Rect.fromLTWH(0, 0, widthMm / scale, depthMm / scale);
    canvas.drawRect(r, line);

    final Paint bar = Paint()..color = steel;
    // A bar at true scale is a dot: drafting exaggerates it so the reader can
    // count the bars and see that they fit. The caption carries the real size.
    final double barR = math.max(3.0, (barDiaMm / scale) / 2);
    final double c = coverMm / scale;
    final double usable = r.width - 2 * c - 2 * barR;
    final int n = barCount < 2 ? 2 : barCount;
    for (int i = 0; i < n; i++) {
      final double x = r.left + c + barR + (n == 1 ? usable / 2 : usable * i / (n - 1));
      canvas.drawCircle(Offset(x, r.bottom - c - barR), barR, bar);
    }
    for (int i = 0; i < topBarCount; i++) {
      final double x = topBarCount == 1
          ? r.center.dx
          : r.left + c + barR + (r.width - 2 * c - 2 * barR) * i / (topBarCount - 1);
      canvas.drawCircle(Offset(x, r.top + c + barR), barR, bar);
    }
  }

  @override
  bool shouldRepaint(_SectionPainter old) =>
      old.widthMm != widthMm ||
      old.depthMm != depthMm ||
      old.coverMm != coverMm ||
      old.barDiaMm != barDiaMm ||
      old.barCount != barCount ||
      old.topBarCount != topBarCount ||
      old.scale != scale;
}
