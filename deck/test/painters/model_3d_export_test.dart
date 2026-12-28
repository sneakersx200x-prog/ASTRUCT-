// The 3D view as a file: the painter drawn onto its own canvas.
//
// The painters ran inside a widget tree and nothing could hand the picture to an
// engineer. This holds the export the way a reader holds the file: the PNG is
// decoded far enough to check its size and that it is not a blank page, because a
// white A4 sheet with nothing on it is exactly what a broken export produces.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_from_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/model_3d_export.dart';

Project _project() => Project(
  name: '3D',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 3,
      'storeyHeights': <double>[3.1, 3.1, 3.1],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
    },
  },
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the export is a PNG the size of A4 landscape', () async {
    final BuildingModel model = modelFor3D(_project())!;
    final Uint8List png = await Model3DExport.png(model);

    // The PNG signature, byte for byte: a file with the wrong one does not open.
    expect(png.sublist(0, 8),
        <int>[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    // The width and height are the first IHDR fields, big-endian, at 16 and 20.
    final ByteData head = ByteData.sublistView(png, 16, 24);
    final int width = head.getUint32(0);
    final int height = head.getUint32(4);
    expect(width, (Model3DExport.paperWidthMm * Model3DExport.dpi / 25.4).round());
    expect(height, (Model3DExport.paperHeightMm * Model3DExport.dpi / 25.4).round());
    // A blank white page compresses to a few kilobytes; a drawing of a building
    // does not. The threshold is the guard against an export that "works" and
    // writes nothing.
    expect(png.length, greaterThan(20000),
        reason: 'the page is blank: the painter drew nothing');
  });

  test('a model with nothing in it is refused, not written as a white sheet',
      () async {
    // No spans, no floors: the boxes are empty, and a page of nothing reads as a
    // picture of an empty site rather than as a refusal.
    final BuildingModel? empty = modelFor3D(Project(name: 'empty'));
    if (empty == null) return;
    await expectLater(Model3DExport.png(empty), throwsStateError);
  });
}
