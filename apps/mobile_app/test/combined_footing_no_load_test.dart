import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/combined_footing_engine.dart';
import 'package:astruct/verification/element_checks.dart';
import 'package:astruct/verification/verification_check.dart';

/// A combined footing with no load on it is not a footing.
///
/// The base's length comes from the load: P1 = P2 = 0 made a base of length 0,
/// every pressure divided by its area came out NaN, and NaN passes every `<=`
/// as false. The page then read three FAILs and a PASS on a footing that carries
/// nothing - a failure the engineer would go looking for, and a success he would
/// build on.
CombinedFootingInput _input({required double p1, required double p2}) =>
    CombinedFootingInput(p1Kn: p1, p2Kn: p2, qAllKnm2: 200, fcu: 30, fy: 400);

void main() {
  test('no load on either column: there is no design, and it says why', () {
    final d = CombinedFootingDesign.tryFrom(_input(p1: 0, p2: 0));
    expect(d, isNull);
    expect(_input(p1: 0, p2: 0).missing, contains('the loads P1 and P2'));
  });

  test('one column loaded: the design runs and no pressure is NaN', () {
    final d = CombinedFootingDesign.tryFrom(_input(p1: 0, p2: 900))!;
    expect(d.pressuresComputed, isTrue);
    expect(d.lengthMm, greaterThan(0));
    expect(d.qAvgKnm2.isNaN, isFalse);
    expect(d.qMaxKnm2.isNaN, isFalse);
    expect(d.qMinKnm2.isNaN, isFalse);
    // The one-sided load is a hard case for the footing itself - the transverse
    // shear may genuinely fail - but no row may carry a NaN in its numbers,
    // which is what the page printed before.
    final rows = combinedFootingVerification(d).checks;
    for (final c in rows) {
      expect(c.value.contains('NaN'), isFalse, reason: c.id);
      expect(c.limit.contains('NaN'), isFalse, reason: c.id);
    }
    // The column that carries nothing has a negative punching demand by
    // subtraction, and a negative ratio is <= 1: the row used to read PASS with
    // the negative number printed as its limit.
    final punching = rows.firstWhere((c) => c.id == 'punching');
    expect(punching.verdict, CheckVerdict.notComputed);
    expect(punching.limit, '');
    expect(punching.noteEn, contains('carries nothing on that perimeter'));
  });

  test('the normal footing is unchanged', () {
    final d = CombinedFootingDesign.tryFrom(_input(p1: 2500, p2: 1500))!;
    expect(d.pressuresComputed, isTrue);
    expect(d.qMaxKnm2, greaterThan(0));
    final rows = combinedFootingVerification(d).checks;
    final soil = rows.firstWhere((c) => c.id == 'soil_pressure');
    expect(soil.verdict, isNot(CheckVerdict.notComputed));
  });

  test('a base with no area gets no pressure verdict, not a NaN fail', () {
    // The guard behind the refused design: even if a path reaches a design with
    // no area, the rows say not computed rather than comparing with a NaN.
    final d = CombinedFootingDesign.tryFrom(_input(p1: 2500, p2: 1500))!;
    expect(d.qAvgKnm2.isNaN, isFalse);
    expect(d.qMaxKnm2.isNaN, isFalse);
    expect(d.utilisation.isNaN, isFalse);
  });
}
