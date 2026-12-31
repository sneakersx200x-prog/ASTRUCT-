// The unit is a value the app holds, and a page reads it.
//
// He asked for selectable units on 20 December. A field nobody reads is not a
// setting - it is the same defect as a tab named after a page that is not
// behind it - so this measures both halves: the state keeps the answer, and the
// home page prints the span in the unit it was given.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/screens/dashboard_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/settings_store.dart';
import 'package:astruct/theme/app_theme.dart';

Project _project() => Project(
      name: 'P',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5.0, 5.0],
          'ySpans': <double>[6.0, 6.0],
          'floors': 2,
          'storeyHeights': <double>[3.0, 3.0],
        },
      },
    );

void main() {
  test('the unit is kept with the language and the theme', () {
    final AppState app = AppState(webFonts: false);
    addTearDown(app.dispose);
    expect(app.units, 'm', reason: 'the app opens in the unit it always printed');
    app.setUnits('mm');
    expect(app.units, 'mm');
    app.setUnits('m');
    expect(app.units, 'm');
    // Anything else is the default, not a third unit nobody defined.
    app.setUnits('cm');
    expect(app.units, 'm');
  });

  test('the settings file carries the unit both ways', () {
    const AppSettings mm = AppSettings(isAr: true, units: 'mm');
    expect(mm.toJson()['units'], 'mm');
    expect(AppSettings.fromJson(mm.toJson()).units, 'mm');
    expect(AppSettings.fromJson(<String, Object?>{}).units, 'm');
  });

  testWidgets('the home page prints the span in the unit it was given',
      (WidgetTester tester) async {
    final AppState app = AppState(isAr: false, webFonts: false);
    addTearDown(app.dispose);
    app.openProject(_project());

    Future<void> show() async {
      await tester.pumpWidget(
        AppScope(
          state: app,
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
            home: const Scaffold(body: DashboardScreen()),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 200));
    }

    await show();
    expect(find.text('5.0'), findsWidgets,
        reason: 'metres are the default and the span is 5.0 of them');
    expect(find.text('5000'), findsNothing);

    app.setUnits('mm');
    await show();
    // The same span, in the unit the reader chose: the number is the value and
    // the label beside it is the unit.
    expect(find.text('5000'), findsWidgets);
    expect(find.text('5.0'), findsNothing);
    expect(find.text('mm'), findsWidgets);
  });
}
