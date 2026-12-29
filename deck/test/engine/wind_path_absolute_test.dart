// The wind path against absolute numbers, not against itself.
//
// The wind files had tests that hold a relation: the gates against their own
// arithmetic, the special cases against the table rows they read, the roof
// refusal against the sentence it prints. A relation stays green when both of
// its sides move together, which is how the columns gained 42% of their steel
// on 28 December with the suite green. This file holds the other kind of
// number: q from V, k from the band, C_e from the figure, and the total force
// on a building whose dimensions are written down here. Every one of them is
// printed with the page it comes from, and a shift in any factor fails here
// with the old number, the new number and the difference.
//
// The chapter's own worked example is the anchor for q: Cairo, V = 33 m/s,
// C_t = C_s = 1.00, Eq (7-4) p. 7-85, q = 0.680625 kN/m2, printed as 0.68.
//
// The building is 20 x 12 m in plan, 12 m high, wind on the long face, so the
// face the wind strikes is 12 m wide and 144 m2. At 12 m, table (7-3) p. 7-88
// gives k = 1.00 for exposure C. C_e is figure (7-2a) p. 7-90: windward 0.80,
// leeward -0.50, side -0.70, roof -0.80. The openings case is the first of
// table (7-4): C_i = -0.20.
//
// By hand:
//   q            = 0.5e-3 x 1.25 x 33^2 x 1.00 x 1.00 = 0.680625 kN/m2
//   windward net = (0.80 - (-0.20)) x 1.00 x 0.680625 = 0.680625
//   leeward net  = (-0.50 - (-0.20)) x 1.00 x 0.680625 = -0.2041875
//   side net     = (-0.70 - (-0.20)) x 1.00 x 0.680625 = -0.3403125
//   roof net     = (-0.80 - (-0.20)) x 1.00 x 0.680625 = -0.408375
//   total force  = (0.80 - (-0.50)) x 1.00 x 0.680625 x 144 = 127.413 kN
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/wind/wind_engine.dart';
import 'package:astruct/engine/input/project/wind_inputs.dart';
import 'package:astruct/engine/input/tools/wind_tables.dart';

/// Pins one number and, when it moves, prints where the number came from, what
/// it was, what the engine now returns and by how much.
void _pin(
  String what,
  String source,
  double expected,
  double actual, {
  double tolerance = 1e-9,
}) {
  final delta = actual - expected;
  final pct = expected == 0 ? double.infinity : delta / expected * 100;
  expect(
    actual,
    closeTo(expected, tolerance),
    reason:
        '$what\n'
        '  source    : $source\n'
        '  old value : $expected\n'
        '  new value : $actual\n'
        '  difference: $delta (${pct.toStringAsFixed(3)}%)',
  );
}

WindInputs _building({
  WindBuildingKind kind = WindBuildingKind.rectangular,
  double? slopeDeg,
  WindRoofBays? bays = WindRoofBays.bothSlopes,
}) => WindInputs(
  route: WindRoute.ordinary,
  site: WindSite.cairo,
  terrain: WindTerrain.flat,
  exposure: WindExposure.c,
  heightM: 12,
  lengthM: 20,
  widthM: 12,
  direction: WindDirection.onLongFace,
  buildingKind: kind,
  roofBays: kind == WindBuildingKind.multiBayRoof ? bays : null,
  roofSlopeDeg: slopeDeg,
  openings: WindOpenings.windwardAndLeeward,
  csEntered: 1.0,
  internalHeightM: 6,
  material: WindStructureMaterial.concrete,
);

