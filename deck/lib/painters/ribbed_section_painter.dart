/// The ribbed panel's own section, drawn from the four numbers on the page.
///
/// Nothing here is a picture of a ribbed slab: every line is the number the
/// field carries - the topping, the overall depth, the rib width and the clear
/// space between ribs - laid out at one horizontal scale, with the vertical
/// stretched by a stated factor because 300 mm across a 4 m bay is a hairline
/// and a hairline cannot be read.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../engine/design/slab/ribbed_slab.dart';
import '../l10n/l10n.dart';
import '../theme/tokens.dart';
import '../report/sheet_steps.dart';

class RibbedSectionPainter extends CustomPainter {
  RibbedSectionPainter({
    required this.kind,
    required this.clearSpaceMm,
    required this.ribWidthMm,
    required this.toppingMm,
    required this.depthMm,
    required this.spanM,
    required this.tokens,
    required this.arabic,
  });

  final RibbedKind kind;
  final double clearSpaceMm;
  final double ribWidthMm;
  final double toppingMm;
  final double depthMm;
  final double spanM;
  final AppTokens tokens;
  final bool arabic;

  /// The vertical stretch, printed on the drawing. The horizontal scale is the
  /// bay, the vertical is not, and a section that stretches one axis without
  /// saying so is a section a reader measures from.
  static const double verticalExaggeration = 3;

  static const double _margin = 16;
  static const double _topRoom = 46;
  static const double _bottomRoom = 46;

