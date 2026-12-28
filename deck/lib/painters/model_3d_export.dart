import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../engine/design/model/building_model.dart';
import 'building_3d.dart';
import 'painter_png.dart';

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

  /// Dots per inch, from the one place that decides it for every export.
  static const double dpi = PainterPng.dpi;

  /// The building as a PNG, or a refusal when there is nothing to draw.
  ///
  /// The pitch is two degrees above the painter's legacy default on purpose: at
  /// the legacy pitch the painter measures its frame from the top corners only
  /// (that is what keeps the screen's default picture the same to the pixel), so
  /// the foot of the building falls off the page. Off that pitch it measures the
  /// soffits and the base too, which is what a file has to show.
  static Future<Uint8List> png(
    BuildingModel model, {
    double yaw = 35 * math.pi / 180,
    double pitch = Building3DPainter.defaultPitch + 2,
  }) async {
    final List<B3Box> boxes = buildBuildingBoxes(model);
    if (boxes.isEmpty) {
      throw StateError('the model holds no member to draw');
    }
    return PainterPng.render(
      // The report's palette, not the screen's: ink black, context grey, ground
      // a shade under the paper so the slab does not float.
      Building3DPainter(
        boxes: boxes,
        ink: const Color(0xFF000000),
        soft: const Color(0xFF6B6B6B),
        ground: const Color(0xFFE4E4E4),
        yaw: yaw,
        pitch: pitch,
      ),
      widthMm: paperWidthMm,
      heightMm: paperHeightMm,
    );
  }
}
