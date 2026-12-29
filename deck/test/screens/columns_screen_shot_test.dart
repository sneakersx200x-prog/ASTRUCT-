// The columns page, both ways, on the real screen.
//
// The design mode is the engine's own section and every row passes, because the
// loop grows the section until they do: a page of green that is a reading and
// not a judgement. The check mode is the engineer's 300 square, and the rows
// that fail there are the ones that tell him why.
@Tags(<String>['golden'])
library;

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_checks.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/screens/column/columns_screen.dart';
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

const ColumnsConfig _config = ColumnsConfig(
  fcu: 30,
  fy: 420,
  // The building is stated: an unstated bracing state is a refusal now, and a
  // refused effective length leaves no row to photograph.
  brace: BraceState.unbraced,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

/// The project both modes design on: his 5+5 by 6+6 grid, two floors, and the
/// column ends stated, because without them there is no effective length and no
/// design - which is a refusal, not a page.
Project _project() => Project(
  name: 'columns page',
  modules: <String, Map<String, dynamic>>{
    'model': <String, dynamic>{
      'xSpans': <double>[5, 5],
      'ySpans': <double>[6, 6],
      'floors': 2,
      'storeyHeights': <double>[3.0, 3.0],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
      // The building's bracing state: without it the effective length has no
      // ratio and the page has no rows to photograph.
      'brace': 'unbraced',
    },
    'loads': <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.995,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 2.0,
      'live': 2.0,
      'roofLive': 2.0,
    },
    'slab': <String, dynamic>{'fcu': 30, 'fy': 420},
  },
);

Widget _host(Widget child, {AppState? state}) {
  final AppState s = state ?? (AppState(webFonts: false)..isAr = true);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: true, webFonts: false),
      debugShowCheckedModeBanner: false,
      builder: (BuildContext c, Widget? w) =>
          Directionality(textDirection: TextDirection.rtl, child: w!),
      home: Scaffold(body: child),
    ),
  );
}

/// One order on every row: what is asked for, then what is available.
bool _readsInOrder(ColumnCheck r) {
  final bool ceiling = r.atMost;
  final double? required = ceiling ? r.value : r.limit;
  final double? available = ceiling ? r.limit : r.value;
  if (required == null || available == null) return true;
  return r.verdict != CheckVerdict.pass || required <= available + 1e-9;
}

void main() {
  setUpAll(_fonts);

  testWidgets('the design passes every row, and the rows say the order they '
      'are printed in', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    // The engine's own numbers, before the page is judged on them.
    final ColumnsDesign design = workbookReferenceDesign(_config);
    final List<ColumnGroupResult> groups =
        design.groups.where((ColumnGroupResult g) => g.active).toList();
    var rows = 0;
    for (final ColumnGroupResult g in groups) {
      for (final ColumnCheck r in columnChecks(
        g,
        lambdaLimit: design.config.lambdaLimit,
      )) {
        rows++;
        expect(_readsInOrder(r), isTrue, reason: '${g.code}/${r.id}');
      }
    }
    expect(rows, 144);

    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(_project());
    addTearDown(state.dispose);
    await tester.pumpWidget(_host(const ColumnsScreen(), state: state));
    await tester.pumpAndSettle();
    expect(find.textContaining('C1'), findsWidgets);

    await expectLater(
      find.byType(ColumnsScreen),
      matchesGoldenFile('goldens/columns_design_ar.png'),
    );
    clearLanguageOverride();
  });

  testWidgets('a 300 square the engineer drew fails, on the page', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    useLanguageForSession('ar');

    final AppState state = AppState(webFonts: false)..isAr = true;
    state.openProject(_project());
    addTearDown(state.dispose);

    await tester.pumpWidget(_host(const ColumnsScreen(), state: state));
    await tester.pumpAndSettle();
    // Switch to the engineer's section and enter 300 by 300.
    await tester.tap(find.text('عندي مقطع').first);
    await tester.pumpAndSettle();

    await expectLater(
      find.byType(ColumnsScreen),
      matchesGoldenFile('goldens/columns_check_ar.png'),
    );
    clearLanguageOverride();
  });
}
