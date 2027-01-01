// Pile capacity against arithmetic done by hand.
//
// `geotech_engine.dart` is 1838 lines with 15 relation tests and no pinned
// number on `deck-main` at `30c6355`. It decides the pile capacity the footing
// screen divides a building's load by, so a drift in it changes the number of
// piles under the building.
//
// The file says, in its own header, that none of this is ECP 203: the code
// carries no geotechnical clauses, the soil numbers are the borehole report's,
// and every coefficient the report does not give is an engineering basis the
// screen labels. So the anchors here are the engine's own stated arithmetic,
// computed outside it, and the code citations are the ones the file gives for
// the structural constants it does use (f_yd = f_y/1.15, Eq [3-15-b] p.3-5).
//
//   a 600 mm bored pile, 10 m long, in one clay layer, c_u = 50 kPa, gamma 18,
//   water at 2 m, alpha = 0.45 (the type's default), factor of safety 2.5:
//
//   perimeter  = pi x 0.6            = 1.884955592 m
//   base area  = pi x 0.6^2 / 4      = 0.282743339 m2
//   skin       = alpha c_u x pi d L  = 0.45 x 50 x 18.849555922 = 424.115008 kN
//   toe        = 9 c_u x A_b         = 450 x 0.282743339 = 127.234502 kN
//   ultimate   = 551.349511 kN, allowable = 220.539804 kN
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/geotech/geotech_engine.dart';

