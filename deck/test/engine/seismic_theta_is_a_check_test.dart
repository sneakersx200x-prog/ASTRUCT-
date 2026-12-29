// θ is a check on the forces, not a precondition for them.
//
// θ = P_tot d_r / (V_tot h) has the storey shear in its denominator, so a
// building with no displacement analysis has no θ - and a run that refused the
// base shear for that read the dependency backwards: the shear is what θ is
// measured against. These tests hold the four states the code names, and the
// row that says which one the page is in.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/results/seismic_rows.dart';

const int kStoreys = 5;
const double kHeight = 3.0;
const double kDead = 1801.7;
const double kLive = 540.0;

SeismicInput _input({List<double?>? drifts}) => SeismicInput(
  place: 'القاهرة',
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: <SeismicStorey>[
    for (int i = 0; i < kStoreys; i++)
      SeismicStorey(
        heightM: kHeight,
        deadKN: kDead,
        liveKN: kLive,
        elasticDriftM: drifts?[i],
      ),
  ],
  planLengthM: 15,
  planWidthM: 12,
  regularInPlan: true,
  regularInElevation: true,
  periodSource: PeriodSource.codeFormula,
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

/// The uniform drift that puts the worst θ at [theta].
///
/// θ is linear in the drift, so one trial run at 0.001 gives the factor: the
/// engine reports its own θ, and the drift is scaled from that. Reading the
/// scaling off the engine keeps this test from re-deriving the formula it is
/// checking.
List<double> _driftFor(double theta) {
  final SeismicValues trial =
      SeismicActions.run(_input(drifts: List<double>.filled(kStoreys, 0.001)))
          .values!;
  final double scale = theta / trial.thetaMax!;
  return List<double>.filled(kStoreys, 0.001 * scale);
}

void main() {
  test('no d_r: the base shear is computed, θ is null, and the verdict is '
      'review - not refused', () {
    final SeismicReport r = SeismicActions.run(_input());
    expect(r.refused, isFalse,
        reason: 'a building with no drift analysis was refused a base shear');
    expect(r.status, SeismicStatus.incomplete);
    final SeismicValues v = r.values!;
    // The shear is S_d λ W, the same number the closed form gives.
    expect(v.baseShearKN, closeTo(v.sdG * v.lambda * v.weightKN, 1e-6));
    expect(v.designBaseShearKN, closeTo(v.baseShearKN, 1e-9),
        reason: 'the forces were amplified without a θ to amplify them by');
    expect(v.thetaMax, isNull, reason: 'θ printed a number nobody measured');
    expect(v.thetaBand, isNull);
    expect(v.amplification, isNull);
    // And the run says it, in words, rather than leaving the reader to notice
    // the absence of a line.
    expect(
      r.notes.any((SeismicNote n) =>
          (n.en ?? '').contains('not verified') ||
              (n.en ?? '').contains('not computed')),
      isTrue,
      reason: 'the run did not say that the P-Δ effect is unverified',
    );
  });

  test('θ = 0.05: the forces are not amplified and nothing is refused', () {
    final SeismicReport r = SeismicActions.run(_input(drifts: _driftFor(0.05)));
    expect(r.refused, isFalse);
    expect(r.status, SeismicStatus.computed);
    final SeismicValues v = r.values!;
    expect(v.thetaMax, closeTo(0.05, 1e-6));
    expect(v.thetaBand, ThetaBand.neglected);
    expect(v.amplification, isNull);
    expect(v.designBaseShearKN, closeTo(v.baseShearKN, 1e-9));
  });

  test('θ = 0.15: every seismic force is multiplied by 1/(1-θ)', () {
    final SeismicReport r = SeismicActions.run(_input(drifts: _driftFor(0.15)));
    expect(r.refused, isFalse);
    final SeismicValues v = r.values!;
    expect(v.thetaMax, closeTo(0.15, 1e-6));
    expect(v.thetaBand, ThetaBand.amplify);
    expect(v.amplification, closeTo(1.0 / (1.0 - v.thetaMax!), 1e-9));
    expect(v.designBaseShearKN,
        closeTo(v.baseShearKN * v.amplification!, 1e-6));
  });

  test('θ = 0.25: the structure is refused', () {
    final SeismicReport r = SeismicActions.run(_input(drifts: _driftFor(0.25)));
    expect(r.refused, isTrue);
    expect(r.values, isNull);
    expect(
      r.gates.any((SeismicGate g) => g.key == 'thetaPDelta'),
      isTrue,
      reason: 'the refusal does not name the gate it stopped on',
    );
  });

  test('the θ row says "not computed" in both languages', () {
    final SeismicValues v = SeismicActions.run(_input()).values!;
    final SeismicRow row = seismicRows(SeismicActions.run(_input()))
        .firstWhere((SeismicRow r) => r.label.contains('θ'));
    expect(row.kind, SeismicRowKind.notComputed);
    expect(row.value, contains('not computed'));
    expect(row.noteIn('en') ?? '', contains('not verified'));
    expect(row.noteIn('ar') ?? '', contains('غير متحققة'));
    // The forces are still there: the row is a gap in the check, not in the
    // numbers.
    expect(v.designBaseShearKN, greaterThan(0));
  });

  test('a storey with no height stops the run before any number, by name', () {
    final SeismicInput flat = SeismicInput(
      place: 'القاهرة',
      spectralType: SpectralType.type1,
      soil: SoilClass.c,
      importance: ImportanceGroup.ii,
      use: BuildingUse.residential,
      system: StructuralSystem.momentFrames,
      ductility: DuctilityLevel.limited,
      storeys: const <SeismicStorey>[
        SeismicStorey(heightM: 3.0, deadKN: kDead, liveKN: kLive),
        SeismicStorey(heightM: 0, deadKN: kDead, liveKN: kLive),
      ],
      planLengthM: 15,
      planWidthM: 12,
      regularInPlan: true,
      regularInElevation: true,
      periodSource: PeriodSource.codeFormula,
      frictionCoefficient: 0.55,
      requiredOverturningFactor: 1.5,
      requiredSlidingFactor: 1.5,
    );
    final SeismicReport r = SeismicActions.run(flat);
    expect(r.refused, isTrue);
    expect(r.values, isNull,
        reason: 'a zero-height storey produced a base shear');
    final SeismicGate g =
        r.gates.firstWhere((SeismicGate g) => g.key == 'storeyHeight');
    expect(g.message, contains('2'),
        reason: 'the refusal does not name the storey: ${g.message}');
    expect(g.messageEn ?? '', contains('Storey 2'));
    expect(g.clause, '8-b-2');
  });
}
