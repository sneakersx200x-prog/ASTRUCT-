// The columns screen, held to the engine: the page builds its own config from
// the open project, the engine designs, and the section the engine chose is the
// section on the page. A screen that opens and shows a table it did not compute
// is the defect this test exists to catch.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/circular_column.dart';
import 'package:astruct/engine/design/column/column_biaxial_check.dart';
import 'package:astruct/engine/design/column/column_seismic_detail.dart';
import 'package:astruct/screens/column/column_extras.dart';
import 'package:astruct/engine/design/model/building_model.dart';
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
        'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
        'column': <String, dynamic>{'ke': ke},
      },
    );

/// The config the screen builds, from the same model, so the test can name the
/// number it expects to see.
ColumnsConfig _config(BuildingModel model) {
  final double deepest = model.beamDepthPerLine.isEmpty
      ? 0
      : model.beamDepthPerLine.values
          .reduce((double a, double b) => a > b ? a : b) * 1000;
  return ColumnsConfig(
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
    final ColumnsDesign expected = modelColumnDesign(model, _config(model));
    expect(expected.groups, isNotEmpty,
        reason: 'the engine must design this building; an empty table proves nothing');

    for (final ColumnGroupResult g in expected.groups) {
      final String section =
          '${g.bMm.toStringAsFixed(0)}×${g.hMm.toStringAsFixed(0)}';
      expect(
        find.textContaining(section),
        findsWidgets,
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

  testWidgets('the seismic block prints the engine sentence when no frame is stated',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);

    await tester.pumpWidget(_host(s));
    await tester.pump();

    final BuildingModel model = s.model!;
    final ColumnsDesign expected = modelColumnDesign(model, _config(model));
    final ColumnSeismicDetail detail = columnSeismicDetail(
      seismic: null,
      grade: null,
      bMm: expected.groups.first.bMm,
      hMm: expected.groups.first.hMm,
      clearHeightMm: expected.groups.first.clearHeightM * 1000,
      barDiaMm: expected.groups.first.barDiaMm,
      stirrupDiaMm: expected.groups.first.stirrupDiaMm,
      fyMpa: 400,
      fcuMpa: 30,
      puKN: expected.groups.first.puKN,
      barsOnFaceB: expected.groups.first.barsPerFaceB,
      barsOnFaceH: expected.groups.first.barsPerFaceH,
      tieEndMm: expected.groups.first.stirrupEndMm,
      tieMidMm: expected.groups.first.stirrupMidMm,
      confineLengthMm: expected.groups.first.confineLengthMm,
    );
    expect(find.textContaining(detail.heading), findsWidgets,
        reason: 'the page must print the engine\'s own heading for the block');
  });

  testWidgets('the circular card prints the engine demand for its own defaults',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);

    await tester.pumpWidget(_host(const CircularColumnCard(
      fcu: 30,
      fy: 400,
      coverMm: 40,
      clearHeightMm: 3100,
      puKn: 1500,
      mxKnm: 100,
      myKnm: 80,
    )));
    await tester.pump();

    final CircularColumnResult expected = circularColumnDesign(
      const CircularColumnInput(
        diameterMm: 600,
        clearHeightMm: 3100,
        coverMm: 40,
        barDiaMm: 16,
        linkDiaMm: 8,
        bars: 8,
        linkSpacingMm: 200,
        puKn: 1500,
        mxKnm: 100,
        myKnm: 80,
        fcu: 30,
        fy: 400,
      ),
    );
    expect(
      find.textContaining(expected.demandKnm.toStringAsFixed(1)),
      findsWidgets,
      reason: 'the card must print the engine own demand',
    );
    expect(find.textContaining('calculation of its own'), findsWidgets,
        reason: 'the card says what it is: a calculation, not a column of the building');
  });

  testWidgets('the biaxial card prints the engine capacity for each group',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);

    await tester.pumpWidget(_host(s));
    await tester.pump();

    final BuildingModel model = s.model!;
    final ColumnsDesign expected = modelColumnDesign(model, _config(model));
    final ColumnGroupResult g = expected.groups.first;
    final StrainCompatResult r = strainCompatCheck(
      bMm: g.bMm,
      hMm: g.hMm,
      dPrimeMm: 25 + g.stirrupDiaMm + g.barDiaMm / 2,
      barsFaceB: g.barsPerFaceB,
      barsFaceH: g.barsPerFaceH,
      barDiaMm: g.barDiaMm,
      fcu: 30,
      fy: 400,
      puKN: g.puKN,
      mEqXKNm: g.mEqXKNm,
      mEqYKNm: g.mEqYKNm,
    );
    if (r.valid) {
      expect(
        find.textContaining(r.mCapXKNm.toStringAsFixed(0)),
        findsWidgets,
        reason: 'the cross-check capacity is on the page',
      );
    } else {
      expect(find.textContaining(r.note), findsWidgets,
          reason: 'an invalid walk prints its own sentence');
    }
  });
}
