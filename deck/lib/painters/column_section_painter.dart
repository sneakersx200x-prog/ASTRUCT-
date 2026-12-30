import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;

import '../theme/tokens.dart';
import 'draw_leader.dart';
import 'drawing_words.dart';

/// Where the section sits in the box it is drawn into.
class _SectionFit {
  const _SectionFit({
    required this.scale,
    required this.w,
    required this.h,
    required this.origin,
    required this.screen,
    required this.ppm,
  });
  final double scale, w, h;
  final Offset origin;
  final bool screen;
  final double ppm;
}

/// The section a column is drawn as. A circular column drawn on the rectangular
/// painter comes out a square, and a square column reads as a design that was
/// made for another building, so the shape is stated and never inferred from
/// b == h.
enum ColumnShape { rectangular, circular }

/// A column's section: the concrete, the tie, and the bars the design placed
/// round the perimeter the way a bar-bender ties them.
///
/// The painter takes numbers, not a result type, so the rectangular engine's
/// group and the circular engine's result both reach it, and the shape is a
/// parameter rather than a guess.
class ColumnSectionPainter extends CustomPainter {
  ColumnSectionPainter({
    required this.bMm,
    required this.hMm,
    required this.barCount,
    required this.coverMm,
    required this.barDiaMm,
    required this.tieDiaMm,
    required this.t,
    this.shape = ColumnShape.rectangular,
    this.paperPxPerMm,
    this.fontFamily = 'Inter',
    this.withBarCall = true,
    this.tieEndMm,
    this.tieMidMm,
    this.confineLengthMm,
    this.selectedBar,
    this.code,
    this.fontFamilyFallback,
    this.sourceNote,
  });

  /// Where the numbers on this drawing come from: the section from the engine
  /// or from the sheet, the cover from the project's card. A drawing that says
  /// 450 x 450 and 25 without saying who chose them is a drawing a reader has
  /// to take on trust, and the one number he cannot check is the one he will
  /// build wrong. Null prints nothing.
  final String? sourceNote;

  /// The faces to fall back to when [fontFamily] has no Arabic glyph.
  ///
  /// A caller that names a face names one face; the code label and the bar call
  /// on this drawing are Arabic in an Arabic session, and a face without Arabic
  /// glyphs prints them as empty boxes. Null is the app's own chain.
  final List<String>? fontFamilyFallback;

  /// The column's own name - `C1-G1` - drawn inside the drawing.
  ///
  /// The card prints it in its title too, and that is not a duplicate on the
  /// sheet: a section is cropped out of the page, printed, and pinned to a wall
  /// beside five others that are the same 450 square, and a section with no
  /// name on it is one nobody can say belongs to the column it was designed
  /// for. It sits in the drawing, not over it, so the picture carries it
  /// wherever the picture goes.
  final String? code;

  /// The bar the screen has selected, by its place in [barPositions]. Null is
  /// no selection, and the number is the same one the finger reports: the
  /// drawing and the hit-test read one list, so a bar cannot be drawn third and
  /// named fourth.
  final int? selectedBar;

  /// The two tie spacings and the length the tight one runs over, when the
  /// column has a confinement region. Null is a column tied at one spacing.
  final double? tieEndMm;
  final double? tieMidMm;
  final double? confineLengthMm;

  /// The section's two sizes. On a circular column both are the diameter.
  final double bMm;
  final double hMm;
  final int barCount;
  final double coverMm;
  final double barDiaMm;
  final double tieDiaMm;
  final ColumnShape shape;
  final AppTokens t;

  /// Pixels per paper millimetre: pen weights, pads and label sizes are paper.
  ///
  /// Null is a screen: the section is fitted to the canvas it is handed and its
  /// pens, pads and numbers are pixels, because a page laid out for a sheet and
  /// shown at a phone's width draws a section with bars bigger than the concrete
  /// and dimensions wider than the box.
  final double? paperPxPerMm;
  final String fontFamily;
  final bool withBarCall;

  /// The section has nothing to draw: a size nobody entered is not a section,
  /// and a sheet drawn at zero is a sheet that lies about what it knows.
  bool get isEmpty => bMm <= 0 || hMm <= 0 || barCount <= 0;

  /// The bar call, as one line: how many bars, how big, and the tie.
  String get barCall => barCallFor(
        barCount: barCount,
        barDiaMm: barDiaMm,
        tieDiaMm: tieDiaMm,
      );

