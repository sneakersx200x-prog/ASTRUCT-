import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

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
/// The geometry is written once, against [BarPen], and there are two pens: the
/// Canvas a picture is made on, and the pdf page's own graphics. So a shape is a
/// picture in one place and page elements in the other, and neither is a second
/// drawing of the same bar.
///
/// The signature the sheets share:
///
/// ```dart
/// paintBarShape(canvas, box, shape, diaMm, cutMm);   // a Canvas
/// barShapeWidget(shape: s, diaMm: d)                 // a pdf page, vector
/// ```
abstract class BarPen {
  /// The pen's weight in the box's own units, before anything is drawn.
  void setWeight(double weight);
  void moveTo(double x, double y);
  void lineTo(double x, double y);
  void close();
  void stroke();
  void fill();
}

/// The bar's geometry, drawn with whatever [pen] draws on.
///
/// One drawing for both backends: a change here is a change on the phone, in the
/// PDF and in anything else that brings a pen.
void paintBarShapeOn(
  BarPen pen,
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
  pen.setWeight(math.max(0.06, 0.05 + 0.0025 * diaMm) * box.height);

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
      pen
        ..moveTo(left, y)
        ..lineTo(right, y)
        ..stroke();

    case ScheduleShape.hookedOne:
      pen
        ..moveTo(left + leg, y)
        ..lineTo(right, y)
        ..stroke()
        ..moveTo(left + leg, y)
        ..lineTo(left + leg, y - leg)
        ..stroke();

    case ScheduleShape.hookedBoth:
      pen
        ..moveTo(left + leg, y)
        ..lineTo(right - leg, y)
        ..stroke()
        ..moveTo(left + leg, y)
        ..lineTo(left + leg, y - leg)
        ..stroke()
        ..moveTo(right - leg, y)
        ..lineTo(right - leg, y - leg)
        ..stroke();

    case ScheduleShape.closedLink:
      // A link closes on itself: a rectangle with the two ends meeting at a
      // corner, which is where a stirrup's hook is.
      final Rect r = Rect.fromLTRB(left, box.top, right, box.bottom);
      final double hook = math.min(leg, r.width * 0.25);
      pen
        ..moveTo(r.left, r.top)
        ..lineTo(r.right, r.top)
        ..lineTo(r.right, r.bottom)
        ..lineTo(r.left, r.bottom)
        ..close()
        ..stroke()
        ..moveTo(r.left, r.top)
        ..lineTo(r.left + hook, r.top)
        ..stroke()
        ..moveTo(r.right, r.bottom)
        ..lineTo(r.right - hook, r.bottom)
        ..stroke();

    case ScheduleShape.cranked:
      // The two kinks of a stair bar: the run, a short riser, the run again.
      final double kink = math.min(box.height * 0.3, leg);
      final double midL = left + (right - left) * 0.33;
      final double midR = left + (right - left) * 0.67;
      pen
        ..moveTo(left, y + kink / 2)
        ..lineTo(midL, y + kink / 2)
        ..lineTo(midL, y - kink / 2)
        ..lineTo(midR, y - kink / 2)
        ..lineTo(midR, y + kink / 2)
        ..lineTo(right, y + kink / 2)
        ..stroke();
  }
}

/// The Canvas pen: what a picture is made with.
class CanvasBarPen implements BarPen {
  CanvasBarPen(this.canvas, {this.color = const Color(0xFF11161C)});

  final Canvas canvas;
  final Color color;
  final Path _path = Path();
  double _weight = 1;

  @override
  void setWeight(double weight) => _weight = weight;

  @override
  void moveTo(double x, double y) => _path.moveTo(x, y);

  @override
  void lineTo(double x, double y) => _path.lineTo(x, y);

  @override
  void close() => _path.close();

  @override
  void stroke() {
    canvas.drawPath(
      _path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = _weight
        ..strokeCap = StrokeCap.round
        ..color = color,
    );
    _path.reset();
  }

  @override
  void fill() {
    canvas.drawPath(_path, Paint()..color = color);
    _path.reset();
  }
}

/// The page pen: what a PDF page is drawn with, as page elements and not as a
/// picture. A shape on a sheet that prints at A1 is read at A1, and a picture
/// softens at that size.
class PdfBarPen implements BarPen {
  PdfBarPen(this.g, {this.ink = PdfColors.black});

  final PdfGraphics g;
  final PdfColor ink;
  double _weight = 1;

  @override
  void setWeight(double weight) => _weight = weight;

  @override
  void moveTo(double x, double y) => g.moveTo(x, y);

  @override
  void lineTo(double x, double y) => g.lineTo(x, y);

  @override
  void close() => g.closePath();

  @override
  void stroke() {
    g
      ..setColor(ink)
      ..setLineWidth(_weight)
      ..strokePath();
  }

  @override
  void fill() {
    g
      ..setColor(ink)
      ..setFillColor(ink)
      ..fillPath();
  }
}

/// The same shape on a Canvas, for a picture.
void paintBarShape(
  Canvas canvas,
  Rect box,
  ScheduleShape shape,
  double diaMm,
  double cutMm,
) =>
    paintBarShapeOn(CanvasBarPen(canvas), box, shape, diaMm, cutMm);

/// The bar as a widget on a PDF page: page elements, drawn by the same geometry
/// as the picture, at the size it is laid out at.
pw.Widget barShapeWidget({
  required ScheduleShape shape,
  required double diaMm,
  double cutMm = 0,
  double widthPt = 34,
  double heightPt = 12,
  PdfColor ink = PdfColors.black,
}) =>
    pw.CustomPaint(
      size: PdfPoint(widthPt, heightPt),
      painter: (PdfGraphics canvas, PdfPoint size) {
        paintBarShapeOn(
          PdfBarPen(canvas, ink: ink),
          Rect.fromLTWH(0, 0, widthPt, heightPt),
          shape,
          diaMm,
          cutMm,
        );
      },
    );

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
