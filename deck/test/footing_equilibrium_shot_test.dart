@Tags(<String>['golden'])
library;

// The two rows this item is about, on the page, before and after.
//
// `horizontalKN` and `overturningMomentKNm` are written by the footing engine
// from the lateral case that puts the most horizontal force on the column. On a
// project with no wind run and no seismic run there is no case, and the rows
// print "not computed". On the reference building - which now states a wind
// page, every number of it read off a table - the twelve footings carry their
// shear and their moment and the two rows are a verdict with a number.
//
// Two pictures, not one: the finished page alone would not show that the rows
// used to be blank.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/wind_project.dart'
    show kWindModule, kWindInputKey;
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/foundation/footings_screen.dart';
import 'package:astruct/screens/wind/wind_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// The app's own fonts, so the words in the picture are words: a shot whose
/// glyphs are boxes proves the layout and says nothing about the sentence.
Future<void> _fonts() async {
  for (final MapEntry<String, String> e in <String, String>{
    'Inter': 'assets/fonts/Inter.ttf',
    'IBM Plex Sans Arabic': 'assets/fonts/IBMPlexSansArabic-Regular.ttf',
  }.entries) {
    final File f = File(e.value);
    if (!f.existsSync()) continue;
    final FontLoader loader = FontLoader(e.key);
    loader.addFont(
      Future<ByteData>.value(ByteData.sublistView(f.readAsBytesSync())),
    );
    await loader.load();
  }
}

Future<void> _pump(WidgetTester t, Project p, Widget page) async {
  useLanguageForSession('en');
  final AppState state = AppState(webFonts: false)..openProject(p);
  addTearDown(state.dispose);
  await t.pumpWidget(AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: page),
    ),
  ));
  await t.pump(const Duration(milliseconds: 400));
  await t.pump(const Duration(milliseconds: 400));
}

void main() {
  setUpAll(_fonts);

  testWidgets('the footings page with no lateral case', (WidgetTester t) async {
    t.view.physicalSize = const Size(420, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    final Project p = referenceProject();
    // No wind run and no seismic run: the case nobody ran.
    p.setValue(kWindModule, kWindInputKey, '');
    await _pump(t, p, const FootingsScreen());
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/ref_footings_no_case.png'),
    );
  });

  testWidgets('the footings page with the wind case', (WidgetTester t) async {
    t.view.physicalSize = const Size(420, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await _pump(t, referenceProject(), const FootingsScreen());
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/ref_footings_with_wind.png'),
    );
  });

  testWidgets('the card with the engine default, before he types', (
    WidgetTester t,
  ) async {
    t.view.physicalSize = const Size(420, 700);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await _pump(t, referenceProject(), const FootingsScreen());
    expect(find.text('default'), findsWidgets);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/ref_card_default_before.png'),
    );
  });

  testWidgets('the card after he types his own fcu', (WidgetTester t) async {
    t.view.physicalSize = const Size(420, 700);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await _pump(t, referenceProject(), const FootingsScreen());
    await t.enterText(find.byKey(const ValueKey<String>('fcu')), '35');
    await t.pump(const Duration(milliseconds: 400));
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/ref_card_default_after.png'),
    );
  });

  testWidgets('the wind page of the reference building', (WidgetTester t) async {
    t.view.physicalSize = const Size(420, 1400);
    t.view.devicePixelRatio = 1.0;
    addTearDown(t.view.reset);
    await _pump(t, referenceProject(), const WindScreen());
    expect(t.takeException(), isNull);
    await expectLater(
      find.byType(Scaffold),
      matchesGoldenFile('goldens/ref_wind_page.png'),
    );
  });
}
