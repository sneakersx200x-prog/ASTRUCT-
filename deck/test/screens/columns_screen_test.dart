// The columns screen, held to the engine: the page builds its own config from
// the open project, the engine designs, and the section the engine chose is the
// section on the page. A screen that opens and shows a table it did not compute
// is the defect this test exists to catch.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/column/columns_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s) => AppScope(
      state: s,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: const Scaffold(body: ColumnsScreen()),
      ),
    );

/// The sheet's own building, at the inputs the columns need: 15 × 12 m, three
/// bays each way, five floors, C30/400.
Project _project({double ke = 1.0}) => Project(
      name: 'b501q',
      modules: <String, Map<String, dynamic>>{
        'model': <String, dynamic>{
          'xSpans': <double>[5, 5, 5],
          'ySpans': <double>[4, 4, 4],
          'floors': 5.0,
          'storeyHeights': <double>[3.5, 3, 3, 3, 3],
          'columnSideM': 0.5,
          'beamWidthM': 0.25,
          'slabThicknessM': 0.14,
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
        'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
        'column': <String, dynamic>{'ke': ke},
      },
    );

/// The config the screen builds, from the same model, so the test can name the
/// number it expects to see.
ColumnsConfig _config(BuildingModel model) {
  // The model carries the deepest beam in millimetres; the config wants
  // millimetres. This multiplied by 1000, so the expected design was made with a
  // 450-metre beam: a clear height below zero, and sections the page never had.
  final double deepest = model.beamDepthPerLine.isEmpty
      ? 0
      : model.beamDepthPerLine.values
          .reduce((double a, double b) => a > b ? a : b);
  return ColumnsConfig(
    brace: BraceState.unbraced,
    fcu: 30,
    fy: 400,
    keManual: 1.0,
    coverMm: 25,
    nFloors: model.floors,
    hGroundM: model.storeyHeights!.first,
    hTypicalM: model.storeyHeights![1],
    beamMaxDepthMm: deepest,
  );
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the section the engine designs is the section on the page',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);

    await tester.pumpWidget(_host(s));
    await tester.pump();

    final BuildingModel model = s.model!;
    // The page designs with the project's own lateral cases, so the test reads
    // the expected design the same way: what this asks is whether the page
    // prints what the engine designed, and a section pinned here would answer a
    // different question.
    final ColumnsDesign expected = modelColumnDesign(
      model,
      lateralCasesOf(s.project!).cases,
      _config(model),
    );
    expect(expected.groups, isNotEmpty,
        reason: 'the engine must design this building; an empty table proves nothing');

    // The page is a lazy ListView: a row below the fold is not built, so a
    // finder that never scrolled reports it as missing. The page is walked to
    // its end, collecting the words it printed on the way, and the engine's
    // sections are then asked for in that collection. Scrolling per section
    // does not work: the same section is printed by several groups, and a
    // finder for it is not unique.
    final Finder list = find.byType(Scrollable).first;
    final Set<String> printed = <String>{};
    void collect() {
      for (final Element e in find.byType(Text).evaluate()) {
        final String? d = (e.widget as Text).data;
        if (d != null) printed.add(d);
      }
    }

    collect();
    for (int i = 0; i < 40; i++) {
      await tester.drag(list, const Offset(0, -220));
      await tester.pump();
      collect();
    }
    final String page = printed.join('\n');
    for (final ColumnGroupResult g in expected.groups) {
      final String section =
          '${g.bMm.toStringAsFixed(0)}×${g.hMm.toStringAsFixed(0)}';
      expect(
        page.contains(section),
        isTrue,
        reason: 'column ${g.code} is ${section} mm in the engine and the page '
            'does not print it',
      );
    }
  });

  testWidgets('a stated factor under the table is designed on and marked',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false)..openProject(_project(ke: 1.0));
    addTearDown(s.dispose);

    await tester.pumpWidget(_host(s));
    await tester.pump();

    final BuildingModel model = s.model!;
    final ColumnsConfig config = _config(model);
    expect(config.keMark, isNotNull, reason: 'ke = 1.00 unbraced is under table 6-2');
    expect(find.textContaining('1.00'), findsWidgets);
    expect(find.textContaining('1.20'), findsWidgets,
        reason: 'the mark names the lowest cell it is compared with');
  });
}
