import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;

import '../theme/tokens.dart';
import 'draw_leader.dart';
import 'text_direction.dart';

/// A footing's plan: the pad, the column standing on it, and the bottom mesh in
/// both directions.
///
/// The mesh is a grid, not a list of bars: a footing's steel is `barsB` lines
/// one way at `spacingB` and `barsL` the other at `spacingL`, and a painter that
/// takes a list of bars cannot say that. Both counts and both spacings are the
/// engine's own fields, so the drawing and the schedule print one mesh.
///
/// The middle band is the one cl 6-59 asks more steel in. It is drawn as a band
/// across the short direction, at the width the engine computed, because a mesh
/// drawn evenly is a mesh that under-provides in that band.
class FootingPlanPainter extends CustomPainter {
  FootingPlanPainter({
    required this.sizeBM,
    required this.sizeLM,
    required this.columnBMm,
    required this.columnHMm,
    required this.barsB,
    required this.barsL,
    required this.spacingBMm,
    required this.spacingLMm,
    required this.coverMm,
    required this.barDiaMm,
    required this.bandWidthMm,
    required this.t,
    this.paperPxPerMm = 12,
    this.fontFamily = 'Inter',
  });

  final double sizeBM;
  final double sizeLM;
  final double columnBMm;
  final double columnHMm;
  final int barsB;
  final int barsL;
  final double spacingBMm;
  final double spacingLMm;
  final double coverMm;
  final double barDiaMm;

  /// The width of the central band the short-direction steel is densified in,
  /// from the engine. Zero is a footing with no band rule applied.
  final double bandWidthMm;
  final AppTokens t;
  final double paperPxPerMm;
  final String fontFamily;

  bool get isEmpty =>
      sizeBM <= 0 || sizeLM <= 0 || barsB <= 0 || barsL <= 0;

  /// Where the bars run, in the plan's own millimetres from the pad's corner.
  /// The B-direction bars run along B and are spread across L; the L-direction
  /// bars the other way. Returned as line segments so a test can count them.
  (List<(Offset, Offset)>, List<(Offset, Offset)>) mesh() {
    if (isEmpty) return (const [], const []);
    final double inset = coverMm + barDiaMm / 2;
    final double b = sizeBM;
    final double l = sizeLM;
    final List<(Offset, Offset)> alongB = <(Offset, Offset)>[];
    for (var i = 0; i < barsB; i++) {
      final double y = barsB == 1
          ? l / 2
          : inset + (l - 2 * inset) * i / (barsB - 1);
      alongB.add((Offset(inset, y), Offset(b - inset, y)));
    }
    final List<(Offset, Offset)> alongL = <(Offset, Offset)>[];
    for (var i = 0; i < barsL; i++) {
      final double x = barsL == 1
          ? b / 2
          : inset + (b - 2 * inset) * i / (barsL - 1);
      alongL.add((Offset(x, inset), Offset(x, l - inset)));
    }
    return (alongB, alongL);
  }

  @override
  /// The three numbers the plan prints, from the values it was built with.
  ///
  /// One place for them, because the plan is drawn twice: as a picture for the
  /// report, and as page elements where it prints larger. Two drawings that
  /// build their own strings print two sets of numbers the first time one of
  /// them changes a rounding.
  String get labelB => '${sizeBM.round()}';
  String get labelL => '${sizeLM.round()}';
  String get labelColumn => '${columnBMm.round()} × ${columnHMm.round()}';

