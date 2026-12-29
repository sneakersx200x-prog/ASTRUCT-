// A slab's section on a phone: the page the report draws, scaled to the card.
//
// The drawing is authored once, in paper millimetres, by
// `SlabSectionGeometry` - the concrete strip with its two breaks, the two
// layers of steel, the cover, the thickness and the length of strip the detail
// shows. The report prints it at 1:10; this draws the same marks on a screen,
// where the card is 300 px wide and a 3 mm number at the sheet's own scale is
// two pixels tall. So the page is fitted to the card, the pens never go under a
// pixel and the numbers never under nine: a section whose dimensions cannot be
// read is a section nobody checks.
//
// Nothing is computed here. Every mark and every number comes from the geometry
// the report uses, so the page and the card cannot disagree.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/tokens.dart';
import 'draw_leader.dart';
import 'slab_section_geometry.dart';

class SlabSectionPainter extends CustomPainter {
  SlabSectionPainter({
    required this.geometry,
    required this.paperWidthMm,
    required this.paperHeightMm,
    required this.t,
    this.paperPxPerMm,
  });

  final SlabSectionGeometry geometry;

  /// The page the geometry was laid out on, in paper millimetres. The scale the
  /// marks are drawn at is this page fitted to the canvas.
  final double paperWidthMm;
  final double paperHeightMm;

  final AppTokens t;

  /// An explicit paper scale, for a caller that prints. Null fits the page to
  /// the canvas it is handed.
  final double? paperPxPerMm;

  static const double _screenLabelPx = 9;

  @override
  void paint(Canvas canvas, Size size) {
    final bool screen = paperPxPerMm == null;
    final double ppm = paperPxPerMm ??
        (paperWidthMm <= 0 || paperHeightMm <= 0
            ? 1
            : math.min(size.width / paperWidthMm,
                size.height / paperHeightMm));
    if (ppm <= 0) return;

    for (final SheetMark m in geometry.marks) {
      final Paint p = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = screen
            ? math.max(sheetWeightMm(m.ink) * ppm, 1.0)
            : sheetWeightMm(m.ink) * ppm
        ..color = _ink(m.ink, screen: screen)
        ..strokeCap = StrokeCap.butt;
      switch (m) {
        case SheetLine():
          canvas.drawLine(
            Offset(m.x1 * ppm, m.y1 * ppm),
            Offset(m.x2 * ppm, m.y2 * ppm),
            p,
          );
        case SheetRect():
          canvas.drawRect(
            Rect.fromLTWH(m.x * ppm, m.y * ppm, m.w * ppm, m.h * ppm),
            p,
          );
        case SheetCircle():
          canvas.drawCircle(
            Offset(m.cx * ppm, m.cy * ppm),
            m.r * ppm,
            m.filled
                ? (Paint()
                  ..style = PaintingStyle.fill
                  ..color = _ink(m.ink, screen: screen))
                : p,
          );
      }
    }

    for (final SheetLabel l in geometry.labels) {
      final double fontPx = screen
          ? math.max(l.sizeMm * ppm, _screenLabelPx)
          : l.sizeMm * ppm;
      // A label is measured before it is placed: the page's lane is sized for
      // 3 mm of paper type, and a screen's 9 px number is wider than that, so
      // the lane is widened with it and a label that would run off the card is
      // pulled back inside it. A dimension cut to "2..." is a number nobody can
      // read.
      final double lane = screen
          ? math.max(l.maxWidthMm * ppm, _screenLabelPx * 10)
          : l.maxWidthMm * ppm;
      final TextPainter probe = TextPainter(
        text: TextSpan(
          text: l.text,
          style: TextStyle(
            fontFamily: 'Inter',
            fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
            fontSize: fontPx,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout(maxWidth: lane);
      // Kept inside the card by the side it actually hangs from. The geometry
      // places a label by an anchor and an alignment - a dimension to the right
      // of its line is right-aligned to it, a bar call is left-aligned - so the
      // bound is that side's, not half the width: with a half-width bound the
      // thickness number still lost its first character off the right edge,
      // and with a whole-width bound the bar calls were pushed over the
      // concrete. Each alignment gets the bound it needs.
      final double w = probe.width;
      final double ax;
      if (!screen) {
        ax = l.x * ppm;
      } else {
        switch (l.align) {
          case SheetLabelAlign.centreLeft:
            ax = math.min(math.max(l.x * ppm, 1), size.width - w - 1);
          case SheetLabelAlign.centreRight:
            ax = math.min(math.max(l.x * ppm, w + 1), size.width - 1);
          default:
            ax = math.min(
                math.max(l.x * ppm, w / 2 + 1), size.width - w / 2 - 1);
        }
      }
      drawSheetText(
        canvas,
        l.text,
        Offset(ax, l.y * ppm),
        TextStyle(
          fontFamily: 'Inter',
          fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
          fontSize: fontPx,
          color: screen ? t.text : const Color(0xFF11161C),
          height: 1.0,
        ),
        align: switch (l.align) {
          SheetLabelAlign.bottomCentre => Alignment.bottomCenter,
          SheetLabelAlign.topCentre => Alignment.topCenter,
          SheetLabelAlign.centreLeft => Alignment.centerLeft,
          SheetLabelAlign.centreRight => Alignment.centerRight,
          SheetLabelAlign.centre => Alignment.center,
        },
        // A screen's number is bigger than the lane the geometry reserved for
        // it, so the lane is widened with it: a dimension cut to "2..." is a
        // number nobody can read.
        maxWidth: lane,
        // The clearing behind a number is the paper's white on paper and the
        // card's own surface on a screen: a white patch under a light label is
        // the same invisible label the ink change was made to fix.
        background: l.clearBehind
            ? (screen ? t.surface : const Color(0xFFFFFFFF))
            : null,
      );
    }
  }

  /// Steel is green, the outline is the page's ink, a rule is grey: the colours
  /// the page's own legend names, not a choice made here.
  ///
  /// The outline is the one that is not a fixed colour. On paper it is the
  /// sheet's near-black, because the sheet is white. On a screen the card is the
  /// dark surface (0xFF111113) and that near-black against it is a contrast of
  /// 1.04 to 1: the outline, the labels and the dimension numbers were drawn in
  /// their right places and were invisible, while the steel and the bars stayed
  /// visible because they carry their own colours.
  Color _ink(SheetInk ink, {required bool screen}) => switch (ink) {
        SheetInk.outline => screen ? t.text : const Color(0xFF11161C),
        SheetInk.mesh => const Color(0xFF2E7D32),
        SheetInk.band => const Color(0xFF666666),
        SheetInk.hatch => const Color(0xFF999999),
        SheetInk.thin => const Color(0xFF666666),
        SheetInk.bar => const Color(0xFFC62828),
      };

  @override
  bool shouldRepaint(SlabSectionPainter old) =>
      old.geometry != geometry ||
      old.paperWidthMm != paperWidthMm ||
      old.paperHeightMm != paperHeightMm ||
      old.paperPxPerMm != paperPxPerMm ||
      old.t != t;
}
