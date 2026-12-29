// The way back: a page set from another page can be left again.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  test('a page opened from another one has a way back', () {
    final AppState app = AppState();
    addTearDown(app.dispose);
    expect(app.canGoBack, isFalse, reason: 'the first page has nothing behind it');
    app.setNav('modules');
    app.setNav('columns');
    expect(app.canGoBack, isTrue);
    expect(app.previousNav, 'modules');
    expect(app.goBack(), isTrue);
    expect(app.navId, 'modules');
    expect(app.goBack(), isTrue);
    expect(app.navId, 'dashboard');
    expect(app.goBack(), isFalse, reason: 'at the start, back leaves the app');
  });

  testWidgets('the top bar carries the arrow once a page is behind', (WidgetTester t) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final AppState app = AppState(isAr: true, themeMode: ThemeMode.dark, webFonts: false);
    addTearDown(app.dispose);
    await t.pumpWidget(AppScope(
      state: app,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: const AppShell(),
      ),
    ));
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byIcon(Icons.arrow_back), findsNothing);
    app.setNav('modules');
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byIcon(Icons.arrow_back), findsOneWidget,
        reason: 'the modules page was reached from the dashboard');
    await t.tap(find.byIcon(Icons.arrow_back));
    await t.pump(const Duration(milliseconds: 300));
    expect(app.navId, 'dashboard');
  });
}
