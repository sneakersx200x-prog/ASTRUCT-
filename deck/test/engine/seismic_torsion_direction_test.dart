// The accidental torsion: one eccentricity per direction, and a shear that is
// in the plane of the floor.
//
// 8-7-2 (8-15) p.135 gives e_ai = 0.05 L_i, and L_i is «بعد الدور المتعامد على
// اتجاه حساب أحمال الزلازل» - the dimension ACROSS the direction of the force.
// A force in X acts across the plan's width, so the eccentricity for X is
// 0.05 x width and for Y is 0.05 x length. One number for both was safe only
// while the length was the larger of the two.
//
// 8-7-3-2-4 item 1 (8-19) p.138 puts M_ti = e_ai F_i on the floor. A moment
// about the vertical adds a shear in the same direction as the push, signed by
// which side of the centre of rigidity the element stands on. It stood in the
// code as a force along z: out of the floor, where it changed no lateral design
// and put a vertical load on the building that nobody applied.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/frame/frame3d.dart' show Frame3Load;
import 'package:astruct/engine/design/misc/frame3_for_model.dart';
import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/plate_kernel/bridge/reference_building.dart';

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

void main() {
  test('each direction takes its own L_i, the one across the push', () {
    final SeismicReport report = SeismicActions.run(_input);
    final SeismicStoreyForce first = report.values!.designForces.first;
    // X pushes across the 12 m width: e = 0.60 m. Y pushes across the 20 m
    // length: e = 1.00 m.
    expect(first.eccentricityXM, closeTo(0.05 * 12, 1e-12));
    expect(first.eccentricityYM, closeTo(0.05 * 20, 1e-12));
    expect(first.torsionXKNm, closeTo(0.05 * 12 * first.forceKN, 1e-9));
    expect(first.torsionYKNm, closeTo(0.05 * 20 * first.forceKN, 1e-9));
  });

  test('a torsion shears the floor in the direction of the push', () {
    final Project p = referenceProject();
    p.setValue('model', 'columnBraceX', 1);
    p.setValue('model', 'columnBraceY', 2);
    p.setValue('model', 'braceConditions', true);
    final BuildingModel model = referenceBuilding(p);
    final ModelFrame3 probe = frame3ForModel(model, fcuMpa: 30);
    List<Frame3Load> run(double torsion) => lateralLoads(
      model,
      probe,
      LateralCase(
        name: 'seismic x',
        axis: 'x',
        storeyForcesKN: const <double>[100],
        storeyTorsionKNm: <double>[torsion],
      ),
      0.5,
    );

    // No torsion: every column takes the same 100/12.
    for (final Frame3Load l in run(0)) {
      expect(l.fx.abs(), closeTo(100 / 12, 1e-9));
    }
    // With torsion the two sides differ, and the pair still nets to nothing:
    // the sum of the shears is the storey force, which is what a couple does.
    final List<Frame3Load> turned = run(100);
    final double sum = turned.fold<double>(0, (double a, Frame3Load l) => a + l.fx);
    expect(sum, closeTo(100, 1e-9));
    final List<double> shears = <double>[
      for (final Frame3Load l in turned) l.fx.abs(),
    ];
    final double mx = shears.reduce((double a, double b) => a > b ? a : b);
    final double mn = shears.reduce((double a, double b) => a < b ? a : b);
    expect(mx, greaterThan(100 / 12));
    expect(mn, lessThan(100 / 12));
    // And nothing out of the floor.
    for (final Frame3Load l in turned) {
      expect(l.fz.abs(), lessThan(1e-9));
    }
  });
}
