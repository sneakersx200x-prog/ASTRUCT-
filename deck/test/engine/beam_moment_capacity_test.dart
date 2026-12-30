// Two questions, two answers. The beam used to answer "is the section
// over-reinforced" and call it "flexure passed": a capacity under its demand
// could stand beside a PASS, because the PASS was about the balanced limit.
//
// These are the negative cases first. A test that only walks the working case
// proves the formula runs, not that it can fail.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/beam/beam_design.dart';

void main() {
  test('steel that carries less than the demand is not adequate', () {
    final carried = momentCarriedKNm(
      asMm2: 380,
      dMm: 550,
      bMm: 300,
      fcu: 25,
      fy: 400,
    );
    expect(carried, lessThan(94.4));
    expect(
      momentCapacityAdequateFor(carriedKNm: carried, demandKNm: 94.4),
      isFalse,
      reason: '380 mm2 at 550 mm effective depth carries ${carried.toStringAsFixed(1)} kN·m, '
          'under the 94.4 kN·m it is read against',
    );
  });

  test('the same rule passes when the steel does carry the demand', () {
    final carried = momentCarriedKNm(
      asMm2: 900,
      dMm: 550,
      bMm: 300,
      fcu: 25,
      fy: 400,
    );
    expect(carried, greaterThan(94.4));
    expect(momentCapacityAdequateFor(carriedKNm: carried, demandKNm: 94.4), isTrue);
  });

  test('no steel carries nothing, and nothing is never adequate', () {
    expect(momentCarriedKNm(asMm2: 0, dMm: 550, bMm: 300, fcu: 25, fy: 400), 0);
    expect(
      momentCapacityAdequateFor(carriedKNm: 0, demandKNm: 0),
      isFalse,
      reason: 'a section with no steel is not adequate for a zero moment: it carries nothing',
    );
  });
}
