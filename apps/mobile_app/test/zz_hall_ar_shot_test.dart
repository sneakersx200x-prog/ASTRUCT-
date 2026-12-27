@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/design/system/tokens.dart';
import 'package:astruct/influence/influence_screen.dart';

import 'app_frame.dart' show enterLoads;

Future<void> _loadFonts() async {
  for (final e in {
    'Manrope': 'assets/fonts/Manrope.ttf',
    'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
    'NotoSansMath': 'assets/fonts/NotoSansMath-Regular.ttf',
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
  setUp(() {
    AppState.instance.setLanguage('ar');
    final p = AppState.instance.startProjectIfNone('hall frame');
    p.setValue('slab', 'fcu', 30.0);
    p.setValue('slab', 'fy', 400.0);
    enterLoads();
  });

  testWidgets('the hall frame tab in Arabic', (t) async {
    t.view.physicalSize = const Size(1080, 2700);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    const p = Palette.dark;
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('page'),
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(
            useMaterial3: true,
            brightness: Brightness.dark,
            fontFamily: 'Manrope',
            fontFamilyFallback: const ['NotoSansArabic'],
            colorScheme: ColorScheme.fromSeed(
              seedColor: p.brand,
              brightness: Brightness.dark,
              surface: p.surface,
            ),
          ),
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: InfluenceScreen(initialTab: 4),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('page')),
    );
    await t.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.6);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final d = Directory('/downloads/sheets-ar');
      if (!d.existsSync()) d.createSync(recursive: true);
      final path = '${d.path}/hall-frame-ar.png';
      File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
      // ignore: avoid_print
      print('shot: $path ${image.width}x${image.height}');
    });
  });
}