  /// The call this painter's own section carries, both spacings when there are
  /// two.
  String get sectionCall => barCallFor(
        barCount: barCount,
        barDiaMm: barDiaMm,
        tieDiaMm: tieDiaMm,
        tieEndMm: tieEndMm,
        tieMidMm: tieMidMm,
        confineLengthMm: confineLengthMm,
      );

  /// The call on the drawing. A column with a confinement region has two tie
  /// spacings, and a call that prints only one of them prints the wrong one: a
  /// drawing saying `Ø8@200` where the column is tied at 100 over the joint is
  /// a drawing the bar-bender builds 200 from, and nothing on it says otherwise.
  static String barCallFor({
    required int barCount,
    required double barDiaMm,
    required double tieDiaMm,
    double? tieEndMm,
    double? tieMidMm,
    double? confineLengthMm,
  }) {
    final String bars = '$barCount Ø${barDiaMm.round()}';
    final String tie;
    if (tieEndMm == null) {
      tie = '';
    } else if (tieMidMm == null || tieMidMm == tieEndMm) {
      tie = '  ·  Ø${tieDiaMm.round()}@${tieEndMm.round()}';
    } else {
      // Both spacings, and the length the tight one runs over: the man reading
      // it has to know where the 100 stops.
      final String conf = confineLengthMm == null
          ? ''
          : ' (${confineLengthMm.round()})';
      tie = '  ·  Ø${tieDiaMm.round()}@${tieEndMm.round()}${conf}'
          '/@${tieMidMm.round()}';
    }
    return '$bars$tie';
  }

  /// Where the bars go, in the section's own millimetres, y downwards from the
  /// top. Round the tie for a rectangle, round a circle inside it for a round
  /// column; the count is the design's, never a layout this painter chose.
  ///
  /// The places are a static function because the page draws the same section
  /// from marks ([ColumnSectionGeometry]) and a bar placed twice, once for the
  /// picture and once for the page, is two drawings of one column.
  List<Offset> barPositions() => <Offset>[
        for (final (double x, double y) in positionsFor(
          shape: shape,
          bMm: bMm,
          hMm: hMm,
          barCount: barCount,
          coverMm: coverMm,
          tieDiaMm: tieDiaMm,
          barDiaMm: barDiaMm,
        ))
          Offset(x, y),
      ];

  /// The bars' places for a section of these numbers, in the section's own
  /// millimetres.
  /// Where the section sits in the box it is given: the scale, the drawn size
  /// and the corner. The drawing and the finger both read this, so a bar is
  /// where the picture puts it and nowhere else.
  _SectionFit _fitFor(Size size) {
    final bool screen = paperPxPerMm == null;
    final double ppm = paperPxPerMm ?? 0;
    final double padPx = screen ? 6 : 3 * ppm;
    final double sidePx = screen ? 34 : (shape == ColumnShape.circular ? 10 : 12) * ppm;
    // The source line under the call needs its own room: a line drawn past the
    // box is a line the canvas clips.
    final double underPx = screen
        ? (withBarCall ? 46 : 8) + (sourceNote == null ? 0 : 18)
        : (withBarCall ? 22 : 5) * ppm;
    final double boxW = size.width - 2 * padPx - sidePx;
    final double boxH = size.height - 2 * padPx - underPx;
    final double scale = bMm > 0 && hMm > 0 && boxW > 0 && boxH > 0
        ? math.min(boxW / bMm, boxH / hMm)
        : 0.0;
    final double w = bMm * scale;
    final double h = hMm * scale;
    return _SectionFit(
      scale: scale,
      w: w,
      h: h,
      origin: Offset(padPx + (boxW - w) / 2, padPx),
      screen: screen,
      ppm: ppm,
    );
  }

  /// Which bar a finger is on, by its place in [barPositions] - the list the
  /// drawing draws from. The index is the bar's number, so the screen and the
  /// picture cannot disagree about which bar was picked.
  int? barIndexAt(Offset local, Size size) {
    if (isEmpty || size.width <= 0 || size.height <= 0) return null;
    final _SectionFit fit = _fitFor(size);
    if (fit.scale <= 0) return null;
    final double r = math.max(
      barDiaMm * fit.scale / 2,
      fit.screen ? 1.6 : 0.9 * fit.ppm,
    );
    final double reach = math.max(r + 8, 14);
    final List<Offset> bars = barPositions();
    int? best;
    double bestDistance = double.infinity;
    for (int i = 0; i < bars.length; i++) {
      final Offset centre = Offset(
        fit.origin.dx + bars[i].dx * fit.scale,
        fit.origin.dy + bars[i].dy * fit.scale,
      );
      final double d = (local - centre).distance;
      if (d <= reach && d < bestDistance) {
        best = i;
        bestDistance = d;
      }
    }
    return best;
  }

