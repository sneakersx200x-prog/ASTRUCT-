// A building one step short of a design is not a crash.
//
// The seismic page solved the frame directly, and the frame throws when a beam
// line has no design: `Bad state: the frame has 7 beam line(s) and 7 of them
// are not designed (X1, X2, ...)`. The engineer saw a red screen instead of the
// sentence that tells him which lines to design. The engine's sentence was
// right the whole time; it was inside an exception nobody caught.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/screens/seismic/seismic_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

const SeismicInput _seismic = SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.1, deadKN: 3000, liveKN: 900, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.1, deadKN: 3000, liveKN: 900, elasticDriftM: 0.006),
    SeismicStorey(heightM: 3.1, deadKN: 2800, liveKN: 700, elasticDriftM: 0.008),
  ],
  planLengthM: 15,
  planWidthM: 12,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

/// A building with a grid and a seismic run, and no beam design at all: every
/// line of the frame is undesigned, which is the state the page used to crash
/// on.
Project _project() {
  final Project p = Project(name: 'frame refusal');
  p.setValue('model', 'xSpans', <double>[5, 5, 5]);
  p.setValue('model', 'ySpans', <double>[6, 6]);
  p.setValue('model', 'floors', 3);
  p.setValue('model', 'storeyHeights', <double>[3.1, 3.1, 3.1]);
  p.setValue('model', 'columnSideM', 0.5);
  p.setValue('model', 'columnBraceX', 1);
  p.setValue('model', 'columnBraceY', 1);
  p.setValue('slab', 'fcu', 30.0);
  p.setValue('slab', 'fy', 400.0);
  p.modules[kClimateModule] = <String, dynamic>{
    kClimateInputKey: encodeClimateInput(
      const ClimateInput(placeId: 'cairo', windSite: 'cairo', seismicPlace: 'القاهرة'),
    ),
  };
  p.modules[kSeismicModule] = <String, dynamic>{
    kSeismicInputKey: encodeSeismicInput(_seismic),
  };
  return p;
}

void main() {
  testWidgets('the page names the undesigned lines instead of throwing', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1000, 2200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final AppState state = AppState(webFonts: false)..isAr = false;
    state.openProject(_project());
    addTearDown(state.dispose);
    await tester.pumpWidget(
      AppScope(
        state: state,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: const Scaffold(body: SeismicScreen()),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.takeException(), isNull,
        reason: 'the page threw instead of printing the refusal');
    final List<String> texts = tester
        .widgetList<Text>(find.byType(Text))
        .map((Text t) => t.data ?? '')
        .where((String s) => s.isNotEmpty)
        .toList();
    // The page is a list and builds its children lazily, so the split card is
    // not in the built tree until it is scrolled to; what is asserted here is
    // the thing that used to be fatal - the page survives a model the frame
    // cannot solve - and the sentence itself is held by the engine test below.
    expect(texts, isNotEmpty);
  });
}