void main() {
  test('q from the wind speed is the chapter\'s own worked example', () {
    _pin(
      'the basic pressure',
      'ECP 201 Eq (7-4) p. 7-85, worked example: Cairo V = 33 m/s, '
          'C_t = C_s = 1.00, printed as 0.68 kN/m2',
      0.680625,
      basicPressure(vMps: 33, ct: 1.0, cs: 1.0),
    );
    // The two coefficients are factors, not decoration: doubling C_t doubles q.
    _pin(
      'the pressure at C_t = 0.90',
      'Eq (7-4): 0.680625 x 0.90',
      0.6125625,
      basicPressure(vMps: 33, ct: 0.90, cs: 1.0),
    );
  });

  test('k at 12 m on exposure C is 1.00, and the band is the table\'s', () {
    final reading = kAt(zM: 12, exposure: WindExposure.c);
    expect(reading, isNotNull, reason: 'table (7-3) reaches 240 m');
    _pin(
      'k at 12 m, exposure C',
      'ECP 201 table (7-3) p. 7-88, band 10-20 m',
      1.00,
      reading!.low,
    );
    expect(reading.table, 'table (7-3)');
    expect(reading.page, '7-88');
  });

  test('C_e on a flat roof and on a pitched one, from the figures', () {
    // Figure (7-2a) p. 7-90, the rectangular building: the roof's -0.80 is the
    // largest suction on it.
    _pin(
      'C_e on a flat roof',
      'ECP 201 figure (7-2a) p. 7-90, roof',
      -0.80,
      ceRoofFlat,
    );
    _pin(
      'C_e on the windward face',
      'ECP 201 figure (7-2a) p. 7-90, windward',
      0.80,
      ceWindward,
    );
    _pin(
      'C_e on the leeward face',
      'ECP 201 figure (7-2a) p. 7-90, leeward',
      -0.50,
      ceLeeward,
    );
    // Figure (7-3b) p. 7-93: -0.80 up to tan = 0.40 (21.8 degrees), +0.80
    // above tan = 0.80 (38.7 degrees). 20 and 45 degrees sit on the flat parts,
    // so the reading is the printed number and not an interpolation.
    _pin(
      'C_e at 20 degrees',
      'ECP 201 figure (7-3b) p. 7-93, tan(20) = 0.364 below 0.40',
      -0.80,
      pitchedRoofCe(slopeDeg: 20).low,
    );
    _pin(
      'C_e at 45 degrees',
      'ECP 201 figure (7-3b) p. 7-93, tan(45) = 1.00 above 0.80',
      0.80,
      pitchedRoofCe(slopeDeg: 45).low,
    );
    expect(
      pitchedRoofCe(slopeDeg: 45).page,
      '7-93',
      reason: 'the reading carries the page it was read on',
    );
  });

  test('the whole path on a 20 x 12 x 12 m building', () {
    final result = windFor(_building());
    expect(
      result.blocked,
      isFalse,
      reason:
          'every input is entered: ${result.refusals.map((e) => e.code).toList()}',
    );
    final path = result.path!;

    _pin('V', 'ECP 201 table (7-1) p. 7-83, Cairo', 33.0, path.vMps);
    _pin(
      'q',
      'ECP 201 Eq (7-4) p. 7-85 with V = 33, C_t = C_s = 1.00',
      0.680625,
      path.qKnm2,
    );
    _pin(
      'k external at 12 m',
      'ECP 201 table (7-3) p. 7-88, band 10-20 m, exposure C',
      1.00,
      path.kExternal,
    );
    _pin(
      'the exposed area',
      'the face the wind strikes: 12 m wide x 12 m high',
      144.0,
      path.exposedAreaM2,
    );
    _pin(
      'the total force',
      '(0.80 - (-0.50)) x 1.00 x 0.680625 x 144, figure (7-2a) p. 7-90',
      127.413,
      path.totalForceKn,
      tolerance: 1e-6,
    );

    SurfacePressure surface(WindSurface s) =>
        path.surfaces.firstWhere((e) => e.surface == s);

    _pin(
      'C_e windward',
      'figure (7-2a) p. 7-90',
      0.80,
      surface(WindSurface.windward).ce.low,
    );
    _pin(
      'C_e leeward',
      'figure (7-2a) p. 7-90',
      -0.50,
      surface(WindSurface.leeward).ce.low,
    );
    _pin(
      'C_e side',
      'figure (7-2a) p. 7-90',
      -0.70,
      surface(WindSurface.side).ce.low,
    );
    _pin(
      'C_e roof',
      'figure (7-2a) p. 7-90',
      -0.80,
      surface(WindSurface.roof).ce.low,
    );
    _pin(
      'C_i, windward and leeward openings',
      'ECP 201 table (7-4), first case',
      -0.20,
      surface(WindSurface.windward).ciValues.first,
    );

    // (C_e - C_i) k q, one per surface, with the sign kept: the roof and the
    // side faces are suction, the windward face is pressure.
    _pin(
      'the net on the windward face',
      '(0.80 - (-0.20)) x 1.00 x 0.680625',
      0.680625,
      surface(WindSurface.windward).governingNet,
    );
    _pin(
      'the net on the leeward face',
      '(-0.50 - (-0.20)) x 1.00 x 0.680625',
      -0.2041875,
      surface(WindSurface.leeward).governingNet,
    );
    _pin(
      'the net on the side face',
      '(-0.70 - (-0.20)) x 1.00 x 0.680625',
      -0.3403125,
      surface(WindSurface.side).governingNet,
    );
    _pin(
      'the net on the roof',
      '(-0.80 - (-0.20)) x 1.00 x 0.680625',
      -0.408375,
      surface(WindSurface.roof).governingNet,
    );

    expect(
      surface(WindSurface.roof).governingDirection,
      contains('suction'),
      reason: 'a roof under -0.408375 kN/m2 is pulled, not pushed',
    );
    expect(
      surface(WindSurface.windward).governingDirection,
      contains('pressure'),
      reason: 'the windward face is pushed',
    );
  });

  test('the roof slope is refused when it is missing, not read as zero', () {
    final missing = windFor(
      _building(kind: WindBuildingKind.pitchedRoof, slopeDeg: null),
    );
    expect(missing.blocked, isTrue);
    expect(
      missing.refusals.map((e) => e.code),
      contains('WIND_ROOF_SLOPE_NOT_SET'),
      reason: 'no slope is not a flat roof',
    );

    // A stated zero is a slope: the flat roof computes, and the pitched roof at
    // 0 degrees reads the figure's -0.80 rather than refusing.
    final flat = windFor(
      _building(kind: WindBuildingKind.pitchedRoof, slopeDeg: 0),
    );
    expect(flat.blocked, isFalse);
    _pin(
      'C_e at a stated 0 degrees',
      'figure (7-3b) p. 7-93, tan(0) below 0.40',
      -0.80,
      flat.path!.surfaces
          .firstWhere((e) => e.surface == WindSurface.roof)
          .ce
          .low,
    );
  });

  test('the inside reads its own height, not the building\'s', () {
    // 7-5-5 gives the internal pressure its own k, and the run computes it at
    // the height the openings are read at - 6 m here, band 0-10 m. On exposure
    // C at 12 m the two are both 1.00 and this test would pass on the defect
    // it exists to catch: the building below is exposure A, where the outside
    // reads 1.15 and the inside 1.00.
    const WindInputs a = WindInputs(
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
      internalHeightM: 6,
      material: WindStructureMaterial.concrete,
    );
    final WindPath path = windFor(a).path!;
    _pin('k at 12 m, exposure A', 'table (7-3) p. 7-88, band 10-20 m', 1.15,
        path.kExternal);
    _pin('k for the inside at 6 m, exposure A',
        'table (7-3) p. 7-88, band 0-10 m; 7-5-5', 1.00, path.kInternal);

    final SurfacePressure ward =
        path.surfaces.firstWhere((e) => e.surface == WindSurface.windward);
    // The surface is read both ways, and the two nets are the two signs:
    //   C_i = +0.30: (0.80 x 1.15 - 0.30 x 1.00) x 0.680625 =  0.4219875
    //   C_i = -0.30: (0.80 x 1.15 + 0.30 x 1.00) x 0.680625 =  0.8303625
    expect(ward.netValues, hasLength(2));
    _pin('windward net, C_i = +0.30',
        '7-1, 7-2, 7-5-5: C_e k_e q - C_i k_i q', 0.4219875,
        ward.netValues.first);
    _pin('windward net, C_i = -0.30', 'the other sign of the same rule',
        0.8303625, ward.netValues.last);
    // The one-k form gives 0.391359 on the first sign, which is 7.3 per cent
    // low and on the unsafe side. It is named here so it cannot come back.
    expect(ward.netValues.first, isNot(closeTo(0.391359, 1e-6)),
        reason: 'the internal pressure took the external k again');

    final SurfacePressure lee =
        path.surfaces.firstWhere((e) => e.surface == WindSurface.leeward);
    // (-0.50 x 1.15 - 0.30 x 1.00) x 0.680625 = -0.595546875
    _pin('leeward net, C_i = +0.30', 'same rule', -0.595546875,
        lee.governingNet);

    // The total force is the two external faces: the inside cancels, so the
    // number the frame is loaded with does not move.
    _pin('the total force', '(0.80 + 0.50) x 1.15 x 0.680625 x 180', 183.1561875,
        path.totalForceKn);
  });
}
