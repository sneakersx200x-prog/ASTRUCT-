// The split of a line's factored load into its dead case and its live case.
//
// This is the step before the design reads its cases from the combination
// engine, and the whole point of it is that it changes no number: the two cases
// put back together with 1.40 and 1.60 are the load the line carried before.
// The test below is that identity, and the arithmetic behind it:
//
//   D = 6 kN/m2, L = 2 kN/m2  ->  wu = 1.40 * 6 + 1.60 * 2 = 11.6
//   lambda = 1.60 * 2 / 11.6 = 0.27586206896551724
//   dead   = (1 - lambda) * 11.6 / 1.40 = 6.0
//   live   = lambda * 11.6 / 1.60       = 2.0

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/beam_model.dart';
import 'package:astruct/engine/design/frame/beam_solver.dart';
import 'package:astruct/engine/design/loads/cases_for_line.dart';
import 'package:astruct/engine/design/loads/combination_engine.dart';
import 'package:astruct/engine/input/loads/load_model.dart';

const LoadModel _loads = LoadModel(
  slabThicknessM: 0.14,
  concreteKnm3: 25,
  sdlKnm2: 3,
  liveKnm2: 2,
  wallKnm2: 0,
  wallHeightM: 0,
);

void main() {
  test('the live share of the factored load is 1.60 L / wu', () {
    // dead = concrete 0.14 * 25 = 3.5 plus sdl 3 = 6.5; live 2.
    // wu = 1.4 * 6.5 + 1.6 * 2 = 9.1 + 3.2 = 12.3
    // lambda = 3.2 / 12.3 = 0.2601626016260163
    expect(_loads.totalDeadKnm2, closeTo(6.5, 1e-12));
    expect(_loads.factoredKnm2, closeTo(12.3, 1e-12));
    expect(liveFractionOf(_loads), closeTo(3.2 / 12.3, 1e-12));
  });

  test('the two cases put back together are the load the line carried', () {
    // A 6 m span under the factored 12.3 kN/m.
    const double wu = 12.3;
    final List<BeamLoad> factored = <BeamLoad>[
      const BeamLoad.uniform(0, 6, wu),
    ];
    final ({List<BeamLoad> dead, List<BeamLoad> live}) split = splitLineLoads(
      factored,
      _loads,
    );
    // The dead case is the dead load itself: 6.5 kN/m, unfactored.
    expect(split.dead.single.w1, closeTo(6.5, 1e-12));
    // And the live case is the live load: 2 kN/m, unfactored.
    expect(split.live.single.w1, closeTo(2.0, 1e-12));
    // The identity the design depends on.
    expect(
      _loads.deadFactor * split.dead.single.w1 +
          _loads.liveFactor * split.live.single.w1,
      closeTo(wu, 1e-12),
    );
  });

  test('a point load and a couple scale with the same share', () {
    final List<BeamLoad> factored = <BeamLoad>[
      const BeamLoad.point(3, 11.6),
      const BeamLoad.couple(1.5, 5.8),
    ];
    final ({List<BeamLoad> dead, List<BeamLoad> live}) split = splitLineLoads(
      factored,
      _loads,
    );
    // The share is the model's, not the load's: lambda = 3.2 / 12.3, so the
    // dead share is (1 - lambda) / 1.40 = 0.528455 and the live share is
    // lambda / 1.60 = 0.162602. A point of 11.6 comes out at 6.130081 and
    // 1.886179, and a couple of 5.8 at 3.065041 and 0.943089.
    expect(split.dead[0].p, closeTo(6.130081300813009, 1e-9));
    expect(split.live[0].p, closeTo(1.886178861788618, 1e-9));
    expect(split.dead[1].m, closeTo(3.0650406504065045, 1e-9));
    expect(split.live[1].m, closeTo(0.9430894308943091, 1e-9));
    // And the identity still holds for the point: 1.40 * 6.130081 +
    // 1.60 * 1.886179 = 11.6.
    expect(
      1.4 * split.dead[0].p + 1.6 * split.live[0].p,
      closeTo(11.6, 1e-9),
    );
    expect(split.dead[0].x1, 3);
    expect(split.dead[1].x1, 1.5);
  });

  test('the combination engine puts the two cases back to 3-1 exactly', () {
    // The identity, through the engine rather than by hand: the same span,
    // solved for the dead case and for the live case, combined by (3-1), is the
    // moment the factored load gives. 12.3 * 36 / 8 = 55.35 kN.m at mid span.
    const double wu = 12.3;
    final BeamModel geometry = BeamModel(
      spans: const <double>[6],
      supports: const <SupportKind?>[SupportKind.pin, SupportKind.roller],
    );
    final ({List<BeamLoad> dead, List<BeamLoad> live}) split = splitLineLoads(
      <BeamLoad>[const BeamLoad.uniform(0, 6, wu)],
      _loads,
    );
    final List<double> xs = <double>[3];
    final LoadCase deadCase = caseOfSolution(
      name: 'D',
      type: LoadCaseType.dead,
      xs: xs,
      momentAt: (double x) => _midMoment(geometry, split.dead, x),
      shearAt: (double x) => _shear(geometry, split.dead, x),
    );
    final LoadCase liveCase = caseOfSolution(
      name: 'L',
      type: LoadCaseType.live,
      xs: xs,
      momentAt: (double x) => _midMoment(geometry, split.live, x),
      shearAt: (double x) => _shear(geometry, split.live, x),
    );
    expect(deadCase.effects['M@3.00'], closeTo(6.5 * 36 / 8, 1e-9));
    expect(liveCase.effects['M@3.00'], closeTo(2.0 * 36 / 8, 1e-9));

    final CombinationReport r = runCombinations(
      cases: <LoadCase>[deadCase, liveCase],
      use: null,
      includeServiceability: false,
    );
    final CombinationResult c31 = r.results.firstWhere(
      (c) => c.combination.id == '3-1',
    );
    expect(c31.values['M@3.00'], closeTo(wu * 36 / 8, 1e-9));
    // Without the two totals the engine will not apply (3-2): its gate is
    // "L is at most 75 per cent of D", and a gate with no numbers behind it
    // does not pass. So (3-1) is the largest here, and that is the honest
    // answer for a caller that gave no totals.
    expect(r.envelopeMax['M@3.00']!.combinationId, '3-1');
    expect(r.envelopeMax['M@3.00']!.value, closeTo(wu * 36 / 8, 1e-9));

    // With the totals it applies: 2 is under 0.75 * 6.5 = 4.875, so (3-2) is
    // 1.50 * (6.5 + 2.0) = 12.75 kN/m and its mid-span moment is 12.75 * 36 / 8
    // = 57.375 kN.m, above (3-1)'s 55.35.
    final CombinationReport withTotals = runCombinations(
      cases: <LoadCase>[deadCase, liveCase],
      use: null,
      deadTotalKN: 6.5,
      liveTotalKN: 2.0,
      includeServiceability: false,
    );
    final CombinationValue max = withTotals.envelopeMax['M@3.00']!;
    expect(max.combinationId, '3-2');
    expect(max.value, closeTo(57.375, 1e-9));
  });
}

/// The moment and the shear at [x] under [loads], from the beam solver.
///
/// These two helpers used to read them out of `buildEnvelope` in
/// `frame/load_cases.dart`, at station 30 - a station, not the `x` the caller
/// passed, and an envelope built over cases this test does not run. The solver
/// answers the question that was asked, at the place that was asked for.
double _midMoment(BeamModel m, List<BeamLoad> loads, double x) =>
    solveBeam(m.withLoads(loads), extraNodes: <double>[x]).momentAt(x);

double _shear(BeamModel m, List<BeamLoad> loads, double x) =>
    solveBeam(m.withLoads(loads), extraNodes: <double>[x]).shearAt(x);
