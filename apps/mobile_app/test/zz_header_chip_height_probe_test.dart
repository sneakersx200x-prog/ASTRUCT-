// A probe, not a picture: does the layout page's header chip fit at the heights
// we photograph it at, or does the tall golden make the defect itself?
//
//   flutter test test/zz_header_chip_height_probe_test.dart
//
// Prints one line per height: the chip's right edge against the screen's, and
// whether the frame reported an overflow. Run it, read the three lines, delete
// nothing - it is the measurement behind the tall golden's first picture.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/app_theme.dart';
import 'package:astruct/layout_screen.dart';
import 'package:astruct/project_store.dart';

import 'app_frame.dart';

Future<void> _loadFonts() async {
  for (final entry in {
    'Manrope': 'assets/fonts/Manrope.ttf',
    'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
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

  setUp(() {
    AppState.instance.project = Project(
      name: 'Site',
      modules: {
        'layout': {'floors': 5, 'thickness': 140.0, 'fy': 400.0, 'live': 2.0},
        'slab': {'fcu': 30.0},
        'loads': {'live': 2.0},
      },
    );
  });

  for (final logicalHeight in [800.0, 1133.0, 2400.0]) {
    testWidgets('the header chip at 360 x $logicalHeight', (tester) async {
      tester.view.physicalSize = Size(1080, logicalHeight * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          // The app's own banner setting. Without it Material draws the red
          // DEBUG ribbon in the corner, over the chip, and that ribbon is what
          // this probe was chasing as a layout defect.
          debugShowCheckedModeBanner: false,
          theme: appTheme(Brightness.dark),
          builder: appSheetScope,
          home: const LayoutScreen(),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      final chip = find.text('SUGGESTION');
      final screen = tester.view.physicalSize.width / tester.view.devicePixelRatio;
      String line;
      if (chip.evaluate().isEmpty) {
        line = 'chip not found';
      } else {
        final r = tester.getRect(chip);
        line = 'chip ${r.left.toStringAsFixed(1)}..${r.right.toStringAsFixed(1)} '
            'on a $screen wide screen'
            '${r.right > screen ? '  OVER THE EDGE' : '  inside'}';
      }
      // ignore: avoid_print
      print('360 x $logicalHeight: $line');
      final e = tester.takeException();
      // ignore: avoid_print
      print('360 x $logicalHeight: exception ${e == null ? 'none' : e.toString().split('\n').first}');
    });
  }

  testWidgets('the page at 360 x 800, at the top and after a scroll', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme(Brightness.dark),
        builder: appSheetScope,
        home: const LayoutScreen(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/zz_probe_top.png'),
    );
    // Down the page, twice, the way a thumb goes.
    for (var i = 0; i < 2; i++) {
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -700));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));
    }
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/zz_probe_scrolled.png'),
    );
  });
}
