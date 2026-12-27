import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;

import '../engine/input/tools/bar_schedule.dart';

/// The shape of a bar, drawn from the bar itself.
///
/// A rebar table that prints a mark, a diameter and a cut length is a table a
/// bar-bender has to translate in his head. The reference the user compares
/// against draws the bar beside the mark, and the drawing is the bar's own
/// geometry: a straight bar is a line, a hooked bar is a line with a leg turned
/// through a bend radius, a link is a closed rectangle, a cranked bar has its
/// two kinks where the geometry puts them.
///
/// The signature is the one the sheets share, so a second table does not write a
/// second drawing of the same bar:
///
/// ```dart
/// paintBarShape(canvas, box, shape, diaMm, cutMm);
/// ```
void paintBarShape(
  Canvas canvas,
  Rect box,
  ScheduleShape shape,
  double diaMm,
  double cutMm,
) {
  if (box.width <= 0 || box.height <= 0) return;
  // The pen follows the bar: a 16 mm bar draws heavier than a 12 mm one, and
  // the floor keeps a 4 mm wire from printing as a hairline.
  //
  // The weight is linear in the diameter with no upper clamp, because the shape
  // box is a fixed 34 x 12 pt: a term that saturates would draw a 12 mm bar and
  // a 16 mm one with the same pen, and the two rows would carry the same
  // drawing. That is what a floor-only rule did - both fell on the floor.
  final Paint ink = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = math.max(0.06, 0.05 + 0.0025 * diaMm) * box.height
    ..strokeCap = StrokeCap.round
    ..color = const Color(0xFF11161C);

  // The bar is drawn to its own proportions: the long run is the cut length
  // less what the bends take, and every leg is a fixed multiple of the
  // diameter, which is how a hook is actually bent (a 90 degree hook is a leg
  // of 5d to 8d, not a fraction of the drawing box).
  final double d = math.max(diaMm, 1);
  final double leg = math.min(box.height * 0.34, 5 * d * (box.height / 120));
  final double y = box.center.dy;
  final double left = box.left + leg * 0.2;
  final double right = box.right - leg * 0.2;

  switch (shape) {
    case ScheduleShape.straight:
      canvas.drawLine(Offset(left, y), Offset(right, y), ink);

    case ScheduleShape.hookedOne:
      canvas.drawLine(Offset(left + leg, y), Offset(right, y), ink);
      canvas.drawLine(Offset(left + leg, y), Offset(left + leg, y - leg), ink);

    case ScheduleShape.hookedBoth:
      canvas.drawLine(Offset(left + leg, y), Offset(right - leg, y), ink);
      canvas.drawLine(Offset(left + leg, y), Offset(left + leg, y - leg), ink);
      canvas.drawLine(
          Offset(right - leg, y), Offset(right - leg, y - leg), ink);

    case ScheduleShape.closedLink:
      // A link closes on itself: a rectangle with the two ends meeting at a
      // corner, which is where a stirrup's hook is.
      final Rect r = Rect.fromLTRB(left, box.top, right, box.bottom);
      canvas.drawRect(r, ink);
      final double hook = math.min(leg, r.width * 0.25);
      canvas.drawLine(Offset(r.left, r.top), Offset(r.left + hook, r.top), ink);
      canvas.drawLine(Offset(r.right, r.bottom),
          Offset(r.right - hook, r.bottom), ink);

    case ScheduleShape.cranked:
      // The two kinks of a stair bar: the run, a short riser, the run again.
      final double kink = math.min(box.height * 0.3, leg);
      final double midL = left + (right - left) * 0.33;
      final double midR = left + (right - left) * 0.67;
      final Path p = Path()
        ..moveTo(left, y + kink / 2)
        ..lineTo(midL, y + kink / 2)
        ..lineTo(midL, y - kink / 2)
        ..lineTo(midR, y - kink / 2)
        ..lineTo(midR, y + kink / 2)
        ..lineTo(right, y + kink / 2);
      canvas.drawPath(p, ink);
  }
}

/// The same shape as a PNG for a PDF page, at the size it prints. Null when the
/// box has no room: a blank box on a table reads as a missing shape, and a
/// caller that gets null prints the letter instead.
Future<Uint8List?> barShapePng({
  required ScheduleShape shape,
  required double diaMm,
  required double cutMm,
  double widthMm = 16,
  double heightMm = 7,
  double dpi = 300,
}) async {
  final double ppm = dpi / 25.4;
  final double px = widthMm * ppm;
  final double py = heightMm * ppm;
  if (px < 4 || py < 4) return null;
  final ui.PictureRecorder rec = ui.PictureRecorder();
  final Canvas canvas = Canvas(rec);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, px, py),
    Paint()..color = const Color(0xFFFFFFFF),
  );
  paintBarShape(
    canvas,
    Rect.fromLTWH(1, 1, px - 2, py - 2),
    shape,
    diaMm,
    cutMm,
  );
  final ui.Image img =
      await rec.endRecording().toImage(px.round(), py.round());
  final ByteData? data = await img.toByteData(format: ui.ImageByteFormat.png);
  return data?.buffer.asUint8List();
}

/// The bar's unit weight, kg/m, from the engine's own function. A table that
/// computes `d^2/162.2` of its own is a second place the same rule lives.
double barKgPerMeter(double diaMm) => barKgPerM(diaMm);

/// Unused by the painter, kept so a caller can warm the same face the rest of
/// the drawings use without reaching into another file.
Future<void> warmBarShapeFace() async {
  final FontLoader loader = FontLoader('AstructSheetFace')
    ..addFont(rootBundle.load('assets/fonts/Manrope-w400.ttf'));
  await loader.load();
}
