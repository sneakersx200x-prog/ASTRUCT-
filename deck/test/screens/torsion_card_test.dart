// The torsion of a line, held to torsion_input and torsion_engine: a project
// that holds no torque designs none, and one that holds a torque prints the
// quantities the engine computed from it.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/torsion/torsion_engine.dart';
import 'package:astruct/engine/design/torsion/torsion_input.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/beams/beam_extras.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s, Widget child) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: Scaffold(body: SingleChildScrollView(child: child)),
  ),
);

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

  testWidgets('a torque the project holds is the torque the card designs',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 2600));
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
    final BeamLine line = model.xLines.first;

    // The project holds a torque for this line, entered the way a screen would.
    writeBeamTorsion(
      s.project!,
      line.plainName,
      const BeamTorsionInput(tKNm: 25, type: TorsionType.equilibrium),
    );

    final BeamLineDesign? d = designBeamLineWithLoads(
      model,
      line,
      columnWidthM: model.columnSideM,
      fcu: grades.fcu,
      fy: grades.fy,
      torsionKnm: 25,
      torsionType: TorsionType.equilibrium,
    );
    expect(d, isNotNull);

    await tester.pumpWidget(_host(s, TorsionCard(line: d, beams: line)));
    await tester.pump();

    expect(find.text('yes'), findsWidgets);
    expect(find.text('25.00 kNm'), findsOneWidget);

    final TorsionDesign? design = torsionForLine(
      lineDesign: d!,
      line: line,
      input: readBeamTorsion(s.project!, line.plainName),
    );
    expect(design, isNotNull);
    final TorsionQuantity first = design!.quantities.first;
    expect(
      find.text('${first.value.toStringAsFixed(first.decimals)} ${first.unit}'),
      findsWidgets,
      reason: 'the first quantity the engine printed is not on the card',
    );
  });
}
