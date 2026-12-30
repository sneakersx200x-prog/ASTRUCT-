import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;

import '../engine/design/beam/beam_design.dart';
import '../theme/tokens.dart';
import 'draw_leader.dart';
import 'drawing_words.dart';

/// The beam's own section: the concrete rectangle, the stirrup, and the bars the
/// design asked for, in the places they are put.
///
/// The frame painter draws the building's frame - every member, with the
/// envelope's numbers on it - and putting that on a beam's sheet would be a
/// drawing of a different thing. A beam sheet needs the section a bar-bender
/// works from: b, h, the cover, the stirrup, the top and bottom bars, and their
/// count and diameter.
///
/// Every number here comes from the design or the inputs it was designed with:
/// the bars are `As` divided by one bar's area, so a section drawn for a design
/// that needed 900 mm² of steel shows the bars that carry 900.
class BeamSectionPainter extends CustomPainter {
  BeamSectionPainter({
    required BeamDesign this.design,
    required BeamDesignInputs this.inputs,
    required this.t,
    this.paperPxPerMm = 12,
    this.fontFamily = 'Inter',
    this.withBarCall = true,
    this.sourceNote,
  })  : screen = false,
        widthMm = 0,
        depthMm = 0,
        coverMm = 0,
        bottomBarMm = 0,
        screenBottomBars = 0,
        topBarMm = 0,
        screenTopBars = 0,
        stirrupDiaMm = 0,
        stirrupLegs = 0,
        scale = 0,
        labelStyle = const TextStyle(),
        outline = const Color(0xFF000000),
        steel = const Color(0xFF1565C0),
        inkColor = const Color(0xFF000000),
        faint = const Color(0xFF888888),
        bottomLabel = '',
        topLabel = '',
        coverLabel = '',
        stirrupLabel = '';

  /// The same drawing on a screen, from the numbers a screen has.
  ///
  /// One drawing, two papers. The sheet's section is laid out in paper
  /// millimetres because the PDF prints it at a fixed size, and it carries the
  /// two dimensions and the bar call. The screen's is laid out in pixels at the
  /// scale the caption prints, and it carries the labels a reader on a phone
  /// needs - bottom, top, cover, the stirrup. Those are two papers, not two
  /// drawings: the geometry below is one, and the widget that showed the second
  /// copy is a thin `CustomPaint` around this class now.
  BeamSectionPainter.screen({
    required this.widthMm,
    required this.depthMm,
    required this.coverMm,
    required this.bottomBarMm,
    required int bottomBars,
    required this.topBarMm,
    required int topBars,
    required this.stirrupDiaMm,
    required this.stirrupLegs,
    required this.scale,
    required this.t,
    required this.labelStyle,
    required this.outline,
    required this.steel,
    required this.inkColor,
    required this.faint,
    required this.bottomLabel,
    required this.topLabel,
    required this.coverLabel,
    required this.stirrupLabel,
    this.sourceNote,
  })  : screen = true,
        screenBottomBars = bottomBars,
        screenTopBars = topBars,
        design = null,
        inputs = null,
        paperPxPerMm = 0,
        fontFamily = 'Inter',
        withBarCall = false;

  /// True when this is the screen's paper: pixels, labels, no paper millimetres.
  final bool screen;

  /// Where the numbers on this drawing came from, in the drawing's own words.
  /// A section the engine chose and a cover the project set are two different
  /// numbers to a reviewer, and a drawing that prints both without saying so
  /// leaves him checking the one nobody chose. Null prints nothing.
  final String? sourceNote;

  final BeamDesign? design;
  final BeamDesignInputs? inputs;

  // The numbers the screen's section is drawn from. Zero on the sheet's paper,
  // which reads its own from [design] and [inputs].
  final double widthMm, depthMm, coverMm, bottomBarMm, topBarMm, stirrupDiaMm, scale;
  final int screenBottomBars, screenTopBars, stirrupLegs;
  final TextStyle labelStyle;
  final Color outline, steel, inkColor, faint;
  final String bottomLabel, topLabel, coverLabel, stirrupLabel;
  final AppTokens t;

  /// Pixels per paper millimetre. The drawing's pen weights, pads and label
  /// sizes are paper, so this is the one number that turns them into canvas
  /// units. 12 is A4 at 300 dpi to the millimetre, the size the PDF prints at.
  final double paperPxPerMm;

