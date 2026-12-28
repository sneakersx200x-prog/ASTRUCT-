// The four cards that wait on another screen's field: each one says what it is
// missing instead of computing on a zero, and the wall quantities on the page
// are the engine's own call on the inputs it was handed.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/quantities/wall_quantities.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/quantities/project_bill_cards.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s, Widget card) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: Scaffold(body: SingleChildScrollView(child: card)),
  ),
);

const WallInputs _wallInputs = WallInputs(
  perimeterM: 60,
  wallHeightM: 3,
  floors: 5,
  openingsPercent: 10,
  externalThicknessMm: 250,
  internalWallLengthPerM2: 0.5,
  planAreaM2: 100,
  internalThicknessMm: 120,
  plasterThicknessMm: 15,
  floorMortarThicknessMm: 50,
  sandFillThicknessMm: 50,
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('no walls and no bill are said, not computed on a zero',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);

    await tester.pumpWidget(_host(s, const WallsOnModelCard(walls: null)));
    await tester.pump();
    expect(find.textContaining('No walls are recorded yet'), findsOneWidget);

    await tester.pumpWidget(_host(s, const WallQuantitiesCard(inputs: null)));
    await tester.pump();
    expect(find.textContaining('No wall inputs yet'), findsOneWidget);

    await tester.pumpWidget(
      _host(
        s,
        const MaterialsOnBoardCard(model: null, board: null, project: null),
      ),
    );
    await tester.pump();
    expect(find.textContaining('No bill yet'), findsOneWidget);

    await tester.pumpWidget(
      _host(s, const CostOnBoardCard(board: null, project: null)),
    );
    await tester.pump();
    expect(find.textContaining('No bill yet'), findsOneWidget);
  });

  testWidgets('the wall quantities on the page are the engine\'s own',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(
      _host(s, const WallQuantitiesCard(inputs: _wallInputs)),
    );
    await tester.pump();

    final WallQuantities q = _wallInputs.compute();
    expect(
      find.text('${q.externalAreaM2.toStringAsFixed(1)} m²'),
      findsOneWidget,
    );
    expect(
      find.text('${q.externalVolumeM3.toStringAsFixed(2)} m³'),
      findsOneWidget,
    );
  });
}
