// The tie designed on the axial the frame carries in it, not on the minimum.
//
// 6-11-3-3, p.6-108, eq [6-72]: T_ud = A_s f_y / gamma_s, gamma_s = 1.15. The
// clause gives no fraction of the axial load to put in its place, so a tie
// designed on its own weight and cl 6-7-1's minimum is a tie with no seismic
// force in it at all.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/design/foundation/footing_engine.dart';
import 'package:astruct/engine/design/foundation/tie_beam_engine.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/footing_seismic.dart';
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
  test('the tie is designed on the largest axial, and the minimum says so', () {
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
        'brace': 'unbraced',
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

    final List<TieAxial> ties = <TieAxial>[
      for (final LateralCase c in lateralCasesOf(p).cases)
        ...storeywiseLateralActions(
          model,
          c,
          fcuMpa: 30,
          fcuForBeams: 30,
          fyForBeams: 400,
        ).tieAxials,
    ];
    expect(ties, isNotEmpty);

    const TieBeamConfig config = TieBeamConfig(fcu: 30, fy: 400);
    final FootingsDesign pads = footingsForModel(
      model,
      config: const FootingsConfig(
        qAllow: 250,
        foundingDepth: 1.5,
        fcu: 30,
        fy: 400,
        serviceRatio: 1.4,
        soilDensity: 18,
        concreteDensity: 25,
      ),
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      seismic: footingSeismicOf(p),
      lateralCases: lateralCasesOf(p).cases,
      fcuForBeams: 30,
      fyForBeams: 400,
    );

    final TieBeamDesign withAxial = tieBeamsForModel(
      model,
      pads,
      config: config,
      tieAxials: ties,
    );
    final TieBeamDesign minimum = tieBeamsForModel(model, pads, config: config);
    expect(withAxial.count, greaterThan(0));

    // The 6 m tie: 137.81 kN is the largest axial in the building (storey 5,
    // case seismic x), and eq [6-72] turns it into
    //   137.81 x 1000 x 1.15 / 400 = 396.2 mm2 a face,
    // against cl 6-7-1 item 2's minimum of 0.15 % x 250 x 500 = 187.5 mm2.
    final TieBeamRun worst = withAxial.runs.reduce(
      (TieBeamRun a, TieBeamRun b) =>
          (a.tensionKN ?? 0) >= (b.tensionKN ?? 0) ? a : b,
    );
    expect(worst.tensionKN, closeTo(137.81, 0.5));
    expect(worst.asTensionMm2, closeTo(137.81 * 1000 * 1.15 / 400, 2));
    expect(worst.asPerFaceMm2, closeTo(worst.asTensionMm2, 0.01));
    expect(worst.governing, TieBeamLimit.tension);
    expect(worst.notes.first, contains('6-11-3-3'));
    expect(worst.notes.first, contains('1.15'));

    // The compression in the same beam, checked and on the row: the same force
    // over 250 x 500 mm is 1.10 MPa, against f_cd 17.0.
    expect(worst.compressionMpa, closeTo(137.81 * 1000 / (250 * 500), 0.01));
    expect(worst.compressionOk, isTrue);
    expect(
      worst.notes.any((String n) => n.contains('compression')),
      isTrue,
      reason: 'the compression in the same beam is on the row, not ignored',
    );

    // Every tie carries a force now; the ones the minimum used to govern are
    // the ones whose steel moved.
    final List<int> moved = <int>[
      for (var i = 0; i < withAxial.runs.length; i++)
        if (withAxial.runs[i].asPerFaceMm2 > minimum.runs[i].asPerFaceMm2 + 1)
          i,
    ];
    final List<TieBeamRun> untouched = <TieBeamRun>[
      for (final TieBeamRun r in withAxial.runs)
        if (r.governing == TieBeamLimit.minimum) r,
    ];
    // ignore: avoid_print
    print('TIE ${withAxial.count} ties, ${moved.length} over the minimum, '
        '${untouched.length} still on it, worst '
        '${worst.asPerFaceMm2.toStringAsFixed(0)} mm2 a face on '
        '${worst.tensionKN!.toStringAsFixed(2)} kN '
        '(${worst.compressionMpa!.toStringAsFixed(2)} MPa compression), '
        'minimum ${minimum.runs.first.asPerFaceMm2.toStringAsFixed(0)}');
    expect(moved.length, greaterThan(0),
        reason: 'if every tie stayed on the minimum, that is the answer too');
    expect(
      moved.length + untouched.length,
      withAxial.count,
      reason: 'a tie is either over the minimum or on it, and the row says '
          'which',
    );
  });
}
