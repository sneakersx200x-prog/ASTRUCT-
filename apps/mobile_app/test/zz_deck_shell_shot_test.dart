// The shell from the deck, at 360 dp, in Arabic.
//
// Run with --update-goldens to write test/goldens/deck_shell_*.png.
@Tags(['golden'])
library;

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:astruct/app_theme.dart';
import 'package:astruct/design/deck_shell.dart';
import 'package:astruct/design/system/tokens.dart';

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

Widget _body(Palette p) => Padding(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Container(
            height: 96,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text('المشروع', style: TextStyle(fontSize: 12, color: p.textSecondary)),
                const SizedBox(height: 6),
                Text('عمارة سكنية نموذجية',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.textPrimary)),
                const SizedBox(height: 4),
                Text('٥ أدوار · ١٥ × ١٢ م', style: TextStyle(fontSize: 11.5, color: p.textSecondary)),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Container(
            height: 64,
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              children: <Widget>[
                Text('الخرسانة', style: TextStyle(fontSize: 12, color: p.textSecondary)),
                const Spacer(),
                Text('٢٧٥٫٠ م³', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: p.textPrimary)),
              ],
            ),
          ),
        ],
      ),
    );

void main() {
  setUpAll(_loadFonts);

  Future<void> shoot(WidgetTester t, String name, Size size, Brightness b,
      {bool backBesideTitle = false}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: appTheme(b),
        darkTheme: appTheme(b),
        themeMode: b == Brightness.dark ? ThemeMode.dark : ThemeMode.light,
        home: Builder(
          builder: (BuildContext c) => DeckShell(
            title: 'المودولات',
            subtitle: 'عمارة سكنية نموذجية · ٥ أدوار',
            current: DeckPlace.modules,
            arabic: true,
            backBesideTitle: backBesideTitle,
            child: _body(Palette.of(b)),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    await expectLater(find.byType(DeckShell), matchesGoldenFile('goldens/$name.png'));
  }

  testWidgets('phone 360', (WidgetTester t) async {
    await shoot(t, 'deck_shell_ar_360', const Size(360, 780), Brightness.dark);
  });

  testWidgets('phone 360 light', (WidgetTester t) async {
    await shoot(t, 'deck_shell_ar_360_light', const Size(360, 780), Brightness.light);
  });

  testWidgets('phone 360, back beside the title', (WidgetTester t) async {
    await shoot(t, 'deck_shell_ar_360_beside', const Size(360, 780), Brightness.dark,
        backBesideTitle: true);
  });

  testWidgets('phone 360 light, back beside the title', (WidgetTester t) async {
    await shoot(t, 'deck_shell_ar_360_beside_light', const Size(360, 780), Brightness.light,
        backBesideTitle: true);
  });
}