  /// The face the numbers are set in. The app's own family, named, so a canvas
  /// draws the digits it draws everywhere else instead of whatever the ambient
  /// default is - which in a test run is a face that prints every glyph as a
  /// filled box.
  final String fontFamily;

  /// Whether the painter sets the bar call under the section itself. A sheet
  /// that prints the call in its own text turns it off here, so the line is not
  /// on the page twice.
  final bool withBarCall;

  /// One bar's area, in mm².
  static double barArea(double diaMm) => math.pi * diaMm * diaMm / 4;

  /// How many bars of [diaMm] carry [asMm2], never fewer than two: a section
  /// with one bar in it is a section nobody can build.
  static int barCount(double asMm2, double diaMm) {
    if (diaMm <= 0) return 2;
    return math.max(2, (asMm2 / barArea(diaMm)).ceil());
  }

  int get bottomBars => screen
      ? screenBottomBars
      : barCount(design!.asPosMm2, inputs!.bottomBarMm);
  int get topBars => screen
      ? screenTopBars
      : barCount(design!.asNegMm2, inputs!.topBarMm);

  /// The bar call, as one line: how many bars, how big, and the stirrup.
  String get barCall => barCallFor(design!, inputs!);

  /// The same line for a caller that has the design but no painter - the sheet
  /// prints it under the section in the page's own text, where it stays
  /// searchable and is set in the sheet's face rather than in the image.
  /// [bottomName] and [topName] name each group in the reader's language.
  ///
  /// Two groups of bars on one line with no name on either is a call a fixer
  /// reads in whichever order he expects: `4 Ø16 · 2 Ø16` under a section that
  /// carries two bars at the top and four at the bottom is the right call and
  /// the wrong steel if he reads the first group as the top. The drawing knows
  /// which face each group sits on, so the line says it.
  static String barCallFor(
    BeamDesign design,
    BeamDesignInputs inputs, {
    String? bottomName,
    String? topName,
  }) {
    final String bottom = bottomName == null ? '' : ' $bottomName';
    final String top = topName == null ? '' : ' $topName';
    return '${barCount(design.asPosMm2, inputs.bottomBarMm)}'
        ' Ø${inputs.bottomBarMm.round()}$bottom  ·  '
        '${barCount(design.asNegMm2, inputs.topBarMm)}'
        ' Ø${inputs.topBarMm.round()}$top  ·  '
        'Ø${inputs.stirrupMm.round()}@${design.stirrupSpacingMm.round()}';
  }

  /// The family the drawing's numbers are set in, loaded from the app's own
  /// assets on first use.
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

  static TextStyle _dimStyle(String family, double ppm) => TextStyle(
        fontFamily: family,
        fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
        fontSize: 3.0 * ppm,
        color: const Color(0xFF000000),
        height: 1.0,
      );

  /// A dimension: two extension lines, the dimension line, two arrowheads and
  /// the number. A number floating beside a shape is not a dimension - it does
  /// not say what it measures or where it stops.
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
    const double gap = 1.2; // from the shape to the dimension line
    const double ext = 2.0; // how far the extension lines run past the line
    final double arrow = 1.6 * ppm;
    final double half = 0.45 * ppm;

