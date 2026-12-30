// The sections, on the drawing: every column's concrete, cover and bars, drawn
// where the plan can be read beside it.
//
//   flutter test test/screens/plan_sections_shot_test.dart --update-goldens
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/plan_editor/member_sections.dart';
import 'package:astruct/plan_editor/plan_canvas.dart';
import 'package:astruct/screens/plan_editor_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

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

Widget _host(AppState state, Widget page) => AppScope(
  state: state,
  child: MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
    builder: (BuildContext c, Widget? w) =>
        Directionality(textDirection: TextDirection.rtl, child: w!),
    home: Scaffold(body: page),
  ),
);

Project _project({bool grades = true}) => Project(
  name: 'قطاعات',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.1, 3.1],
      'columnSideM': 0.4,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.16,
      'columnEndCase': 1,
      'columnBraceX': 1,
      'columnBraceY': 1,
      'braceConditions': true,
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.5,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 1.5,
      'live': 2.0,
      'roofLive': 1.5,
    },
    if (grades) 'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
  },
);

void main() {
  setUpAll(_fonts);

  for (final (String name, bool grades) in <(String, bool)>[
    ('sections_360', true),
    // No grades: the design cannot run, so no column has a section. The
    // drawing says nothing rather than drawing a section on a default.
    ('sections_nogrades_360', false),
  ]) {
    testWidgets('$name: each column carries its section and its bars', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(720, 1600);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      useLanguageForSession('ar');

      final AppState state = AppState(webFonts: false)..isAr = true;
      addTearDown(state.dispose);
      state.openProject(_project(grades: grades));
      await tester.pumpWidget(_host(state, const PlanEditorScreen()));
      await tester.pumpAndSettle();

      final PlanCanvas cv = tester.widget<PlanCanvas>(find.byType(PlanCanvas));
      final Map<String, MemberSection> sections = cv.sections;
      // ignore: avoid_print
      print('$name sections=${sections.length} '
          '${sections.entries.map((MapEntry<String, MemberSection> e) => '${e.key} ${e.value.sizeText} ${e.value.barText} c${e.value.coverMm.toStringAsFixed(0)}').join(' | ')}');

      if (grades) {
        expect(sections, isNotEmpty,
            reason: 'the design ran, so the columns have sections');
        final MemberSection one = sections.values.first;
        expect(one.bMm, greaterThan(0));
        expect(one.hMm, greaterThan(0));
        expect(one.barCount, greaterThan(0));
        expect(one.barDiaMm, greaterThan(0));
      } else {
        expect(sections, isEmpty,
            reason: 'no grades, no design, and no section drawn on a default');
      }

      await expectLater(
        find.byType(PlanCanvas),
        matchesGoldenFile('goldens/$name.png'),
      );
      clearLanguageOverride();
    });
  }
}
