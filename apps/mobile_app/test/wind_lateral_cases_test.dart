// The wind case reaches the frame, and the numbers are the hand's.
//
// `windStoreyForcesKN` had no caller because nothing built a band; with the
// bands built from the model's own geometry, the wind page's saved input
// becomes two lateral cases - one per axis - the same shape seismic produces.
//
// The check here is arithmetic done by hand on the same numbers the screen
// shows: q times the net coefficient times the face width times the band.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/lateral_cases_for_project.dart';
import 'package:astruct/wind_engine.dart';
import 'package:astruct/wind_project.dart';
import 'package:astruct/wind_tables.dart';

WindPage page() => const WindPage(
  inputs: WindInputs(
    route: WindRoute.ordinary,
    site: WindSite.cairo,
    terrain: WindTerrain.flat,
    exposure: WindExposure.b,
    heightM: 9,
    lengthM: 12,
    widthM: 18,
    direction: WindDirection.onLongFace,
    buildingKind: WindBuildingKind.rectangular,
    roofSlopeDeg: 0,
    openings: WindOpenings.windward,
    csEntered: 0.9,
    internalHeightM: 4.5,
  ),
);

void main() {
  test('two axes, and the forces are q times the coefficient times the face',
      () {
    final r = windLateralCases(
      page: page(),
      storeyHeightsM: const [3, 3, 3],
      widthAcrossWindM: 18,
      depthAlongWindM: 12,
    );
    expect(r.missing, isNull);
    expect(r.cases.length, 2);
    expect(r.cases.map((c) => c.axis).toList(), ['x', 'y']);

    final q = windFor(page().inputs).path!.qKnm2;
    // The net coefficient the module used: windward 0.80, leeward -0.50.
    const net = ceWindward - ceLeeward;
    for (final c in r.cases) {
      final width = c.axis == 'x' ? 18.0 : 12.0;
      final expected = [
        q * net * width * 3.0,
        q * net * width * 3.0,
        q * net * width * 1.5,
      ];
      for (var i = 0; i < expected.length; i++) {
        expect(
          c.storeyForcesKN[i],
          closeTo(expected[i], 0.01),
          reason: '${c.name}, storey ${i + 1}: q x net x width x band',
        );
      }
    }
  });

  test('no wind page: a named gap, not a case of zeros', () {
    final r = windLateralCases(
      page: null,
      storeyHeightsM: const [3, 3, 3],
      widthAcrossWindM: 18,
      depthAlongWindM: 12,
    );
    expect(r.cases, isEmpty);
    expect(r.missing, contains('wind page'));
  });
}
