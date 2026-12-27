@Tags(['diagnostic'])
library;

// The beam line card in Arabic at 360: the torsion rows read by the eye.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/beam_line_screen.dart';
import 'package:astruct/building_model.dart';
import 'package:astruct/project_store.dart';

import 'app_frame.dart';

Future<void> _load(String family, String path) async {
  final file = File(path);
  if (!file.existsSync()) return;
  final loader = FontLoader(family);
  loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  await loader.load();
}

void main() {
  setUpAll(() async {
    await _load('Manrope', 'assets/fonts/Manrope.ttf');
    await _load('NotoSansArabic', 'assets/fonts/NotoSansArabic-Regular.ttf');
  });

  testWidgets('the beam card in Arabic', (tester) async {
    AppState.instance.project = Project(
      name: 'torsion ar',
      modules: {
        'app': {'language': 'ar', 'theme': 'dark'},
        'beams': {'seismic': 'not stated'},
        'slab': {'fcu': 30, 'fy': 400},
      },
    );
    enterLoads();
    enterCover(fireHours: 2);
    final model = BuildingModel();
    tester.view.physicalSize = const Size(360, 3200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('shot'),
        child: appFrame(
          BeamLineScreen(line: model.beamLines.first, model: model),
          language: 'ar',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final boundary = tester.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('shot')),
    );
    await tester.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.0);
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      File('/downloads/torsion-ar.png')
          .writeAsBytesSync(data!.buffer.asUint8List());
      // ignore: avoid_print
      print('shot ${image.width}x${image.height}');
    });
  });
}