    if (horizontal) {
      final double y = from.dy + gap * ppm;
      // Extension lines, from just off the shape to just past the line.
      for (final double x in [from.dx, to.dx]) {
        canvas.drawLine(Offset(x, from.dy + 0.4 * ppm),
            Offset(x, y + ext * ppm), ink);
      }
      canvas.drawLine(Offset(from.dx, y), Offset(to.dx, y), ink);
      for (final Offset p in [Offset(from.dx, y), Offset(to.dx, y)]) {
        final double dir = p.dx == from.dx ? 1 : -1;
        final Path head = Path()
          ..moveTo(p.dx, p.dy)
          ..lineTo(p.dx + dir * arrow, p.dy - half)
          ..lineTo(p.dx + dir * arrow, p.dy + half)
          ..close();
        canvas.drawPath(head, ink);
      }
      drawSheetText(canvas, text, Offset((from.dx + to.dx) / 2, y + 0.8 * ppm),
          style, align: Alignment.topCenter, maxWidth: to.dx - from.dx);
    } else {
      final double x = from.dx + gap * ppm;
      for (final double y in [from.dy, to.dy]) {
        canvas.drawLine(Offset(from.dx + 0.4 * ppm, y),
            Offset(x + ext * ppm, y), ink);
      }
      canvas.drawLine(Offset(x, from.dy), Offset(x, to.dy), ink);
      for (final Offset p in [Offset(x, from.dy), Offset(x, to.dy)]) {
        final double dir = p.dy == from.dy ? 1 : -1;
        final Path head = Path()
          ..moveTo(p.dx, p.dy)
          ..lineTo(p.dx - half, p.dy + dir * arrow)
          ..lineTo(p.dx + half, p.dy + dir * arrow)
          ..close();
        canvas.drawPath(head, ink);
      }
      drawSheetText(
          canvas,
          text,
          Offset(x + 0.8 * ppm, (from.dy + to.dy) / 2),
          style,
          align: Alignment.centerLeft,
          maxWidth: 30 * ppm);
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Every length below is paper millimetres times [paperPxPerMm]: the drawing
    // is laid out for the size it will be printed at, so a 3 mm number is 3 mm
    // on the page. Laying it out in image pixels and letting the page shrink it
    // is what made the first version's labels unreadable.
    if (screen) {
      _paintScreen(canvas, size);
      return;
    }
    final double ppm = paperPxPerMm;
    final double widthMm = inputs!.widthMm;
    final double depthMm = design!.depthMm;
    if (widthMm <= 0 || depthMm <= 0 || ppm <= 0) return;

    const double padMm = 3;
    const double sideMm = 12; // the depth dimension, beside the section
    final double underMm =
        withBarCall ? 15 : 5; // the width dimension, and the bar call under it
    final double boxW = size.width - 2 * padMm * ppm - sideMm * ppm;
    final double boxH = size.height - 2 * padMm * ppm - underMm * ppm;
    final double scale = math.min(boxW / widthMm, boxH / depthMm);
    final double w = widthMm * scale;
    final double h = depthMm * scale;
    final Offset o = Offset(padMm * ppm + (boxW - w) / 2, padMm * ppm);

    final Paint ink = Paint()..color = const Color(0xFFC62828);
    final Paint line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.5 * ppm, 0.30 * ppm)
      ..color = const Color(0xFF000000);
    final Paint light = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(0.35 * ppm, 0.18 * ppm)
      ..color = const Color(0xFF666666);

    // The concrete, and the stirrup at the cover.
    canvas.drawRect(Rect.fromLTWH(o.dx, o.dy, w, h), line);
    final double c = inputs!.coverMm * scale;
    canvas.drawRect(
      Rect.fromLTWH(o.dx + c, o.dy + c, w - 2 * c, h - 2 * c),
      light,
    );

    // The bars: one circle per bar the design's steel needs, spread across the
    // width inside the stirrup.
    void row(int count, double diaMm, double yMm) {
      final double r = math.max(diaMm * scale / 2, 0.9 * ppm);
      final double left = o.dx + c + r + 0.6 * ppm;
      final double right = o.dx + w - c - r - 0.6 * ppm;
      final double y = o.dy + yMm * scale;
      for (var i = 0; i < count; i++) {
        final double x = count == 1
            ? (left + right) / 2
            : left + (right - left) * i / (count - 1);
        canvas.drawCircle(Offset(x, y), r, ink);
      }
    }

    final BeamDesignInputs inp = inputs!;
    final double bottomY =
        depthMm - inp.coverMm - inp.stirrupMm - inp.bottomBarMm / 2;
    final double topY = inp.coverMm + inp.stirrupMm + inp.topBarMm / 2;
    row(bottomBars, inp.bottomBarMm, bottomY);
    row(topBars, inp.topBarMm, topY);

