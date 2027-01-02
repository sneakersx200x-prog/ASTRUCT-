// A design that stopped says so, and this is the picture of it saying so.
//
// The page used to wait for a design that was never coming: the button stayed
// off and the sentence under it said "computing the design" for ever. A
// sentence in the code is not a sentence on the screen, so this test forces the
// design to fail (`debugDesignFailure`) and reads the words off the page.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart' show referenceProject;
import 'package:astruct/screens/reports/reports_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import '../support/screen_png.dart';

Future<void> _fonts() async {
  for (final MapEntry<String, String> e in <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  }.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  setUpAll(_fonts);

  testWidgets('a design that stopped says so on the reports page',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final GlobalKey shot = GlobalKey();
    final AppState s = AppState(webFonts: false, isAr: true, computeOffMain: true)
      ..debugDesignFailure = true
      ..openProject(referenceProject(name: 'reference'));

    await tester.pumpWidget(AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        builder: (BuildContext c, Widget? w) =>
            Directionality(textDirection: TextDirection.rtl, child: w!),
        home: RepaintBoundary(
          key: shot,
          child: Scaffold(body: const ReportsScreen()),
        ),
      ),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(s.designFailed, isTrue, reason: 'the forced failure did not land');
    expect(
      find.textContaining('التصميم وقف'),
      findsOneWidget,
      reason: 'the page still says it is computing after the design stopped',
    );
    expect(find.textContaining('بيحسب التصميم'), findsNothing);

    final File png = await savePng(tester, shot, 'design_stopped_reports');
    // The injected failure lands on a timer, like the isolate it stands in for.
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    print('SHOT ${png.path} ${png.lengthSync()} bytes');
    s.dispose();
  });
}
