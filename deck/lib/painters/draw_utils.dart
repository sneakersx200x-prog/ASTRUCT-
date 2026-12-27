import 'dart:math' as math;

import 'package:flutter/material.dart';

/// The direction a run of text is laid out in: right to left when its first
/// strong character is Arabic, left to right otherwise.
///
/// Every painter in this folder used to force [TextDirection.ltr], which is
/// right for `Ø16 @ 200` and wrong for a word in Arabic: the glyphs of a shaped
/// Arabic word were placed left to right, so the word printed backwards and a
/// sentence printed in the reverse order of its words. The direction belongs to
/// the text, not to the drawing.
TextDirection directionOf(String text) {
  for (final r in text.runes) {
    if (_isArabic(r)) return TextDirection.rtl;
    if (_isLatin(r)) return TextDirection.ltr;
  }
  return TextDirection.ltr;
}

bool _isArabic(int r) =>
    (r >= 0x0600 && r <= 0x06FF) || // Arabic
    (r >= 0x0750 && r <= 0x077F) || // Arabic supplement
    (r >= 0x08A0 && r <= 0x08FF) || // Arabic extended-A
    (r >= 0xFB50 && r <= 0xFDFF) || // presentation forms A
    (r >= 0xFE70 && r <= 0xFEFF); // presentation forms B

bool _isLatin(int r) =>
    (r >= 0x41 && r <= 0x5A) || (r >= 0x61 && r <= 0x7A);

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
  /// A colour to clear behind the words before they are drawn.
  ///
  /// A label written over a grid is a label a rule runs through: `بحر · 3.00`
  /// printed with the elevation's own vertical line crossing the word, which
  /// reads as two broken words and not as one label. Any text drawn over a
  /// drawing's lines carries the drawing's background behind it.
  Color? background,
  double backgroundPadding = 2,
}) {
  final TextPainter tp = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: directionOf(text),
    maxLines: 1,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth);
  final Offset o = Offset(
    anchor.dx - tp.width * (align.x + 1) / 2,
    anchor.dy - tp.height * (align.y + 1) / 2,
  );
  if (background != null) {
    canvas.drawRect(
      Rect.fromLTWH(
        o.dx - backgroundPadding,
        o.dy - backgroundPadding,
        tp.width + 2 * backgroundPadding,
        tp.height + 2 * backgroundPadding,
      ),
      Paint()..color = background,
    );
  }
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
  Color? background,
}) {
  canvas.save();
  canvas.translate(anchor.dx, anchor.dy);
  canvas.rotate(angle);
  drawText(canvas, text, Offset.zero, style, align: align, background: background);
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
  double d = 0;
  while (d < len) {
    final double e = math.min(d + dash, len);
    canvas.drawLine(a + dir * d, a + dir * e, paint);
    d += dash + gap;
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
  while (d < len) {
    final double seg = longDash ? dash : dot;
    final double e = math.min(d + seg, len);
    canvas.drawLine(a + dir * d, a + dir * e, paint);
    d += seg + gap;
    longDash = !longDash;
  }
}

/// Architectural 45 degree tick used at the ends of dimension lines.
void drawSlash(Canvas canvas, Offset c, Paint paint, {double r = 3.5}) {
  canvas.drawLine(Offset(c.dx - r, c.dy + r), Offset(c.dx + r, c.dy - r), paint);
}

/// A leader: the thin line that joins a label to the thing it names.
///
/// A label that names an element has to stand on that element - `S2 TOP` on the
/// top bar, `SLOPE 29.3 deg` on the slope - and a label standing on a line is a
/// word a line runs through. The leader is the way a sheet has always solved
/// it: the words move clear and a thin line says which element they belong to.
///
/// It runs from [from] to the nearest point on [box]'s edge, with a short
/// shoulder so it meets the label square-on rather than at a random angle.
void drawLeader(Canvas canvas, Offset from, Rect box, Paint paint) {
  // The nearest edge, and the point on it level with the anchor.
  final double dx = from.dx < box.left
      ? box.left - from.dx
      : (from.dx > box.right ? from.dx - box.right : 0);
  final double dy = from.dy < box.top
      ? box.top - from.dy
      : (from.dy > box.bottom ? from.dy - box.bottom : 0);
  Offset to;
  if (dx == 0 && dy == 0) return; // the label already covers its own anchor
  if (dx > dy) {
    to = Offset(from.dx < box.left ? box.left : box.right,
        from.dy.clamp(box.top, box.bottom));
  } else {
    to = Offset(from.dx.clamp(box.left, box.right),
        from.dy < box.top ? box.top : box.bottom);
  }
  canvas.drawLine(from, to, paint);
  // A dot at the element's end: a leader that just stops leaves the reader
  // guessing which line it came off.
  canvas.drawCircle(from, 1.6, Paint()..color = paint.color);
}
