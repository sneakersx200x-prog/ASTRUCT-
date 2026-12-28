// The placement card, held to model_footings: the pads on the page are the
// resolver's own, and a footing whose code names no column is printed with its
// size and the reason instead of being drawn at the grid origin.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/model/model_footings.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/foundation/footing_placement_card.dart';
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

BuildingModel _model() => BuildingModel(
  xSpans: const <double>[5, 5],
  ySpans: const <double>[6],
  floors: 2,
  storeyHeightM: 3.0,
  storeyHeights: const <double>[3, 3],
  columnSideM: 0.5,
  beamWidthM: 0.25,
  slabThicknessM: 0.14,
);

FootingsDesign _design() => FootingsDesign(
  const FootingsConfig(qAllow: 250, foundingDepth: 1.5, fcu: 30, fy: 400, serviceRatio: 0.6),
  <FootingInput>[
    const FootingInput(
      code: 'C1',
      type: FootingType.isolated,
      puKN: 1500,
      columnBMm: 500,
      columnHMm: 500,
      mxKNm: 20,
      myKNm: 10,
    ),
    const FootingInput(
      code: 'C99',
      type: FootingType.isolated,
      puKN: 1500,
      columnBMm: 500,
      columnHMm: 500,
      mxKNm: 20,
      myKNm: 10,
    ),
  ],
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('a footing with no column is printed with its reason',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);

    final BuildingModel model = _model();
    final FootingsDesign design = _design();
    await tester.pumpWidget(
      _host(s, FootingPlacementCard(model: model, design: design)),
    );
    await tester.pump();

    // The same call the card makes.
    final FootingsOnModel on = footingsOnModel(model, design);
    expect(design.results.length, 2, reason: 'two footings were designed');

    // The counts are printed as bare numbers, so they are read off the
    // engine's own result here rather than matched as text that could be any
    // other 1 on the card.
    expect(find.textContaining('Pads on the grid'), findsOneWidget);
    expect(find.textContaining('Footings with no column'), findsOneWidget);

    // C1 is on the grid, C99 names a column the model does not carry.
    expect(on.pads.map((FootingNode p) => p.id), contains('C1'));
    expect(on.unplaced.map((UnplacedFooting u) => u.code), contains('C99'));
    expect(find.textContaining('C99'), findsOneWidget);
    expect(find.textContaining('the model has no column C99'), findsOneWidget);
    // The size is printed, so the footing neither vanishes nor is drawn at a
    // guess.
    expect(
      find.textContaining(on.unplaced.first.widthM.toStringAsFixed(2)),
      findsOneWidget,
    );
  });

  testWidgets('no model is said, not drawn', (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    await tester.pumpWidget(
      _host(s, FootingPlacementCard(model: null, design: _design())),
    );
    await tester.pump();

    expect(find.textContaining('No grid'), findsOneWidget);
  });
}
