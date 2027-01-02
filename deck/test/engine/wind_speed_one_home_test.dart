// The speed the engineer writes is an input, and an input does not evaporate.
//
// The site page writes `climate/vManual` and the report prints it, the wind page
// displays it, and the engine read `WindInputs.vTyped` out of the wind page's
// own blob - which `encodeWindPage` deliberately does not write, because the
// speed has one home. So the number was shown on two pages and read by neither
// path that designs: 30 m/s and 45 m/s came out of the same building with the
// same force to the last digit.
//
// These three hold the fix: the run reads the site record, the force moves with
// the speed it is given, and when nothing is written the run says which speed it
// used instead of passing the table's off as the engineer's.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/wind/wind_engine.dart';
import 'package:astruct/engine/input/project/climate_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/wind_project.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';
import 'package:astruct/engine/results/wind_base.dart';

/// The chapter's own example: Cairo, C_t = C_s = 1.00.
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

/// The same page and place, with the site record's typed speed set to [v].
Project _project({double? v}) => Project(
  name: 'W',
  modules: <String, Map<String, dynamic>>{
    kWindModule: <String, dynamic>{
      kWindInputKey: encodeWindPage(const WindPage(inputs: _stated)),
    },
    kClimateModule: <String, dynamic>{
      kClimateInputKey: encodeClimateInput(
        ClimateInput(placeId: 'cairo', windSite: 'cairo', vManual: v),
      ),
    },
  },
);

void main() {
  test('the speed in the site record is the speed the run uses', () {
    final WindRun at30 = windRunOf(_project(v: 30));
    final WindRun at45 = windRunOf(_project(v: 45));

    expect(at30.result.path, isNotNull, reason: 'the run stopped: '
        '${at30.result.refusals.map((WindRefusal r) => r.code)}');
    expect(at45.result.path, isNotNull);

    // The reading says which speed it used, so a page printing it cannot print
    // the table's while the design ran on the engineer's.
    expect(at30.result.path!.vMps, closeTo(30, 1e-9));
    expect(at45.result.path!.vMps, closeTo(45, 1e-9));
  });

  test('the force follows the speed: 30 -> 45 is a factor of 2.25', () {
    final double at30 = windTotalForceKNOf(_project(v: 30))!;
    final double at45 = windTotalForceKNOf(_project(v: 45))!;

    // q = 0.6 C_t C_s V^2, and the total force is q times the coefficients and
    // the area, so the ratio is (45/30)^2 exactly - a hand calculation, not a
    // previous run's output.
    expect(at45 / at30, closeTo(2.25, 1e-9),
        reason: 'V 30 -> 45 gave ${at30.toStringAsFixed(6)} -> '
            '${at45.toStringAsFixed(6)} kN, a factor of '
            '${(at45 / at30).toStringAsFixed(6)}');
  });

  test('with no speed written the run uses the table and says so', () {
    final WindRun none = windRunOf(_project());
    final WindPath table = windFor(_stated).path!;

    // The number is the table's own, to the last digit: this is not a different
    // speed, it is the same speed, declared.
    expect(none.result.path!.vMps, closeTo(table.vMps, 1e-9));
    expect(none.totalForceKn, closeTo(table.totalForceKn, 1e-9));

    final String said = none.result.notes.join(' | ');
    expect(said.contains('No speed is written'), isTrue,
        reason: 'the run used the table without saying so: $said');
    expect(said.contains('${table.vMps.toStringAsFixed(0)} m/s'), isTrue,
        reason: 'the note does not name the speed it used: $said');
  });
}
