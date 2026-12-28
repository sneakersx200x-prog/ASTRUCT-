// The beams page, held to the engine: every line of the open project is
// designed by `designBeamLineWithLoads`, and the section, the steel and the
// stirrup spacing printed on the page are the engine's own fields. A page that
// opens and shows a beam it did not design is the defect this test exists to
// catch.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/beam_loads.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/beam/beams_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(AppState s) => AppScope(
  state: s,
  child: MaterialApp(
    theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
    debugShowCheckedModeBanner: false,
    home: const Scaffold(body: BeamsScreen()),
  ),
);

/// The sheet's own building: 15 × 12 m, three bays each way, five floors.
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

String _n(double v) => v.toStringAsFixed(v.abs() >= 100 ? 0 : 1);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('the section and the steel the engine designs are on the page',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(460, 2000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false)..openProject(_project());
    addTearDown(s.dispose);

    await tester.pumpWidget(_host(s));
    await tester.pump();

    final BuildingModel model = s.model!;
    final ProjectInputs inputs = ProjectInputs(
      project: s.project!,
      beamWidthMm: model.beamWidthM * 1000,
      columnLeastDimensionMm: model.columnSideM * 1000,
    );
    final MaterialsReadiness grades = materialsReadiness(inputs);
    expect(grades.fcu, 30);
    expect(grades.fy, 400);

    final BeamLine line = model.xLines.first;
    final BeamLineDesign? d = designBeamLineWithLoads(
      model,
      line,
      columnWidthM: model.columnSideM,
      fcu: grades.fcu,
      fy: grades.fy,
    );
    expect(d, isNotNull, reason: 'the engine must design this line');

    expect(
      find.text(
        '${d!.design.widthMm.toStringAsFixed(0)}×'
        '${d.design.depthMm.toStringAsFixed(0)}',
      ),
      findsWidgets,
      reason: 'the section the engine chose is not the section on the page',
    );
    expect(
      find.text('${_n(d.design.asPosMm2)} mm2'),
      findsWidgets,
      reason: 'the bottom steel the engine sized is not on the page',
    );
    expect(
      find.text('${_n(d.design.asNegMm2)} mm2'),
      findsWidgets,
      reason: 'the top steel the engine sized is not on the page',
    );
    expect(
      find.text('${_n(d.design.stirrupSpacingMm)} mm'),
      findsWidgets,
      reason: 'the stirrup spacing the engine chose is not on the page',
    );
  });
}
