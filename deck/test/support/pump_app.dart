// One way to open the app in a test.
//
// Every test that pumps `AppShell` has to give it the direction the app gives
// it, and three tests written in one evening did not: they drew an Arabic page
// inside a bare `MaterialApp`, measured a page the user never sees, and the
// direction guard caught each one after it landed. The wrapper is one line, and
// a wrapper nobody has to remember is better than a line everybody must.
//
//     await pumpAppShell(tester, state, navId: 'reports');
//
// A test that needs a different host - a bare widget, a shot, a page without
// the shell - keeps writing its own `pumpWidget`; this is for the shell.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// Open the app on [state], in Arabic, in the direction the app gives it.
///
/// [navId] picks the page before the first frame, which is how a test asks for
/// one screen without tapping through the sidebar.
Future<void> pumpAppShell(
  WidgetTester tester,
  AppState state, {
  String? navId,
  bool isAr = true,
}) async {
  if (navId != null) state.navId = navId;
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: Directionality(
        textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: isAr, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: const AppShell(),
        ),
      ),
    ),
  );
  await tester.pump();
}
