// A beam section: concrete outline, stirrup, bars, and the dimensions on the
// drawing itself.
//
// Three things this drawing must not do. It must not print a scale that only
// holds on paper - a screen has no fixed size, so the scale is named as the
// report's, not the screen's. It must not leave the dimensions in a caption
// under the picture, where a reader has to carry them back up. And it must not
// draw the steel as dots: a bar has a diameter and a count, and both are written
// beside it the way a draftsman writes them.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/input/text/l10n.dart';
import '../state/app_state.dart';
import '../theme/text.dart';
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
    this.stirrupDiaMm = 8,
    this.stirrupLegs = 2,
    this.stirrupSpacingMm,
    this.maxHeightDp = 150,
    this.maxWidthDp = 250,
  });

  final double widthMm;
  final double depthMm;
  final double coverMm;
  final double barDiaMm;
  final int barCount;
  final int topBarCount;
  final double stirrupDiaMm;
  final int stirrupLegs;
  final double? stirrupSpacingMm;
  final double maxHeightDp;
  final double maxWidthDp;

  /// The scale the drawing is *drawn* at, printed as the report's scale. The
  /// screen scales the whole picture again to fit, so this number is true of the
  /// printed report and is labelled as such.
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
      size: Size(widthMm / d + 62, depthMm / d + 62),
      painter: _SectionPainter(
        widthMm: widthMm,
        depthMm: depthMm,
        coverMm: coverMm,
        barDiaMm: barDiaMm,
        barCount: barCount,
        topBarCount: topBarCount,
        stirrupDiaMm: stirrupDiaMm,
        stirrupLegs: stirrupLegs,
        scale: d.toDouble(),
        outline: t.muted,
        steel: t.blue,
        ink: t.text,
        faint: t.faint,
        bottomLabel: '$barCount Ø${_n(barDiaMm)} ${tr('bottom')}',
        topLabel: '$topBarCount Ø${_n(barDiaMm)} ${tr('top')}',
        coverLabel: tr('cover'),
        labelStyle: ts(context, size: 9),
        stirrupLabel:
            'Ø${_n(stirrupDiaMm)} @ ${stirrupSpacingMm == null ? '—' : _n(stirrupSpacingMm!)} · $stirrupLegs ${tr('legs')}',
      ),
    );
  }
}

