import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// A painter drawn onto its own canvas, as a PNG.
///
/// The painters in this folder are `CustomPainter`s: they run inside a widget
/// tree, and nothing in the app could hand the picture to an engineer. The
/// contract is `paint(Canvas, Size)` and nothing else, so a picture can be
/// recorded off-tree - and the file and the screen are then one drawing, not two
/// that agree today.
///
/// The paper is white with the caller's ink, whatever the app's theme is: a
/// picture that goes into a report is read on paper, and a dark screen captured
/// as-is comes out as a black rectangle with nothing legible on it.
class PainterPng {
  const PainterPng._();

  /// Dots per inch. 200 is the smallest that keeps a 250 mm column edge sharp
  /// when the page is printed; 300 is the printing trade's number and four times
  /// the pixels for a line drawing.
  static const double dpi = 200;

  static double pxPerMm(double dpi) => dpi / 25.4;

  /// The picture, on a white sheet [widthMm] by [heightMm].
  static Future<Uint8List> render(
    CustomPainter painter, {
    required double widthMm,
    required double heightMm,
    double dpi = dpi,
  }) async {
    final double k = pxPerMm(dpi);
    final Size size = Size(widthMm * k, heightMm * k);
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    painter.paint(canvas, size);
    final ui.Picture picture = recorder.endRecording();
    final ui.Image image =
        await picture.toImage(size.width.round(), size.height.round());
    try {
      final ByteData? data =
          await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) {
        throw StateError('the picture could not be encoded as a PNG');
      }
      return data.buffer.asUint8List();
    } finally {
      // The picture and the image hold memory the Dart heap does not see, and a
      // screen that exports a few times without releasing them is a screen the
      // phone kills.
      picture.dispose();
      image.dispose();
    }
  }
}
