// The deep beam card: the engine's verdict on whether the clause applies, and
// its numbers when it does.
//
// The clause 4-2-2-7-1 check was computed by the engine for no screen. The
// verdict is the engine's - the page does not decide whether a span is deep.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/deep_beam_engine.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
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

Project _project() => Project(
  name: 'D',
  modules: <String, Map<String, dynamic>>{
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
  },
);

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('the page prints the engine\'s own verdict on the deep beam clause',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(390, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final AppState state = AppState(webFonts: false);
    addTearDown(state.dispose);
    state.openProject(_project());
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
    await tester.scrollUntilVisible(find.text(tr('Deep beam')), 400,
        scrollable: find.byType(Scrollable).first);

    final BuildingModel m = _model();
    final BeamLineDesign? design = designBeamLineWithLoads(m, m.beamLines.first);
    expect(design, isNotNull, reason: 'the fixture designs no line');
    if (design == null) return;
    final DeepBeamDesign? deep = design.deepBeam;
    expect(deep, isNotNull,
        reason: 'the design carries no deep beam check at all');
    if (deep == null) return;

    if (!deep.isDeep) {
      expect(
        find.text(tr('this span is not deep: its span to depth is over the '
            'clause\'s limit, so the ordinary beam rules apply')),
        findsOneWidget,
        reason: 'the engine says this span is not deep and the page does not',
      );
    } else {
      expect(find.textContaining(deep.criticalSectionMm.toStringAsFixed(1)),
          findsWidgets,
          reason: 'the section the clause names is not on the page');
      expect(find.textContaining(deep.quNPerMm2.toStringAsFixed(1)),
          findsWidgets,
          reason: 'q_u at that section is not on the page');
    }
  });
}
