// A roof with no slope is not a flat roof, and it is not a crash.
//
// The multi-bay roof whose first bay rises with the wind reads C_e off figure
// (7-3b) against tan(alpha). With no slope stated there is nothing to read it
// against, and the engine used to throw from inside the surface list - which is
// a screen that dies, on the roof most projects have. It is a named refusal
// instead: the page says the slope is not entered and keeps running.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/wind/wind_engine.dart';
import 'package:astruct/engine/input/project/wind_inputs.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';

/// Everything the chain needs except the roof, so that what a test reaches is
/// the roof question and not an earlier one.
WindInputs _inputs({
  required WindBuildingKind kind,
  WindRoofBays? bays,
  double? slopeDeg,
  WindOpenings openings = WindOpenings.windwardAndLeeward,
}) =>
    WindInputs(
      route: WindRoute.ordinary,
      site: WindSite.cairo,
      terrain: WindTerrain.flat,
      exposure: WindExposure.c,
      heightM: 12,
      lengthM: 20,
      widthM: 12,
      direction: WindDirection.onLongFace,
      buildingKind: kind,
      roofBays: bays,
      roofSlopeDeg: slopeDeg,
      openings: openings,
      csEntered: 1.0,
      internalHeightM: 6,
      material: WindStructureMaterial.concrete,
    );

List<String> _codes(WindResult r) => r.refusals.map((e) => e.code).toList();

void main() {
  test('a several-bay roof rising with the wind and no slope refuses, and '
      'does not throw', () {
    late WindResult result;
    expect(
      () => result = windFor(
        _inputs(
          kind: WindBuildingKind.multiBayRoof,
          bays: WindRoofBays.up,
          openings: WindOpenings.windward,
        ),
      ),
      returnsNormally,
      reason: 'a missing slope is a refusal, not a crash on the screen',
    );
    expect(result.blocked, isTrue);
    expect(_codes(result), contains('WIND_ROOF_SLOPE_NOT_SET'));
    expect(
      result.refusals.firstWhere((e) => e.code == 'WIND_ROOF_SLOPE_NOT_SET').what,
      'the roof slope',
    );
  });

  test('the same refusal holds for a roof pitched both ways', () {
    final result = windFor(
      _inputs(
        kind: WindBuildingKind.multiBayRoof,
        bays: WindRoofBays.bothSlopes,
        openings: WindOpenings.windward,
      ),
    );
    expect(result.blocked, isTrue);
    expect(_codes(result), contains('WIND_ROOF_SLOPE_NOT_SET'));
  });

  test('a pitched roof and a single-slope roof still refuse the missing slope',
      () {
    for (final kind in [
      WindBuildingKind.pitchedRoof,
      WindBuildingKind.singleSlopeUp,
      WindBuildingKind.singleSlopeDown,
    ]) {
      final result = windFor(_inputs(kind: kind));
      expect(result.blocked, isTrue, reason: '$kind');
      expect(_codes(result), contains('WIND_ROOF_SLOPE_NOT_SET'),
          reason: '$kind');
    }
  });

  test('a first bay falling with the wind needs no slope and still computes',
      () {
    final result = windFor(
      _inputs(
        kind: WindBuildingKind.multiBayRoof,
        bays: WindRoofBays.down,
        openings: WindOpenings.windward,
      ),
    );
    expect(_codes(result), isNot(contains('WIND_ROOF_SLOPE_NOT_SET')),
        reason: 'figure (7-6) prints -0.80 for that bay, a constant');
    expect(result.blocked, isFalse);
    expect(result.path, isNotNull);
  });

  test('with the slope stated the several-bay roof computes', () {
    final result = windFor(
      _inputs(
        kind: WindBuildingKind.multiBayRoof,
        bays: WindRoofBays.up,
        slopeDeg: 20,
        openings: WindOpenings.windward,
      ),
    );
    expect(result.blocked, isFalse);
    expect(result.path!.surfaces.map((s) => s.surface),
        contains(WindSurface.roof));
  });

  test('zero slope is a stated slope, and is not the same as none', () {
    final flat = windFor(_inputs(kind: WindBuildingKind.pitchedRoof, slopeDeg: 0));
    expect(_codes(flat), isNot(contains('WIND_ROOF_SLOPE_NOT_SET')),
        reason: 'zero was entered; it is a value the engineer chose');
  });
}
