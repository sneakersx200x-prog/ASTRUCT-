// A seismic project with no seismic case gets no column design.
//
// The gate existed on ColumnsConfig and could not fire: every config the app
// built carried no `seismic` at all, so a building whose seismic run stopped -
// a 64 m building stops at 8-b-2 p.156, the 60 m limit of the period formula -
// was designed on gravity, converged in two passes, and printed a complete
// table.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

BuildingModel _model(Project p, {int floors = 20}) {
  const double h = 3.2;
  return BuildingModel.forTests(
    xSpans: const <double>[5, 5, 5, 5],
    ySpans: const <double>[6, 6, 6],
    floors: floors,
    storeyHeightM: h,
    storeyHeights: <double>[for (var i = 0; i < floors; i++) h],
    columnSideM: 0.5,
    beamWidthM: 0.25,
    slabThicknessM: 0.14,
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
      slabThicknessM: 0.14,
      wallKnm2: 11.024 / 2.96,
      wallHeightM: 2.96,
    ),
    inputs: ProjectInputs(
      project: p,
      beamWidthMm: 250,
      columnLeastDimensionMm: 500,
    ),
  );
}

SeismicInput _seismic(int floors) => SeismicInput(
      place: 'القاهرة',
      spectralType: SpectralType.type1,
      soil: SoilClass.c,
      importance: ImportanceGroup.ii,
      use: BuildingUse.residential,
      system: StructuralSystem.momentFrames,
      ductility: DuctilityLevel.limited,
      storeys: <SeismicStorey>[
        for (var i = 0; i < floors; i++)
          SeismicStorey(
            heightM: 3.2,
            deadKN: 4000,
            liveKN: 1200,
            elasticDriftM: 0.004,
          ),
      ],
      planLengthM: 20,
      planWidthM: 18,
      regularInPlan: true,
      regularInElevation: true,
      frictionCoefficient: 0.55,
      requiredOverturningFactor: 1.5,
      requiredSlidingFactor: 1.5,
    );

void main() {
  test('a 64 m building with no seismic case is refused, and named', () {
    final Project p = Project(name: 'tall')
      ..modules['model'] = <String, dynamic>{
        'xSpans': <double>[5, 5, 5, 5],
        'ySpans': <double>[6, 6, 6],
        'floors': 20,
        'columnEndCase': 1,
      }
      ..modules[kSeismicModule] = <String, dynamic>{
        kSeismicInputKey: encodeSeismicInput(_seismic(20)),
      };
    p.put(StorageKey.slabFcu, 30);
    p.put(StorageKey.slabFy, 400);
    final BuildingModel model = _model(p);

    final LateralCases cases = lateralCasesOf(p);
    // The seismic run stops at the period formula's own limit, and says where.
    expect(cases.cases, isEmpty);
    expect(cases.reason, contains('8-b-2'));
    expect(cases.reason, contains('60'));

    // The design refuses, and the refusal is the config's own gate - which
    // could not fire before the cases were passed in.
    final ColumnsConfig cfg = columnsConfigOf(
      model: model,
      project: p,
      fcu: 30,
      fy: 400,
      seismicProject: true,
      lateralCases: cases.cases,
    );
    expect(cfg.seismicCaseRefusal, isNotNull);
    final ColumnsDesign design =
        modelColumnDesign(model, cases.cases, cfg);
    expect(design.groups, isEmpty);

    // And the loop does not call a gravity-only design settled.
    final ColumnConvergence conv = convergeColumnDesign(
      model,
      cases.cases,
      config: cfg,
      lateralReason: cases.reason,
    );
    expect(conv.lateralCaseCount, 0);
    expect(conv.verdict, contains('gravity alone'));
    expect(conv.verdict, isNot(contains('settled at pass')));
    expect(conv.verdict, contains('8-b-2'));
  });

}
