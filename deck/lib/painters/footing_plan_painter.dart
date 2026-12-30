import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;

import '../theme/tokens.dart';
import 'draw_leader.dart';
import 'footing_plan_geometry.dart';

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
    this.callLabel = '',
    this.paperPxPerMm,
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

  /// The line under the plan: the cover, the bar, its spacing and the depth.
  /// Empty is a caller that has no numbers to print, and the plan is then the
  /// two dimensions alone.
  final String callLabel;
  final AppTokens t;
  /// Pixels per paper millimetre. Null is a screen: the page is the canvas
  /// divided by [screenPaperPxPerMm], pens never go under a pixel, and a label
  /// never under [screenLabelPx]. A sheet's 3 mm number drawn at the sheet's
  /// own 12 px/mm on a phone card is a 36 px number on a 25 mm page: the
  /// drawing is cropped and the numbers are cut in half.
  final double? paperPxPerMm;

  static const double screenPaperPxPerMm = 3;
  static const double screenLabelPx = 9;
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

  /// The three numbers the plan prints, from the values it was built with.
  ///
  /// One place for them, because the plan is drawn twice: as a picture for the
  /// report, and as page elements where it prints larger. Two drawings that
  /// build their own strings print two sets of numbers the first time one of
  /// them changes a rounding.
  String get labelB => '${sizeBM.round()}';
  String get labelL => '${sizeLM.round()}';
  String get labelColumn => '${columnBMm.round()} × ${columnHMm.round()}';

  /// The plan's marks, laid out on a page of [paperW] x [paperH] millimetres.
  ///
  /// This is the drawing. A renderer that draws these marks is a backend, not a
  /// second drawing: the picture for the report and the page that prints at A1
  /// read the same list.
  FootingPlanGeometry geometry(double paperW, double paperH) {
    final (List<(Offset, Offset)> alongB, List<(Offset, Offset)> alongL) =
        mesh();
    return FootingPlanGeometry.build(
      paperW: paperW,
      paperH: paperH,
      sizeBM: sizeBM,
      sizeLM: sizeLM,
      columnBMm: columnBMm,
      columnHMm: columnHMm,
      barsB: barsB,
      barsL: barsL,
      coverMm: coverMm,
      barDiaMm: barDiaMm,
      bandWidthMm: bandWidthMm,
      labelB: labelB,
      labelL: labelL,
      labelColumn: labelColumn,
      callLabel: callLabel,
      meshB: <(double, double, double, double)>[
        for (final (Offset a, Offset b) in alongB) (a.dx, a.dy, b.dx, b.dy),
      ],
      meshL: <(double, double, double, double)>[
        for (final (Offset a, Offset b) in alongL) (a.dx, a.dy, b.dx, b.dy),
      ],
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final bool screen = paperPxPerMm == null;
    final double ppm = paperPxPerMm ?? screenPaperPxPerMm;
    if (isEmpty || ppm <= 0) return;
    final FootingPlanGeometry g = geometry(size.width / ppm, size.height / ppm);
    if (g.scale <= 0) return;

    for (final SheetMark m in g.marks) {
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

    for (final SheetLabel l in g.labels) {
      final TextStyle style = TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
        fontSize: screen
            ? math.max(l.sizeMm * ppm, screenLabelPx)
            : l.sizeMm * ppm,
        // The sheet's near-black on paper; the card's text colour on a screen,
        // where that near-black is 1.04 to 1 against the dark surface and the
        // footing's outline and numbers were drawn and invisible.
        color: screen ? t.text : const Color(0xFF11161C),
        height: 1.0,
      );
      drawSheetText(
        canvas,
        l.text,
        Offset(l.x * ppm, l.y * ppm),
        style,
        align: switch (l.align) {
          SheetLabelAlign.bottomCentre => Alignment.bottomCenter,
          SheetLabelAlign.topCentre => Alignment.topCenter,
          SheetLabelAlign.centreLeft => Alignment.centerLeft,
          SheetLabelAlign.centreRight => Alignment.centerRight,
          SheetLabelAlign.centre => Alignment.center,
        },
        // A screen's label is bigger than the paper millimetres the geometry
        // reserved for it, so its lane is widened with it: a dimension cut to
        // "2..." is a number nobody can read.
        maxWidth: screen
            ? math.max(l.maxWidthMm * ppm, screenLabelPx * 5)
            : l.maxWidthMm * ppm,
        background: l.clearBehind
            ? (screen ? t.surface : const Color(0xFFFFFFFF))
            : null,
      );
    }
  }

  /// The colour of an ink. Meaning, not taste: steel is green, a spacing rule is
  /// grey, the hatch is lighter than the outline it sits in.
  Color _ink(SheetInk ink, {required bool screen}) =>
      screen ? screenInkFor(ink, t) : Color(sheetPaperInkArgb(ink));

  @override
  bool shouldRepaint(FootingPlanPainter old) =>
      old.sizeBM != sizeBM ||
      old.sizeLM != sizeLM ||
      old.barsB != barsB ||
      old.barsL != barsL ||
      old.spacingBMm != spacingBMm ||
      old.spacingLMm != spacingLMm ||
      old.bandWidthMm != bandWidthMm ||
      old.callLabel != callLabel ||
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
