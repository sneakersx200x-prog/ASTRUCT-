// The beam-column joint against the numbers its own page prints.
//
// `joint_shear.dart` (422 lines) had no test on `deck-main` at `30c6355`. Its
// header says every number in it is REVIEW until it is matched against the
// user's copy of the code, and that is a state the test keeps: it pins the
// arithmetic the file performs, not the clause reading it is waiting for.
//
// The anchors, with the page each comes from as the file cites it:
//
//   Eq 6-58, PDF p. 257:  Q_ujmax = k_j A_j sqrt(f_cu / gamma_c)
//     k_j = 2.0 (Table 6-15, PDF p. 258: type 1, continuous column, four faces)
//     A_j = 200000 mm2, f_cu = 30, gamma_c = 1.50
//     Q_ujmax = 2.0 x 200000 x sqrt(20) / 1000 = 1788.854382 kN
//   lambda: 1.00 for a type-1 joint, 1.25 for type-2 (cl 6-6-2)
//   b_j = min(b + c2, b + 2x), and A_j = b_j c2 (PDF p. 257)
//   the confinement ratio: the beam is confining at 0.75 of the joint face
//     (cl 6-6-2, PDF p. 256)
//
// The square root in Eq 6-58 is the reason this file exists: without it the
// capacity at f_cu 30 comes out 4.47 times larger, and the file says so.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/frame/joint_shear.dart';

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

