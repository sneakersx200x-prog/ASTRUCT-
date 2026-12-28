// The panelled beams card: the share each direction takes, from the engine that
// computes it, and the method the live load picks.
//
// panelled_beams.dart carried the whole panelled method - the shares, the beam
// of each direction, the perimeter beams, the slab steel - and no screen called
// any of it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/panelled_beams.dart';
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

Project _project({double? live = 3.0}) => Project(
  name: 'P',
  modules: <String, Map<String, dynamic>>{
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
    if (live != null) 'loads': <String, dynamic>{'live': live},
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
  await tester.scrollUntilVisible(find.text(tr('Panelled beams')), 400,
      scrollable: find.byType(Scrollable).first);
}

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('each bay carries the shares the engine computed',
      (WidgetTester tester) async {
    await _pump(tester, _project());

    final PanelledShares? shares =
        panelledShares(longSpanM: 6, shortSpanM: 5);
    expect(shares, isNotNull, reason: 'the fixture has no shares');
    if (shares == null) return;

    expect(find.textContaining('alpha ${shares.alpha.toStringAsFixed(3)}'),
        findsWidgets,
        reason: 'the share the short direction takes is not on the page');
    expect(find.textContaining('beta ${shares.beta.toStringAsFixed(3)}'),
        findsWidgets);
  });


  testWidgets('the depth field carries the lecture suggestion and says whose it is',
      (WidgetTester tester) async {
    await _pump(tester, _project());

    final double? suggestion = panelledBeamDepthSuggestionMm(spanM: 5);
    expect(suggestion, isNotNull, reason: 'a 5 m span has no suggestion');
    if (suggestion == null) return;

    expect(
      find.textContaining(
          'the depth is the suggestion, not an entry: ${suggestion.toStringAsFixed(0)} mm'),
      findsWidgets,
      reason: 'the suggestion is not on the page as a suggestion',
    );

    // Typing a depth turns that line into the engineer's own value: the page
    // stops calling this one the suggestion and keeps the suggestion beside it.
    final Finder field =
        find.byKey(const ValueKey<String>('panelled-depth_S0_short'));
    expect(field, findsOneWidget, reason: 'the first bay has no depth field');
    await tester.enterText(field, '650');
    await tester.pump();
    expect(
      find.textContaining(
          'the suggested depth is ${suggestion.toStringAsFixed(0)} mm'),
      findsOneWidget,
      reason: 'the entered depth did not become the engineer\'s',
    );
  });

  test('the model wrapper is the engine, with the metres converted', () {
    // Same beam two ways: the wrapper takes metres, panelledBeamFor takes
    // millimetres. If the two disagree the wrapper is a second formula, not a
    // conversion.
    final PanelledShares? shares = panelledShares(longSpanM: 6, shortSpanM: 5);
    expect(shares, isNotNull);
    if (shares == null) return;

    final PanelledBeamDesign? fromModel = panelledBeamFromModel(
      spanM: 5,
      spacingM: 6,
      otherSpacingM: 5,
      share: shares.alpha,
      wAverageKnm2: 20,
      slabThicknessM: 0.14,
      beamWidthM: 0.25,
      beamDepthMm: 600,
      coverMm: 25,
      barMm: 16,
      fcu: 30,
      fy: 400,
    );
    final PanelledBeamDesign? direct = panelledBeamFor(
      wAverageKnm2: 20,
      share: shares.alpha,
      spacingM: 6,
      spanM: 5,
      otherSpacingM: 5,
      slabThicknessMm: 140,
      beamWidthMm: 250,
      beamDepthMm: 600,
      coverMm: 25,
      barMm: 16,
      fcu: 30,
      fy: 400,
    );
    expect(fromModel, isNotNull);
    expect(direct, isNotNull);
    if (fromModel == null || direct == null) return;

    expect(fromModel.asMm2, closeTo(direct.asMm2, 1e-9));
    expect(fromModel.asMinMm2, closeTo(direct.asMinMm2, 1e-9));
    expect(fromModel.effectiveDepthMm, closeTo(direct.effectiveDepthMm, 1e-9));
    expect(fromModel.stirrupSpacingMm,
        closeTo(direct.stirrupSpacingMm, 1e-9));
    expect(fromModel.bars, direct.bars);
  });

  test('the average load wrapper is the engine, with the metres converted', () {
    final ({double slabKnm2, double beamKN, double areaM2, double averageKnm2, String basis})?
        fromModel = panelledAverageLoadFromModel(
      shortSpanM: 5,
      longSpanM: 6,
      slabThicknessM: 0.14,
      coveringKnm2: 2.0,
      liveKnm2: 3.0,
      beamWidthM: 0.25,
      beamDepthMm: 600,
      totalBeamLengthM: 22,
    );
    final ({double slabKnm2, double beamKN, double areaM2, double averageKnm2, String basis})?
        direct = panelledAverageLoad(
      shortSpanM: 5,
      longSpanM: 6,
      slabThicknessMm: 140,
      coveringKnm2: 2.0,
      liveKnm2: 3.0,
      beamWidthMm: 250,
      beamDepthMm: 600,
      totalBeamLengthM: 22,
    );
    expect(fromModel, isNotNull);
    expect(direct, isNotNull);
    if (fromModel == null || direct == null) return;
    expect(fromModel.averageKnm2, closeTo(direct.averageKnm2, 1e-9));
    expect(fromModel.slabKnm2, closeTo(direct.slabKnm2, 1e-9));
    expect(fromModel.beamKN, closeTo(direct.beamKN, 1e-9));
  });

  testWidgets('no live load means no method, and the page says so',
      (WidgetTester tester) async {
    await _pump(tester, _project(live: null));

    expect(find.text(tr('no live load is entered, so no method is chosen')),
        findsOneWidget);
  });
}
