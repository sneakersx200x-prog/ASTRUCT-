import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../engine/design/model/building_model.dart';
import 'building_3d.dart';

/// The 3D view as a file.
///
/// The painters were screen-only: a [CustomPainter] runs inside a widget tree,
/// and nothing in the app could hand the picture to an engineer. It does not
/// need the tree - `paint(Canvas, Size)` is the whole contract - so the export
/// records the painter onto its own canvas and writes the PNG. What is on the
/// screen and what is in the file are then the same painter, not two drawings
/// that agree today.
///
/// The sheet is white with black ink, whatever the app's theme is: a picture
/// pasted into a report is read on paper, and a dark screen captured as-is comes
/// out as a black rectangle with nothing legible on it.
class Model3DExport {
  const Model3DExport._();

  /// A4 landscape, the paper the report prints on.
  static const double paperWidthMm = 420;
  static const double paperHeightMm = 297;

  /// Dots per inch. 200 is the smallest that keeps a 250 mm column edge sharp
  /// when the page is printed; 300 is the printing trade's number and four times
  /// the pixels for a picture of a model, which is a line drawing and not a
  /// photograph.
  static const double dpi = 200;

  static double get _pxPerMm => dpi / 25.4;

  /// The building as a PNG, or a refusal when there is nothing to draw.
  ///
  /// The pitch is two degrees above the painter's legacy default on purpose: at
  /// the legacy pitch the painter measures its frame from the top corners only
  /// (that is what keeps the screen's default picture the same to the pixel), so
  /// the foot of the building falls off the page. Off that pitch it measures the
  /// soffits and the base too, which is what a file has to show.
  ///
  /// A blank page is not an export: an empty model is named as such instead of
  /// written out as a white sheet that reads as a picture of an empty site.
  static Future<Uint8List> png(
    BuildingModel model, {
    double yaw = 35 * math.pi / 180,
    double pitch = Building3DPainter.defaultPitch + 2,
  }) async {
    final List<B3Box> boxes = buildBuildingBoxes(model);
    if (boxes.isEmpty) {
      throw StateError('the model holds no member to draw');
    }
    final Size size = Size(paperWidthMm * _pxPerMm, paperHeightMm * _pxPerMm);
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas canvas = Canvas(recorder);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFFFFFFFF),
    );
    // The report's palette, not the screen's: ink black, context grey, ground a
    // shade under the paper so the slab does not float.
    Building3DPainter(
      boxes: boxes,
      ink: const Color(0xFF000000),
      soft: const Color(0xFF6B6B6B),
      ground: const Color(0xFFE4E4E4),
      yaw: yaw,
      pitch: pitch,
    ).paint(canvas, size);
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
      // screen that exports a few times without releasing them is a screen that
      // is killed by the phone.
      picture.dispose();
      image.dispose();
    }
  }
}
