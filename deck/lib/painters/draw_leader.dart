import 'package:flutter/material.dart';

import 'text_direction.dart';

/// Draw a run of text with the drawing's background cleared behind it.
///
/// A label written over a grid is a label a rule runs through: `بحر · 3.00`
/// printed with the elevation's own vertical line crossing the word reads as two
/// broken words and not as one label. Any text drawn over a drawing's lines
/// carries the drawing's background behind it - and the direction belongs to the
/// text, so an Arabic label is laid out right to left.
void drawSheetText(
  Canvas canvas,
  String text,
  Offset anchor,
  TextStyle style, {
  Alignment align = Alignment.center,
  double maxWidth = 260,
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

/// A line from an entity to the label that names it.
///
/// The leader starts on the thing it names and stops at the nearest edge of the
/// label's box, with a dot at the far end: a leader that just stops leaves the
/// reader guessing which line it came off.
void drawLeader(Canvas canvas, Offset from, Rect box, Paint paint) {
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
  canvas.drawCircle(from, 1.6, Paint()..color = paint.color);
}
