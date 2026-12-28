// The deflection card: the engine's two limits on the page, and the three
// values the code leaves to the engineer asked for by name.
//
// The engine computed this all along and no screen called it. What this test
// holds is that the page prints the engine's own numbers for the same span, and
// that it prints no deflection while a value it needs is not entered.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_deflection.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/slab/slab_deflection.dart';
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

Project _project({bool withEngineerValues = true}) => Project(
  name: 'B',
  modules: <String, Map<String, dynamic>>{
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
    if (withEngineerValues)
      'beams': <String, dynamic>{
        'deflectionSupportFactor': 5 / 384,
        'deflectionSustainedFraction': 0.5,
        'deflectionFinishesAge': 'threeMonths',
      },
  },
);

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  Future<void> pump(WidgetTester tester, Project p) async {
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
    await tester.scrollUntilVisible(find.text(tr('Deflection')), 400,
        scrollable: find.byType(Scrollable).first);
  }

  testWidgets('the two limits are the engine\'s own numbers',
      (WidgetTester tester) async {
    await pump(tester, _project());

    final BuildingModel m = _model();
    final BeamLineDesign? design = designBeamLineWithLoads(m, m.beamLines.first);
    expect(design, isNotNull, reason: 'the fixture designs no line');
    if (design == null) return;
    final double? fcu = design.inputs.fcu;
    final double? fy = design.inputs.fy;
    expect(fcu, isNotNull);
    expect(fy, isNotNull);
    if (fcu == null || fy == null) return;

    final BeamDeflection d = beamDeflection(
      BeamDeflectionInputs(
        widthMm: design.design.widthMm,
        depthMm: design.design.depthMm,
        effectiveDepthMm: design.design.dBottomMm,
        spanMm: design.serviceSpanM * 1000,
        asMm2: design.design.asPosMm2,
        asDashMm2: design.design.asMinMm2,
        fcu: fcu,
        fy: fy,
        wDeadKnm: design.serviceDeadKNm,
        wLiveKnm: design.serviceLiveKNm,
        sustainedLiveFraction: 0.5,
        zeta1: LoadDuration.fiveYearsOrMore.zeta,
        zeta2: LoadDuration.threeMonths.zeta,
        supportFactor: 5 / 384,
      ),
    );

    expect(
      find.textContaining(d.totalCheck.deltaMm.toStringAsFixed(2)),
      findsWidgets,
      reason: 'the total deflection the engine computed is not on the page',
    );
    expect(
      find.textContaining(d.incrementalCheck.deltaMm.toStringAsFixed(2)),
      findsWidgets,
      reason: 'the part added after the finishes is not on the page',
    );
  });

  testWidgets('a value the code leaves to the engineer is asked for by name',
      (WidgetTester tester) async {
    await pump(tester, _project(withEngineerValues: false));

    expect(find.text('· ${tr('the sustained share of the live load')}'),
        findsOneWidget);
    expect(find.text('· ${tr('the age the finishes went on')}'), findsOneWidget);
    expect(find.text(tr('the deflection is not computed until these are entered')),
        findsOneWidget);
  });
}
