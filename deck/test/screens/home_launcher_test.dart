// The home page leads to every page, and says so with the page's own icon.
//
// He asked for a home that leads to everything on 20 December, and on 31
// December he said there is no home page at all. The dashboard existed and the
// tabs carried five; this holds the grid that carries all of them, and the
// picture of it at the size he reads it.
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/models.dart';
import 'package:astruct/data/nav_items.dart';
import 'package:astruct/painters/module_mark_painter.dart';
import 'package:astruct/screens/dashboard_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _fonts() async {
  final Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  setUpAll(_fonts);

  // The guard the wall guide earned: two tiles that draw one picture.
  //
  // `walls_guide` was the wall with a leader and a dot, and at 24 pixels the
  // launcher printed the same picture twice with the label doing the work. The
  // eye found that one. This catches the mechanical half of it - two ids
  // resolving to one mark - and the other half, a drawing no tile shows, which
  // is what a case left behind after its id was taken away becomes.
  test('no two launcher tiles resolve to the same mark', () {
    final Map<String, String> byMark = <String, String>{};
    for (final NavItem item in Nav.all) {
      if (!hasModuleMark(item.id)) continue;
      final String mark = moduleMarkName(item.id);
      expect(byMark.containsKey(mark), isFalse,
          reason: '${item.id} and ${byMark[mark]} are one drawing ($mark) '
              'printed on two tiles');
      byMark[mark] = item.id;
    }
    for (final String mark in moduleMarkNames) {
      expect(byMark.containsKey(mark), isTrue,
          reason: 'the painter draws $mark and no tile shows it');
    }
  });

  testWidgets('the home page draws every page in the app', (WidgetTester t) async {
    t.view.physicalSize = const Size(360, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);

    await t.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          home: const Scaffold(body: SafeArea(child: DashboardScreen())),
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));

    // The value: one tile per row the sidebar carries, and pressing one opens
    // it. A grid shorter than the nav is a home that hides pages.
    expect(find.text('الشاشات'), findsWidgets);
    for (final NavItem item in Nav.all) {
      expect(find.text(item.ar), findsWidgets,
          reason: 'the home page does not draw ${item.id}');
    }

    await t.tap(find.text(Nav.byId('columns').ar).first);
    await t.pump();
    expect(state.navId, 'columns',
        reason: 'the tile did not open the page it draws');

    await t.drag(find.byType(ListView).first, const Offset(0, 600));
    await t.pump(const Duration(milliseconds: 200));
    await expectLater(
      find.byType(DashboardScreen),
      matchesGoldenFile('goldens/home_launcher_ar_360.png'),
    );
  });
}
