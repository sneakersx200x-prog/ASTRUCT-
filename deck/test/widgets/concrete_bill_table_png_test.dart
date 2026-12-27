// The bill's table as a picture: the same widget the screen mounts, with a real
// project's numbers, rendered and hashed.
//
// The hash is the guard. A row that changes, a total that moves, a line that
// disappears - any of them changes the picture and fails this test, so the PNG
// in the report cannot be older than the table beside it. To accept a new
// picture on purpose: run it, open build/concrete-bill.png, check it with your
// eyes, then write the hash it printed into test/widgets/concrete_bill_table.hash.
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/concrete_rows.dart';
import 'package:astruct/engine/design/quantities/quantity_board.dart';
import 'package:astruct/engine/design/schedule/schedule_engine.dart';
import 'package:astruct/engine/design/slab/slab_panels_for_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/widgets/concrete_bill_table.dart';

/// FNV-1a over the picture's bytes: no package, no platform, just a number that
/// moves when a pixel does.
String pictureHash(Uint8List bytes) {
  // 32 bits, not 64: a 64-bit FNV in Dart overflows into a negative int and
  // prints a hash with a minus sign, which is not a hash a man can compare.
  var h = 0x811c9dc5;
  for (final b in bytes) {
    h ^= b;
    h = (h * 0x01000193) & 0xFFFFFFFF;
  }
  return h.toRadixString(16).padLeft(8, '0');
}

void main() {
  testWidgets('the bill table renders, and its picture is the one on record', (
    tester,
  ) async {
    // The picture is of the bill in the language the man reads it in. The
    // board's labels are translated as it is built, so the language is set
    // before anything is built.
    currentLanguage = 'ar';

    // The Arabic has to come out as Arabic, not as the test font's boxes: the
    // workflow puts a face beside this test before it runs, and a picture of
    // boxes is not a picture of the bill.
    final font = File('test/widgets/Amiri-Regular.ttf');
    if (Platform.environment['BILL_PNG'] != '1') {
      // Only the picture workflow takes a picture: the ordinary suite has no
      // face to draw Arabic with, and a run that cannot see the picture has no
      // business judging it.
      // ignore: avoid_print
      print('not taking a picture here: BILL_PNG is not 1');
      return;
    }
    if (!font.existsSync() || font.lengthSync() < 50000) {
      fail(
        'no Arabic face at ${font.path}: the workflow fetches it before running '
        'this test, and a picture of boxes proves nothing',
      );
    }
    final loader = FontLoader('Amiri')
      ..addFont(Future.value(font.readAsBytesSync().buffer.asByteData()));
    await loader.load();

    final project = Project(name: 'default model');
    project.setValue('slab', 'fcu', 30);
    project.setValue('slab', 'fy', 400);
    project.setValue('cover', 'slab', 20);
    final model = BuildingModel(
      inputs: ProjectInputs(
        project: project,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );
    final columns = modelColumnDesign(
      model,
      ColumnsConfig(fcu: 30, fy: 400, nFloors: model.floors),
    );
    final footings = footingsForModel(
      model,
      config: const FootingsConfig(
        qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.44496908375492,
      ),
    );
    final panels = slabPanelsForModel(model);
    final board = QuantityBoard.of(
      model: model,
      columns: columns,
      footings: footings,
      schedule: scheduleForModel(model),
      panels: panels.panels.map((p) => p.forSchedule).toList(),
    );
    final rows = <ConcreteRow>[
      ...slabRows(model),
      ...beamRows(model, model.beamDepthPerLine),
      ...columnRows(columns),
      ...footingRows(footings),
      ...pileCapRows(null),
    ];

    final key = GlobalKey();
    // 1880 physical at 2x is 940 logical: wider than the table's own 880, so
    // the columns are inside the picture instead of cut off at its edge.
    tester.view.physicalSize = const Size(1880, 3000);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: Colors.white,
          body: SingleChildScrollView(
            child: RepaintBoundary(
              key: key,
              child: ConcreteBillTable(
                board: board,
                rows: rows,
                fontFamily: 'Amiri',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final bytes = await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    });

    final out = File('build/concrete-bill.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(bytes!);
    // ignore: avoid_print
    print('picture: ${out.path} (${bytes.length} bytes)');
    final hash = pictureHash(bytes);
    // ignore: avoid_print
    print('picture hash: $hash');

    final record = File('test/widgets/concrete_bill_table.hash');
    if (!record.existsSync()) {
      // ignore: avoid_print
      print('no hash on record yet: write $hash into ${record.path}');
      return;
    }
    expect(
      hash,
      record.readAsStringSync().trim(),
      reason:
          'the table changed: open ${out.path}, check it, then put $hash in '
          '${record.path}',
    );
  });
}
