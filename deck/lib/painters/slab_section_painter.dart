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
        ..color = _ink(m.ink)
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
                  ..color = _ink(m.ink))
                : p,
          );
      }
    }

    for (final SheetLabel l in geometry.labels) {
      final double size = screen
          ? math.max(l.sizeMm * ppm, _screenLabelPx)
          : l.sizeMm * ppm;
      drawSheetText(
        canvas,
        l.text,
        Offset(l.x * ppm, l.y * ppm),
        TextStyle(
          fontFamily: 'Inter',
          fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
          fontSize: size,
          color: const Color(0xFF11161C),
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
        maxWidth: screen
            ? math.max(l.maxWidthMm * ppm, _screenLabelPx * 5)
            : l.maxWidthMm * ppm,
        background: l.clearBehind ? const Color(0xFFFFFFFF) : null,
      );
    }
  }

  /// Steel is green, the outline is black, a rule is grey: the colours the
  /// page's own legend names, not a choice made here.
  static Color _ink(SheetInk ink) => switch (ink) {
        SheetInk.outline => const Color(0xFF11161C),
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