    // What the section is: the two dimensions a man sets the formwork by, and
    // the bar call under them.
    final TextStyle dimStyle = _dimStyle(fontFamily, ppm);
    _dim(canvas, ink, dimStyle,
        from: Offset(o.dx, o.dy + h),
        to: Offset(o.dx + w, o.dy + h),
        horizontal: true,
        text: '${widthMm.round()}',
        ppm: ppm);
    _dim(canvas, ink, dimStyle,
        from: Offset(o.dx + w, o.dy),
        to: Offset(o.dx + w, o.dy + h),
        horizontal: false,
        text: '${depthMm.round()}',
        ppm: ppm);
    if (!withBarCall) return;
    drawSheetText(
      canvas,
      barCall,
      Offset(size.width / 2, o.dy + h + 8.5 * ppm),
      TextStyle(
        fontFamily: fontFamily,
        fontFamilyFallback: const <String>['IBM Plex Sans Arabic'],
        fontSize: 2.6 * ppm,
        height: 1.0,
        color: const Color(0xFF000000),
      ),
      align: Alignment.topCenter,
      maxWidth: size.width - 2 * padMm * ppm,
    );
  }

  @override
  bool shouldRepaint(BeamSectionPainter old) =>
      old.screen != screen ||
      old.widthMm != widthMm ||
      old.depthMm != depthMm ||
      old.coverMm != coverMm ||
      old.bottomBars != bottomBars ||
      old.topBars != topBars ||
      old.stirrupLegs != stirrupLegs ||
      old.scale != scale ||
      old.design != design ||
      old.inputs != inputs ||
      old.t != t ||
      old.paperPxPerMm != paperPxPerMm ||
      old.fontFamily != fontFamily ||
      old.withBarCall != withBarCall ||
      old.sourceNote != sourceNote;


  /// The screen's paper: pixels at [scale], the labels a reader on a phone
  /// needs, and no paper millimetres. This was `_SectionPainter` inside the
  /// widget, and the two drew the same beam; a beam section on the screen and
  /// the same section on the sheet that the contractor builds from are one
  /// drawing or they are two answers.
  void _paintScreen(Canvas canvas, Size size) {
    final double left = 26, top = 16;
    final Rect r = Rect.fromLTWH(left, top, widthMm / scale, depthMm / scale);

    canvas.drawRect(
      r,
      Paint()
        ..color = outline
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    // The stirrup: inside the cover, rounded at the corners, and its legs are
    // counted in the label - a section without a stirrup is not a beam section.
    final double c = coverMm / scale;
    final Rect s = r.deflate(c);
    canvas.drawRRect(
      RRect.fromRectAndRadius(s, Radius.circular(math.min(8, s.width / 6))),
      Paint()
        ..color = steel.withValues(alpha: 0.75)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    // Legs drawn as vertical strokes through the stirrup, so the count is visible.
    for (int i = 0; i < stirrupLegs; i++) {
      final double x = stirrupLegs == 1
          ? s.center.dx
          : s.left + s.width * i / (stirrupLegs - 1);
      canvas.drawLine(
        Offset(x, s.top),
        Offset(x, s.bottom),
        Paint()
          ..color = steel.withValues(alpha: 0.22)
          ..strokeWidth = 0.9,
      );
    }

    final Paint bar = Paint()..color = steel;
    final double barR = math.max(2.4, (bottomBarMm / scale) / 2);
    final double inset = c + stirrupDiaMm / scale + barR;
    final int n = bottomBars < 2 ? 2 : bottomBars;
    for (int i = 0; i < n; i++) {
      final double x = r.left + inset + (r.width - 2 * inset) * i / (n - 1);
      canvas.drawCircle(Offset(x, r.bottom - inset), barR, bar);
    }
    // No top steel in the schedule is no top steel on the drawing.
    for (int i = 0; i < topBars; i++) {
      final double x = topBars == 1
          ? r.center.dx
          : r.left + inset + (r.width - 2 * inset) * i / (topBars - 1);
      canvas.drawCircle(Offset(x, r.top + inset), barR, bar);
    }

    // Dimensions on the drawing: the width under it, the depth beside it, and
    // the cover as a short dimension at the bottom-left corner.
    _screenDim(canvas, Offset(r.left, r.bottom + 10),
        Offset(r.right, r.bottom + 10), _num(widthMm));
    _screenDim(canvas, Offset(r.right + 10, r.top),
        Offset(r.right + 10, r.bottom), _num(depthMm), vertical: true);
    // The cover measures a short distance inside the element, so its dimension
    // goes outside the section with leader lines - drawn inside, it sits on the
    // corner of the stirrup and reads as part of it.
    final double leaderX = r.left - 16;
    final Paint leader = Paint()
      ..color = faint
      ..strokeWidth = 0.7;
    canvas.drawLine(Offset(r.left, r.top), Offset(leaderX, r.top), leader);
    canvas.drawLine(Offset(r.left, r.top + c), Offset(leaderX, r.top + c), leader);
    _screenDim(canvas, Offset(leaderX, r.top), Offset(leaderX, r.top + c),
        _num(coverMm), vertical: true);

    // The bar and stirrup labels sit on their own lines under the drawing, not
    // over it: a label on top of a dimension is two numbers the reader cannot
    // tell apart.
    _screenText(canvas, bottomLabel, Offset(r.left, r.bottom + 24), steel, 8.5);
    if (topBars > 0) {
      _screenText(canvas, topLabel, Offset(r.right + 14, r.top - 4), steel, 8.5);
    }
    final String? note = sourceNote;
    if (note != null && note.trim().isNotEmpty) {
      _screenText(canvas, drawingText(note),
          Offset(size.width / 2, r.bottom + 42), faint, 8);
    }
  }

  static String _num(double v) =>
      v == v.roundToDouble() ? v.toStringAsFixed(0) : '$v';

  void _screenDim(Canvas canvas, Offset a, Offset b, String label,
      {bool vertical = false}) {
    final Paint p = Paint()
      ..color = faint
      ..strokeWidth = 0.8;
    canvas.drawLine(a, b, p);
    if (vertical) {
      canvas.drawLine(a.translate(-3, 0), a.translate(3, 0), p);
      canvas.drawLine(b.translate(-3, 0), b.translate(3, 0), p);
    } else {
      canvas.drawLine(a.translate(0, -3), a.translate(0, 3), p);
      canvas.drawLine(b.translate(0, -3), b.translate(0, 3), p);
    }
    final TextPainter tp = TextPainter(
      text: TextSpan(
          text: label, style: labelStyle.copyWith(color: inkColor, fontSize: 9)),
      textDirection: TextDirection.ltr,
    )..layout();
    final Offset at = vertical
        ? Offset(a.dx + 3, (a.dy + b.dy) / 2 - tp.height / 2)
        : Offset((a.dx + b.dx) / 2 - tp.width / 2, a.dy + 2);
    tp.paint(canvas, at);
  }

  void _screenText(Canvas canvas, String s, Offset at, Color color, double size) {
    TextPainter(
      text: TextSpan(
          text: s, style: labelStyle.copyWith(color: color, fontSize: size)),
      textDirection: TextDirection.ltr,
    )
      ..layout()
      ..paint(canvas, at);
  }

  /// The section as a PNG for a PDF page, authored at the size it will print:
  /// [heightMm] tall on paper at [dpi]. A drawing laid out at one size and
  /// printed at another is a drawing whose labels shrink with it.
  static Future<Uint8List> png({
    required BeamDesign design,
    required BeamDesignInputs inputs,
    required AppTokens t,
    double heightMm = 46,
    double dpi = 300,
    bool withBarCall = false,
  }) async {
    // The face is bound to the canvas here rather than left to whatever the
    // platform's default is: on a device that default may not carry the Ø of a
    // bar call, and in a test run it prints every glyph as a filled box. The
    // bytes are the ones the PDF sets its own text in, so the drawing and the
    // page around it are one typeface.
    final String fontFamily = await _sheetFace();
    final double ppm = dpi / 25.4;
    final double widthMm = inputs.widthMm <= 0 ? 1 : inputs.widthMm;
    final double depthMm = design.depthMm <= 0 ? widthMm : design.depthMm;
    // The section takes the height above the dimension and the bar call under
    // it; the image is as wide as the wider of the section (plus its depth
    // dimension) and the bar call, so nothing on it is clipped.
    final double underMm = withBarCall ? 15 : 5;
    const double sideMm = 12;
    final double sectionH = heightMm - underMm - 3;
    final double sectionW = sectionH * widthMm / depthMm;

    // Wide enough for the section and its depth dimension, and for the bar call
    // when the painter sets it.
    double callMm = 0;
    if (withBarCall) {
      final TextPainter tp = TextPainter(
        text: TextSpan(
          text: barCallFor(design, inputs),
          style: TextStyle(fontFamily: fontFamily, fontFamilyFallback: const <String>['IBM Plex Sans Arabic'], fontSize: 2.6 * ppm),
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
    BeamSectionPainter(
      design: design,
      inputs: inputs,
      t: t,
      paperPxPerMm: ppm,
      fontFamily: fontFamily,
      withBarCall: withBarCall,
    ).paint(canvas, Size(px, py));
    final ui.Image img =
        await rec.endRecording().toImage(px.round(), py.round());
    final ByteData? data = await img.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  }
}
