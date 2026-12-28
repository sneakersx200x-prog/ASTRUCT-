// The lambda row's sign is the comparison of the two numbers it prints.
//
// The row printed the sign of `lambda == 0.85`, and lambda is 1.0 for a
// two-storey building whatever its period. So a building with two storeys and a
// period under 2Tc printed "T1 > 2Tc" over a T1 that was smaller - a relation
// false on its own numbers, on the row a reader uses to see why lambda is 1.0.
//
// The fixture is a real small building: two storeys of a residential frame on
// soil (c), importance group ii, 12 m by 10 m, regular in plan and elevation.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';

SeismicInput _twoStoreys() => const SeismicInput(
  agG: 0.15, // Cairo, zone 3 on figure 8-1 p.118: ag = 0.15 g
  soil: SoilClass.c,
  spectralType: SpectralType.type1,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.bearingWallsRcShearWalls,
  planLengthM: 12,
  planWidthM: 10,
  regularInPlan: true,
  regularInElevation: true,
  storeys: <SeismicStorey>[
    SeismicStorey(heightM: 3.0, deadKN: 1800, liveKN: 400),
    SeismicStorey(heightM: 3.0, deadKN: 1500, liveKN: 350),
  ],
);

final RegExp _lambdaLine =
    RegExp(r'T₁ ([٠-٩0-9٫.]+) ث ([≤>]) 2T_C = ([٠-٩0-9٫.]+) ث');

/// The Arabic digits the report prints, back to a number.
double _n(String s) => double.parse(
  s.replaceAllMapped(RegExp('[٠-٩]'), (Match m) => '${'٠١٢٣٤٥٦٧٨٩'.indexOf(m[0]!)}')
      .replaceAll('٫', '.'),
);

void main() {
  test('two storeys under 2Tc print the sign that holds', () {
    final SeismicReport r = SeismicActions.run(_twoStoreys());
    final SeismicStep? row = r.steps
        .where((SeismicStep s) => s.key == 'lambda')
        .firstOrNull;
    if (row == null) {
      // ignore: avoid_print
      print('GATES: ${r.gates.map((SeismicGate g) => '${g.clause} ${g.printed}').join(' | ')}');
      // ignore: avoid_print
      print('STEPS: ${r.steps.map((SeismicStep s) => s.key).join(',')}');
    }
    expect(row, isNotNull, reason: 'the lambda row is in the report');
    final RegExpMatch? m = _lambdaLine.firstMatch(row!.text);
    expect(m, isNotNull, reason: 'the row states the relation: ${row.text}');
    final double t1 = _n(m!.group(1)!);
    final double twoTc = _n(m.group(3)!);
    // The sign the row prints must be true of the numbers beside it, whatever
    // lambda came out as.
    final String sign = m.group(2)!;
    // The case that broke: two storeys give lambda = 1.0 whatever the period,
    // and the row used to take its sign from lambda.
    expect(row.text, contains('λ = 1.00'),
        reason: 'two storeys take lambda 1.0: ${row.text}');
    expect(sign, '≤',
        reason: 'T1 is under 2Tc on this building, and the row says so');
    expect(sign == '≤' ? t1 <= twoTc + 1e-9 : t1 > twoTc + 1e-9, isTrue,
        reason: 'the row prints "$sign" between $t1 and $twoTc');
  });
}
