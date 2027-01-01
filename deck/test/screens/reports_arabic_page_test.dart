// The reports page on an Arabic phone.
//
// The page's sentences are handed to `tr()` - most of them from small switch
// functions (`_familyMissing`, `_familyStep`, `_familyReason`) rather than as
// literals at the call site - and nineteen of them had no entry in the
// dictionary. `key_guard` read the three literals and missed the sixteen that
// arrive through a variable, so the page printed nineteen English sentences on
// an Arabic screen and the guard reported three.
//
// This reads what the page printed. It fails on the head that had the nineteen,
// and it is the reason the nineteen entries exist.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/reports/reports_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

import '../support/arabic_page_guard.dart';

Future<void> _fonts() async {
  const Map<String, String> faces = <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
    'Roboto': 'assets/fonts/Inter.ttf',
    'MaterialIcons': 'test/fixtures/fonts/MaterialIcons-Regular.otf',
  };
  for (final MapEntry<String, String> e in faces.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader l = FontLoader(e.key);
    l.addFont(Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())));
    await l.load();
  }
}

void main() {
  setUpAll(_fonts);

  // A project with nothing designed: the state the page was photographed in,
  // and the state that prints a reason and a step for every member.
  testWidgets('an Arabic reports page prints no English sentence',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    useLanguageForSession('ar');
    addTearDown(clearLanguageOverride);
    final AppState state = AppState(webFonts: false, isAr: true);
    state.openProject(Project(name: 'R', modules: <String, Map<String, dynamic>>{}));
    addTearDown(state.dispose);

    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
          debugShowCheckedModeBanner: false,
          // The app wraps every page in this Directionality (lib/app.dart).
          // Without it the page is drawn left to right in Arabic: a page the
          // user never sees, and a picture of a defect that is not there.
          builder: (BuildContext c, Widget? w) =>
              Directionality(textDirection: TextDirection.rtl, child: w!),
          home: const Scaffold(body: ReportsScreen()),
        ),
      ),
    );
    await tester.pump();

    expectArabicPage(tester, atLeastArabic: 15);
  });
}