  void paint(Canvas canvas, Size size) {
    final double ppm = paperPxPerMm;
    if (isEmpty || ppm <= 0) return;

    const double padMm = 3;
    const double underMm = 8;
    const double sideMm = 12;
    final double boxW = size.width - 2 * padMm * ppm - sideMm * ppm;
    final double boxH = size.height - 2 * padMm * ppm - underMm * ppm;
    final double scale = math.min(boxW / sizeBM, boxH / sizeLM);
    final double w = sizeBM * scale;
    final double h = sizeLM * scale;
    final Offset o = Offset(padMm * ppm + (boxW - w) / 2, padMm * ppm);

    final Paint ink = Paint()..color = const Color(0xFF11161C);
    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.5 * ppm, 0.30 * ppm)
      ..color = const Color(0xFF11161C);
    // The palette: the mesh is green, the pad's outline black, the column grey.
    final Paint meshInk = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.30 * ppm, 0.15 * ppm)
      ..color = const Color(0xFF2E7D32);
    final Paint band = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.35 * ppm, 0.18 * ppm)
      ..color = const Color(0xFF666666);

    // The pad, then the bottom mesh over it.
    canvas.drawRect(Rect.fromLTWH(o.dx, o.dy, w, h), line);
    final (List<(Offset, Offset)> alongB, List<(Offset, Offset)> alongL) =
        mesh();
    for (final (Offset a, Offset b) in alongB) {
      canvas.drawLine(
          Offset(o.dx + a.dx * scale, o.dy + a.dy * scale),
          Offset(o.dx + b.dx * scale, o.dy + b.dy * scale),
          meshInk);
    }
    for (final (Offset a, Offset b) in alongL) {
      canvas.drawLine(
          Offset(o.dx + a.dx * scale, o.dy + a.dy * scale),
          Offset(o.dx + b.dx * scale, o.dy + b.dy * scale),
          meshInk);
    }

    // The band the short-direction steel is densified in, if the engine set one.
    if (bandWidthMm > 0 && bandWidthMm < sizeLM) {
      final double y0 = o.dy + (sizeLM - bandWidthMm) / 2 * scale;
      final double y1 = o.dy + (sizeLM + bandWidthMm) / 2 * scale;
      canvas.drawLine(Offset(o.dx, y0), Offset(o.dx + w, y0), band);
      canvas.drawLine(Offset(o.dx, y1), Offset(o.dx + w, y1), band);
    }

    // The column on the pad.
    final double cw = columnBMm * scale;
    final double ch = columnHMm * scale;
    canvas.drawRect(
      Rect.fromLTWH(o.dx + (w - cw) / 2, o.dy + (h - ch) / 2, cw, ch),
      line,
    );
    // The column is hatched so it reads as a column and not as a hole. The
    // hatch is clipped to the column: a hatch line that runs out of its own
    // rectangle is a line the reader takes for a bar.
    canvas.save();
    canvas.clipRect(
        Rect.fromLTWH(o.dx + (w - cw) / 2, o.dy + (h - ch) / 2, cw, ch));
    for (double x = -ch; x < cw + ch; x += 3 * ppm) {
      canvas.drawLine(
        Offset(o.dx + (w - cw) / 2 + x, o.dy + (h - ch) / 2),
        Offset(o.dx + (w - cw) / 2 + x - ch, o.dy + (h - ch) / 2 + ch),
        Paint()
          ..color = const Color(0xFF999999)
          ..strokeWidth = math.max(0.2 * ppm, 0.1 * ppm),
      );
    }
    canvas.restore();

    // The column's own width, dimensioned on the plan: a reader who measures
    // the drawing must find the column's size on it, not only in the table.
    _dim(canvas, ink, dimStyle0(ppm, fontFamily),
        from: Offset(o.dx + (w - cw) / 2, o.dy + (h - ch) / 2),
        to: Offset(o.dx + (w + cw) / 2, o.dy + (h - ch) / 2),
        horizontal: true,
        text: labelColumn,
        ppm: ppm,
        inside: true);

    // The two sizes of the pad, dimensioned.
    final TextStyle dimStyle = TextStyle(
      fontFamily: fontFamily,
      fontSize: 3.0 * ppm,
      color: const Color(0xFF000000),
      height: 1.0,
    );
    _dim(canvas, ink, dimStyle,
        from: Offset(o.dx, o.dy + h),
        to: Offset(o.dx + w, o.dy + h),
        horizontal: true,
        text: labelB,
        ppm: ppm);
    _dim(canvas, ink, dimStyle,
        from: Offset(o.dx + w, o.dy),
        to: Offset(o.dx + w, o.dy + h),
        horizontal: false,
        text: labelL,
        ppm: ppm);
  }

  static TextStyle dimStyle0(double ppm, String family) => TextStyle(
        fontFamily: family,
        fontSize: 2.6 * ppm,
        color: const Color(0xFF11161C),
        height: 1.0,
      );

  void _dim(
    Canvas canvas,
    Paint ink,
    TextStyle style, {
    required Offset from,
    required Offset to,
    required bool horizontal,
    required String text,
    required double ppm,
    bool inside = false,
  }) {
    if (inside) {
      // A dimension inside the drawing: the line on the column's own top edge
      // with a tick at each end, and the number above it.
      canvas.drawLine(from, to, ink);
      for (final Offset p in [from, to]) {
        canvas.drawLine(
            Offset(p.dx, p.dy - 1.2 * ppm), Offset(p.dx, p.dy + 1.2 * ppm), ink);
      }
      // The number clears the mesh behind it: a label with a green line through
      // it reads as two numbers.
      drawSheetText(canvas, text,
          Offset((from.dx + to.dx) / 2, from.dy - 1.4 * ppm), style,
          align: Alignment.bottomCenter,
          maxWidth: to.dx - from.dx + 20 * ppm,
          background: const Color(0xFFFFFFFF));
      return;
    }
    const double gap = 1.2;
    const double ext = 2.0;
    final double arrow = 1.6 * ppm;
    final double half = 0.45 * ppm;
    if (horizontal) {
      final double y = from.dy + gap * ppm;
      for (final double x in [from.dx, to.dx]) {
        canvas.drawLine(
            Offset(x, from.dy + 0.4 * ppm), Offset(x, y + ext * ppm), ink);
      }
      canvas.drawLine(Offset(from.dx, y), Offset(to.dx, y), ink);
      for (final Offset p in [Offset(from.dx, y), Offset(to.dx, y)]) {
        final double dir = p.dx == from.dx ? 1 : -1;
        canvas.drawPath(
          Path()
            ..moveTo(p.dx, p.dy)
            ..lineTo(p.dx + dir * arrow, p.dy - half)
            ..lineTo(p.dx + dir * arrow, p.dy + half)
            ..close(),
          ink,
        );
      }
      drawSheetText(canvas, text, Offset((from.dx + to.dx) / 2, y + 0.8 * ppm),
          style, align: Alignment.topCenter, maxWidth: to.dx - from.dx);
    } else {
      final double x = from.dx + gap * ppm;
      for (final double y in [from.dy, to.dy]) {
        canvas.drawLine(
            Offset(from.dx + 0.4 * ppm, y), Offset(x + ext * ppm, y), ink);
      }
      canvas.drawLine(Offset(x, from.dy), Offset(x, to.dy), ink);
      for (final Offset p in [Offset(x, from.dy), Offset(x, to.dy)]) {
        final double dir = p.dy == from.dy ? 1 : -1;
        canvas.drawPath(
          Path()
            ..moveTo(p.dx, p.dy)
            ..lineTo(p.dx - half, p.dy + dir * arrow)
            ..lineTo(p.dx + half, p.dy + dir * arrow)
            ..close(),
          ink,
        );
      }
      drawSheetText(canvas, text, Offset(x + 0.8 * ppm, (from.dy + to.dy) / 2),
          style, align: Alignment.centerLeft, maxWidth: 30 * ppm);
    }
  }

  @override
  bool shouldRepaint(FootingPlanPainter old) =>
      old.sizeBM != sizeBM ||
      old.sizeLM != sizeLM ||
      old.barsB != barsB ||
      old.barsL != barsL ||
      old.spacingBMm != spacingBMm ||
      old.spacingLMm != spacingLMm ||
      old.bandWidthMm != bandWidthMm ||
      old.t != t;

  static String? _faceFamily;

  static Future<String> _sheetFace() async {
    const String family = 'AstructSheetFace';
    if (_faceFamily == family) return family;
    final FontLoader loader = FontLoader(family)
      ..addFont(rootBundle.load('assets/fonts/Manrope-w400.ttf'));
    await loader.load();
    _faceFamily = family;
    return family;
  }

  /// The plan as a PNG authored at the size it prints. Null when the footing has
  /// no size or no mesh: a sheet with a blank plan says so instead of drawing
  /// one.
  static Future<Uint8List?> png({
    required double sizeBM,
    required double sizeLM,
    required double columnBMm,
    required double columnHMm,
    required int barsB,
    required int barsL,
    required double spacingBMm,
    required double spacingLMm,
    required double coverMm,
    required double barDiaMm,
    required double bandWidthMm,
    required AppTokens t,
    double heightMm = 56,
    double dpi = 300,
  }) async {
    final FootingPlanPainter probe = FootingPlanPainter(
      sizeBM: sizeBM,
      sizeLM: sizeLM,
      columnBMm: columnBMm,
      columnHMm: columnHMm,
      barsB: barsB,
      barsL: barsL,
      spacingBMm: spacingBMm,
      spacingLMm: spacingLMm,
      coverMm: coverMm,
      barDiaMm: barDiaMm,
      bandWidthMm: bandWidthMm,
      t: t,
    );
    if (probe.isEmpty) return null;
    final String fontFamily = await _sheetFace();
    final double ppm = dpi / 25.4;
    const double padMm = 3;
    const double underMm = 8;
    const double sideMm = 12;
    // The image takes the plan's own proportions, plus the two dimensions.
    final double planH = heightMm - underMm - 3;
    final double planW = planH * sizeBM / sizeLM;
    final double px = (planW + sideMm + padMm) * ppm;
    final double py = heightMm * ppm;
    final ui.PictureRecorder rec = ui.PictureRecorder();
    final Canvas canvas = Canvas(rec);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, px, py),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    FootingPlanPainter(
      sizeBM: sizeBM,
      sizeLM: sizeLM,
      columnBMm: columnBMm,
      columnHMm: columnHMm,
      barsB: barsB,
      barsL: barsL,
      spacingBMm: spacingBMm,
      spacingLMm: spacingLMm,
      coverMm: coverMm,
      barDiaMm: barDiaMm,
      bandWidthMm: bandWidthMm,
      t: t,
      paperPxPerMm: ppm,
      fontFamily: fontFamily,
    ).paint(canvas, Size(px, py));
    final ui.Image img =
        await rec.endRecording().toImage(px.round(), py.round());
    final ByteData? data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }
}