  static List<(double, double)> positionsFor({
    required ColumnShape shape,
    required double bMm,
    required double hMm,
    required int barCount,
    required double coverMm,
    required double tieDiaMm,
    required double barDiaMm,
  }) {
    if (bMm <= 0 || hMm <= 0 || barCount <= 0) return const <(double, double)>[];
    final double inset = coverMm + tieDiaMm + barDiaMm / 2;
    if (shape == ColumnShape.circular) {
      final double radius = math.max(bMm / 2 - inset, 0);
      final double cx = bMm / 2;
      final double cy = hMm / 2;
      return <(double, double)>[
        for (var i = 0; i < barCount; i++)
          (
            cx + radius * math.cos(2 * math.pi * i / barCount - math.pi / 2),
            cy + radius * math.sin(2 * math.pi * i / barCount - math.pi / 2),
          ),
      ];
    }
    final double w = math.max(bMm - 2 * inset, 0);
    final double d = math.max(hMm - 2 * inset, 0);
    final double perimeter = 2 * (w + d);
    if (perimeter <= 0) return const <(double, double)>[];
    final List<(double, double)> out = <(double, double)>[];
    for (var i = 0; i < barCount; i++) {
      double s = perimeter * i / barCount;
      if (s <= w) {
        out.add((inset + s, hMm - inset)); // bottom face, left to right
      } else if ((s -= w) <= d) {
        out.add((bMm - inset, hMm - inset - s)); // right face, upwards
      } else if ((s -= d) <= w) {
        out.add((bMm - inset - s, inset)); // top face, right to left
      } else {
        s -= w;
        out.add((inset, inset + s)); // left face, downwards
      }
    }
    return out;
  }

