// The axial force a beam carries, from the joint equilibrium the frame already
// solved: 6-11-3-3, p.6-108, designs the tie on T_ult, and the print gives no
// fraction of the axial load to replace it with.
//
// The check is not "the code returns what the code computed": the beam axials
// have to close on the force the case applies at that storey, which is a number
// from the case and not from the shears.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';

const SeismicInput _seismic = SeismicInput(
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
    SeismicStorey(heightM: 3.2, deadKN: 4200, liveKN: 1400, elasticDriftM: 0.007),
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
  final Project p = Project(name: 'tie axial')
    ..modules['model'] = <String, dynamic>{
      'xSpans': <double>[5, 5, 5],
      'ySpans': <double>[6, 6],
      'floors': 5,
      'storeyHeights': <double>[3.2, 3.2, 3.2, 3.2, 3.2],
      'columnSideM': 0.5,
      'beamWidthM': 0.25,
      'slabThicknessM': 0.14,
      'columnEndCase': 1,
    }
    ..modules['loads'] = <String, dynamic>{
      'gConc': 25.0,
      'finishes': 1.995,
      'plaster': 0.4,
      'partitions': 1.0,
      'extra': 0.0,
      'roofFinishes': 2.0,
      'live': 2.0,
      'roofLive': 2.0,
    }
    ..modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(_seismic),
    };
  p.setValue('slab', 'fcu', 30);
  p.setValue('slab', 'fy', 400);
  const double t = 0.14;
  final BuildingModel model = BuildingModel(
    xSpans: const <double>[5, 5, 5],
    ySpans: const <double>[6, 6],
    floors: 5,
    storeyHeightM: 3.2,
    storeyHeights: const <double>[3.2, 3.2, 3.2, 3.2, 3.2],
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: t,
    loads: LoadModel.of(
      const LoadsInputs(
        gConc: 25,
        tSlab: 140,
        finishes: 1.995,
        plaster: 0.4,
        partitions: 1.0,
        extra: 0.0,
        roofFinishes: 2.0,
        live: 2.0,
        roofLive: 2.0,
      ),
      slabThicknessM: t,
      wallKnm2: 11.024 / 2.96,
      wallHeightM: 2.96,
    ),
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );

  test('every beam axial closes on the force the case applies', () {
    final List<LateralCase> cases = lateralCasesOf(p).cases;
    expect(cases, isNotEmpty);
    for (final LateralCase c in cases) {
      final StoreywiseLateral a = storeywiseLateralActions(
        model,
        c,
        fcuMpa: 30,
        fcuForBeams: 30,
        fyForBeams: 400,
      );
      expect(a.addsUp, isTrue, reason: a.reason ?? '');
      expect(a.tieAxials, isNotEmpty);

      for (var s = 0; s < c.storeyForcesKN.length; s++) {
        final double force = c.storeyForcesKN[s];
        final List<TieAxial> atStorey = a.tieAxials
            .where((TieAxial x) => x.storey == s + 1)
            .toList();
        // One line of beams per frame line: the last beam on each line plus the
        // column after it has to carry the storey's whole force, because that
        // column takes the remainder the beams left.
        final Map<int, List<TieAxial>> byLine = <int, List<TieAxial>>{};
        for (final TieAxial x in atStorey) {
          byLine.putIfAbsent(x.line, () => <TieAxial>[]).add(x);
        }
        var closed = 0.0;
        for (final List<TieAxial> line in byLine.values) {
          final TieAxial last = line.last;
          final double lastColumnShear =
              a.shearByStorey[last.toColumn]![s];
          // The last beam carries everything the columns before it took, and
          // the column after it takes the rest of the storey force.
          closed += last.axialKN + lastColumnShear;
        }
        expect(
          closed,
          closeTo(force, 1e-6),
          reason: 'storey ${s + 1}: the beams and the last columns close on '
              '${closed.toStringAsFixed(3)} of ${force.toStringAsFixed(3)} kN',
        );
        // The free edge starts at zero: the first bay carries only the first
        // column's shear, never the whole storey.
        for (final List<TieAxial> line in byLine.values) {
          final double firstColumnShear =
              a.shearByStorey[line.first.fromColumn]![s];
          expect(line.first.axialKN, closeTo(firstColumnShear, 1e-9));
        }
      }
    }
  });
}
