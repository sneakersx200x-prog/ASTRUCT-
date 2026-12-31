// The two frame counts on the seismic page, each beside the grid it is read
// against.
//
// One field said "frames resisting in this direction" and wrote one number for
// both directions: a building braced in X and not in Y stated 3 and the page
// had nothing to say about the direction it was short in. The page now asks
// twice, and each field carries the number of lines the building draws in that
// direction - "3" is not a count a reader can judge until he knows whether the
// grid has three lines or four.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/screens/seismic/seismic_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

/// One stated building, so the page draws its fields instead of its "no
/// seismic input" card.
const SeismicInput _stated = SeismicInput(
  place: 'Cairo',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
    SeismicStorey(heightM: 3.2, deadKN: 3900, liveKN: 900, elasticDriftM: 0.009),
  ],
  planLengthM: 15,
  planWidthM: 12,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

void main() {
  setUpAll(() => useLanguageForSession('en'));

  testWidgets('two counts, each beside its grid', (WidgetTester tester) async {
    // The page is a lazy list: a row that was never built is a row the test
    // cannot read, so the surface is tall enough for the whole page.
    await tester.binding.setSurfaceSize(const Size(420, 30000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final AppState s = AppState(webFonts: false);
    addTearDown(s.dispose);
    final Project p = referenceProject();
    // The page's first gate: with no place there is no site, and the page
    // prints the gate card instead of a single field. A test that pumped that
    // card and found no fields would be reading the wrong page.
    p.modules[kClimateModule] = <String, dynamic>{
      kClimateInputKey: encodeClimateInput(
        const ClimateInput(placeId: 'cairo', windSite: 'cairo'),
      ),
    };
    s.openProject(p);

    await tester.pumpWidget(
      AppScope(
        state: s,
        child: MaterialApp(
          theme: AppTheme.build(Brightness.dark, isAr: false, webFonts: false),
          debugShowCheckedModeBanner: false,
          home: const Scaffold(body: SeismicScreen(initial: _stated)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The reference building draws three lines in X and four in Y, measured
    // from its beams (X1 X2 X3, Y1 Y2 Y3 Y4).
    final Finder xField = find.widgetWithText(TextField, 'Frames resisting in X, of 3 lines');
    final Finder yField = find.widgetWithText(TextField, 'Frames resisting in Y, of 4 lines');
    expect(xField, findsOneWidget,
        reason: 'the X count has to name the grid it is read against');
    expect(yField, findsOneWidget,
        reason: 'and so does the Y count, with its own number');

    await tester.enterText(xField, '3');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(yField, '2');
    await tester.pump(const Duration(milliseconds: 200));

    expect(p.value<num>(kSeismicModule, kFramesInDirectionXKey), 3,
        reason: 'the X count is written where the X row reads it');
    expect(p.value<num>(kSeismicModule, kFramesInDirectionYKey), 2,
        reason: 'and the Y count where the Y row reads it - two numbers, not '
            'one read twice');
  });
}
