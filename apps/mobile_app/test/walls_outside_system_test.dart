// 6-8-3-6: a wall outside the seismic system still has requirements.
//
// The engine used to say only that the seismic minimums of 6-8-3 were not
// required of such a wall, which read as the code having nothing to say about
// it. The clause says the opposite: minimum ductility, a design for the moments
// and shears the lateral displacement causes (or detailing that allows plastic
// hinges), and transverse ties so those hinges can form.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/walls_engine.dart';

WallSeismicMinimums _m() => const WallSeismicMinimums(
  acMm2: 300000,
  verticalSeismicMm2: 750,
  vertical65Mm2: 600,
  verticalRequiredMm2: 750,
  verticalFromSeismic: true,
  verticalProvidedMm2: 800,
  verticalOk: true,
  verticalBarMm: 12,
  verticalSpacingMm: 150,
  verticalBarOk: true,
  verticalSpacingOk: true,
  horizontal65Pct: 0.2,
  horizontal65Mm2: 600,
  horizontalSeismicMm2: 750,
  horizontalRequiredMm2: 750,
  horizontalFromSeismic: true,
  horizontalBarMm: 12,
  horizontalSpacingMm: 150,
  horizontalBarOk: true,
  horizontalSpacingOk: true,
  tieApplies: false,
  tieTriggerMm2: 3000,
  tieMinMm: 8,
  tieFromBar: false,
  tiePointsPerM2: 4,
);

void main() {
  test('a wall stated as outside the system carries 6-8-3-6', () {
    final steps = seismicMinimumSteps(_m(), rhoPct: 0.27, seismicWall: false);
    final step = steps.firstWhere((s) => s.key == 'seismic_outside_system');
    expect(step.value!, contains('6-8-3-6'));
    expect(step.value!, contains('6-2-2-8-6-2'));
    expect(step.value!, contains('مفصلات لدنة'));
  });

  test('a wall inside the system does not carry it', () {
    final steps = seismicMinimumSteps(_m(), rhoPct: 0.27, seismicWall: true);
    expect(steps.any((s) => s.key == 'seismic_outside_system'), isFalse);
  });

  test('a wall nobody has classified does not carry it either', () {
    // Null is nobody having said, and it is not false: the step is for a wall
    // somebody has stated is outside the system, not for one nobody has decided.
    final steps = seismicMinimumSteps(_m(), rhoPct: 0.27, seismicWall: null);
    expect(steps.any((s) => s.key == 'seismic_outside_system'), isFalse);
  });
}
