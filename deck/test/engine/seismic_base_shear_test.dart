// The number the frame asked for, out of the project and not out of a screen.
//
// Three states, and the test holds all three: a project that never had a
// seismic input, a project whose run was refused, and a project with a stated
// run. The first two must give null and not a number, because 0.12 W is what a
// default looks like when it is printed as a design.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/seismic_base_shear.dart';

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
  frictionCoefficient: 0.55,
  requiredOverturningFactor: 1.5,
  requiredSlidingFactor: 1.5,
);

void main() {
  test('a project that never had a seismic input gives no number', () {
    final Project p = Project(name: 'Never stated');
    expect(seismicReportOf(p), isNull);
    expect(designBaseShearKNOf(p), isNull);
  });

  test('a stated project gives the run\'s own design base shear', () {
    final Project p = Project(name: 'Stated')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(_stated),
      };
    final SeismicReport? report = seismicReportOf(p);
    expect(report, isNotNull);
    final double? vb = designBaseShearKNOf(p);
    expect(vb, isNotNull);
    // The same number the engine gives for the same input: the project path
    // does not recompute, it decodes and runs.
    expect(vb, SeismicActions.run(_stated).values!.designBaseShearKN);
    expect(vb!, greaterThan(0));
  });

  test('a run the chapter refuses gives no number, and says why', () {
    // No soil class: the spectrum cannot be read, so the run stops.
    const SeismicInput partial = SeismicInput(
      place: 'القاهرة',
      spectralType: SpectralType.type1,
      importance: ImportanceGroup.ii,
      use: BuildingUse.residential,
      system: StructuralSystem.momentFrames,
      ductility: DuctilityLevel.limited,
      storeys: <SeismicStorey>[
        SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.004),
      ],
      planLengthM: 24,
      planWidthM: 14,
      regularInPlan: true,
      regularInElevation: true,
    );
    final Project p = Project(name: 'Partial')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(partial),
      };
    final SeismicReport? report = seismicReportOf(p);
    expect(report, isNotNull);
    expect(report!.values, isNull, reason: 'a refused run has no values');
    expect(designBaseShearKNOf(p), isNull);
    expect(report.gates, isNotEmpty,
        reason: 'the refusal is a gate, not a silence');
    expect(report.status, isNot(SeismicStatus.computed));
  });

  test('the share needs the count, and a missing count is null and not one', () {
    final Project p = Project(name: 'Stated, no count')
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(_stated),
      };
    final double vb = designBaseShearKNOf(p)!;
    expect(framesInDirectionOf(p, alongX: true), isNull);
    expect(frameLateralLoadKN(p, alongX: true), isNull,
        reason: 'one frame carrying the building is an assumption, not a default');
    expect(lateralShareStep(p, alongX: true), isNull);

    setFramesInDirection(p, 3, alongX: true);
    expect(framesInDirectionOf(p, alongX: true), 3);
    // The other direction is still unstated: one count for both directions is
    // the number read twice that the split exists to end.
    expect(framesInDirectionOf(p, alongX: false), isNull,
        reason: 'the X count is not the Y count');
    expect(frameLateralLoadKN(p, alongX: true), closeTo(vb / 3, 1e-9));
    final String step = lateralShareStep(p, alongX: true)!;
    expect(step, contains(vb.toStringAsFixed(2)));
    expect(step, contains('3 frame'));
    // The assumption is written, not implied by a quotient.
    expect(step, contains('equal shares'));

    // A count of zero is not a count: it is a division by nothing.
    setFramesInDirection(p, 0, alongX: true);
    expect(framesInDirectionOf(p, alongX: true), isNull);
    expect(frameLateralLoadKN(p, alongX: true), isNull);
  });

  test('a project with no seismic input has no share either', () {
    final Project p = Project(name: 'Nothing stated');
    setFramesInDirection(p, 2, alongX: true);
    expect(designBaseShearKNOf(p), isNull);
    expect(frameLateralLoadKN(p, alongX: true), isNull);
    expect(lateralShareStep(p, alongX: true), isNull);
  });
}
