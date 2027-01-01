// The bar at 360: the page's own name has to survive the buttons beside it.
//
// The defect report joined the bar and the bar gave nothing back. On a 360 phone
// the brand, the back arrow and five controls left the title sixteen pixels, and
// a FittedBox at sixteen pixels draws a word nobody can read. The language and
// the theme were the two that already had a home - the settings page - so the
// bar keeps the door to that page and not a second copy of the settings.
//
// The measurement is the space the title is given, not a picture: a picture at
// 360 is evidence of shape, not of text (tool/reading_a_screen.md), and the
// number is the thing that was wrong.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/shell/top_bar.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _pump(WidgetTester t, {required bool ar}) async {
  t.view.physicalSize = const Size(360, 800);
  t.view.devicePixelRatio = 1.0;
  addTearDown(t.view.reset);
  final AppState app =
      AppState(isAr: ar, themeMode: ThemeMode.dark, webFonts: false);
  addTearDown(app.dispose);
  // Two pages deep, so the back arrow is in the bar: it is the widest state the
  // bar has and the one a reader reaches every time he opens a module.
  app.setNav('modules');
  app.setNav('settings');
  await t.pumpWidget(AppScope(
    state: app,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build(Brightness.dark, isAr: ar, webFonts: false),
      builder: (BuildContext c, Widget? w) => Directionality(
        textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
        child: w!,
      ),
      home: const AppShell(),
    ),
  ));
  await t.pump(const Duration(milliseconds: 200));
}

void main() {
  for (final bool ar in <bool>[true, false]) {
    testWidgets(
        'at 360 the bar leaves the page name a readable width (${ar ? 'ar' : 'en'})',
        (WidgetTester t) async {
      await _pump(t, ar: ar);

      // The one box that holds the title.
      final Finder title = find.descendant(
        of: find.byType(TopBar),
        matching: find.byType(FittedBox),
      );
      expect(title, findsOneWidget,
          reason: 'the bar does not hold the page name');
      final double w = t.getSize(title).width;
      expect(w, greaterThanOrEqualTo(100),
          reason: 'the page name has $w px of the 360 beside the buttons, which '
              'is a word scaled down to nothing');
      expect(t.takeException(), isNull,
          reason: 'the bar threw while it laid out');

      // The two doors the bar is for, and it keeps both.
      expect(
          find.descendant(
              of: find.byType(TopBar),
              matching: find.byIcon(Icons.bug_report_outlined)),
          findsOneWidget,
          reason: 'the defect report left the bar');
      expect(
          find.descendant(
              of: find.byType(TopBar),
              matching: find.byIcon(Icons.settings_outlined)),
          findsOneWidget,
          reason: 'the settings door left the bar');

      // And the two controls that moved to the settings page are not here a
      // second time: two places for one setting is two answers to one question.
      expect(
          find.descendant(
              of: find.byType(TopBar), matching: find.text('EN')),
          findsNothing,
          reason: 'the language toggle is in the bar as well as on the page');
      expect(
          find.descendant(of: find.byType(TopBar), matching: find.text('ع')),
          findsNothing,
          reason: 'the language toggle is in the bar as well as on the page');
      expect(
          find.descendant(
              of: find.byType(TopBar),
              matching: find.byIcon(Icons.dark_mode_outlined)),
          findsNothing,
          reason: 'the theme toggle is in the bar as well as on the page');
      expect(
          find.descendant(
              of: find.byType(TopBar),
              matching: find.byIcon(Icons.light_mode_outlined)),
          findsNothing,
          reason: 'the theme toggle is in the bar as well as on the page');
    });
  }
}