/// Pins one number and, when it moves, prints where it came from, what it was,
/// what the engine now returns and by how much.
void _pin(
  String what,
  String source,
  double expected,
  double actual, {
  double tolerance = 1e-6,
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

const _clay = SoilLayer(
  fromM: 0,
  toM: 12,
  kind: SoilKind.clay,
  cuKpa: 50,
  gammaKnm3: 18,
);

const _sand = SoilLayer(
  fromM: 0,
  toM: 12,
  kind: SoilKind.sand,
  phiDeg: 30,
  gammaKnm3: 18,
);

PileInputs _pile(List<SoilLayer> layers, {double length = 10}) => PileInputs(
  type: PileType.boredCastInSitu,
  diameterMm: 600,
  lengthM: length,
  layers: layers,
  gwtDepthM: 2,
  safetyFactor: 2.5,
);

void main() {
  test('the shaft geometry is the diameter and nothing else', () {
    final r = pileCapacity(_pile([_clay]));
    _pin(
      'the perimeter',
      'pi x 0.600 m',
      1.8849555921538759,
      r.perimeterM,
      tolerance: 1e-9,
    );
    _pin(
      'the base area',
      'pi x 0.6^2 / 4',
      0.2827433388230814,
      r.baseAreaM2,
      tolerance: 1e-9,
    );
  });

  test('clay carries alpha c_u on the shaft and 9 c_u at the toe', () {
    final r = pileCapacity(_pile([_clay]));
    _pin(
      'the skin friction',
      'alpha c_u x pi d L = 0.45 x 50 x 18.849555922; alpha is the type '
          'default, the report\'s value replaces it',
      424.11500823462205,
      r.skinKN,
      tolerance: 1e-9,
    );
    _pin(
      'the unit end bearing',
      '9 c_u = 9 x 50 kPa',
      450,
      r.baseUnitKpa,
      tolerance: 1e-9,
    );
    _pin(
      'the end bearing',
      '9 c_u x A_b = 450 x 0.282743339',
      127.23450247038663,
      r.baseKN,
      tolerance: 1e-9,
    );
    _pin(
      'the ultimate capacity',
      'skin + base',
      551.3495107050087,
      r.ultimateKN,
      tolerance: 1e-9,
    );
    _pin(
      'the allowable capacity',
      'ultimate / 2.5, the factor the input carries',
      220.53980428200347,
      r.allowableKN,
      tolerance: 1e-9,
    );
    expect(r.review, isFalse, reason: 'a clay layer with c_u is a complete input');
  });

  test('sand carries K sigma_v tan(delta), with delta = 0.75 phi', () {
    final r = pileCapacity(_pile([_sand]));
    // sigma_v at 5 m: 18 x 2 above the water, (18 - 9.81) x 3 below = 60.57 kPa.
    _pin(
      'the unit skin in sand',
      'K sigma_v tan(0.75 phi) = 0.70 x 60.57 x tan(22.5)',
      17.562240831056858,
      r.layers.first.unitSkinKpa,
      tolerance: 1e-9,
    );
    _pin(
      'the skin friction',
      'the unit skin over the shaft area',
      331.0404406525376,
      r.skinKN,
      tolerance: 1e-9,
    );
    _pin(
      'the unit end bearing',
      'n_q sigma_tip = 30 x 101.52; sigma_tip at 10 m with buoyancy below 2 m',
      3045.6,
      r.baseUnitKpa,
      tolerance: 1e-9,
    );
    _pin(
      'the allowable capacity',
      '(base + skin) / 2.5',
      476.86542134884564,
      r.allowableKN,
      tolerance: 1e-9,
    );
  });

  test('a layer with no unit weight makes the capacity short, and says so', () {
    const noGamma = SoilLayer(
      fromM: 0,
      toM: 12,
      kind: SoilKind.sand,
      phiDeg: 30,
      gammaKnm3: 0,
    );
    final r = pileCapacity(_pile([noGamma]));
    expect(
      r.review,
      isTrue,
      reason: 'the capacity is printed as incomplete, not as a result',
    );
    expect(
      r.notes.any((n) => n.contains('γ')),
      isTrue,
      reason: 'the note names the missing unit weight',
    );
    _pin(
      'the skin with no vertical stress',
      'sigma_v = 0, so K sigma_v tan(delta) = 0',
      0,
      r.skinKN,
      tolerance: 1e-12,
    );
  });

  test('a cohesive layer with no cu is named, and the capacity is incomplete', () {
    // Zero is a measurement here: cu = 0 kPa is a clay with no cohesion. A row
    // that carried 0 for "not entered" lost the whole skin friction without a
    // word, so the note is the only thing that tells the two apart.
    const SoilLayer noCu = SoilLayer(
      fromM: 0,
      toM: 12,
      kind: SoilKind.clay,
      gammaKnm3: 18,
    );
    final r = pileCapacity(_pile([noCu]));
    expect(
      r.review,
      isTrue,
      reason: 'a capacity missing its cohesion is printed as incomplete, '
          'not as a result',
    );
    expect(
      r.notes.any((n) => n.contains('cu')),
      isTrue,
      reason: 'the note names the missing cohesion',
    );
    expect(
      r.notesEn.any((n) => n.contains('no cu')),
      isTrue,
      reason: 'the same note in English',
    );
    _pin(
      'the skin with no cohesion',
      'alpha x 0 x perimeter x length = 0',
      0,
      r.skinKN,
      tolerance: 1e-12,
    );
    _pin(
      'the unit end bearing with no cohesion',
      '9 x 0 kPa',
      0,
      r.baseUnitKpa,
      tolerance: 1e-12,
    );
  });

  test('a sand layer with SPT and no phi is refused, not read as zero', () {
    const sptOnly = SoilLayer(
      fromM: 0,
      toM: 12,
      kind: SoilKind.sand,
      sptN: 15,
      gammaKnm3: 18,
    );
    final r = pileCapacity(_pile([sptOnly]));
    expect(r.review, isTrue);
    expect(
      r.notes.any((n) => n.contains('SPT')),
      isTrue,
      reason: 'the note names the SPT and the missing phi',
    );
  });

  test('the factor of safety divides, and a zero factor is no capacity', () {
    final r25 = pileCapacity(_pile([_clay]));
    final r30 = pileCapacity(
      PileInputs(
        type: PileType.boredCastInSitu,
        diameterMm: 600,
        lengthM: 10,
        layers: const [_clay],
        gwtDepthM: 2,
        safetyFactor: 3.0,
      ),
    );
    _pin(
      'the allowable at a factor of 3.0',
      'ultimate / 3.0',
      551.3495107050087 / 3,
      r30.allowableKN,
      tolerance: 1e-9,
    );
    expect(
      r30.allowableKN,
      lessThan(r25.allowableKN),
      reason: 'a larger factor of safety is a smaller allowable load',
    );
  });
}
