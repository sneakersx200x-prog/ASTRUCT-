@Tags(['golden'])
library;

// The field after he types ٢٥٠ into it, recorded as an image.
//
//   flutter test test/arabic_digits_shot_test.dart --update-goldens
//
// The point of the picture is that the box still shows what he typed while the
// project holds 250 mm: the fix is at the boundary between the field and the
// number, not a rewrite of the field, so the sheet looks exactly as it did.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_theme.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/design/sheet_scaffold.dart';
import 'package:astruct/layout_screen.dart';
import 'package:astruct/project_store.dart';
import 'app_frame.dart';

Future<void> _loadFonts() async {
  for (final entry in {
    'Manrope': 'assets/fonts/Manrope.ttf',
    'NotoSansArabic': 'assets/fonts/NotoSansArabic-Regular.ttf',
    'IBMPlexSansArabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
  }.entries) {
    final file = File(entry.value);
    if (!file.existsSync()) continue;
    final loader = FontLoader(entry.key);
    loader.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
    await loader.load();
  }
  final icons = File('test/fixtures/fonts/MaterialIcons-Regular.otf');
  if (icons.existsSync()) {
    final loader = FontLoader('MaterialIcons');
    loader.addFont(Future.value(ByteData.sublistView(icons.readAsBytesSync())));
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
      },
    );
    AppState.instance.setLanguage('en');
  });

  testWidgets('the thickness field holds ٢٥٠ and the project holds 250', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 3400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(
      MaterialApp(
        theme: appTheme(Brightness.dark),
        debugShowCheckedModeBanner: false,
        builder: (context, child) => appSheetScope(context, child),
        home: const LayoutScreen(),
      ),
    );
    await tester.pump();

    await tester.scrollUntilVisible(
      find.text('Slab thickness'),
      300,
      scrollable: find.byType(Scrollable).first,
      maxScrolls: 80,
    );
    await tester.pump();

    final row = find.ancestor(
      of: find.text('Slab thickness'),
      matching: find.byType(SheetField),
    );
    await tester.enterText(
      find.descendant(of: row, matching: find.byType(TextField)),
      '٢٥٠',
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      AppState.instance.project!.number('model', 'slabThicknessM', 0),
      0.25,
      reason: 'the field reached the project at the one home a thickness has: '
          'metres under model/, not the retired layout/thickness it used to '
          'carry',
    );

    await expectLater(
      row,
      matchesGoldenFile('goldens/arabic_digits_thickness.png'),
    );
  });
}
