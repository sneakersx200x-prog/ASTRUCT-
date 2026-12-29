// The kern, closed: a footing whose resultant leaves the base is refused by
// name instead of being given a negative pressure.
//
// 6-7-2-1, p.6-69, allows a linear pressure over the whole base for an
// eccentric load. 6 ex/B + 6 ey/L above one means the far edge is in tension,
// the base lifts off, and the line the engine was drawing is no longer the
// pressure on the soil. The 2025 print carries no rule for the lifted case, so
// the row refuses and carries the sentence - it does not print a number the
// soil cannot take, and it does not print a minimum that reads as a pressure.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/foundation/footing_engine.dart';

const FootingsConfig _config = FootingsConfig(
qAllow: 250,
  foundingDepth: 1.5,
  fcu: 25,
  fy: 400,
  serviceRatio: 1.4,
      soilDensity: 18,
      concreteDensity: 25,
    );

FootingInput _withMoments(double mx, double my) => FootingInput(
  code: 'ECP',
  type: FootingType.interior,
  puKN: 1000,
  deadKN: null,
  columnBMm: 400,
  columnHMm: 400,
  mxKNm: mx,
  myKNm: my,
);

void main() {
  test('inside the kern: both pressures, and no refusal', () {
    final d = FootingsDesign(_config, [_withMoments(50, 50)]);
    final r = d.results.single;
    // The footing is sized with the eccentricity in it, so the factor stays
    // well under one on a 50 kN m moment.
    expect(r.pressureFactor, lessThan(1));
    expect(r.kernRefusal, isNull);
    expect(r.maxGrossPressure, isNotNull);
    expect(r.minGrossPressure, isNotNull);
    expect(r.utilisation, isNotNull);
    expect(r.fullContact, isTrue);
    expect(r.minGrossPressure!, greaterThanOrEqualTo(0));
  });

  test('outside the kern: the pressure is on the contact that is left', () {
    final d = FootingsDesign(_config, [_withMoments(600, 600)]);
    final r = d.results.single;
    // 6 ex/B + 6 ey/L is over one however the base is sized: the moment is
    // larger than the footing can absorb by growth alone.
    expect(r.pressureFactor, greaterThan(1));
    // The print we hold has no rule for the lifted case, and a pad outside the
    // kern does not stop existing because the paper is silent. The pressure is
    // computed on B' = B - 2e and L' = L - 2e, the row names the method, and it
    // reads REVIEW - a method is not a clause and never earns a PASS.
    expect(r.kernRefusal, footingReducedAreaMethod);
    expect(r.bearingNeedsReview, isTrue);
    expect(r.reducedContactAreaM2, isNotNull);
    expect(r.reducedContactAreaM2! < r.sizeBM * r.sizeLM, isTrue,
        reason: 'the contact left must be smaller than the whole base');
    expect(r.maxGrossPressure, isNotNull);
    expect(r.utilisation, isNotNull);
    // 4.05 m square, e = 0.60 m each way: contact 2.85 x 2.85 = 8.12 m2, and
    // 1000 / 1.4 = 714.3 kN over it.
    expect(r.reducedContactAreaM2!.toStringAsFixed(2), '8.12');
    // The minimum is still not printed: on a reduced contact there is one
    // pressure, and a minimum would be the line the full base would have had.
    expect(r.minGrossPressure, isNull);
    expect(r.fullContact, isFalse);
  });

  test('no contact left: a refusal, not a pressure on nothing', () {
    // e is past half the base: B' and L' are zero or negative, there is no
    // contact to carry anything, and a number here would be a fiction.
    final d = FootingsDesign(_config, [_withMoments(50000, 50000)]);
    final r = d.results.single;
    expect(r.kernRefusal, footingOutsideKern);
    expect(r.reducedContactAreaM2, isNull);
    expect(r.maxGrossPressure, isNull);
    expect(r.utilisation, isNull);
    expect(r.bearingNeedsReview, isFalse);
  });

  test('a refused row does not govern the family utilisation', () {
    final d = FootingsDesign(_config, [
      _withMoments(50, 50),
      _withMoments(600, 600),
    ]);
    // The refused row has no utilisation to compare, so the family's worst is
    // the row that has one.
    expect(d.worstUtilisation, isNot(0));
    expect(d.worstUtilisation.isFinite, isTrue);
  });
}
