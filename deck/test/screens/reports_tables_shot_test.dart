// The two new pages, photographed from inside the app: the phone's own frame,
// the app's theme and fonts, and the states the parent asked to see.
//
// A shot is evidence, so each one is a state that exists: the top of the code
// tables page, the same page with the filter on the rows nobody read, the
// reports page with a member in the set, and the reports page with a project
// the set cannot print.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/code_register.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/reports/reports_screen.dart';
import 'package:astruct/screens/tables/tables_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Future<void> _loadFonts() async {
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

Widget _host(AppState state, Widget child) => AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: state.isAr, webFonts: false),
        home: Scaffold(body: child),
      ),
    );

Project _project({bool withSlab = false}) => Project(
      name: 'عمارة سكنية — الدور الأرضي',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5],
          'ySpans': <double>[6, 6],
          'floors': 2,
          'storeyHeights': <double>[3.0, 3.0],
          'columnSideM': 0.5,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
        },
        if (withSlab)
          'slab': <String, dynamic>{
            'fcu': 30.0,
            'fy': 420.0,
            'cover': 25.0,
            'barDia': 12.0,
            'thickness': 140.0,
            'spanM': 4.0,
            'otherSpanM': 5.0,
            'wu': 12.0,
            'continuity': 1.0,
          },
      },
    );

void main() {
  late CodeRegister register;

  setUpAll(() async {
    await _loadFonts();
    register = parseCodeRegister(
      tablesTsv: File(CodeRegisterPaths.tables).readAsStringSync(),
      clauseMarkdown: File(CodeRegisterPaths.clauses).readAsStringSync(),
      chapterFourTsv: File(CodeRegisterPaths.chapterFour).readAsStringSync(),
    );
  });

  setUp(() => useLanguageForSession('ar'));
  tearDown(clearLanguageOverride);

  Future<void> shot(
    WidgetTester tester,
    Widget page,
    String name, {
    AppState? state,
  }) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = state ?? AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s, page));
    await tester.pump();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/shots/$name.png'),
    );
  }

  testWidgets('code tables, top of the page', (WidgetTester tester) async {
    await shot(tester, TablesScreen(register: register), 'tables_top_ar');
  });

  testWidgets('code tables, the rows nobody read', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(_host(s, TablesScreen(register: register)));
    await tester.pump();
    await tester.tap(find.text('مش مقروء من الورق'));
    await tester.pump();
    await expectLater(find.byType(MaterialApp),
        matchesGoldenFile('goldens/shots/tables_unread_ar.png'));
  });

  testWidgets('reports, a member in the set', (WidgetTester tester) async {
    final AppState s = AppState(webFonts: false);
    s.openProject(_project(withSlab: true));
    await shot(tester, const ReportsScreen(), 'reports_in_set_ar', state: s);
  });

  testWidgets('reports, the project the set cannot print',
      (WidgetTester tester) async {
    final AppState s = AppState(webFonts: false);
    s.openProject(_project());
    await shot(tester, const ReportsScreen(), 'reports_not_in_set_ar', state: s);
  });
}
