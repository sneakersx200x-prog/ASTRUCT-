@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/levels_screen.dart';
import 'package:astruct/slab_screen.dart';

import 'app_frame.dart';

Future<void> _loadFonts() async {
  for (final e in {
    'Manrope': 'assets/fonts/Manrope.ttf',
    'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final f = File(e.value);
    if (!f.existsSync()) continue;
    final l = FontLoader(e.key);
    l.addFont(Future.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  setUpAll(_loadFonts);
  final tag = Platform.environment['SHOT_TAG'] ?? 'after';
  final screens = <String, Widget>{
    'levels': const LevelsScreen(),
    'slab': const SlabScreen(),
  };
  for (final e in screens.entries) {
    testWidgets('units ${e.key}', (t) async {
      AppState.instance.project = null;
      AppState.instance.setLanguage('ar');
      t.view.physicalSize = const Size(360 * 2, 1800 * 2);
      t.view.devicePixelRatio = 2.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('page'),
          child: appFrame(e.value, language: 'ar'),
        ),
      );
      await t.pump(const Duration(milliseconds: 300));
      await t.pumpAndSettle();
      var empties = 0;
      for (final w in t.widgetList<Text>(find.byType(Text))) {
        final s = w.data ?? w.textSpan?.toPlainText();
        if (s != null && s.trim().isEmpty) empties++;
      }
      final boundary = t.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('page')),
      );
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2.0);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final d = Directory('/downloads/sheets-ar');
        final f = File('${d.path}/units-$tag-${e.key}.png');
        f.writeAsBytesSync(bytes!.buffer.asUint8List());
        // ignore: avoid_print
        print('shot: ${f.path} empties=$empties');
      });
    });
  }
}
