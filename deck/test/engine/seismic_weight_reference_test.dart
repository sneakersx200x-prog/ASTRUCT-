// The seismic weight of the reference building from its own loads, and what
// the design comes to on it.
//
// The fixture this branch was tested on until now carried 4200 kN of dead load
// a storey - a number typed into a test, twice the building's own. Every
// seismic moment and every column section taken from that fixture was a design
// for a building 2.4 times heavier than the one the model describes. This file
// pins the derived weight and the design on it, so a change to either is seen.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/columns_config_of.dart';
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/loads/load_model.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';
import 'package:astruct/engine/input/project/seismic_inputs.dart';
import 'package:astruct/engine/input/project/seismic_project.dart';
import 'package:astruct/engine/results/lateral_cases.dart';
import 'package:astruct/engine/results/seismic_base_shear.dart';

const double _h = 3.2;
const int _floors = 5;
const double _t = 0.14;

BuildingModel _model(Project p) => BuildingModel.forTests(
      xSpans: const <double>[5, 5, 5],
      ySpans: const <double>[6, 6],
      floors: _floors,
      storeyHeightM: _h,
      storeyHeights: const <double>[_h, _h, _h, _h, _h],
      columnSideM: 0.5,
      beamWidthM: 0.25,
      slabThicknessM: _t,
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
        slabThicknessM: _t,
        wallKnm2: 11.024 / 2.96,
        wallHeightM: 2.96,
      ),
      inputs: ProjectInputs(
        project: p,
        beamWidthMm: 250,
        columnLeastDimensionMm: 500,
      ),
    );

void main() {
  test('the weight is the building\'s own, and the design follows it', () {
    final Project p = Project(name: 'seismic weight')
      ..modules['model'] = <String, dynamic>{
        'xSpans': <double>[5, 5, 5],
        'ySpans': <double>[6, 6],
        'floors': _floors,
        'storeyHeights': <double>[_h, _h, _h, _h, _h],
        'columnSideM': 0.5,
        'beamWidthM': 0.25,
        'slabThicknessM': _t,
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
      };
    p.setValue('slab', 'fcu', 30);
    p.setValue('slab', 'fy', 400);
    // The building is a moment frame, so it is unbraced in both directions
    // (cl 6-4-2, p.6-41). Absent, the column engine refuses every column and
    // the design comes back with no groups - the row below then reads nothing.
    p.setValue('model', 'columnBraceX', 2);
    p.setValue('model', 'columnBraceY', 2);
    final BuildingModel model = _model(p);

    // The storey's own dead load, from the building: the slab, the finishes
    // over it, the beams on the lines and the columns that carry it. Every
    // term is a length or a density, not a typed total.
    double sum(List<double> v) => v.fold(0.0, (double a, double b) => a + b);
    final double area = sum(model.xSpans) * sum(model.ySpans);
    expect(area, 180);
    final double slab = _t * 25 * area;
    final double finishes = (1.995 + 0.4 + 1.0) * area;
    // 3 lines of 15 m and 4 lines of 12 m of beam, 250 wide and 500 deep.
    const double beamM = 93;
    final double beams = beamM * 0.25 * 0.5 * 25;
    final double columns =
        model.columns.length * 0.5 * 0.5 * _h * 25;
    final double deadKN = slab + finishes + beams + columns;
    final double liveKN = 2.0 * area;
    // 9.84 kN/m2 of dead and 2.00 of live: the numbers a residential floor of
    // this span carries. The fixture's 23.3 was twice this.
    expect(deadKN / area, closeTo(9.84, 0.01));
    expect(liveKN / area, closeTo(2.00, 0.001));

    p.modules[kSeismicModule] = <String, dynamic>{
      kSeismicInputKey: encodeSeismicInput(
        SeismicInput(
          place: 'القاهرة',
          spectralType: SpectralType.type1,
          soil: SoilClass.c,
          importance: ImportanceGroup.ii,
          use: BuildingUse.residential,
          system: StructuralSystem.momentFrames,
          ductility: DuctilityLevel.limited,
          storeys: <SeismicStorey>[
            for (var i = 0; i < _floors; i++)
              SeismicStorey(
                heightM: _h,
                // The roof finishes are lighter than the floor's.
                deadKN: i == _floors - 1 ? deadKN - 0.2 * finishes : deadKN,
                liveKN: liveKN,
                elasticDriftM: 0.004 + 0.001 * i,
              ),
          ],
          planLengthM: 15,
          planWidthM: 12,
          regularInPlan: true,
          regularInElevation: true,
          frictionCoefficient: 0.55,
          requiredOverturningFactor: 1.5,
          requiredSlidingFactor: 1.5,
        ),
      ),
    };

    final SeismicValues v = seismicReportOf(p)!.values!;
    // W = Σ(D + 0.25 L) over the five storeys, 8-7-1 p.134.
    expect(v.weightKN, closeTo(9186.4, 1));
    expect(v.baseShearKN, closeTo(607.92, 0.5));

    final LateralCases lc = lateralCasesOf(p);
    final ColumnsConfig cfg =
        columnsConfigOf(model: model, project: p, fcu: 30, fy: 400);
    final ColumnsDesign d = modelColumnDesign(model, lc.cases, cfg);
    final List<ColumnGroupResult> gs = d.groups.toList()
      ..sort((ColumnGroupResult a, ColumnGroupResult b) =>
          b.puKN.compareTo(a.puKN));
    // The worst column carries 2783.9 kN on this tree's loads and the design
    // takes it to 600 x 600. 3148.3 was the same column before the beam work
    // that landed under this branch: the beams carry less to the column now,
    // and the weight did not move (W is still 9186.4). The 700 x 700 this
    // branch reported before that was the fixture's weight, not the building's.
    expect(gs.first.puKN, closeTo(2783.88, 1));
    expect(gs.first.bMm, 600);
    expect(gs.first.hMm, 600);

    final Frame3Envelope env = frame3Envelope(
      model,
      fcuMpa: 30,
      fcuForBeams: 30,
      fyForBeams: 400,
      lateralCases: lc.cases,
    );
    final ColumnEnvelopeMoment base = env.moments
        .firstWhere((ColumnEnvelopeMoment m) => m.columnId == 'C8' && m.storey == 1);
    expect(base.momentXKNm, closeTo(200.5, 1));
    // Gravity on its own is a fraction of it, and it is the same number the
    // fixture gave: the model's loads did not change, only the weight did.
    //
    // Moved from 12.31 to 13.93 when the plane frame started solving on
    // cl. 6-1(ي)'s 0.5 I_g. Gravity's joint moment is the difference between
    // the two beam hogging moments either side of the column, and that split
    // follows the column-to-beam stiffness ratio: with the column's I halved
    // and its axial area left gross, the column takes a larger share of the
    // joint and C8's gravity moment rises 13 per cent. The seismic moment
    // above it is unchanged, so the column is still governed by the quake.
    final ColumnsDesign gravityOnly = modelColumnDesign(model, const [], cfg);
    final ColumnGroupResult c8 = gravityOnly.groups
        .firstWhere((ColumnGroupResult g) => g.code.startsWith('C8'));
    expect(c8.mxKNm, closeTo(13.93, 0.05));
  });
}
