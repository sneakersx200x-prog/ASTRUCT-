// The combined footing, as the page holds it: two columns, the distance
// between them, and - once the soil report and the grades are entered - the
// length and the width the design adopted, with the pressure at each end.
//
// A plan, and it says so. Every number on it is the design's, not the
// painter's: a length drawn from a guess is a picture of the app's guess, and
// the footing is the one element where a guess costs a pour.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

class CombinedFootingSketchPainter extends CustomPainter {
  CombinedFootingSketchPainter({
    required this.lengthMm,
    required this.widthMm,
    required this.a1Mm,
    required this.spacingMm,
    required this.c1xMm,
    required this.c1yMm,
    required this.c2xMm,
    required this.c2yMm,
    required this.qMaxKnm2,
    required this.qMinKnm2,
    required this.bottomBarMm,
    required this.barSpacingMm,
    required this.bars,
    required this.t,
    this.labelStyle,
    this.widthNote,
  });

  /// The adopted footing, in mm. Null until the design runs: the columns are
  /// then drawn at their own spacing and the outline is left open, because a
  /// footing whose size nobody has computed has no size to draw.
  final double? lengthMm;
  final double? widthMm;

  /// The first column's centre from the left end, and the centre-to-centre
  /// spacing. Both are the design's when it ran, the field's when it did not.
  final double? a1Mm;
  final double? spacingMm;

  final double? c1xMm, c1yMm, c2xMm, c2yMm;

  /// The bearing pressure at the two ends, kN/m2.
  final double? qMaxKnm2, qMinKnm2;

  final double? bottomBarMm, barSpacingMm;
  final int? bars;

  final AppTokens t;
  final TextStyle? labelStyle;

  /// The sentence that says the width is drawn enlarged, when it is. The
  /// painter does not translate: the page passes the words.
  final String Function(double ratio)? widthNote;

  /// The rectangle the footing was drawn in, on the last paint. The guard that
  /// asks whether a drawing is big enough to read has to ask the painter what
  /// it drew, not the card it sat in: a card 360 wide can hold a plan 248 by
  /// 92, and only the second pair is the drawing.
  Rect? drawnPlan;

