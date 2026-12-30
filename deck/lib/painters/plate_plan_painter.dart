import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';

/// One beam line as the plan draws it: the spans it runs through, and what the
/// design says about it when the design said anything.
class PlatePlanLine {
  const PlatePlanLine({
    required this.name,
    required this.spansMm,
    this.section,
  });

  final String name;
  final List<double> spansMm;

  /// The section under the line, or null when the engine gave none. Null is
  /// drawn as nothing rather than as a made-up size: the page's own table says
  /// why in the engine's words.
  final String? section;
}

/// The beams of the open project, drawn to scale as a plan.
///
/// The plates page listed its beam lines as rows of numbers and left the
/// drawing to the export: the page a fixer opens to see the plates showed him a
/// table. This is the picture that belongs above those rows - every line at its
/// own spans, its section beside it, and the marks that tie a line back to its
/// row.
///
/// It draws the geometry the model carries, not only the lines the design
/// finished: a line with no section is still a beam in the building, and a plan
/// that leaves it out is a plan somebody builds from.
class PlatePlanPainter extends CustomPainter {
  const PlatePlanPainter({
    required this.tokens,
    required this.lines,
    required this.caption,
    required this.nothingToDraw,
    required this.fontFamily,
  });

  final AppTokens tokens;
  final List<PlatePlanLine> lines;

  /// The word above the plan, in the reader's language.
  final String caption;

  /// What the plan says when there is no line to draw, instead of an empty box
  /// that looks like a plan of nothing.
  final String nothingToDraw;

  /// The face the rest of the page is set in. A TextPainter carries no theme,
  /// so without this the plan's own labels are drawn in a face the app never
  /// chose - boxes on a device with no default font.
  final String fontFamily;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..color = tokens.borderStrong;
    final Paint fill = Paint()..color = tokens.surfaceAlt;
    final Paint support = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = tokens.blue;
    final Paint stirrup = Paint()
      ..strokeWidth = 0.7
      ..color = tokens.blue.withValues(alpha: 0.55);

    _text(caption, 12, tokens.muted).paint(canvas, const Offset(12, 8));

    if (lines.isEmpty) {
      _text(nothingToDraw, 12.5, tokens.muted).paint(canvas, const Offset(12, 30));
      return;
    }

    const double left = 12;
    // A column for the line's name and a column for its section, so the bars
    // sit between them instead of under the words.
    const double nameW = 66;
    const double labelW = 72;
    final double top = 34;
    final double usableW = math.max(size.width - left - 12 - nameW - labelW, 40);
    final double rowH = math.min(
      56,
      math.max(size.height - top - 8, 20) / lines.length,
    );
    double longest = 0;
    for (final PlatePlanLine l in lines) {
      double total = 0;
      for (final double s in l.spansMm) {
        total += s;
      }
      if (total > longest) longest = total;
    }
    final double scale = longest <= 0 ? 1 : usableW / longest;

    double y = top;
    for (final PlatePlanLine l in lines) {
      final double barTop = y + rowH * 0.20;
      final double barH = math.min(rowH * 0.34, 18);
      // The name sits at the start of the line, the section at its end.
      _text(l.name, 11, tokens.text, maxWidth: nameW - 6)
          .paint(canvas, Offset(left, y + 2));
      double x = left + nameW;
      for (final double span in l.spansMm) {
        final double w = math.max(span * scale, 6);
        final Rect bar = Rect.fromLTWH(x, barTop, w, barH);
        canvas.drawRect(bar, fill);
        canvas.drawRect(bar, outline);
        // Ticks across the bar, so the line reads as a beam and not a box.
        final int ticks = math.min(28, (w / 12).floor());
        for (int i = 1; i < ticks; i++) {
          final double tx = bar.left + bar.width * (i / math.max(ticks, 1));
          canvas.drawLine(Offset(tx, bar.top), Offset(tx, bar.bottom), stirrup);
        }
        // The span's own length, over its bar. A plan of beams with no span on
        // it is a picture of beams: the one number a reader measures from is
        // the bay, and it was printed in the table below the picture instead of
        // on it. Only where the bar is wide enough to hold a number.
        if (w >= 18) {
          _text((span / 1000).toStringAsFixed(2), 9, tokens.faint, maxWidth: w)
              .paint(canvas, Offset(bar.left, bar.top - 12));
        }
        // The support at the far end of each span.
        canvas.drawLine(
          Offset(bar.right, bar.top - barH * 0.45),
          Offset(bar.right, bar.bottom + barH * 0.45),
          support,
        );
        x = bar.right;
      }
      if (l.section != null) {
        _text(l.section!, 10.5, tokens.muted, maxWidth: labelW)
            .paint(canvas, Offset(x + 6, barTop));
      }
      y += rowH;
      if (y > size.height) break;
    }
  }

  TextPainter _text(String s, double size, Color color, {double? maxWidth}) =>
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
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
      )..layout(maxWidth: maxWidth ?? double.infinity);

  @override
  bool shouldRepaint(PlatePlanPainter old) =>
      old.lines != lines ||
      old.tokens != tokens ||
      old.caption != caption ||
      old.fontFamily != fontFamily;
}
