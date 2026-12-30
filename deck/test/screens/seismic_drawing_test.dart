// The seismic page draws the building its numbers are for: the storeys and the
// force on each.
//
// The page printed them as rows, so the one thing the chapter is about - a force
// that grows with height and sums into a base shear - was read as arithmetic in
// a table. A drawing that is there but too small to read, or that carries no
// number, is the defect this measures, on the width the user has.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/painters/seismic_elevation_painter.dart';
import 'package:astruct/screens/seismic/seismic_screen.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/theme/app_theme.dart';

const SeismicInput _stated = SeismicInput(
  place: 'القاهرة',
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
  planLengthM: 24,
  planWidthM: 14,
  regularInPlan: true,
  regularInElevation: true,
  periodSource: PeriodSource.codeFormula,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

void main() {
  testWidgets('the seismic page draws its storeys, with their forces', (
    WidgetTester t,
  ) async {
    t.view.physicalSize = const Size(1080, 12000);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);

    final AppState state = AppState(isAr: true, webFonts: false);
    addTearDown(state.dispose);

    await t.pumpWidget(AppScope(
      state: state,
      child: MaterialApp(
        theme: AppTheme.build(Brightness.light, isAr: true, webFonts: false),
        debugShowCheckedModeBanner: false,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: const Scaffold(body: SeismicScreen(initial: _stated)),
        ),
      ),
    ));
    await t.pump(const Duration(milliseconds: 300));
    await t.pump(const Duration(milliseconds: 300));

    final Finder paint = find.byWidgetPredicate(
      (Widget w) => w is CustomPaint && w.painter is SeismicElevationPainter,
    );
    expect(paint, findsOneWidget, reason: 'the page draws its storeys');

    final Size drawn = t.getSize(paint);
    expect(drawn.width, greaterThan(280),
        reason: 'a 360 px page leaves the drawing its width');
    expect(drawn.height, greaterThan(180));

    final SeismicElevationPainter p =
        (t.widget<CustomPaint>(paint)).painter! as SeismicElevationPainter;
    expect(p.levels.length, 3, reason: 'one level per storey, not a summary');
    expect(p.baseShearKN, greaterThan(0));
    expect(p.levels.first.forceKN, greaterThan(0));
    expect(p.callLabel, contains('kN'),
        reason: 'the call line carries the numbers it was drawn for');
    // The unit sits beside its number, in an isolate: «1091 · kN الوزن» is the
    // same line with the unit on the wrong side, and it is what the page
    // printed before the run was isolated.
    expect(
      RegExp(r'\u2066[0-9.]+ kN\u2069').hasMatch(p.callLabel),
      isTrue,
      reason: 'a Latin number and its unit travel together inside Arabic',
    );
  });
}
