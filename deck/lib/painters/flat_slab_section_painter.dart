/// The flat slab as a section: the slab between two columns, the bars in it, and
/// the two groups of top steel that a fixer must not read as one.
///
/// The clause puts a hogging moment at the middle of an interior span ([6-19],
/// p.6-25) as well as the negative moment at the column face (table 6-5). Both
/// are top steel, both lie on the same line of the section, and the one thing
/// this drawing has to make impossible is reading them as a single continuous
/// bar: bars at the face and bars in the middle carry different moments, come
/// from different clauses, and are cut and placed separately.
///
/// The length of the middle group is not in the clause, so the drawing never
/// draws a scaled length for it: it draws the group and prints the length it was
/// given, or an em dash with the sentence that says why.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/design/slab/flat_slab.dart';
import '../l10n/l10n.dart';
import '../theme/tokens.dart';

class FlatSlabSectionPainter extends CustomPainter {
  FlatSlabSectionPainter({
    required this.input,
    required this.result,
    required this.tokens,
    required this.arabic,
  });

  final FlatSlabInput input;
  final FlatSlabResult result;
  final AppTokens tokens;
  final bool arabic;

  static const double _margin = 26;
  static const double _topRoom = 52;
  static const double _bottomRoom = 74;

  /// The section's vertical scale is exaggerated, and the drawing says so: 200 mm
  /// of concrete across 6 m of span is a hairline, and a hairline cannot show two
  /// groups of bars. A section drawing that quietly stretches one axis is a
  /// drawing a reader measures from.
  static const double verticalExaggeration = 6;

