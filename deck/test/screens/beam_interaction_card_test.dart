// The beam interaction card: the beam against its own section's two curves.
//
// beam_interaction.dart carried the two curves - the moment a section carries
// against the steel in it, and the shear against the stirrup spacing - and no
// screen called any of it. Every cell here is compared to the engine's own
// function, not to a number copied out of a run: a table that drifts from the
// curve is a table nobody can trust beside the chart.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_interaction.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/screens/beams/beams_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';
import 'package:astruct/widgets/beam_interaction_chart.dart';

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
  name: 'I',
  modules: <String, Map<String, dynamic>>{
    'slab': <String, dynamic>{'fcu': 30.0, 'fy': 400.0},
  },
);

/// The cell a row prints: the number at one decimal and its unit, isolated so
/// the two are not split by the paragraph direction.
String _cell(double value, String unit) =>
    '\u2066${value.toStringAsFixed(1)} $unit\u2069';

Future<void> _pump(WidgetTester tester) async {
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
  await tester.scrollUntilVisible(find.text(tr('Beam interaction')), 400,
      scrollable: find.byType(Scrollable).first);
}

void main() {
  setUp(() => useLanguageForSession('en'));
  tearDown(clearLanguageOverride);

  testWidgets('every cell is the engine function, on the design the line has',
      (WidgetTester tester) async {
    await _pump(tester);

    final BuildingModel m = _model();
    final BeamLineDesign? line =
        designBeamLineWithLoads(m, m.beamLines.first);
    expect(line, isNotNull, reason: 'the fixture designs no line');
    if (line == null) return;

    final BeamFlexureCurve bottom =
        BeamFlexureCurve.of(line.design, line.inputs);
    final BeamFlexureCurve top =
        BeamFlexureCurve.of(line.design, line.inputs, top: true);
    final BeamShearCurve shear = BeamShearCurve.of(line.design, line.inputs);
    final BeamPoint pb = bottom.pointFor(line.design);
    final BeamPoint pt = top.pointFor(line.design, top: true);

    expect(find.text(_cell(bottom.maxMomentKNm, 'kN·m')), findsWidgets,
        reason: 'the most moment the section takes is not on the page');
    expect(find.text(_cell(bottom.momentAtMinSteelKNm, 'kN·m')), findsWidgets);
    expect(find.text(_cell(pb.asMm2, 'mm²')), findsWidgets);
    expect(find.text(_cell(pb.momentKNm, 'kN·m')), findsWidgets);
    expect(find.text(_cell(pb.demandKNm, 'kN·m')), findsWidgets);
    expect(find.text(_cell(pt.asMm2, 'mm²')), findsWidgets);
    expect(find.text(_cell(pt.momentKNm, 'kN·m')), findsWidgets);
    expect(find.text(_cell(pt.demandKNm, 'kN·m')), findsWidgets);

    expect(find.text(_cell(shear.concreteKN, 'kN')), findsWidgets,
        reason: 'the shear the concrete carries is not on the page');
    expect(find.text(_cell(shear.ceilingKN, 'kN')), findsWidgets);
    expect(
        find.text(_cell(
            shear.capacityKN(line.design.stirrupSpacingMm), 'kN')),
        findsWidgets);
    expect(find.text(_cell(line.design.shearKN, 'kN')), findsWidgets);

    expect(
      find.text(trf('utilisation {0}', <String>[
        pb.utilisation.isNaN ? tr('not computed') : pb.utilisation.toStringAsFixed(3),
      ])),
      findsOneWidget,
    );

    // The two charts are on the page, and their samples are the engine's own
    // functions - a chart that drifts from the curve above it fails here.
    expect(find.byType(BeamFlexureChart), findsOneWidget);
    expect(find.byType(BeamShearChart), findsOneWidget);
    final List<Offset> flex = flexureSamples(bottom);
    expect(flex.length, greaterThan(2));
    expect(flex.first.dy, closeTo(bottom.momentKNm(bottom.asMinMm2), 1e-9),
        reason: 'the first sample is not the curve at the minimum steel');
    expect(flex.last.dy, closeTo(bottom.maxMomentKNm, 1e-9),
        reason: 'the last sample is not the section full');
    final List<Offset> shr = shearSamples(shear);
    expect(shr.first.dy, closeTo(shear.capacityKN(75), 1e-9));
    expect(shr.last.dy, closeTo(shear.capacityKN(300), 1e-9));

    // And the verdict the page shows is the engine's own: carries is a getter
    // on the point, not a comparison written into the screen.
    expect(
      find.text(pb.carries
          ? tr('the steel carries the moment')
          : tr('the steel does not carry the moment')),
      findsWidgets,
    );
  });
}