void main() {
  test('the joint capacity is Eq 6-58 with the square root in it', () {
    final r = jointShearCheck(
      qjuKN: 1200,
      kj: 2.0,
      ajMm2: 200000,
      fcuMPa: 30,
    );
    _pin(
      'Q_ujmax',
      'Eq 6-58, PDF p. 257: k_j A_j sqrt(f_cu / 1.50), k_j = 2.0',
      1788.854382,
      r.capacityKN,
      tolerance: 1e-5,
    );
    // Without the root the same call would read 8000 kN - the number the file
    // warns about, 4.47 times the true capacity.
    expect(
      r.capacityKN,
      lessThan(2.0 * 200000 * 20 / 1000),
      reason: 'the root is in the equation and the capacity is not A_j f_cu',
    );
    _pin(
      'the utilisation at 1200 kN',
      'Q_ju / Q_ujmax',
      1200 / 1788.854382,
      r.utilisation,
      tolerance: 1e-9,
    );
    expect(r.pass, isTrue);
    expect(
      jointShearCheck(qjuKN: 1800, kj: 2.0, ajMm2: 200000, fcuMPa: 30).pass,
      isFalse,
      reason: 'a demand over the capacity fails, and 1800 > 1788.85',
    );
  });

  test('k_j is the table\'s own number for the row', () {
    // Table 6-15, PDF p. 258: continuous column - four faces 2.0 / 1.6,
    // three faces 1.6 / 1.2, other 1.2 / 0.9; type 1 first, type 2 second.
    final four = jointKj(
      position: JointColumnPosition.continuous,
      confinement: JointConfinement.fourFaces,
    );
    _pin('four faces, type 1', 'Table 6-15, PDF p. 258', 2.0, four.type1);
    _pin('four faces, type 2', 'Table 6-15, PDF p. 258', 1.6, four.type2);
    final three = jointKj(
      position: JointColumnPosition.continuous,
      confinement: JointConfinement.threeFaces,
    );
    _pin('three faces, type 1', 'Table 6-15, PDF p. 258', 1.6, three.type1);
    _pin('three faces, type 2', 'Table 6-15, PDF p. 258', 1.2, three.type2);
    final other = jointKj(
      position: JointColumnPosition.continuous,
      confinement: JointConfinement.other,
    );
    _pin('other, type 1', 'Table 6-15, PDF p. 258', 1.2, other.type1);
    _pin('other, type 2', 'Table 6-15, PDF p. 258', 0.9, other.type2);
    // A terminating column is never better confined than a continuous one.
    for (final c in JointConfinement.values) {
      final t = jointKj(
        position: JointColumnPosition.terminating,
        confinement: c,
      );
      final k = jointKj(
        position: JointColumnPosition.continuous,
        confinement: c,
      );
      expect(
        t.type1,
        lessThanOrEqualTo(k.type1),
        reason: 'a column that ends at the joint cannot carry more than one '
            'that runs through it (${c.name})',
      );
    }
  });

  test('lambda is 1.00 and 1.25, and type 2 is the larger demand', () {
    _pin('type 1', 'cl 6-6-2: lambda for a type-1 joint', 1.00, jointLambda(JointType.type1));
    _pin('type 2', 'cl 6-6-2: lambda for a type-2 joint', 1.25, jointLambda(JointType.type2));
  });

  test('the effective area is min(b + c2, b + 2x) by c2', () {
    // Beam 250 wide centred in a column 400 x 600:
    //   the two sides are (400 - 250)/2 = 75 each, so x = 75
    //   b + c2  = 250 + 600 = 850
    //   b + 2x  = 250 + 150 = 400 = c1  ->  governs
    //   A_j     = 400 x 600  = 240000
    //
    // These numbers moved from b_j = 650 and A_j = 390000: the old call passed
    // 200 into this slot, which is the distance from the beam's AXIS to the
    // column's face, and the clause's x is the distance from the beam's FACE to
    // the column's face. 200 mm from the face is not a geometry a 400 mm column
    // with a 250 mm beam can have - the beam would hang outside it.
    final a = jointEffectiveArea(
      beamWidthMm: 250,
      columnWidthMm: 400,
      columnDepthMm: 600,
    );
    _pin('x', 'cl 6-6-2 item 6, p.6-66: the smaller of the two sides', 75, a.xMm);
    _pin('b_j', 'cl 6-6-2 item 6, p.6-66: min(b + c2, b + 2x)', 400, a.widthMm);
    _pin('A_j', 'cl 6-6-2 item 6, p.6-66: A_j = b_j c2', 240000, a.ajMm2);
    expect(a.governing, contains('2x'));

    // A beam off the column's centre takes the SMALLER side, which is what
    // «البعد الأصغر x» says. Offset 25: the sides are 100 and 50, so x = 50 and
    // b + 2x = 350.
    final offset = jointEffectiveArea(
      beamWidthMm: 250,
      columnWidthMm: 400,
      columnDepthMm: 600,
      beamAxisOffsetMm: 25,
    );
    _pin('x off centre', 'the smaller of 100 and 50', 50, offset.xMm);
    _pin('b_j off centre', 'b + 2x = 250 + 100', 350, offset.widthMm);
    _pin('A_j off centre', '350 x 600', 210000, offset.ajMm2);
  });

  test('the confinement ratio is the beam against 75% of the joint face', () {
    final ok = jointConfinementCheck(
      beamAreaMm2: 150000,
      jointFaceAreaMm2: 200000,
    );
    _pin('the ratio', 'cl 6-6-2, PDF p. 256', 0.75, ok.ratio, tolerance: 1e-12);
    expect(ok.ok, isTrue, reason: 'exactly 75% is confining');

    final notOk = jointConfinementCheck(
      beamAreaMm2: 140000,
      jointFaceAreaMm2: 200000,
    );
    _pin('the ratio below the limit', 'cl 6-6-2', 0.70, notOk.ratio, tolerance: 1e-12);
    expect(notOk.ok, isFalse);
    expect(
      notOk.required,
      0.75,
      reason: 'the requirement is the clause\'s and does not move with the beam',
    );
  });

  test('the elastic joint shear refuses without the lever arm', () {
    final blocked = elasticJointShear(m1KNm: 100, m2KNm: 80, leverArmM: null);
    expect(blocked.qBeamKN, isNull);
    expect(blocked.blocked, isNotNull, reason: 'no lever arm is not a lever arm of zero');

    // With one: (100 + 80) / 0.40 = 450 kN, less the column's shear.
    final r = elasticJointShear(
      m1KNm: 100,
      m2KNm: 80,
      leverArmM: 0.40,
      qucolKN: 50,
    );
    _pin(
      'Q_beam',
      'cl 6-6-2, PDF p. 256: lambda (M1 + M2) / z - Q_ucol',
      450 - 50,
      r.qBeamKN!,
      tolerance: 1e-9,
    );
    // The moments are magnitudes: a joint with the two ends bending opposite
    // ways adds them, which is what the abs() in the formula is for.
    final signs = elasticJointShear(m1KNm: -100, m2KNm: 80, leverArmM: 0.40);
    _pin(
      'Q_beam with the signs reversed',
      'the formula takes the magnitude of each end moment',
      450,
      signs.qBeamKN!,
      tolerance: 1e-9,
    );
  });
}
