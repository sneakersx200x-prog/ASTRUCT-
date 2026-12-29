// The wind shared out over the storeys.
//
// The engine has given one total force since it was written, and a total is not
// a load a frame can be solved with: the frame needs a force at each level.
// Clause 7-5-4 reads k at the height of the point, so a storey's share is its
// mean height's k times its own height, and the shares are normalised to the
// total the chapter gives - the total is read at the building's height, which is
// the largest k on the building.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_engine.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';

const WindInputs _stated = WindInputs(
  route: WindRoute.ordinary,
  site: WindSite.cairo,
  terrain: WindTerrain.flat,
  exposure: WindExposure.a,
  heightM: 12,
  lengthM: 20,
  widthM: 15,
  direction: WindDirection.onLongFace,
  buildingKind: WindBuildingKind.rectangular,
  openings: WindOpenings.allFour,
  csEntered: 1.0,
  material: WindStructureMaterial.concrete,
  internalHeightM: 6,
  storeyLevelsM: <double>[0, 3, 6, 9, 12],
);

void main() {
  test('the storey forces add up to the total on the building', () {
    final WindPath path = windFor(_stated).path!;
    expect(path.storeyForcesKN, hasLength(4));
    expect(path.storeyLevelsM, <double>[1.5, 4.5, 7.5, 10.5]);
    final double sum =
        path.storeyForcesKN.fold<double>(0, (double a, double b) => a + b);
    expect(sum, closeTo(path.totalForceKn, 1e-9));
  });

  test('a storey higher up carries more than the one below it', () {
    // k rises with the height in every exposure, so the top storey's share is
    // the largest and the bottom one's the smallest. A distribution that did
    // the opposite would put the load where the wind is weakest.
    final WindPath path = windFor(_stated).path!;
    final List<double> f = path.storeyForcesKN;
    expect(f.last, greaterThan(f.first));
    for (int i = 1; i < f.length; i++) {
      expect(f[i], greaterThanOrEqualTo(f[i - 1]));
    }
  });

  test('no storey levels is no distribution, and not a list of zeros', () {
    const WindInputs none = WindInputs(
      route: WindRoute.ordinary,
      site: WindSite.cairo,
      terrain: WindTerrain.flat,
      exposure: WindExposure.a,
      heightM: 12,
      lengthM: 20,
      widthM: 15,
      direction: WindDirection.onLongFace,
      buildingKind: WindBuildingKind.rectangular,
      openings: WindOpenings.allFour,
      csEntered: 1.0,
      material: WindStructureMaterial.concrete,
      internalHeightM: 6,
    );
    final WindPath path = windFor(none).path!;
    expect(path.storeyForcesKN, isEmpty);
    expect(path.storeyLevelsM, isEmpty);
    expect(path.totalForceKn, greaterThan(0));
  });

  test('a storey above the table has no k, so there is no distribution', () {
    const WindInputs tall = WindInputs(
      route: WindRoute.ordinary,
      site: WindSite.cairo,
      terrain: WindTerrain.flat,
      exposure: WindExposure.a,
      heightM: 200,
      lengthM: 20,
      widthM: 15,
      direction: WindDirection.onLongFace,
      buildingKind: WindBuildingKind.rectangular,
      openings: WindOpenings.allFour,
      csEntered: 1.0,
      material: WindStructureMaterial.concrete,
      internalHeightM: 6,
      storeyLevelsM: <double>[0, 100, 200, 300],
    );
    expect(windFor(tall).path!.storeyForcesKN, isEmpty);
  });
}
