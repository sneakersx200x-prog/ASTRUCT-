@Tags(['golden'])
library;

// The slab sheet's RESULTS card in Arabic.
//
// The card is generated: every row comes from the engine as "Arabic | English"
// and the card chose the English half whatever the language was, so an Arabic
// sheet named its rows in English. The unit was a cell of its own and sat to the
// left of the number, and an empty value printed the English words «not read».
//   flutter test test/slab_results_arabic_shot_test.dart

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/l10n.dart';
import 'package:astruct/slab_screen.dart';

import 'app_frame.dart';
import 'small_project_fixture.dart';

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
  setUp(installSmallProject);
  tearDown(clearSmallProject);

  Future<void> shoot(WidgetTester t, String name) async {
    final boundary = t.renderObject<RenderRepaintBoundary>(
      find.byKey(const ValueKey('page')),
    );
    await t.runAsync(() async {
      final image = await boundary.toImage(pixelRatio: 2.0);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      expect(bytes, isNotNull);
      final dir = Directory('/downloads/slab-results-ar');
      if (!dir.existsSync()) dir.createSync(recursive: true);
      final path = '${dir.path}/$name';
      File(path).writeAsBytesSync(bytes!.buffer.asUint8List());
      // ignore: avoid_print
      print('slab results: $path ${image.width}x${image.height}');
    });
  }

  testWidgets('the RESULTS card in Arabic', (t) async {
    // Tall enough for the whole card in one picture: the strip, the cards, the
    // drawing and the checks are one page to the reader, and a shot of the top
    // of it is a shot of the tab bar.
    t.view.physicalSize = const Size(1080, 6600);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('page'),
        child: appFrame(const SlabScreen(), language: 'ar'),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    final tab = find.text(tr('RESULTS'));
    expect(tab, findsWidgets, reason: 'the sheet has a RESULTS tab');
    await t.tap(tab.first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));
    await shoot(t, 'results.png');
  });

  // The VERIFICATION tab of the same sheet. It is a separate picture because a
  // tab is only readable when it is the thing on the screen: the results card
  // above it says nothing about the rows a reader signs.
  testWidgets('the VERIFICATION tab in Arabic', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      RepaintBoundary(
        key: const ValueKey('page'),
        child: appFrame(const SlabScreen(), language: 'ar'),
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 300));

    final tab = find.text(tr('CHECKS AND TESTS'));
    expect(tab, findsWidgets, reason: 'the sheet has a checks tab');
    await t.tap(tab.first);
    await t.pump();
    await t.pump(const Duration(milliseconds: 400));

    final scroll = find.byType(Scrollable);
    for (var step = 0; step < 3; step++) {
      if (step > 0 && scroll.evaluate().isNotEmpty) {
        await t.drag(scroll.first, const Offset(0, -800));
        await t.pump(const Duration(milliseconds: 300));
      }
      await t.pump(const Duration(seconds: 2));
      await shoot(t, 'verify-$step.png');
    }
  });

  // The rest of the sheet's tabs, one picture each: a tab is a screen, and the
  // results card says nothing about the inputs above it.
  for (final entry in const [
    ('PANELS', 'panels'),
    ('GEOMETRY', 'geometry'),
    ('MATERIALS', 'materials'),
  ]) {
    testWidgets('the ${entry.$2} tab in Arabic', (t) async {
      t.view.physicalSize = const Size(1080, 2400);
      t.view.devicePixelRatio = 3.0;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        RepaintBoundary(
          key: const ValueKey('page'),
          child: appFrame(const SlabScreen(), language: 'ar'),
        ),
      );
      await t.pump();
      await t.pump(const Duration(milliseconds: 300));

      final tab = find.text(tr(entry.$1));
      expect(tab, findsWidgets, reason: 'the sheet has a ${entry.$1} tab');
      await t.tap(tab.first);
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(seconds: 2));
      await shoot(t, '${entry.$2}.png');
    });
  }
}
