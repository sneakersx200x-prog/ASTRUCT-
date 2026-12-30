// The numbers behind a seismic gate row, and the direction of the operator.
//
// A gate row printed its clause and its page and nothing else when the run went
// past it: a green tick on a comparison the reader could not see. The numbers
// were always in the engine - they were only written into the sentence the row
// prints when the gate fires.
//
// The second thing here is the operator. A `≤` inside an Arabic sentence is
// mirrored by the bidi algorithm unless it is isolated, and the row then prints
// «T ≥ 4» over a code that tests the other side. The isolate is the fix and it
// is what these tests hold.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';

const SeismicInput _input = SeismicInput(
  agG: 0.15,
  spectralType: SpectralType.type1,
  soil: SoilClass.c,
  importance: ImportanceGroup.ii,
  use: BuildingUse.residential,
  system: StructuralSystem.momentFrames,
  ductility: DuctilityLevel.limited,
  storeys: [
    SeismicStorey(heightM: 3, deadKN: 3000, liveKN: 900, elasticDriftM: 0.004),
    SeismicStorey(heightM: 3, deadKN: 3000, liveKN: 900, elasticDriftM: 0.008),
    SeismicStorey(heightM: 3, deadKN: 2000, liveKN: 600, elasticDriftM: 0.010),
  ],
  planLengthM: 20,
  planWidthM: 12,
  regularInPlan: true,
  regularInElevation: true,
  frictionCoefficient: 0.5,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

const String _lri = '\u2066';
const String _pdi = '\u2069';

void main() {
  test('a comparison is one protected run, both ends', () {
    final String run = comparisonRun('T₁ = 0.390 s', '≤', '4.0 s');
    expect(run.startsWith(_lri), isTrue);
    expect(run.endsWith(_pdi), isTrue);
    // Nothing inside it is separately isolated: one run, one order.
    expect(run.substring(1, run.length - 1).contains(_lri), isFalse);
  });

  test('the period row carries its numbers on a run that passed', () {
    final SeismicReport report = SeismicActions.run(_input);
    expect(report.status, SeismicStatus.computed);
    final String? row = report.compared['periodLimit'];
    expect(row, isNotNull, reason: 'the row the run went past printed nothing');
    // T1 = 0.3897 s against 4.0 s, the print's own limit (8-4-2-5 p.126).
    expect(row!, contains('0.390'));
    expect(row, contains('4.0'));
    // The operator the code tests is T1 <= 4, and the row says so. A reversed
    // sign here is the defect: the code refuses above 4 s.
    expect(row, contains('≤'));
    expect(row.contains('≥'), isFalse);
  });

  test('the simplified-method row carries the pair it compares', () {
    final SeismicReport report = SeismicActions.run(_input);
    final String? row = report.compared['simplifiedMethod'];
    expect(row, isNotNull);
    expect(row!, contains('≤'));
    expect(row.contains('2.0'), isTrue);
  });

  test('a run refused by the analysis period still records its pair', () {
    // 3.0 s from an analysis against 1.2 x the (B-1) value of 0.3897 s = 0.4676.
    const SeismicInput slow = SeismicInput(
      agG: 0.15,
      spectralType: SpectralType.type1,
      soil: SoilClass.c,
      importance: ImportanceGroup.ii,
      use: BuildingUse.residential,
      system: StructuralSystem.momentFrames,
      ductility: DuctilityLevel.limited,
      periodSource: PeriodSource.analysis,
      analysisPeriodS: 3.0,
      participatingMassRatio: 0.95,
      storeys: [
        SeismicStorey(heightM: 3, deadKN: 3000, liveKN: 900, elasticDriftM: 0.004),
        SeismicStorey(heightM: 3, deadKN: 3000, liveKN: 900, elasticDriftM: 0.008),
        SeismicStorey(heightM: 3, deadKN: 2000, liveKN: 600, elasticDriftM: 0.010),
      ],
      planLengthM: 20,
      planWidthM: 12,
      regularInPlan: true,
      regularInElevation: true,
      frictionCoefficient: 0.5,
      requiredOverturningFactor: 1.5,
      requiredSlidingFactor: 1.5,
    );
    final SeismicReport report = SeismicActions.run(slow);
    expect(report.status, SeismicStatus.refused);
    final String? row = report.compared['analysisPeriodCap'];
    expect(row, isNotNull);
    expect(row!, contains('3.000'));
    expect(row, contains('0.468'));
    expect(row, contains('≤'));
  });
}
