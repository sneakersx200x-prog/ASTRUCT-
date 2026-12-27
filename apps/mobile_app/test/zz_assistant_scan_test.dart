@Tags(['golden'])
library;

// The assistant screen inside the app frame in Arabic, with a question that
// matches a guide step, so the step card is on the page. Printed and shot, not
// asserted: the picture is the evidence.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/assistant/assistant_screen.dart';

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

  for (final q in ['القص', 'التراكب', 'الغطاء', 'الثقب']) {
    testWidgets('assistant: a real step card for "$q"', (t) async {
      AppState.instance.project = null;
      AppState.instance.setLanguage('ar');
      t.view.physicalSize = const Size(360 * 3, 2400 * 3);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(const SizedBox());
      await t.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('page'),
          child: appFrame(AssistantScreen(initialQuestion: q), language: 'ar'),
        ),
      );
      await t.pump(const Duration(milliseconds: 600));
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 800)),
      );
      await t.pumpAndSettle();
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await t.pumpAndSettle();

      final texts = <String>[];
      for (final w in t.widgetList<Text>(find.byType(Text))) {
        final s = w.data ?? w.textSpan?.toPlainText();
        if (s != null && s.trim().isNotEmpty) texts.add(s);
      }
      final latin = [
        for (final s in texts)
          if (RegExp(r'[A-Za-z]{2,}').hasMatch(s)) s,
      ];
      // ignore: avoid_print
      print('Q=$q texts=${texts.length} latin=${latin.length}');
      for (final s in texts) {
        // ignore: avoid_print
        print('TEXT[$q]: $s');
      }
      for (final s in latin) {
        // ignore: avoid_print
        print('LATIN[$q]: $s');
      }
      final boundary = t.renderObject<RenderRepaintBoundary>(
        find.byKey(const ValueKey('page')),
      );
      await t.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 2.0);
        final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
        final d = Directory('/downloads/sheets-ar');
        if (!d.existsSync()) d.createSync(recursive: true);
        final f = File('${d.path}/assistant-$q-ar.png');
        f.writeAsBytesSync(bytes!.buffer.asUint8List());
        // ignore: avoid_print
        print('shot: ${f.path} ${image.width}x${image.height}');
      });
    });
  }
}
