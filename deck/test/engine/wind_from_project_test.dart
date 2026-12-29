// The wind the project carries, read back by another page.
//
// The wind page writes a blob and nothing in lib read it: the seismic page had
// no way to know what the wind pushes with, so the comparison the code asks for
// - 203 3-2-1-1 item 4, the larger of wind and earthquake and never the sum -
// could not be made. This holds the read path: no blob is not a zero force, a
// blob that refuses is not a number, and a blob that runs gives the engine's own
// number and not a second one computed here.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_engine.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/wind_project.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';
import 'package:astruct/engine/results/wind_base.dart';

/// The chapter's own example: Cairo, V = 33 m/s, C_t = C_s = 1.00.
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
);

Project _project({String? blob}) => Project(
  name: 'W',
  modules: <String, Map<String, dynamic>>{
    if (blob != null) kWindModule: <String, dynamic>{kWindInputKey: blob},
  },
);

void main() {
  test('a project with no wind page has no wind force, and that is not zero', () {
    final WindRun none = windRunOf(_project());
    expect(none.neverOpened, isTrue);
    expect(none.totalForceKn, isNull);
    expect(windTotalForceKNOf(_project()), isNull);
    expect(windTotalForceKNOf(null), isNull);
  });

  test('the blob the page writes runs to the engine\'s own number', () {
    final WindPath enginePath = windFor(_stated).path!;
    final Project p = _project(blob: encodeWindPage(const WindPage(inputs: _stated)));
    final WindRun run = windRunOf(p);

    expect(run.neverOpened, isFalse);
    expect(run.hasNumbers, isTrue);
    expect(run.qKnm2, closeTo(0.680625, 1e-9));
    expect(run.totalForceKn, closeTo(enginePath.totalForceKn, 1e-9));
    expect(run.exposedAreaM2, closeTo(15 * 12, 1e-9));
  });

  test('a page that refuses has no number, and the refusals are named', () {
    const WindPage half = WindPage(
      inputs: WindInputs(route: WindRoute.ordinary, site: WindSite.cairo),
    );
    final WindRun run = windRunOf(_project(blob: encodeWindPage(half)));

    expect(run.neverOpened, isFalse);
    expect(run.hasNumbers, isFalse);
    expect(run.totalForceKn, isNull);
    expect(
      run.refusals.map((WindRefusal r) => r.code),
      contains('WIND_EXPOSURE_NOT_SET'),
    );
  });

  test('a blob that does not decode is no page, not an empty one', () {
    expect(windRunOf(_project(blob: '{not json')).neverOpened, isTrue);
  });
}
