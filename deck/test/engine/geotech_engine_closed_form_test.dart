// The geotechnical module against arithmetic done by hand.
//
// The file says of itself that ECP 203 carries no geotechnical clause and that
// every soil number is an input (geotech_engine.dart:1-16). So the reference
// here is not a code clause: it is the closed form the module implements, and
// the assumptions are written beside each number.
//
// PILE CAPACITY, the form the module uses (pileCapacity, geotech_engine.dart:1600):
//
//   skin, clay:      fs = alpha * cu
//   skin, granular:  fs = K * sigma'v * tan(delta),  delta = deltaRatio * phi
//   toe, clay:       qb = 9 * cu
//   toe, granular:   qb = Nq * sigma'v(tip)
//   effective stress: gamma above the water table, (gamma - 9.81) below it
//   Q_ult = sum(fs * perimeter * h) + qb * area;  Q_all = Q_ult / SF
//
// The pile below: bored cast in situ (alpha 0.45, K 0.70), D = 600 mm,
// L = 12 m, water at 2 m, sand 0-6 m with phi 30 and gamma 18, clay 6-12 m
// with cu 75 and gamma 17, SF 2.5, deltaRatio 0.75 (the module's defaults).
//
//   perimeter = pi * 0.6 = 1.884956 m, area = pi * 0.36 / 4 = 0.282743 m2
//   sigma'v at 3 m = 18*2 + (18-9.81)*1 = 44.19 kPa
//   fs(0-6) = 0.70 * 44.19 * tan(22.5 deg) = 12.8129 kPa
//   fs(6-12) = 0.45 * 75 = 33.75 kPa
//   skin = 12.8129 * 11.3097 + 33.75 * 11.3097 = 144.910 + 381.704 = 526.614 kN
//   toe  = 9 * 75 * 0.282743 = 190.852 kN
//   Q_ult = 717.465 kN,  Q_all = 286.986 kN
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/geotech/geotech_engine.dart';

const sand = SoilLayer(
  fromM: 0,
  toM: 6,
  kind: SoilKind.sand,
  phiDeg: 30,
  gammaKnm3: 18,
);

const clay = SoilLayer(
  fromM: 6,
  toM: 12,
  kind: SoilKind.clay,
  cuKpa: 75,
  gammaKnm3: 17,
);

