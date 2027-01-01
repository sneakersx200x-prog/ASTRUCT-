// The settings live on the settings page; the bar carries the door to them.
//
// He said there was no settings screen on 31 December. There was one - it was
// reachable from a gear that did not exist yet - and the language and the theme
// were still buttons in the top bar beside it, so the page and the bar held two
// copies of the same two settings. A copy is not a second way in: it is a second
// answer, and the two answers can disagree. This holds the page to the three
// things the bar used to carry, and holds the export to the page that makes the
// file instead of a button that did nothing.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/screens/settings_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('the settings page holds the language, the theme and the export',
      (WidgetTester t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState app =
        AppState(isAr: true, themeMode: ThemeMode.dark, webFonts: false);
    addTearDown(app.dispose);
    app.setNav('dashboard');
    app.setNav('settings');

    await t.pumpWidget(AppScope(
      state: app,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        builder: (BuildContext c, Widget? w) => Directionality(
          textDirection: TextDirection.rtl,
          child: w!,
        ),
        home: const Scaffold(body: SafeArea(child: SettingsScreen())),
      ),
    ));
    await t.pump(const Duration(milliseconds: 200));

    // The three the bar used to carry, on the page they belong to.
    expect(find.text('اللغة'), findsOneWidget,
        reason: 'the settings page does not hold the language');
    expect(find.text('المظهر'), findsOneWidget,
        reason: 'the settings page does not hold the theme');
    expect(find.text('تصدير التقرير'), findsOneWidget,
        reason: 'the settings page does not hold the export');

    // And the export row opens the page that builds the file: one place makes
    // it, and this row is the way there rather than a second button.
    await t.tap(find.text('تصدير التقرير'));
    await t.pump(const Duration(milliseconds: 200));
    expect(app.navId, 'reports',
        reason: 'the export row names the reports page and opened ${app.navId}');
  });
}
