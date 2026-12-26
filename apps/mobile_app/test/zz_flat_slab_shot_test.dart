@Tags(['diagnostic'])
library;

import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/flat_slab_view.dart';

import 'app_frame.dart';

Future<void> _loadFonts() async {
  for (final entry in {
    'Manrope': 'assets/fonts/Manrope.ttf',
    'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final file = File(entry.value);
    if (!file.existsSync()) continue;
    final loader = FontLoader(entry.key);
    loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await loader.load();
  }
}

void main() {
  setUpAll(_loadFonts);

  testWidgets('the flat slab, its checks and its steel', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final project = AppState.instance.startProjectIfNone('flat slab');
    enterLoads();
    enterCover();
    project.setValue('slab', 'fcu', 30.0);
    project.setValue('slab', 'fy', 420.0);

    await tester.pumpWidget(
      appFrame(
        RepaintBoundary(
          key: const ValueKey('shot'),
          child: const Material(
            color: Colors.transparent,
            child: SingleChildScrollView(
              padding: EdgeInsets.all(12),
              child: FlatSlabView(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> shot(String name) async {
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('shot')),
      );
      final bytes = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2.0);
        final data = await image.toByteData(format: ui.ImageByteFormat.png);
        return data!.buffer.asUint8List();
      });
      Directory('/downloads').createSync(recursive: true);
      File('/downloads/$name').writeAsBytesSync(bytes!);
      expect(bytes.length, greaterThan(10000));
    }

    await shot('flat-slab.png');
    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -600),
    );
    await tester.pumpAndSettle();
    await shot('flat-slab-steel.png');
  });
}
