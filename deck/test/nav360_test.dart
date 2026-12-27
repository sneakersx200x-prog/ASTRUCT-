// The bottom bar at 360 dp: the narrowest phone the app claims to support. A
// strip that overflows by a few pixels is the first thing the user sees, and
// Flutter reports it as an exception rather than as a layout warning.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  for (final bool arabic in <bool>[false, true]) {
  testWidgets('the shell at 360x780 lays out with no overflow (${arabic ? 'ar' : 'en'})', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final AppState state = AppState(webFonts: false, isAr: arabic);
    addTearDown(state.dispose);
    await tester.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: arabic, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const AppShell(),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull);
  });
  }
}
