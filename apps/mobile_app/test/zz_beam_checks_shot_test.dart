@Tags(['golden'])
library;

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/beams_screen.dart';
import 'package:astruct/l10n.dart';

import 'app_frame.dart' show appFrame, enterDesignInputs;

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
  setUp(enterDesignInputs);
  tearDown(() => AppState.instance.project = null);

  testWidgets('the beam checks tab in Arabic', (t) async {
    t.view.physicalSize = const Size(1080, 9000);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('page'),
        child: appFrame(const BeamsScreen(), language: 'ar'),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    final tab = find.text(tr('CHECKS AND TESTS'));
    expect(tab, findsWidgets);
    await t.tap(tab.first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('page')),
    );
    await t.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final d = Directory('/downloads/beams-ar');
      if (!d.existsSync()) d.createSync(recursive: true);
      final path = '${d.path}/checks.png';
      File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
      // ignore: avoid_print
      print('beam checks: $path ${image.width}x${image.height}');
    });
    await t.pump(const Duration(seconds: 1));
  });
}
