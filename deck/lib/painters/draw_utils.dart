import 'dart:math' as math;

import 'package:flutter/material.dart';
import '../report/sheet_steps.dart';

/// Draws single-line text anchored at [anchor]. [align] says which point of the
/// text box sits on the anchor: Alignment.center = centred, centerLeft = text
/// starts at the anchor, centerRight = text ends at the anchor.
void drawText(
  Canvas canvas,
  String text,
  Offset anchor,
  TextStyle style, {
  Alignment align = Alignment.center,
  double maxWidth = 260,
}) {
  final TextPainter tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  final Offset o = Offset(
    anchor.dx - tp.width * (align.x + 1) / 2,
    anchor.dy - tp.height * (align.y + 1) / 2,
  );
  tp.paint(canvas, o);
}

/// Same as [drawText] but rotated by [angle] radians around [anchor].
void drawTextRotated(
  Canvas canvas,
  String text,
  Offset anchor,
  TextStyle style, {
  double angle = -math.pi / 2,
  Alignment align = Alignment.center,
}) {
  canvas.save();
  canvas.translate(anchor.dx, anchor.dy);
  canvas.rotate(angle);
  drawText(canvas, text, Offset.zero, style, align: align);
  canvas.restore();
}

void drawDashedLine(
  Canvas canvas,
  Offset a,
  Offset b,
  Paint paint, {
  double dash = 4,
  double gap = 3,
}) {
  final double len = (b - a).distance;
  if (len <= 0) return;
  final Offset dir = (b - a) / len;
  // The pattern must advance: a dash and a gap of zero never end, and the walk
  // is capped so a pattern too fine for the line cannot become a hang either.
  for (final double d in stepsAcrossOrNone(from: 0, to: len, step: dash + gap)) {
    final double e = math.min(d + dash, len);
    canvas.drawLine(a + dir * d, a + dir * e, paint);
  }
}

/// Engineering centre-line pattern: long dash, gap, dot, gap.
void drawDashDot(
  Canvas canvas,
  Offset a,
  Offset b,
  Paint paint, {
  double dash = 10,
  double gap = 3,
  double dot = 1.5,
}) {
  final double len = (b - a).distance;
  if (len <= 0) return;
  final Offset dir = (b - a) / len;
  double d = 0;
  bool longDash = true;
  // The pattern alternates, so the step is not one number and cannot be handed
  // to walkSteps: it is checked where it is taken instead. A dash and a gap of
  // zero do not advance, and the walk stops rather than never ending, and it is
  // capped so a pattern too fine for the line cannot become a hang either.
  var guard = 0;
  while (d < len && guard++ < 4096) {
    final double seg = longDash ? dash : dot;
    final double e = math.min(d + seg, len);
    canvas.drawLine(a + dir * d, a + dir * e, paint);
    final double advance = seg + gap;
    if (!(advance > 0)) break;
    d += advance;
    longDash = !longDash;
  }
}

/// Architectural 45 degree tick used at the ends of dimension lines.
void drawSlash(Canvas canvas, Offset c, Paint paint, {double r = 3.5}) {
  canvas.drawLine(Offset(c.dx - r, c.dy + r), Offset(c.dx + r, c.dy - r), paint);
}