  @override
  void paint(Canvas canvas, Size size) {
    final TextStyle style = (labelStyle ?? const TextStyle())
        .copyWith(fontSize: 11, color: t.muted);
    final double padL = 34, padR = 46, padT = 42, padB = 32;
    final double availW = math.max(size.width - padL - padR, 10);
    final double availH = math.max(size.height - padT - padB, 10);

    void label(String text, Offset at, {TextStyle? with_}) {
      final TextPainter tp = TextPainter(
        text: TextSpan(text: text, style: with_ ?? style),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      tp.paint(canvas, at - Offset(tp.width / 2, tp.height / 2));
    }

    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = t.text.op(0.85);
    final Paint dim = Paint()
      ..color = t.blue.op(0.9)
      ..strokeWidth = 0.9;
    final Paint dash = Paint()
      ..color = t.blue.op(0.55)
      ..strokeWidth = 0.9;

    final double s = (spacingMm ?? 0) > 0 ? spacingMm! : 0;
    final double c1x = (c1xMm ?? 0) > 0 ? c1xMm! : 300;
    final double c2x = (c2xMm ?? 0) > 0 ? c2xMm! : c1x;
    final double c1y = (c1yMm ?? 0) > 0 ? c1yMm! : c1x;
    final double c2y = (c2yMm ?? 0) > 0 ? c2yMm! : c1y;

    // The extent the picture is scaled to. With a design it is the footing;
    // without one it is what the fields state: the two columns and the gap
    // between their centres, and nothing beyond them.
    final bool hasFooting = (lengthMm ?? 0) > 0 && (widthMm ?? 0) > 0;
    final double extentX = hasFooting
        ? lengthMm!
        : math.max(s + math.max(c1x, c2x), math.max(c1x, c2x));
    final double extentY = hasFooting
        ? widthMm!
        : math.max(math.max(c1y, c2y) * 1.6, 300);

    // The plan is 8 m by 2 m, so at the card's width it is a band 61 px deep:
    // a line, not a footing. The width is drawn enlarged instead, and the
    // picture says so - a plan enlarged without saying it reads as a real
    // aspect, which is the same defect as a section drawn to no scale.
    final double kX = availW / math.max(extentX, 1);
    final double kProp = math.min(kX, availH / math.max(extentY, 1));
    const double minDepthPx = 92;
    double kY = kProp;
    double exaggeration = 1;
    if (extentY * kProp < minDepthPx && minDepthPx <= availH) {
      kY = minDepthPx / extentY;
      exaggeration = kY / kProp;
    }
    final double w = extentX * kX;
    final double h = extentY * kY;
    final double left = padL + (availW - w) / 2;
    final double top = padT + (availH - h) / 2;
    final Rect plan = Rect.fromLTWH(left, top, w, h);

    drawnPlan = plan;

    // The footing outline, or its absence.
    if (hasFooting) {
      canvas.drawRect(plan, line);
    } else {
      // Open ends: two long edges and no end line, so the picture says the
      // length is not decided yet instead of deciding it here.
      canvas.drawLine(plan.topLeft, plan.topRight, dash);
      canvas.drawLine(plan.bottomLeft, plan.bottomRight, dash);
    }

    // The two columns, filled, on the centre line.
    final double cy = plan.center.dy;
    final double x1Mm = hasFooting ? (a1Mm ?? 0) : 0;
    final double x2Mm = x1Mm + s;
    void column(double xMm, double bxMm, double byMm) {
      final Rect r = Rect.fromCenter(
        center: Offset(plan.left + xMm * kX, cy),
        width: math.max(bxMm * kX, 6),
        height: math.max(byMm * kY, 6),
      );
      canvas.drawRect(
        r,
        Paint()
          ..style = PaintingStyle.fill
          ..color = t.text.op(0.18),
      );
      canvas.drawRect(r, line);
    }

    column(x1Mm, c1x, c1y);
    column(x2Mm, c2x, c2y);

    // Centre-to-centre spacing, above the columns.
    final double yTop = math.max(plan.top - 16, 12);
    final double cx1 = plan.left + x1Mm * kX;
    final double cx2 = plan.left + x2Mm * kX;
    if (s > 0) {
      canvas.drawLine(Offset(cx1, yTop), Offset(cx2, yTop), dim);
      for (final double x in <double>[cx1, cx2]) {
        canvas.drawLine(Offset(x, yTop - 4), Offset(x, yTop + 4), dim);
        canvas.drawLine(Offset(x, cy - 2), Offset(x, yTop), dash);
      }
      label('s ${s.round()}', Offset((cx1 + cx2) / 2, yTop - 9));
    } else {
      label('s —', Offset((cx1 + cx2) / 2, yTop - 9));
    }

    // The footing length, below.
    final double yb = plan.bottom + 16;
    if (hasFooting) {
      canvas.drawLine(Offset(plan.left, yb), Offset(plan.right, yb), dim);
      for (final double x in <double>[plan.left, plan.right]) {
        canvas.drawLine(Offset(x, yb - 4), Offset(x, yb + 4), dim);
      }
      label('L ${lengthMm!.round()}', Offset(plan.center.dx, yb + 10));
      // a1 and a2, the two projections, small and inside the length line.
      label('a1 ${(a1Mm ?? 0).round()}', Offset(cx1, yb + 10));
      label('a2 ${((lengthMm! - x2Mm)).round()}', Offset(cx2, yb + 10));
    } else {
      canvas.drawLine(Offset(plan.left, yb), Offset(plan.right, yb), dash);
      label('L —', Offset(plan.center.dx, yb + 10));
    }

    // The width, at the right.
    final double xr = plan.right + 18;
    if (hasFooting) {
      canvas.drawLine(Offset(xr, plan.top), Offset(xr, plan.bottom), dim);
      for (final double y in <double>[plan.top, plan.bottom]) {
        canvas.drawLine(Offset(xr - 4, y), Offset(xr + 4, y), dim);
      }
      label('B ${widthMm!.round()}', Offset(xr + 12, plan.center.dy));
    } else {
      label('B —', Offset(xr + 8, plan.center.dy));
    }

    // The pressure at the two ends: the design's own numbers, at the ends they
    // belong to, because qMax at the wrong end is a footing poured the wrong
    // way round.
    if (qMaxKnm2 != null && qMinKnm2 != null) {
      // Inside the outline, clear of the edge it belongs to: a pressure
      // printed on the line it acts along is a pressure the reader moves.
      label('q ${qMaxKnm2!.toStringAsFixed(1)}',
          Offset(plan.left + 34, plan.bottom - 13),
          with_: style.copyWith(color: t.amber));
      label('q ${qMinKnm2!.toStringAsFixed(1)}',
          Offset(plan.right - 34, plan.bottom - 13),
          with_: style.copyWith(color: t.amber));
    }

    // The steel along the length, and - on the same line, so the card's own
    // bottom edge does not cut either - the note that says the width is drawn
    // enlarged. A plan enlarged without saying it reads as a real aspect.
    final List<String> foot = <String>[
      if (barSpacingMm != null && bottomBarMm != null)
        // Rounded down: a spacing rounded up puts fewer bars in the same
        // length, and the bender reads this number, not the engine's.
        '${bars == null ? '' : '${bars}'}Ø${bottomBarMm!.round()}'
            ' @ ${barSpacingMm!.floor()}',
      if (exaggeration > 1.05 && widthNote != null) widthNote!(exaggeration),
    ];
    if (foot.isNotEmpty) {
      label(foot.join('  ·  '), Offset(size.width / 2, size.height - 9));
    }
  }

  @override
  bool shouldRepaint(CombinedFootingSketchPainter old) =>
      old.lengthMm != lengthMm ||
      old.widthMm != widthMm ||
      old.a1Mm != a1Mm ||
      old.spacingMm != spacingMm ||
      old.qMaxKnm2 != qMaxKnm2 ||
      old.qMinKnm2 != qMinKnm2 ||
      old.barSpacingMm != barSpacingMm ||
      old.t != t;
}
