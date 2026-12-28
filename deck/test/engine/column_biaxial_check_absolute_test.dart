// The strain-compatibility cross-check, against the section arithmetic by hand.
//
// `column_biaxial_check.dart` (206 lines) had no test on `deck-main` at
// `30c6355`. It is transcribed from the user's Columns sheet (the DG-DL block of
// build357) and the sheet labels its own cross-check NOT VERIFIED, so the test
// does not claim the section capacity is verified against the clause. What it
// pins is that the transcription still computes what the transcription says:
//
//   a 400 x 600 column, d' = 45 mm, 2 bars on one face and 3 on the other,
//   16 mm bars, f_cu 30, f_y 400, so
//   A_bar = pi x 16^2 / 4 = 201.0619298 mm2
//   f_cd  = 0.67 x 30 / 1.5 = 13.4 N/mm2
//   f_yd  = 400 / 1.15 = 347.826087 N/mm2
//   6 bars in the ring: 2 x 3 + 2 x 2 - 4
//
// Deep in compression every bar yields, so the axial is the block plus the whole
// steel and nothing else:
//
//   P = (f_cd x 600 x 400 + 6 x A_bar x f_yd) / 1000 = 3635.607506 kN
//
// and the moment about mid-depth is zero, because the block is centred and the
// two bar groups are both at f_yd.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/column/column_biaxial_check.dart';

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

const double _fcd = 0.67 * 30 / 1.5;
const double _fyd = 400 / 1.15;
const double _barArea = 3.141592653589793 * 16 * 16 / 4;

ColumnSectionResponse _section({
  required double depth,
  required double width,
  int faceBars = 3,
  int sideBars = 2,
}) => ColumnSectionResponse(
  depthMm: depth,
  widthMm: width,
  dPrimeMm: 45,
  faceBars: faceBars,
  sideBars: sideBars,
  barAreaMm2: _barArea,
  fcd: _fcd,
  fyd: _fyd,
);

void main() {
  test('deep in compression the axial is the block plus the whole steel', () {
    final s = _section(depth: 400, width: 600);
    _pin(
      'the block stress',
      'ECP Eq [4-1], p.4-4: 0.67 f_cu / 1.5',
      13.4,
      s.fcd,
    );
    _pin(
      'the steel stress',
      'ECP Eq [3-15-b], p.3-5: f_y / 1.15',
      347.82608695652175,
      s.fyd,
      tolerance: 1e-9,
    );
    _pin(
      'the axial at c = 4000 mm',
      '(13.4 x 600 x 400 + 6 x 201.06193 x 347.826087) / 1000',
      3635.6075057316457,
      s.axialAt(4000),
      tolerance: 1e-6,
    );
    // Every bar is at f_yd there, so the section is symmetric about mid-depth
    // and the moment is zero - not a small number, zero.
    expect(
      s.momentAt(4000).abs(),
      lessThan(1e-6),
      reason: 'a symmetric section deep in compression carries no moment',
    );
  });

  test('the moment grows as the neutral axis comes in, and it is about mid-depth', () {
    final s = _section(depth: 400, width: 600);
    final deep = s.momentAt(4000).abs();
    final mid = s.momentAt(200).abs();
    final shallow = s.momentAt(60).abs();
    expect(deep, lessThan(1e-6));
    expect(
      mid,
      greaterThan(deep),
      reason: 'the neutral axis inside the section is what makes a moment',
    );
    // And it falls again on the way to a very shallow axis: the compression
    // block runs out before the lever arm can grow. A curve that only rose
    // would be a section with no maximum, which no interaction diagram has.
    expect(
      shallow,
      lessThan(mid),
      reason: 'the moment has a peak inside the section, not at its edge',
    );
  });

  test('the twelve-step walk lands on the depth that carries the axial', () {
    final s = _section(depth: 400, width: 600);
    // Pick a depth, read the axial there, and ask for that axial back.
    const c0 = 260.0;
    final p0 = s.axialAt(c0);
    final found = s.neutralAxisFor(p0);
    _pin(
      'the axial at the depth the walk returns',
      'the walk is eleven halving steps from 3d, so it lands within 1% of the '
          'axial and not on the depth itself',
      p0,
      s.axialAt(found),
      tolerance: 0.01 * p0,
    );
    expect(
      found,
      greaterThan(0),
      reason: 'a neutral axis inside the section is a positive depth',
    );
  });

  test('the cross-check refuses a layout that is not a perimeter ring', () {
    final one = strainCompatCheck(
      bMm: 400,
      hMm: 600,
      dPrimeMm: 45,
      barsFaceB: 1,
      barsFaceH: 3,
      barDiaMm: 16,
      fcu: 30,
      fy: 400,
      puKN: 1000,
      mEqXKNm: 0,
      mEqYKNm: 0,
    );
    expect(
      one.valid,
      isFalse,
      reason: 'one bar on a face is not a ring, and the note says so',
    );
    expect(one.note, contains('perimeter ring'));

    // A section carrying far more than its capacity is out of range, and that
    // is a refusal too - not a valid cross-check with a wrong number.
    final over = strainCompatCheck(
      bMm: 400,
      hMm: 600,
      dPrimeMm: 45,
      barsFaceB: 2,
      barsFaceH: 3,
      barDiaMm: 16,
      fcu: 30,
      fy: 400,
      puKN: 20000,
      mEqXKNm: 0,
      mEqYKNm: 0,
    );
    expect(over.valid, isFalse);
    expect(over.note, contains('out of range'));
  });

  test('the two directions are the same section turned, and agree on a square', () {
    // A square column: bending about either axis is the same problem, so the
    // two capacities are the same number and neither is zero.
    final square = strainCompatCheck(
      bMm: 400,
      hMm: 400,
      dPrimeMm: 45,
      barsFaceB: 3,
      barsFaceH: 3,
      barDiaMm: 16,
      fcu: 30,
      fy: 400,
      puKN: 800,
      mEqXKNm: 0,
      mEqYKNm: 0,
    );
    expect(square.valid, isTrue);
    _pin(
      'M_x - M_y on a square section',
      'a square section bent about either axis: the two are the same problem',
      0,
      (square.mCapXKNm - square.mCapYKNm).abs(),
      tolerance: 1e-9,
    );
    expect(square.mCapXKNm, greaterThan(0));
  });
}