String _n(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

/// The line printed under the drawing: what it was drawn from, and the scale the
/// report prints it at.
/// The lines printed under the drawing: one property per line.
///
/// Seven properties on one line cannot be read on a phone, and mixing Arabic
/// words with Latin numbers on one line reorders them however the isolate is
/// placed. One line each solves both, so there is no separator to reorder.
List<String> beamSectionCaptionLines({
  required double widthMm,
  required double depthMm,
  required double coverMm,
  required double barDiaMm,
  required int barCount,
  required int topBarCount,
  required double stirrupDiaMm,
  required int stirrupLegs,
  double? stirrupSpacingMm,
  required int scaleDenominator,
}) {
  String iso(String s) => '\u2066$s\u2069';
  return <String>[
    iso('${_n(widthMm)} × ${_n(depthMm)} mm'),
    '${tr('cover')} ${iso(_n(coverMm))}',
    '${iso('$barCount Ø${_n(barDiaMm)}')} ${tr('bottom')}',
    '${iso('$topBarCount Ø${_n(barDiaMm)}')} ${tr('top')}',
    '${iso('Ø${_n(stirrupDiaMm)}')} ${tr('legs')} ${iso('$stirrupLegs')}'
        '${stirrupSpacingMm == null ? '' : ' ${iso('@ ${_n(stirrupSpacingMm)}')}'}',
    '${tr('Scale in the report')} ${iso('1:$scaleDenominator')}',
  ];
}

/// The same lines as one string, for a caller that prints them in one widget.
String beamSectionCaption({
  required double widthMm,
  required double depthMm,
  required double coverMm,
  required double barDiaMm,
  required int barCount,
  required int topBarCount,
  required double stirrupDiaMm,
  required int stirrupLegs,
  double? stirrupSpacingMm,
  required int scaleDenominator,
}) =>
    beamSectionCaptionLines(
      widthMm: widthMm,
      depthMm: depthMm,
      coverMm: coverMm,
      barDiaMm: barDiaMm,
      barCount: barCount,
      topBarCount: topBarCount,
      stirrupDiaMm: stirrupDiaMm,
      stirrupLegs: stirrupLegs,
      stirrupSpacingMm: stirrupSpacingMm,
      scaleDenominator: scaleDenominator,
    ).join('\n');

/// The words the section drawing paints, for the guard that reads screens.
///
/// A CustomPainter draws text with a TextPainter, not a Text, so a test that
/// walks the widget tree cannot see it - and the worst defect of the night was
/// a painter drawing black boxes where the Arabic should be. Every painter that
/// writes words exposes them here, and the guard reads this list.
List<String> beamSectionLabelsForTest() => beamSectionCaptionLines(
  widthMm: 250,
  depthMm: 700,
  coverMm: 25,
  barDiaMm: 16,
  barCount: 3,
  topBarCount: 2,
  stirrupDiaMm: 8,
  stirrupLegs: 2,
  stirrupSpacingMm: 150,
  scaleDenominator: 20,
);

class _SectionPainter extends CustomPainter {
  _SectionPainter({
    required this.widthMm,
    required this.depthMm,
    required this.coverMm,
    required this.barDiaMm,
    required this.barCount,
    required this.topBarCount,
    required this.stirrupDiaMm,
    required this.stirrupLegs,
    required this.scale,
    required this.outline,
    required this.steel,
    required this.ink,
    required this.faint,
    required this.bottomLabel,
    required this.topLabel,
    required this.coverLabel,
    required this.stirrupLabel,
    required this.labelStyle,
  });

  final double widthMm, depthMm, coverMm, barDiaMm, stirrupDiaMm, scale;
  final int barCount, topBarCount, stirrupLegs;
  final Color outline, steel, ink, faint;
  final String bottomLabel, topLabel, coverLabel, stirrupLabel;

  /// The app's own text style, so Arabic in the drawing is drawn with the font
  /// the app registers. A TextPainter with no family renders Arabic as boxes.
  final TextStyle labelStyle;

  @override
  void paint(Canvas canvas, Size size) {
    final double left = 26, top = 16;
    final Rect r = Rect.fromLTWH(left, top, widthMm / scale, depthMm / scale);

    canvas.drawRect(
      r,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );

    // The stirrup: inside the cover, rounded at the corners, and its legs are
    // counted in the label - a section without a stirrup is not a beam section.
    final double c = coverMm / scale;
    final Rect s = r.deflate(c);
    canvas.drawRRect(
      RRect.fromRectAndRadius(s, Radius.circular(math.min(8, s.width / 6))),
      Paint()
        ..color = steel.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );
    // Legs drawn as vertical strokes through the stirrup, so the count is visible.
    for (int i = 0; i < stirrupLegs; i++) {
      final double x = stirrupLegs == 1 ? s.center.dx : s.left + s.width * i / (stirrupLegs - 1);
      canvas.drawLine(
        Offset(x, s.top),
        Offset(x, s.bottom),
        Paint()
          ..color = steel.withValues(alpha: 0.22)
          ..strokeWidth = 0.9,
      );
    }

    final Paint bar = Paint()..color = steel;
    final double barR = math.max(2.4, (barDiaMm / scale) / 2);
    final double inset = c + stirrupDiaMm / scale + barR;
    final int n = barCount < 2 ? 2 : barCount;
    for (int i = 0; i < n; i++) {
      final double x = r.left + inset + (r.width - 2 * inset) * i / (n - 1);
      canvas.drawCircle(Offset(x, r.bottom - inset), barR, bar);
    }
    final int m = topBarCount < 1 ? 1 : topBarCount;
    for (int i = 0; i < m; i++) {
      final double x = m == 1 ? r.center.dx : r.left + inset + (r.width - 2 * inset) * i / (m - 1);
      canvas.drawCircle(Offset(x, r.top + inset), barR, bar);
    }

    // Dimensions on the drawing: the width under it, the depth beside it, and
    // the cover as a short dimension at the bottom-left corner.
    _dimension(canvas, Offset(r.left, r.bottom + 10), Offset(r.right, r.bottom + 10), _n(widthMm));
    _dimension(canvas, Offset(r.right + 10, r.top), Offset(r.right + 10, r.bottom), _n(depthMm), vertical: true);
    // The cover measures a short distance inside the element, so its dimension
    // goes outside the section with leader lines - drawn inside, it sits on the
    // corner of the stirrup and reads as part of it.
    final double leaderX = r.left - 16;
    final Paint leader = Paint()
      ..color = faint
      ..strokeWidth = 0.9;
    canvas.drawLine(Offset(r.left, r.top), Offset(leaderX, r.top), leader);
    canvas.drawLine(Offset(r.left, r.top + c), Offset(leaderX, r.top + c), leader);
    _dimension(canvas, Offset(leaderX, r.top), Offset(leaderX, r.top + c), _n(coverMm), vertical: true);

    // The bar and stirrup labels sit on their own lines under the drawing, not
    // over it: a label on top of a dimension is two numbers the reader cannot
    // tell apart.
    _text(canvas, bottomLabel, Offset(r.left, r.bottom + 24), steel, 9.5);
    _text(canvas, topLabel, Offset(r.right + 14, r.top - 4), steel, 9.5);
  }

  void _dimension(Canvas canvas, Offset a, Offset b, String label, {bool vertical = false}) {
    final Paint p = Paint()
      ..color = faint
      ..strokeWidth = 1.1;
    canvas.drawLine(a, b, p);
    if (vertical) {
      canvas.drawLine(a.translate(-3, 0), a.translate(3, 0), p);
      canvas.drawLine(b.translate(-3, 0), b.translate(3, 0), p);
    } else {
      canvas.drawLine(a.translate(0, -3), a.translate(0, 3), p);
      canvas.drawLine(b.translate(0, -3), b.translate(0, 3), p);
    }
    final TextPainter tp = TextPainter(
      text: TextSpan(text: label, style: labelStyle.copyWith(color: ink, fontSize: 10)),
      textDirection: TextDirection.ltr,
    )..layout();
    final Offset at = vertical
        ? Offset(a.dx + 3, (a.dy + b.dy) / 2 - tp.height / 2)
        : Offset((a.dx + b.dx) / 2 - tp.width / 2, a.dy + 2);
    tp.paint(canvas, at);
  }

  void _text(Canvas canvas, String s, Offset at, Color color, double size) {
    TextPainter(
      text: TextSpan(text: s, style: labelStyle.copyWith(color: color, fontSize: size)),
      textDirection: TextDirection.ltr,
    )
      ..layout()
      ..paint(canvas, at);
  }

  @override
  bool shouldRepaint(_SectionPainter old) =>
      old.widthMm != widthMm ||
      old.depthMm != depthMm ||
      old.coverMm != coverMm ||
      old.barDiaMm != barDiaMm ||
      old.barCount != barCount ||
      old.topBarCount != topBarCount ||
      old.stirrupLegs != stirrupLegs ||
      old.scale != scale;
}
