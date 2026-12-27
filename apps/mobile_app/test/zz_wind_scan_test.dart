@Tags(['golden'])
library;

// A reading of the wind screen in Arabic at a 360 phone: every Text the screen
// draws, and the Latin left in it. The count is the evidence, so it is printed
// rather than asserted here - the guard that asserts lives in
// arabic_screens_test once the number is zero.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/wind_screen.dart';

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

  testWidgets('wind screen: the Latin left in an Arabic render', (t) async {
    AppState.instance.project = null;
    AppState.instance.setLanguage('ar');
    t.view.physicalSize = const Size(360 * 3, 4000 * 3);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(RepaintBoundary(key: const ValueKey('page'), child: appFrame(const WindScreen(), language: 'ar')));
    await t.pumpAndSettle();

    final texts = <String>[];
    for (final w in t.widgetList<Text>(find.byType(Text))) {
      final s = w.data ?? w.textSpan?.toPlainText();
      if (s != null && s.trim().isNotEmpty) texts.add(s);
    }
    final withLatin = <String>[];
    for (final s in texts) {
      if (RegExp(r'[A-Za-z]{2,}').hasMatch(s)) withLatin.add(s);
    }
    final withSpace = withLatin.where((s) => s.contains(' ')).toList();
    final single = withLatin.where((s) => !s.contains(' ')).toList();
    // ignore: avoid_print
    print('SCAN texts=${texts.length} latin=$withLatin '
        'withSpace=${withSpace.length} single=${single.length}');
    for (final s in withLatin) {
      // ignore: avoid_print
      print('LATIN: $s');
    }
    // The picture: the same render, written where the report can attach it.
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('page')),
    );
    await t.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 1.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final d = Directory('/downloads/sheets-ar');
      if (!d.existsSync()) d.createSync(recursive: true);
      File('${d.path}/wind-ar.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      // ignore: avoid_print
      print('shot: ${d.path}/wind-ar.png ${image.width}x${image.height}');
    });
  });
}
