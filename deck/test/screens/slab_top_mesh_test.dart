// The top-mesh card on the slab screen, held to the rule every wiring test
// here carries: move the input, watch the output move.
//
// بند ٩ asks for a top mesh above 160 mm, and the screen asks for the bar line
// the engineer called, not for an area. Typing a wider spacing has to turn the
// verdict red and a tighter one has to turn it green, and an empty field has to
// say there is nothing to check - not that the slab passes.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/slab/slab_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/theme/app_theme.dart';

Widget _host(Widget child) {
  final AppState state = AppState(webFonts: false, isAr: false);
  return AppScope(
    state: state,
    child: MaterialApp(
      theme: AppTheme.build(Brightness.light, isAr: false, webFonts: false),
      home: Scaffold(body: child),
    ),
  );
}

Project _project({double thickness = 180}) {
  final Project p = Project(name: 'slab');
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  p.setValue('slab', 'cover', 25);
  p.setValue('slab', 'barDia', 12);
  p.setValue('slab', 'thickness', thickness);
  return p;
}

BuildingModel _model({double thickness = 180}) => BuildingModel(
  xSpans: const <double>[5, 5],
  ySpans: const <double>[6, 6],
  floors: 5,
  columnSideM: 0.50,
  beamWidthM: 0.25,
  slabThicknessM: thickness / 1000,
  loads: LoadModel.of(
    const LoadsInputs(
      gConc: 25,
      tSlab: 180,
      finishes: 1.5,
      plaster: 0.5,
      partitions: 1.0,
      extra: 0.5,
      roofFinishes: 2.0,
      live: 2.0,
      roofLive: 1.5,
    ),
    slabThicknessM: thickness / 1000,
    wallKnm2: 5.34,
    wallHeightM: 2.85,
  ),
);

Future<void> _enter(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(ValueKey<String>(key)), text);
  await tester.pump();
}

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('an entered bar line is measured against the clause, and moves',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 5200));
    await tester.pumpWidget(_host(SlabScreen(
      project: _project(),
      model: _model(),
      save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 27)),
    )));
    await tester.pump();

    // Nothing called yet: there is nothing to check, and the screen says so
    // rather than showing a pass or a zero.
    expect(find.textContaining('the top mesh is not entered'), findsOneWidget);
    expect(find.textContaining('meets clause 9'), findsNothing);

    // 8 mm at 250 mm gives 201 mm²/m, under the 251.3 the clause asks: short.
    await _enter(tester, 'topMeshDia', '8');
    await _enter(tester, 'topMeshSpacing', '250');
    expect(find.textContaining('is below the required'), findsOneWidget);
    expect(find.textContaining('short 50'), findsOneWidget);

    // The same bar closer together clears it. The input moved and the verdict
    // moved with it.
    await _enter(tester, 'topMeshSpacing', '150');
    expect(find.textContaining('meets clause 9'), findsOneWidget);
    expect(find.textContaining('is below the required'), findsNothing);
  });

  testWidgets('a floor 160 mm or thinner asks for no mesh at all',
      (WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 5200));
    await tester.pumpWidget(_host(SlabScreen(
      project: _project(thickness: 160),
      model: _model(thickness: 160),
      save: (Project q) async => SaveResult.saved(DateTime(2026, 12, 27)),
    )));
    await tester.pump();
    expect(
      find.textContaining('every panel is 160 mm or thinner'),
      findsOneWidget,
    );
  });
}
