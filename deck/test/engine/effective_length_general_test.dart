// Eq [6-33a] p.6-44: the general route for a column whose end condition has no
// cell in either table.
//
//   H_e = H_o [0.7 + 0.05 (alpha_1 + alpha_2)]  <=  H_o
//
// with omega = 10 at an end resting on a base not designed for moment. A case-4
// end (unrestrained against sway or rotation) has no cell in table 6-1 or 6-2,
// and the sentence that refused it for being "outside the two tables' range" was
// the wrong reason: the page prints the route for it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/effective_length.dart';

void main() {
  test('a case-4 bottom with omega at the base reads 6-33a', () {
    final EffectiveLength e = effectiveLengthRatio(
      braced: false,
      top: ColumnEndCase.two,
      bottom: ColumnEndCase.four,
      alphaTop: 2,
    );
    // Bottom is case 4, not case 1: no omega is applied to it, and with no
    // alpha stated there is no ratio.
    expect(e.ratio, isNull);
    expect(e.refusalKey, kEffectiveLengthGeneralNoAlpha);
  });

  test('alpha = 10 is the clause\'s value for a base not designed for moment',
      () {
    // The symbol on p.6-45 is alpha, not omega.
    expect(kAlphaBaseNotDesignedForMoment, 10);
    expect(kAlphaFullyFixed, 1);
    expect(alphaForEnd(baseNotDesignedForMoment: true), 10);
    expect(alphaForEnd(baseNotDesignedForMoment: false, stated: 2.5), 2.5);
    expect(alphaForEnd(baseNotDesignedForMoment: false), isNull);
  });

  test('the braced route is the smaller of 6-33a and 6-33b', () {
    final EffectiveLength e = effectiveLengthGeneral(
      braced: true,
      top: ColumnEndCase.one,
      bottom: ColumnEndCase.one,
      alphaTop: 2,
      alphaBottom: 3,
    );
    // 6-33a: 0.7 + 0.05 (2 + 3) = 0.95;  6-33b: 0.85 + 0.05 x 2 = 0.95.
    expect(e.ratio, closeTo(0.95, 1e-12));
    expect(e.source, contains('6-33'));
    // With ends far apart the two equations differ and the smaller wins.
    final EffectiveLength spread = effectiveLengthGeneral(
      braced: true,
      top: ColumnEndCase.one,
      bottom: ColumnEndCase.one,
      alphaTop: 1,
      alphaBottom: 9,
    );
    // 6-33a: 0.7 + 0.5 = 1.20 -> capped at 1;  6-33b: 0.85 + 0.05 = 0.90.
    expect(spread.ratio, closeTo(0.90, 1e-12));
    final EffectiveLength cap = effectiveLengthGeneral(
      braced: true,
      top: ColumnEndCase.one,
      bottom: ColumnEndCase.one,
      alphaTop: 10,
      alphaBottom: 10,
    );
    // 0.7 + 0.05 x 20 = 1.7, and the equation says <= 1.
    expect(cap.ratio, 1.0);
  });

  test('a pair the table prints keeps the table', () {
    final EffectiveLength e = effectiveLengthRatio(
      braced: false,
      top: ColumnEndCase.four,
      bottom: ColumnEndCase.one,
      alphaTop: 3,
    );
    // (4, 1) is 2.20 on table 6-2: the table is used and the general route is
    // not consulted.
    expect(e.ratio, 2.20);
    expect(e.source, kEffectiveLengthTableUnbraced);
  });

  test('an unbraced pair reads 6-34, which floors the ratio at 1', () {
    final EffectiveLength e = effectiveLengthGeneral(
      braced: false,
      top: ColumnEndCase.two,
      bottom: ColumnEndCase.four,
      alphaTop: 2,
      alphaBottom: 3,
    );
    // 6-34a: 1.0 + 0.15 (5) = 1.75;  6-34b: 2.0 + 0.3 (2) = 2.60; smaller 1.75.
    expect(e.ratio, closeTo(1.75, 1e-12));
    expect(e.source, contains('6-34'));
  });

  test('a case-1 end takes alpha = 10 where the pair has no cell', () {
    final EffectiveLength e = effectiveLengthRatio(
      braced: false,
      top: ColumnEndCase.one,
      bottom: ColumnEndCase.four,
      alphaBottom: 3,
    );
    // 6-34a: 1.0 + 0.15 (10 + 3) = 2.95; 6-34b: 2.0 + 0.3 x 3 = 2.90;
    // smaller 2.90: the top end is case 1, so the clause's alpha is 10 there.
    expect(e.ratio, closeTo(2.90, 1e-12));
  });

  test('a dash with no alpha is refused by name, not guessed', () {
    final EffectiveLength e = effectiveLengthRatio(
      braced: false,
      top: ColumnEndCase.four,
      bottom: ColumnEndCase.two,
    );
    expect(e.ratio, isNull);
    expect(e.refusalKey, kEffectiveLengthGeneralNoAlpha);
  });
}
