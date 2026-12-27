import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;

import '../engine/design/beam/beam_design.dart';
import '../theme/tokens.dart';
import 'draw_leader.dart';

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
    required this.design,
    required this.inputs,
    required this.t,
    this.paperPxPerMm = 12,
    this.fontFamily = 'Inter',
    this.withBarCall = true,
  });

  final BeamDesign design;
  final BeamDesignInputs inputs;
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

  int get bottomBars => barCount(design.asPosMm2, inputs.bottomBarMm);
  int get topBars => barCount(design.asNegMm2, inputs.topBarMm);

  /// The bar call, as one line: how many bars, how big, and the stirrup.
  String get barCall => barCallFor(design, inputs);

  /// The same line for a caller that has the design but no painter - the sheet
  /// prints it under the section in the page's own text, where it stays
  /// searchable and is set in the sheet's face rather than in the image.
  static String barCallFor(BeamDesign design, BeamDesignInputs inputs) =>
      '${barCount(design.asPosMm2, inputs.bottomBarMm)}'
      ' Ø${inputs.bottomBarMm.round()}  ·  '
      '${barCount(design.asNegMm2, inputs.topBarMm)}'
      ' Ø${inputs.topBarMm.round()}  ·  '
      'Ø${inputs.stirrupMm.round()}@${design.stirrupSpacingMm.round()}';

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
    final double ppm = paperPxPerMm;
    final double widthMm = inputs.widthMm;
    final double depthMm = design.depthMm;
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

    final Paint ink = Paint()..color = const Color(0xFF000000);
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
    final double c = inputs.coverMm * scale;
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

    final double bottomY =
        depthMm - inputs.coverMm - inputs.stirrupMm - inputs.bottomBarMm / 2;
    final double topY = inputs.coverMm + inputs.stirrupMm + inputs.topBarMm / 2;
    row(bottomBars, inputs.bottomBarMm, bottomY);
    row(topBars, inputs.topBarMm, topY);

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
      old.design != design ||
      old.inputs != inputs ||
      old.t != t ||
      old.paperPxPerMm != paperPxPerMm ||
      old.fontFamily != fontFamily ||
      old.withBarCall != withBarCall;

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
          style: TextStyle(fontFamily: fontFamily, fontSize: 2.6 * ppm),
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
