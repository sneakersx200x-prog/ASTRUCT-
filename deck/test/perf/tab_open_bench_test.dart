// MEASUREMENT ONLY: per-screen open / return / in-place rebuild at 360x780.
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/shell/app_shell.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _fonts() async {
  for (final MapEntry<String, String> e in <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'MaterialIcons':
        '/tmp/sdk/flutter/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader loader = FontLoader(e.key);
    loader.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await loader.load();
  }
}

Widget _app(AppState state) => AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const AppShell(),
      ),
    );

Future<void> _settle(WidgetTester tester) async {
  for (int i = 0; i < 15 && tester.binding.hasScheduledFrame; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

void main() {
  setUpAll(_fonts);
  const List<String> focus = <String>[
    'checks', 'columns', 'footings', 'boq', 'reports', 'project',
    'assistant', 'inputs', 'model3d', 'plan', 'seismic',
  ];
  testWidgets('screen open/return/rebuild bench', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    // ignore: avoid_print
    print('BENCH2_START');
    for (final String id in focus) {
      final AppState s = AppState(webFonts: false, isAr: true)
        ..openProject(referenceProject(name: 'reference'))
        ..navId = 'dashboard';
      await tester.pumpWidget(_app(s));
      await tester.pump(const Duration(milliseconds: 300));

      Stopwatch sw = Stopwatch()..start();
      s.setNav(id);
      await tester.pump();
      final int openFirst = sw.elapsedMilliseconds;
      await _settle(tester);
      sw.stop();
      final int openTotal = sw.elapsedMilliseconds;
      const int openReads = 0;
      const int openCols = 0;

      s.setNav('dashboard');
      await tester.pump();
      await _settle(tester);

      sw = Stopwatch()..start();
      s.setNav(id);
      await tester.pump();
      final int retFirst = sw.elapsedMilliseconds;
      await _settle(tester);
      sw.stop();
      final int retTotal = sw.elapsedMilliseconds;
      const int retReads = 0;
      const int retCols = 0;

      sw = Stopwatch()..start();
      s.valueRevision.value++;
      await tester.pump();
      final int rebFirst = sw.elapsedMilliseconds;
      await _settle(tester);
      sw.stop();
      final int rebTotal = sw.elapsedMilliseconds;
      const int rebReads = 0;
      const int rebCols = 0;

      // ignore: avoid_print
      print('SCREEN $id | open=${openFirst}/${openTotal}ms read=$openReads colDesign=$openCols '
          '| return=${retFirst}/${retTotal}ms read=$retReads colDesign=$retCols '
          '| rebuild=${rebFirst}/${rebTotal}ms read=$rebReads colDesign=$rebCols');
      s.dispose();
    }
    // ignore: avoid_print
    print('BENCH2_END');
  }, timeout: const Timeout(Duration(minutes: 12)));
}