  @override
  void paint(Canvas canvas, Size size) {
    final double spanMm = spanM * 1000;
    final double pitch = ribWidthMm + clearSpaceMm;
    final double ribDepth = depthMm - toppingMm;
    if (spanMm <= 0 || pitch <= 0 || ribDepth <= 0 || toppingMm <= 0) return;

    final double drawWidth = size.width - 2 * _margin;
    final double sx = drawWidth / spanMm;
    final double sy = sx * verticalExaggeration;
    final double top = _topRoom;
    final double tsPx = toppingMm * sy;
    final double ribPx = math.min(ribDepth * sy, size.height - _topRoom - _bottomRoom - tsPx);
    if (ribPx <= 2) return;
    final double bottom = top + tsPx + ribPx;
    final double left = _margin;
    final double right = left + drawWidth;

    // The fill stays light and the outline does not: a section drawn in the
    // border colour is a section a man reads on a phone in the sun as a blank
    // box. The concrete is the light tone; every edge that carries meaning -
    // the rib, the topping - is drawn in the text colour.
    final Paint concrete = Paint()..color = tokens.border.withValues(alpha: 0.30);
    final Paint ribInk = Paint()
      ..color = tokens.text
      ..strokeWidth = 0.9
      ..style = PaintingStyle.stroke;
    final Paint ink = Paint()
      ..color = tokens.text
      ..strokeWidth = 0.9
      ..style = PaintingStyle.stroke;
    final Paint dim = Paint()
      ..color = tokens.muted
      ..strokeWidth = 0.6;

    // The topping, across the whole bay.
    canvas.drawRect(Rect.fromLTRB(left, top, right, top + tsPx), concrete);

    // The ribs, at their own width and at the pitch the field states.
    final int ribs = (spanMm / pitch).floor() + 1;
    for (int i = 0; i < ribs; i++) {
      final double x = left + i * pitch * sx;
      final double w = math.min(ribWidthMm * sx, right - x);
      if (w <= 0) break;
      final Rect r = Rect.fromLTRB(x, top + tsPx, x + w, bottom);
      canvas.drawRect(r, concrete);
      canvas.drawRect(r, ribInk);
      // The block sits between this rib and the next one: it is not concrete,
      // so it is drawn as an outline and never filled.
      final double nx = x + pitch * sx;
      if (i < ribs - 1 && nx <= right + 0.5) {
        final Rect b = Rect.fromLTRB(x + w, top + tsPx, math.min(nx, right), bottom);
        _dashedRect(canvas, b, dim);
      }
    }

    // The topping's own outline over the ribs.
    canvas.drawRect(Rect.fromLTRB(left, top, right, top + tsPx), ink);

    String L(String key) => arabic ? arOf(key) : key;
    double text(String s, Offset at,
        {double fontSize = 9, Color? colour, double? maxWidth}) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: s,
          style: TextStyle(
            fontSize: fontSize,
            color: colour ?? tokens.muted,
            height: 1.2,
            fontFamily: 'Inter',
            fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
          ),
        ),
        textDirection: arabic ? TextDirection.rtl : TextDirection.ltr,
      )..layout(maxWidth: maxWidth ?? size.width);
      tp.paint(canvas, at);
      return tp.height;
    }

    // ---- the depth, at the right edge -------------------------------------
    final double dimX = right - 2;
    canvas.drawLine(Offset(dimX, top), Offset(dimX, bottom), dim);
    for (final double y in <double>[top, top + tsPx, bottom]) {
      canvas.drawLine(Offset(dimX - 4, y), Offset(dimX + 4, y), dim);
    }

    // ---- the rib width and the clear space, under one rib -----------------
    final double dimY = bottom + 12;
    canvas.drawLine(Offset(left, dimY), Offset(left + ribWidthMm * sx, dimY), dim);
    final double gapStart = left + ribWidthMm * sx;
    final double gapEnd = gapStart + clearSpaceMm * sx;
    canvas.drawLine(Offset(gapStart, dimY), Offset(gapEnd, dimY), dim);
    for (final double x in <double>[left, gapStart, gapEnd]) {
      canvas.drawLine(Offset(x, dimY - 3), Offset(x, dimY + 3), dim);
    }

    // ---- the bay, above the topping ---------------------------------------
    canvas.drawLine(Offset(left, top - 6), Offset(right, top - 6), dim);
    for (final double x in <double>[left, right]) {
      canvas.drawLine(Offset(x, top - 10), Offset(x, top - 2), dim);
    }

    // ---- the numbers, in one line under the drawing -----------------------
    // A 120 mm rib is ten pixels wide on a 4 m bay: its own dimension line is
    // there, and the number for it is here. Printed on the line, the rib's
    // number and the gap's number would sit on top of each other and read as
    // one word.
    final String spacing = kind == RibbedKind.waffle
        ? 'S = ${(ribWidthMm + clearSpaceMm).toStringAsFixed(0)}'
        : 'e = ${clearSpaceMm.toStringAsFixed(0)}';
    text(
      'ts = ${toppingMm.toStringAsFixed(0)} · t = ${depthMm.toStringAsFixed(0)} · '
      'b = ${ribWidthMm.toStringAsFixed(0)} · $spacing',
      Offset(left, dimY + 8),
      fontSize: 9,
      colour: tokens.text,
      maxWidth: drawWidth,
    );
    text(
      'L = ${spanM.toStringAsFixed(2)} m · ${L('vertical scale x3')}',
      Offset(left, dimY + 24),
      fontSize: 8,
      maxWidth: drawWidth,
    );
  }

  void _dashedRect(Canvas canvas, Rect r, Paint p) {
    const double dash = 4;
    const double gap = 3;
    for (final double x in stepsAcrossOrNone(from: r.left, to: r.right, step: dash + gap)) {
      canvas.drawLine(Offset(x, r.top), Offset(math.min(x + dash, r.right), r.top), p);
      canvas.drawLine(Offset(x, r.bottom), Offset(math.min(x + dash, r.right), r.bottom), p);
    }
    for (final double y in stepsAcrossOrNone(from: r.top, to: r.bottom, step: dash + gap)) {
      canvas.drawLine(Offset(r.left, y), Offset(r.left, math.min(y + dash, r.bottom)), p);
      canvas.drawLine(Offset(r.right, y), Offset(r.right, math.min(y + dash, r.bottom)), p);
    }
  }

  @override
  bool shouldRepaint(RibbedSectionPainter old) =>
      old.kind != kind ||
      old.clearSpaceMm != clearSpaceMm ||
      old.ribWidthMm != ribWidthMm ||
      old.toppingMm != toppingMm ||
      old.depthMm != depthMm ||
      old.spanM != spanM ||
      old.arabic != arabic ||
      old.tokens != tokens;
}