  @override
  void paint(Canvas canvas, Size size) {
    final span = input.spanXM;
    if (span <= 0 || input.thicknessMm <= 0) return;

    final drawWidth = size.width - 2 * _margin;
    final scale = drawWidth / span;
    final slabTop = _topRoom;
    final t = math.min(
      input.thicknessMm / 1000 * scale * verticalExaggeration,
      46.0,
    );
    final slabBottom = slabTop + t;
    final colW = input.columnXmm / 1000 * scale;
    final left = _margin;
    final right = _margin + drawWidth;

    final ink = Paint()
      ..color = tokens.text
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    final fill = Paint()..color = tokens.surfaceAlt;
    final bar = Paint()
      ..color = tokens.steel
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    final midBar = Paint()
      ..color = tokens.warn
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    // ---- the concrete ------------------------------------------------------
    final slab = Rect.fromLTRB(left, slabTop, right, slabBottom);
    canvas.drawRect(slab, fill);
    canvas.drawRect(slab, ink);
    const double colDepth = 26;
    for (final x in [left, right]) {
      final col = Rect.fromLTRB(
        x - colW / 2,
        slabBottom,
        x + colW / 2,
        slabBottom + colDepth,
      );
      canvas.drawRect(col, fill);
      canvas.drawRect(col, ink);
    }

    // ---- bottom steel ------------------------------------------------------
    final bottomY = slabBottom - 5;
    canvas.drawLine(Offset(left + colW / 2, bottomY),
        Offset(right - colW / 2, bottomY), bar..strokeWidth = 2.0);

    // ---- the support's own top steel, at each column face -------------------
    final topY = slabTop + 5;
    final faceRun = drawWidth * 0.18;
    for (final x in [left, right]) {
      final dir = x == left ? 1.0 : -1.0;
      canvas.drawLine(Offset(x, topY), Offset(x + dir * faceRun, topY), bar);
    }

    // ---- [6-19]: the middle of the span, its own group ---------------------
    //
    // Drawn at the span's centre and never scaled to a length: the clause gives
    // the moment and not the length, and a length drawn to scale on a shop
    // drawing is a length somebody will build.
    final mid = (left + right) / 2;
    final half = math.min(drawWidth * 0.09, 42.0);
    canvas.drawLine(Offset(mid - half, topY), Offset(mid + half, topY), midBar);
    // A tie bar under the group, so it reads as one group and not as a stray
    // mark: two ticks down from its ends.
    for (final x in [mid - half, mid + half]) {
      canvas.drawLine(Offset(x, topY), Offset(x, topY + 9), midBar);
    }

    // ---- the words on the drawing -----------------------------------------
    // Arabic on an Arabic page, English on an English one: the drawing is part
    // of the sheet, not a picture dropped onto it.
    String L(String key) => arabic ? arOf(key) : key;
    double text(String s, Offset at,
        {double fontSize = 9, Color? colour, double? maxWidth}) {
      final tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontSize: fontSize,
            color: colour ?? tokens.muted,
            height: 1.2,
            // A raw TextPainter has no theme font: without this the golden
            // renders the words as boxes and the drawing is checked unread.
            fontFamily: 'Inter',
            fontFamilyFallback: const ['IBM Plex Sans Arabic'],
          ),
        ),
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      )..layout(maxWidth: maxWidth ?? size.width);
      tp.paint(canvas, at);
      return tp.height;
    }

    // The two groups are named by where they sit, not by an address. The
    // addresses that used to be printed here (6-5, 6-19) were written from
    // memory: the register has 6-5 as the walls clause, p.6-58, and 6-19 as no
    // clause at all. An address on a drawing is read as authority, so it comes
    // back only from a row in the register.
    text(L('at the face'),
        Offset(left + 2, slabTop - 30), fontSize: 8);
    text(L('section, vertical scale x6'),
        Offset(right - 130, slabTop - 44), fontSize: 7.5);
    text(L('at mid-span'),
        Offset(mid - 26, slabTop - 30), fontSize: 8, colour: tokens.warn);

    final len = input.midspanTopLengthMm;
    final lenLine = len == null
        ? L('span-middle top bars: length - the clause gives the moment, '
            'not the length')
        : '${L('span-middle top bars')}: ${len.toStringAsFixed(0)} mm';

    // The sentence the whole drawing exists for.
    final caption = L('the bars at the column face and the bars at the '
        'middle of the span are two groups - not one continuous bar');
    final captionY = slabBottom + colDepth + 10;
    final h = text(caption, Offset(left, captionY),
        fontSize: 8.5, colour: tokens.text, maxWidth: drawWidth);
    final double lenH = text(lenLine, Offset(left, captionY + h + 3),
        fontSize: 8.5, colour: tokens.warn, maxWidth: drawWidth);

    // What the section was drawn for, and what the engine put in it. A section
    // with no thickness, no cover and no bar call is a shape: the two numbers
    // that decide every other number in it are the two a reader looks for
    // first, and the steel is the engine's own - "not computed" is printed
    // when the engine has none.
    final FlatSlabSteel? firstSteel =
        result.steel.isEmpty ? null : result.steel.first;
    final String steelCall = firstSteel == null || firstSteel.barDiaMm <= 0
        ? '${L('bottom steel')}: ${L('not computed')}'
        : '${L('bottom steel')}: \u00d8'
            '${firstSteel.barDiaMm.toStringAsFixed(0)} @ '
            '${firstSteel.spacingMm.toStringAsFixed(0)} mm';
    final String facts =
        '${L('thickness')} ${input.thicknessMm.toStringAsFixed(0)} mm  \u00b7  '
        '${L('cover')} ${input.coverMm.toStringAsFixed(0)} mm  \u00b7  '
        '$steelCall';
    text(facts, Offset(left, captionY + h + 3 + lenH + 3),
        fontSize: 8.5, colour: tokens.text, maxWidth: drawWidth);

    // ---- the span dimension ------------------------------------------------
    final dimY = slabTop - 4;
    canvas.drawLine(Offset(left, dimY), Offset(right, dimY), ink..strokeWidth = 0.6);
    for (final x in [left, right]) {
      canvas.drawLine(Offset(x, dimY - 3), Offset(x, dimY + 3), ink);
    }
    text('L1 = ${span.toStringAsFixed(2)} m',
        Offset(mid - 28, dimY - 12), fontSize: 8);
  }

  @override
  bool shouldRepaint(FlatSlabSectionPainter old) =>
      old.input != input || old.result != result || old.arabic != arabic;
}

/// The section, sized for a card.
class FlatSlabSectionDrawing extends StatelessWidget {
  const FlatSlabSectionDrawing({
    super.key,
    required this.input,
    required this.result,
    required this.arabic,
  });

  final FlatSlabInput input;
  final FlatSlabResult result;
  final bool arabic;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).extension<AppTokens>()!;
    return SizedBox(
      height: 208,
      width: double.infinity,
      child: CustomPaint(
        painter: FlatSlabSectionPainter(
          input: input,
          result: result,
          tokens: t,
          arabic: arabic,
        ),
      ),
    );
  }
}
