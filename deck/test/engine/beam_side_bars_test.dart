// The side bars of a deep beam: cl 6-3-1-9 (5) and (6), printed p.6-39 (PDF 230,
// footer «صفحة رقم: ٣٩-٦») of the 445-page ECP 203-2025 copy.
//
// The clause gives two numbers for the same bars:
//
//   (5) a beam deeper than 600 mm carries side shrinkage bars, not less than
//       8 per cent of the tension steel, 300 mm apart or closer;
//   (6) a beam deeper than 900 mm carries the same, and a bar diameter not less
//       than sqrt(S_b b / f_y).
//
// The engine counted the spacing only. A 250 x 700 beam with 4301 mm2 of tension
// steel came out with 2 bars per face - the spacing's answer - where the clause's
// own area floor asks for 3: 8 per cent of 4301 is 344 mm2, and a T14 is 154 mm2.
// The floor was not a number the design could miss; it was a number the design
// never computed. Both counts are now made and the larger one is the count.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/beam/beam_engine.dart';

BeamResult _beam({
  required double depth,
  required double muPos,
  double width = 250,
}) =>
    designBeam(
      width: width,
      depth: depth,
      fys: 240,
          fcu: 30,
      fy: 400,
      cover: 25,
      bottomBar: 16,
      topBar: 16,
      stirrup: 8,
      muPos: muPos,
      muNegLeft: 90,
      muNegRight: 90,
      qSupport: 60,
    );

void main() {
  test('a beam 600 mm deep or shallower gets no side bars and no line', () {
    final r = _beam(depth: 500, muPos: 120);
    expect(r.sideBarsPerFace, 0);
    expect(r.sideBarFromSpacing, 0);
    expect(r.sideBarFromArea, 0);
    // The floor is still stated, so the row can show what it would have been.
    expect(r.sideBarAreaRequiredMm2, greaterThan(0));
    expect(r.sideBarLine, isNull);
  });

  test('a deep beam with light steel is governed by the 300 mm spacing', () {
    final r = _beam(depth: 700, muPos: 120);
    expect(r.sideBarFromSpacing, 2);
    expect(r.sideBarFromArea, 1);
    expect(r.sideBarsPerFace, 2);
    expect(r.sideBarGoverns, 'the 300 mm spacing');
    // Both counts are printed: the one that governs and the one that does not.
    expect(r.sideBarLine, contains('2 from the spacing'));
    expect(r.sideBarLine, contains('1 from 8 per cent'));
    expect(r.sideBarLine, contains('the 300 mm spacing governs'));
    expect(r.sideBarLine, contains('cl 6-3-1-9 (5) and (6)'));
  });

  test('a deep beam with heavy steel is governed by the 8 per cent floor', () {
    final r = _beam(depth: 700, muPos: 900);
    // 8 per cent of the tension steel, over one bar's area, is the count - and
    // it is larger than the spacing's. Before this the beam got 2 and the
    // clause's floor was never computed at all.
    expect(r.asPos, closeTo(4301, 5));
    expect(r.sideBarFromSpacing, 2);
    expect(r.sideBarFromArea, 3);
    expect(r.sideBarsPerFace, 3);
    expect(r.sideBarGoverns, 'the 8 per cent of the tension steel');
    expect(r.sideBarLine, contains('the 8 per cent of the tension steel governs'));
  });

  test('the bar diameter is the clause expression, not a chosen bar', () {
    // phi >= sqrt(S_b b / f_y) = sqrt(300 x 250 / 400) = 13.69 mm, so a 14.
    final r = _beam(depth: 700, muPos: 120);
    expect(r.sideBarDiaMm, closeTo(14, 1e-9));
  });
}