  static TextStyle _dimStyle(
    String family,
    double unit,
    double textPx,
    Color color,
    List<String> fallback,
  ) =>
      TextStyle(
        fontFamily: family,
        fontFamilyFallback: fallback,
        fontSize: textPx,
        color: color,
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
  }) {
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
  void paint(Canvas canvas, Size size) {
    final bool screen = paperPxPerMm == null;
    // Paper: the sheet's own millimetres. Screen: the pad and the two dimension
    // lanes in pixels, and a floor under the numbers so they stay readable when
    // a 450 mm section is drawn 248 px wide.
    final double ppm = paperPxPerMm ?? 0;
    // The unit the dimension lines are offset by: paper millimetres on a sheet,
    // pixels on a screen.
    final double unit = screen ? 7 : ppm;
    final double textPx = screen ? 10 : 3 * ppm;
    if (isEmpty || (!screen && ppm <= 0)) return;

    final _SectionFit fit = _fitFor(size);
    final double scale = fit.scale;
    final double w = fit.w;
    final double h = fit.h;
    final Offset o = fit.origin;

    // The printed palette: red for the main bars, blue for the ties, the
    // page's own ink for the outline and the dimensions.
    //
    // On paper the ink is the sheet's near-black, because the sheet is white
    // and that is what a drawing is printed in. On a screen it is the theme's
    // text colour: this card is drawn on the dark surface (0xFF111113) and the
    // sheet's near-black (0xFF11161C) against it is a contrast of 1.04 to 1 -
    // the outline and both dimension lines were drawn, correctly placed, and
    // invisible. The bars and the tie stayed visible because they carry their
    // own colours, which is why the drawing looked like a section with no
    // dimensions instead of a section with no ink.
    final Color inkColor = screen ? t.text : const Color(0xFF11161C);
    final Paint ink = Paint()..color = const Color(0xFFC62828);
    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = screen ? 1.4 : math.max(0.5 * ppm, 0.30 * ppm)
      ..color = inkColor;
    final Paint light = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = screen ? 1.0 : math.max(0.35 * ppm, 0.18 * ppm)
      // The tie follows the theme on a screen: the sheet's blue is chosen for
      // white paper, and on the dark card it measured 2.20 to 1 - a link drawn
      // and barely there. The printed sheet keeps the paper's blue.
      ..color = screen ? t.blue : const Color(0xFF1565C0);

    // The concrete, and the tie at the cover.
    final double c = (coverMm + tieDiaMm) * scale;
    if (shape == ColumnShape.circular) {
      final Offset centre = Offset(o.dx + w / 2, o.dy + h / 2);
      canvas.drawCircle(centre, w / 2, line);
      canvas.drawCircle(centre, w / 2 - c, light);
    } else {
      canvas.drawRect(Rect.fromLTWH(o.dx, o.dy, w, h), line);
      canvas.drawRect(
        Rect.fromLTWH(o.dx + c, o.dy + c, w - 2 * c, h - 2 * c),
        light,
      );
    }

    // The bars, at the places the tie puts them.
    final double r = math.max(barDiaMm * scale / 2, screen ? 1.6 : 0.9 * ppm);
    final List<Offset> bars = barPositions();
    for (int i = 0; i < bars.length; i++) {
      final Offset centre = Offset(o.dx + bars[i].dx * scale, o.dy + bars[i].dy * scale);
      if (i == selectedBar) {
        // A ring round the bar he picked: the bar is a dot at this size, and a
        // dot that is picked has to look picked.
        canvas.drawCircle(
          centre,
          r + (screen ? 4.0 : 2.0 * ppm),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = screen ? 2.0 : 0.6 * ppm
            ..color = screen ? t.amber : const Color(0xFF11161C),
        );
      }
      canvas.drawCircle(centre, r, ink);
    }

    final Paint dimInk = Paint()..color = inkColor;
    final TextStyle dimStyle = _dimStyle(fontFamily, unit, textPx, inkColor,
        fontFamilyFallback ?? kArabicFallback);

    // The column's code, inside the concrete and clear of the bars that ring
    // the perimeter: the picture has to say which column it is.
    final String? name = code;
    if (name != null && name.trim().isNotEmpty) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: name,
          style: TextStyle(
            fontFamily: fontFamily,
            fontFamilyFallback: fontFamilyFallback ?? kArabicFallback,
            fontSize: textPx * (screen ? 1.1 : 1.25),
            fontWeight: FontWeight.w600,
            color: inkColor,
            height: 1.0,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final double pad = screen ? 3 : 1.2 * ppm;
      // A rectangle has a corner to sit in; a circle has none, and the corner
      // of its bounding box is outside the concrete - the name goes at the top
      // of the circle instead, over the middle of it.
      // Clear of the corner bar: the code is a name on the drawing, not ink
      // laid over a bar the bar-bender has to count.
      final Offset at = shape == ColumnShape.circular
          ? Offset(o.dx + (w - tp.width) / 2, o.dy + c + pad)
          : Offset(o.dx + c + 2.4 * r + pad, o.dy + c + pad);
      tp.paint(canvas, at);
    }
    if (shape == ColumnShape.circular) {
      // One diameter, dimensioned under the circle: a line through the section
      // crosses the bars and reads as geometry that is not there.
      _dim(canvas, dimInk, dimStyle,
          from: Offset(o.dx, o.dy + h),
          to: Offset(o.dx + w, o.dy + h),
          horizontal: true,
          text: 'Ø${bMm.round()}',
          ppm: unit);
    } else {
      _dim(canvas, dimInk, dimStyle,
          from: Offset(o.dx, o.dy + h),
          to: Offset(o.dx + w, o.dy + h),
          horizontal: true,
          text: '${bMm.round()}',
          ppm: unit);
      _dim(canvas, dimInk, dimStyle,
          from: Offset(o.dx + w, o.dy),
          to: Offset(o.dx + w, o.dy + h),
          horizontal: false,
          text: '${hMm.round()}',
          ppm: unit);
    }
    if (screen) {
      // The cover, measured where it is: from the concrete face to the tie, at
      // the left of the section with its own leader lines. A section with a
      // bar call and no cover is a section the bar-bender sets the steel in by
      // eye.
      final double leaderX = math.max(2, o.dx - 10);
      final Paint lead = Paint()
        ..color = inkColor.withValues(alpha: 0.55)
        ..strokeWidth = 0.8;
      canvas.drawLine(Offset(o.dx, o.dy), Offset(leaderX, o.dy), lead);
      canvas.drawLine(Offset(o.dx, o.dy + c), Offset(leaderX, o.dy + c), lead);
      _dim(canvas, dimInk, dimStyle,
          from: Offset(leaderX, o.dy),
          to: Offset(leaderX, o.dy + c),
          horizontal: false,
          text: '${coverMm.round()}',
          ppm: unit);
    }
    if (!withBarCall) return;
    drawSheetText(
      canvas,
      // The call on the screen carries the tie spacings when the design has
      // them: "8 Ø16" says how much steel, and nothing says how far apart the
      // ties go - which is the number the site asks for.
      screen && (tieEndMm != null || tieMidMm != null) ? sectionCall : barCall,
      // Below the dimension line and its number. It used to sit 10 px under
      // the section, which is where the bottom dimension's own text is: the
      // width and the bar call were printed on top of each other, and two
      // numbers written over each other are neither of them readable.
      Offset(size.width / 2, o.dy + h + (screen ? 30 : 12.0 * ppm)),
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: fontFamilyFallback ?? kArabicFallback,
        fontSize: screen ? 11 : 2.6 * ppm,
        height: 1.0,
        color: screen ? t.text : const Color(0xFF000000),
      ),
      align: Alignment.topCenter,
      maxWidth: size.width - 2 * (screen ? 6 : 3 * ppm),
    );
    final String? note = sourceNote;
    if (screen && note != null && note.trim().isNotEmpty) {
      drawSheetText(
        canvas,
        drawingText(note),
        Offset(size.width / 2, o.dy + h + 48),
        TextStyle(
          fontFamily: fontFamily,
          fontFamilyFallback: fontFamilyFallback ?? kArabicFallback,
          fontSize: 10,
          height: 1.0,
          color: t.faint,
        ),
        align: Alignment.topCenter,
        maxWidth: size.width - 12,
      );
    }
  }

  @override
  bool shouldRepaint(ColumnSectionPainter old) =>
      old.bMm != bMm ||
      old.hMm != hMm ||
      old.selectedBar != selectedBar ||
      old.barCount != barCount ||
      old.coverMm != coverMm ||
      old.barDiaMm != barDiaMm ||
      old.tieDiaMm != tieDiaMm ||
      old.shape != shape ||
      old.t != t ||
      old.paperPxPerMm != paperPxPerMm ||
      old.fontFamily != fontFamily ||
      old.withBarCall != withBarCall ||
      old.sourceNote != sourceNote ||
      old.tieEndMm != tieEndMm ||
      old.tieMidMm != tieMidMm ||
      old.confineLengthMm != confineLengthMm;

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

  /// The section as a PNG authored at the size it prints, so its numbers print
  /// at 3 mm instead of shrinking with a stretched image. Null when the section
  /// has no size: a sheet with a blank drawing says so, it does not draw one.
  static Future<Uint8List?> png({
    required double bMm,
    required double hMm,
    required int barCount,
    required double coverMm,
    required double barDiaMm,
    required double tieDiaMm,
    required AppTokens t,
    ColumnShape shape = ColumnShape.rectangular,
    double heightMm = 46,
    double dpi = 300,
    bool withBarCall = false,
    double? tieEndMm,
    double? tieMidMm,
    double? confineLengthMm,
  }) async {
    final ColumnSectionPainter probe = ColumnSectionPainter(
      bMm: bMm,
      hMm: hMm,
      barCount: barCount,
      coverMm: coverMm,
      barDiaMm: barDiaMm,
      tieDiaMm: tieDiaMm,
      t: t,
      shape: shape,
      tieEndMm: tieEndMm,
      tieMidMm: tieMidMm,
      confineLengthMm: confineLengthMm,
    );
    if (probe.isEmpty) return null;
    final String fontFamily = await _sheetFace();
    final double ppm = dpi / 25.4;
    final double underMm = withBarCall ? 15 : 5;
    const double sideMm = 12;
    final double sectionH = heightMm - underMm - 3;
    // The section keeps its own proportions: a 300 x 900 column is three times
    // as tall as it is wide on the paper.
    final double sectionW = sectionH * bMm / hMm;

    double callMm = 0;
    if (withBarCall) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: probe.barCall,
          style: TextStyle(fontFamily: fontFamily, fontFamilyFallback: kArabicFallback, fontSize: 2.6 * ppm),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      callMm = tp.width / ppm + 6;
    }

    final double px = math.max(sectionW + sideMm, callMm) * ppm;
    final double py = heightMm * ppm;
    final ui.PictureRecorder rec = ui.PictureRecorder();
    final Canvas canvas = Canvas(rec);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, px, py),
      Paint()..color = const Color(0xFFFFFFFF),
    );
    ColumnSectionPainter(
      bMm: bMm,
      hMm: hMm,
      barCount: barCount,
      coverMm: coverMm,
      barDiaMm: barDiaMm,
      tieDiaMm: tieDiaMm,
      t: t,
      shape: shape,
      paperPxPerMm: ppm,
      fontFamily: fontFamily,
      withBarCall: withBarCall,
      tieEndMm: tieEndMm,
      tieMidMm: tieMidMm,
      confineLengthMm: confineLengthMm,
    ).paint(canvas, Size(px, py));
    final ui.Image img =
        await rec.endRecording().toImage(px.round(), py.round());
    final ByteData? data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }
}