void main() {
  group('pile capacity, bored cast in situ, 600 mm, 12 m', () {
    const inputs = PileInputs(
      type: PileType.boredCastInSitu,
      diameterMm: 600,
      lengthM: 12,
      layers: [sand, clay],
      gwtDepthM: 2,
    );
    final r = pileCapacity(inputs);

    test('the geometry is the shaft the diameter gives', () {
      expect(r.perimeterM, closeTo(math.pi * 0.6, 1e-12));
      expect(r.baseAreaM2, closeTo(math.pi * 0.6 * 0.6 / 4, 1e-12));
    });

    test('the sand skin is K sigma\'v tan(delta) = 12.8129 kPa', () {
      expect(r.layers.first.unitSkinKpa, closeTo(12.812868, 1e-5));
      expect(r.layers.first.capacityKN, closeTo(144.910125, 1e-4));
    });

    test('the clay skin is alpha cu = 33.75 kPa', () {
      expect(r.layers.last.unitSkinKpa, closeTo(33.75, 1e-9));
      expect(r.layers.last.capacityKN, closeTo(381.703507, 1e-4));
    });

    test('the skin is the sum of the two layers, 526.614 kN', () {
      expect(r.skinKN, closeTo(526.613632, 1e-4));
    });

    test('the toe in clay is 9 cu = 675 kPa, 190.852 kN', () {
      expect(r.baseUnitKpa, closeTo(675, 1e-9));
      expect(r.baseKN, closeTo(190.851754, 1e-4));
    });

    test('Q_ult = 717.465 kN and Q_all = 286.986 kN at SF 2.5', () {
      expect(r.ultimateKN, closeTo(717.465386, 1e-4));
      expect(r.allowableKN, closeTo(286.986154, 1e-4));
      expect(r.safetyFactor, 2.5);
    });

    test('nothing in this pile is held for review: every input was given', () {
      expect(r.review, isFalse);
    });
  });

  group('the water table and the unit weight', () {
    test('a higher water table lowers the effective stress and the skin', () {
      final dry = pileCapacity(const PileInputs(
        type: PileType.boredCastInSitu,
        diameterMm: 600,
        lengthM: 12,
        layers: [sand, clay],
        gwtDepthM: 100,
      ));
      final wet = pileCapacity(const PileInputs(
        type: PileType.boredCastInSitu,
        diameterMm: 600,
        lengthM: 12,
        layers: [sand, clay],
        gwtDepthM: 0,
      ));
      // No water in the first 6 m: sigma'v at 3 m = 18 * 3 = 54 kPa, so the
      // sand skin is 0.70 * 54 * tan(22.5) = 15.6573 kPa.
      expect(dry.layers.first.unitSkinKpa, closeTo(15.657273, 1e-5));
      // Water at the surface: sigma'v = (18 - 9.81) * 3 = 24.57 kPa, and the
      // skin is 0.70 * 24.57 * tan(22.5) = 7.1241 kPa.
      expect(wet.layers.first.unitSkinKpa, closeTo(7.124059, 1e-5));
      expect(wet.skinKN, lessThan(dry.skinKN));
    });

    test('a layer with no unit weight is a review, never a silent 18 kN/m3', () {
      final r = pileCapacity(const PileInputs(
        type: PileType.boredCastInSitu,
        diameterMm: 600,
        lengthM: 12,
        layers: [
          SoilLayer(fromM: 0, toM: 6, kind: SoilKind.sand, phiDeg: 30),
          clay,
        ],
        gwtDepthM: 2,
      ));
      // The flag is set and the note names the missing gamma, so the number is
      // printed as short rather than as a result. That part is right.
      expect(r.review, isTrue);
      expect(r.notes.any((n) => n.contains('γ')), isTrue);
    });

    // Fixed on 29 December: _sigmaV used to subtract 9.81 per metre below the
    // water table even where gamma was zero, so a weightless submerged layer
    // gave sigma-v = -9.81 kPa, a negative skin of -2.844 kPa and -32.169 kN of
    // capacity instead of zero - a number with the wrong sign, printed as a
    // result, under a comment saying such a layer contributes no stress. The
    // layer now contributes nothing, above the table or below it, and this test
    // guards that instead of documenting the defect.
    test('a weightless layer contributes no stress, which it does not', () {
      final r = pileCapacity(const PileInputs(
        type: PileType.boredCastInSitu,
        diameterMm: 600,
        lengthM: 12,
        layers: [
          SoilLayer(fromM: 0, toM: 6, kind: SoilKind.sand, phiDeg: 30),
          clay,
        ],
        gwtDepthM: 2,
      ));
      // No weight, no stress, no skin - and not a negative one.
      expect(r.layers.first.unitSkinKpa, closeTo(0, 1e-9));
      expect(r.layers.first.capacityKN, closeTo(0, 1e-9));
      // The second layer is weighed, so the pile still carries something: the
      // fix removes the weightless layer, it does not empty the pile.
      expect(r.skinKN, greaterThan(0));
    });
  });

  group('the allowable pressure at the founding level', () {
    const holeA = Borehole(
      id: 'BH-1',
      xM: 0,
      yM: 0,
      gwtDepthM: 3,
      layers: [
        SoilLayer(
          fromM: 0,
          toM: 4,
          kind: SoilKind.sand,
          phiDeg: 32,
          gammaKnm3: 18,
          qAllKpa: 200,
          qAllSource: QAllSource.report,
        ),
      ],
    );
    const holeB = Borehole(
      id: 'BH-2',
      xM: 20,
      yM: 0,
      gwtDepthM: 3,
      layers: [
        SoilLayer(
          fromM: 0,
          toM: 3,
          kind: SoilKind.clay,
          cuKpa: 60,
          gammaKnm3: 17,
          qAllKpa: 150,
        ),
      ],
    );

    test('the weakest hole at the founding depth governs, and is named', () {
      final b = bearingAtFounding(const [holeA, holeB], 2.0);
      expect(b.qAllKpa, 150);
      expect(b.source, 'layer');
      expect(b.boreholeId, 'BH-2');
      expect(b.layer, SoilKind.clay);
      expect(b.fromLayers, isTrue);
    });

    test('a hole that does not reach the founding depth does not govern', () {
      // At 3.5 m BH-2 has no layer, so only BH-1 is read and it governs.
      final b = bearingAtFounding(const [holeA, holeB], 3.5);
      expect(b.qAllKpa, 200);
      expect(b.boreholeId, 'BH-1');
    });

    test('a layer with no q_all cannot govern, even if it is the weaker soil',
        () {
      const quiet = Borehole(
        id: 'BH-3',
        xM: 40,
        yM: 0,
        gwtDepthM: 3,
        layers: [
          SoilLayer(fromM: 0, toM: 4, kind: SoilKind.clay, cuKpa: 25),
        ],
      );
      final b = bearingAtFounding(const [holeA, quiet], 2.0);
      expect(b.qAllKpa, 200);
      expect(b.boreholeId, 'BH-1');
    });

    test('no layer value falls back to the flat number and says it is blind',
        () {
      final b = bearingAtFounding(const [holeB], 8.0, flatQAllKpa: 120);
      expect(b.qAllKpa, 120);
      expect(b.source, 'flat');
      expect(b.fromLayers, isFalse);
      // The note has to say the flat number cannot see a weak layer below.
      expect(b.noteEn, contains('does not see a weak layer'));
    });

    test('nothing entered at all is zero pressure, not a guessed one', () {
      final b = bearingAtFounding(const [], 2.0);
      expect(b.qAllKpa, 0);
      expect(b.source, 'flat');
      expect(b.noteEn, contains('there is no design pressure'));
    });
  });
}
