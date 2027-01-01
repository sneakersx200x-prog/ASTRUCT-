// The plate the screen paints, rendered to a PNG.
//
// The plates page shows the first composed sheet of the set with
// [PlateSheetPainter]. This renders that painter offscreen from the reference
// building, so the picture can be looked at without a phone: the same
// primitives, the same painter, the same size the page gives it.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/painters/plate_sheet_painter.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';
import 'package:astruct/plate_kernel/plate_kernel.dart';
import 'support/out.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // The page paints its words in the app's own face. Without it the test
  // harness has no font at all and every word comes out as a box.
  setUpAll(() async {
    final FontLoader loader = FontLoader('Inter');
    loader.addFont(rootBundle.load('assets/fonts/Inter.ttf'));
    await loader.load();
  });

  test('the sheet the page paints', () async {
    final Project project = referenceProject();
    final BuildingModel model = referenceBuilding(project);
    final List<String> refusals = <String>[];
    final BridgeResult built = const PlateBridge().beamSheet(
        project: referenceProject().name,
      rows: beamRowsForModel(model, refusals: refusals),
      sheetNo: 'S-08',
    );
    expect(built.ok, isTrue, reason: built.message);
    final LayoutResult laid = const LayoutEngine().composeSet(
      plates: <PlateRequest>[built.plates.first.at(20)],
      paper: Paper(size: PaperSize.a2),
    );
    expect(laid.sheets, isNotEmpty, reason: laid.refusals.join('; '));
    final SheetLayout sheet = laid.sheets.first;
    final List<Prim> prims = const Emitter().sheet(sheet, tally: <String, int>{});
    expect(prims, isNotEmpty);

    const Size canvas = Size(1200, 850);
    final ui.PictureRecorder recorder = ui.PictureRecorder();
    final Canvas c = Canvas(recorder);
    PlateSheetPainter(
      prims: prims,
      paperWidthMm: sheet.paper.widthMm,
      paperHeightMm: sheet.paper.heightMm,
      ink: const Color(0xFF111111),
      paperColor: Colors.white,
      fontFamily: 'Inter',
    ).paint(c, canvas);
    final ui.Image image = await recorder.endRecording().toImage(
          canvas.width.toInt(),
          canvas.height.toInt(),
        );
    final ByteData? png = await image.toByteData(format: ui.ImageByteFormat.png);
    expect(png, isNotNull);
    outputFile('plate-screen.png').writeAsBytesSync(
      png!.buffer.asUint8List(),
    );
    print('WROTE ${outputDir().path}/plate-screen.png');
  });
}
