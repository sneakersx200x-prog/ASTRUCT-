// The corbel card: the engine's six checks and its steel areas on the page, and
// the engineer's inputs asked for by name while they are not entered.
//
// The corbel is not in the building model, so every number it is designed from
// is the engineer's except the two grades. The engine computed it all along and
// no screen called it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/corbel_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

BuildingModel _model() => BuildingModel(
  xSpans: <double>[5, 5],
  ySpans: <double>[6],
  floors: 2,
  storeyHeightM: 3.5,
  storeyHeights: <double>[3.5, 3.0],
  columnSideM: 0.5,
  beamWidthM: 0.25,
  slabThicknessM: 0.14,
);

const Map<String, dynamic> _corbel = <String, dynamic>{
  'quKN': 200.0,
  'nuKN': 50.0,
  'aMm': 150.0,
  'dMm': 400.0,
  'faceHeightMm': 500.0,
  'midHeightMm': 300.0,
  'widthMm': 300.0,
  'frictionSurface': 'castInPlace',
};

Project _project({bool withCorbel = true}) => Project(
  name: 'C',
  modules: <String, Map<String, dynamic>>{
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
    if (withCorbel) 'corbel': _corbel,
  },
);

Future<void> _pump(WidgetTester tester, Project p) async {
  await tester.binding.setSurfaceSize(const Size(390, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final AppState state = AppState(webFonts: false);
  addTearDown(state.dispose);
  state.openProject(p);
  await tester.pumpWidget(
    AppScope(
      state: state,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
        home: Scaffold(body: BeamsScreen(model: _model())),
      ),
    ),
  );
  await tester.pump();
  await tester.scrollUntilVisible(find.text(tr('Corbel')), 400,
      scrollable: find.byType(Scrollable).first);
}

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('the corbel is the engine\'s, and its checks are on the page',
      (WidgetTester tester) async {
    await _pump(tester, _project());

    final CorbelDesign d = designCorbel(
      CorbelInput(
        quN: 200000,
        nuN: 50000,
        geometry: const CorbelGeometry(
          aMm: 150,
          dMm: 400,
          heightAtFaceMm: 500,
          heightAtMidMm: 300,
        ),
        widthMm: 300,
        fcuNPerMm2: 30,
        fyNPerMm2: 400,
        frictionSurface: FrictionSurface.castInPlace,
        frictionAngleDeg: 90,
      ),
    );

    expect(find.textContaining(d.asMm2.toStringAsFixed(1)), findsWidgets,
        reason: 'the main steel the engine designed is not on the page');
    expect(find.textContaining(d.ahMm2.toStringAsFixed(1)), findsWidgets,
        reason: 'the horizontal stirrups are not on the page');
    // One row per check the engine returned, each with its verdict word.
    expect(d.checks.length, 6, reason: 'the fixture no longer matches the engine');
    expect(find.textContaining('PASS'), findsWidgets,
        reason: 'the verdicts are not printed beside the checks');
  });

  testWidgets('a corbel with nothing entered asks for its own numbers',
      (WidgetTester tester) async {
    await _pump(tester, _project(withCorbel: false));

    expect(find.text('· ${tr('Vertical load Q_u')}'), findsOneWidget);
    expect(find.text('· ${tr('Corbel width')}'), findsOneWidget);
    expect(find.text(tr('the corbel is not designed until these are entered')),
        findsOneWidget);
  });
}
