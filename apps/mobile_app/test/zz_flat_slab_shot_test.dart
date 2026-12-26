@Tags(['diagnostic'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/l10n.dart';
import 'package:astruct/slab_screen.dart';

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
        RepaintBoundary(key: const ValueKey('shot'), child: const SlabScreen()),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('flat'));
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
    await tester.drag(find.byType(SlabScreen), const Offset(0, -700));
    await tester.pumpAndSettle();
    await shot('flat-slab-steel.png');

    // The same screen with the app set to Arabic. Every word on it is the
    // dictionary's, so the reader's language decides it; the clause, table and
    // page numbers stay Latin because they are references.
    // A blank frame first: the list keeps its scroll offset across a pump, and
    // the first Arabic shot came out already scrolled, identical to the second.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      appFrame(
        RepaintBoundary(key: const ValueKey('shot'), child: const SlabScreen()),
        language: 'ar',
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(tr('flat')));
    await tester.pumpAndSettle();
    await shot('flat-slab-ar.png');
    await tester.drag(find.byType(SlabScreen), const Offset(0, -700));
    await tester.pumpAndSettle();
    await shot('flat-slab-steel-ar.png');
  });
}
