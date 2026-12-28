// The section read back from its steel, held to beam_interaction: the moment
// the curve says the provided bars carry is the number on the card, and the
// shear capacity at the design spacing is the curve's own.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_interaction.dart';
import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/beams/beam_extras.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState s = AppState(webFonts: false);
  return AppScope(
    state: s,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
      debugShowCheckedModeBanner: false,
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

Project _project() => Project(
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
  },
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the moment the provided steel carries is the curve\'s own',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);
    final BuildingModel model = s.model!;
    final ProjectInputs inputs = ProjectInputs(
      project: s.project!,
      beamWidthMm: model.beamWidthM * 1000,
      columnLeastDimensionMm: model.columnSideM * 1000,
    );
    final MaterialsReadiness grades = materialsReadiness(inputs);
    final BeamLineDesign? d = designBeamLineWithLoads(
      model,
      model.xLines.first,
      columnWidthM: model.columnSideM,
      fcu: grades.fcu,
      fy: grades.fy,
    );
    expect(d, isNotNull);

    await tester.pumpWidget(_host(BeamInteractionCard(line: d)));
    await tester.pump();

    final BeamPoint point =
        BeamFlexureCurve.of(d!.design, d.inputs).pointFor(d.design);
    expect(
      find.text('${point.momentKNm.toStringAsFixed(1)} kNm'),
      findsWidgets,
      reason: 'the moment the curve reads back is not on the card',
    );
    expect(
      find.text('${point.demandKNm.toStringAsFixed(1)} kNm'),
      findsWidgets,
      reason: 'the demand the curve carries is not on the card',
    );

    final BeamShearCurve shear = BeamShearCurve.of(d.design, d.inputs);
    expect(
      find.text(
        '${shear.capacityKN(d.design.stirrupSpacingMm).toStringAsFixed(1)} kN',
      ),
      findsOneWidget,
      reason: 'the shear capacity at the design spacing is not on the card',
    );
    expect(
      find.text('${shear.ceilingKN.toStringAsFixed(1)} kN'),
      findsOneWidget,
      reason: 'the ceiling of Eq 4-27 is not on the card',
    );
  });
}
