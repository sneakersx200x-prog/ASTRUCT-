// MEASUREMENT ONLY: first-pump time, 5 opens each, median is the number.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _app(AppState s) => AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        // The app lays every page out in the language's direction
        // (lib/app.dart); a host that does not is not the page the user sees.
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        debugShowCheckedModeBanner: false,
        home: const AppShell(),
      ),
    );

void main() {
  testWidgets('median of 5 first pump', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final AppState s = AppState(webFonts: false, isAr: true)
      ..openProject(referenceProject(name: 'reference'))
      ..navId = 'dashboard';
    await tester.pumpWidget(_app(s));
    await tester.pump(const Duration(milliseconds: 300));
    for (final String id in <String>['columns', 'footings', 'seismic', 'model3d', 'plan']) {
      final List<int> ms = <int>[];
      for (int i = 0; i < 5; i++) {
        s.setNav('dashboard');
        await tester.pump();
        final Stopwatch sw = Stopwatch()..start();
        s.setNav(id);
        await tester.pump();
        sw.stop();
        ms.add(sw.elapsedMilliseconds);
      }
      final List<int> sorted = List<int>.from(ms)..sort();
      // ignore: avoid_print
      print('MEDIAN $id runs=$ms median=${sorted[2]}');
    }
  }, timeout: const Timeout(Duration(minutes: 5)));
}
