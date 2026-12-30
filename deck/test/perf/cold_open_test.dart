// MEASUREMENT ONLY: cold - app just started, first time a screen is opened.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('cold open', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    for (final String id in <String>['columns', 'footings', 'checks', 'boq', 'reports']) {
      final AppState s = AppState(webFonts: false, isAr: true, computeOffMain: true)
        ..openProject(referenceProject(name: 'reference'))
        ..navId = 'dashboard';
      await tester.pumpWidget(AppScope(
        state: s,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: const AppShell(),
        ),
      ));
      await tester.pump(); // the app's first frame, nothing settled
      final Stopwatch sw = Stopwatch()..start();
      s.setNav(id);
      await tester.pump();
      final int first = sw.elapsedMilliseconds;
      int waited = 0;
      while ((s.computing || s.computingColumns || s.computingFootings) && waited < 30000) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
        waited += 10;
      }
      await tester.pump();
      sw.stop();
      // ignore: avoid_print
      print('COLD $id firstFrame=${first}ms numbers=${sw.elapsedMilliseconds}ms');
      s.dispose();
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
