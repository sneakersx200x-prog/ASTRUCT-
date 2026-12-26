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
import 'package:astruct/column_screen.dart';

import 'app_frame.dart';

// A picture of the round column inside the columns module, for the reader who
// asked to see the shape before the build.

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

  testWidgets('the circular column, inside the columns module', (tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final project = AppState.instance.startProjectIfNone('circular column');
    enterLoads();
    enterCover();
    project.setValue('slab', 'fcu', 35.0);
    project.setValue('slab', 'fy', 460.0);

    await tester.pumpWidget(
      appFrame(
        RepaintBoundary(
          key: const ValueKey('shot'),
          child: const ColumnScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('circular'));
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

    await shot('circular-column.png');
    // The checks table sits under the twelve directions; the sheet scrolls, so
    // the second picture is the same screen further down.
    await tester.drag(find.byType(ColumnScreen), const Offset(0, -760));
    await tester.pumpAndSettle();
    await shot('circular-column-checks.png');
  });
}
