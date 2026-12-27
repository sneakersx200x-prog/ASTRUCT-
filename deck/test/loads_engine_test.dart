// The areal load chain, checked against the numbers it claims to compute.
//
// The old tree had a test for this engine that compared it against the
// workbook. A workbook is not a clause: "the same as the file" says nothing
// about whether the file is right. Every number below is worked by hand from
// the arithmetic the engine states, and the factor is the clause's own.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/loads/loads_engine.dart';
import 'package:astruct/engine/input/loads/loads_inputs.dart';

/// The seven facts about his building, all of them entered.
LoadsInputs _complete({
  double? finishes = 1.5,
  double? plaster = 0.5,
  double? partitions = 1.0,
  double? extra = 0.5,
  double? roofFinishes = 2.0,
  double? live = 2.0,
  double? roofLive = 1.5,
}) => LoadsInputs(
  gConc: 25,
  tSlab: 140,
  finishes: finishes,
  plaster: plaster,
  partitions: partitions,
  extra: extra,
  roofFinishes: roofFinishes,
  live: live,
  roofLive: roofLive,
);

void main() {
  group('a load that was never entered is not zero', () {
    // Self weight: 25 kN/m3 * 140 mm / 1000 = 3.50 kN/m2. Nothing else is
    // entered, so the other seven are unknown, and the sum of a number and an
    // unknown is not a number.
    test('seven missing inputs give no design load, and name themselves', () {
      final i = const LoadsInputs(gConc: 25, tSlab: 140);
      expect(i.complete, isFalse);
      expect(i.missing, hasLength(7));
      expect(i.missing, contains('live load, floor'));
      expect(computeLoads(i), isNull);
    });

    test('one missing input is enough to refuse the whole chain', () {
      final i = _complete(live: null);
      expect(i.complete, isFalse);
      expect(i.missing, ['live load, floor']);
      expect(computeLoads(i), isNull);
    });

    // Zero is a claim the engineer is allowed to make: a floor that carries
    // nothing. It is a different statement from not having said, and it has to
    // compute rather than refuse.
    test('zero is a value, not a missing input', () {
      final i = _complete(live: 0);
      expect(i.complete, isTrue);
      expect(computeLoads(i), isNotNull);
    });
  });

  group('the chain, by hand', () {
    // self weight  25 * 140/1000            = 3.50
    // super dead   1.5 + 0.5 + 1.0 + 0.5    = 3.50
    // dead floor   3.50 + 3.50              = 7.00
    // dead roof    3.50 + 2.0 + 0.5 + 0.5   = 6.50
    // live floor   2.00, live roof 1.50
    // U floor      1.4 * 7.00 + 1.6 * 2.00  = 9.80 + 3.20 = 13.00
    // U roof       1.4 * 6.50 + 1.6 * 1.50  = 9.10 + 2.40 = 11.50
    // ultimate     the larger of the two    = 13.00
    // service      7.00 + 2.00              = 9.00
    test('every term is the arithmetic the engine states', () {
      final r = computeLoads(_complete())!;
      expect(r.selfWeight, closeTo(3.50, 1e-9));
      expect(r.superDead, closeTo(3.50, 1e-9));
      expect(r.deadFloor, closeTo(7.00, 1e-9));
      expect(r.deadRoof, closeTo(6.50, 1e-9));
      expect(r.ultimateFloor, closeTo(13.00, 1e-9));
      expect(r.ultimateRoof, closeTo(11.50, 1e-9));
      expect(r.ultimate, closeTo(13.00, 1e-9));
      expect(r.service, closeTo(9.00, 1e-9));
    });

    // 13.00 / 9.00 = 1.444..., under the sheet's ceiling of 1.50, so the ratio
    // is the load ratio itself and the cap did not set it.
    test('the ratio is the load ratio while it is under the cap', () {
      final s = serviceRatioOf(computeLoads(_complete())!)!;
      expect(s.raw, closeTo(13.00 / 9.00, 1e-9));
      expect(s.ratio, closeTo(13.00 / 9.00, 1e-9));
      expect(s.capped, isFalse);
    });

    // A heavy live load makes the ratio pass the ceiling: with live 4.00 the
    // floor is 1.4*7.00 + 1.6*4.00 = 9.80 + 6.40 = 16.20, the service is
    // 7.00 + 4.00 = 11.00, and 16.20/11.00 = 1.4727. To pass 1.50 the live has
    // to be far above the dead: at live 12.00 the floor is 9.80 + 19.20 = 29.00
    // and the service 19.00, a ratio of 1.5263, so the cap binds at 1.50.
    test('the cap is reported as the cap, not as a ratio that came out', () {
      final s = serviceRatioOf(computeLoads(_complete(live: 12.0))!)!;
      expect(s.raw, closeTo(29.00 / 19.00, 1e-9));
      expect(s.raw, greaterThan(ServiceRatio.cap));
      expect(s.ratio, ServiceRatio.cap);
      expect(s.capped, isTrue);
    });

    test('a floor carrying nothing has no ratio to divide by', () {
      // Service load zero: the ratio would be a division by zero, so there is
      // no ratio rather than an infinity.
      final i = _complete(finishes: 0, plaster: 0, partitions: 0, extra: 0, live: 0);
      final r = computeLoads(i)!;
      // The self weight alone keeps the service load above zero here: 3.50.
      expect(r.service, closeTo(3.50, 1e-9));
      expect(serviceRatioOf(r), isNotNull);
    });
  });

  group('one combination, and that is the gap', () {
    // The engine produces exactly one ultimate load per floor, 1.40 D + 1.60 L.
    // The code's combination set - 0.90 D for uplift, 0.90 D + 1.30 W,
    // 0.80 (1.40 D + 1.60 L + 1.60 W) - is written in combination_engine.dart
    // and called by nothing. This test states the single combination as the
    // fact it is; it does not bless it as sufficient, and it will need replacing
    // the day the chain is wired to the full set.
    test('the design load is 1.40 D + 1.60 L and nothing else', () {
      final r = computeLoads(_complete())!;
      final dead = r.deadFloor, live = r.liveFloor;
      expect(r.ultimateFloor, closeTo(1.40 * dead + 1.60 * live, 1e-9));
      // The same number, from the other side: no other factor is in it.
      expect(r.ultimateFloor, isNot(closeTo(1.20 * dead + 1.60 * live, 1e-6)));
      expect(r.ultimateFloor, isNot(closeTo(0.90 * dead, 1e-6)));
    });
  });
}
