// Cold open: the app has just started, a screen is opened for the first time.
//
// It measures the first frame only, and deliberately does not wait for the
// numbers: a widget test's clock is fake, and an isolate started from inside
// that zone never answers while the clock stands still - a wait here hangs the
// suite instead of measuring anything. The first frame is the number this
// harness can be trusted for; "time until the numbers appear" needs the phone.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/theme/app_theme.dart';

void main() {
  testWidgets('cold open, first frame only', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    for (final String id in <String>[
      'columns',
      'footings',
      'checks',
      'boq',
      'reports',
    ]) {
      final AppState s = AppState(
        webFonts: false,
        isAr: true,
        computeOffMain: true,
      )
        ..openProject(referenceProject(name: 'reference'))
        ..navId = 'dashboard';
      await tester.pumpWidget(AppScope(
        state: s,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
          builder: (BuildContext c, Widget? child) => Directionality(
            textDirection: TextDirection.rtl,
            child: child ?? const SizedBox.shrink(),
          ),
          debugShowCheckedModeBanner: false,
          home: const AppShell(),
        ),
      ));
      await tester.pump(); // the app's first frame, nothing settled
      final Stopwatch sw = Stopwatch()..start();
      s.setNav(id);
      await tester.pump();
      sw.stop();
      // ignore: avoid_print
      print('COLD $id firstFrame=${sw.elapsedMilliseconds}ms '
          'computing=${s.computing} cols=${s.computingColumns} '
          'foot=${s.computingFootings}');
      expect(tester.takeException(), isNull);
      s.dispose();
    }
  }, timeout: const Timeout(Duration(minutes: 3)));
}
