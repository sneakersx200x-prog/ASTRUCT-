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

  test('omega = 10 is the clause\'s value for a base not designed for moment',
      () {
    expect(kOmegaBaseNotForMoment, 10);
    expect(alphaForEnd(baseNotDesignedForMoment: true), 10);
    expect(alphaForEnd(baseNotDesignedForMoment: false, stated: 2.5), 2.5);
    expect(alphaForEnd(baseNotDesignedForMoment: false), isNull);
  });

  test('the ratio follows the printed equation, capped at 1', () {
    final EffectiveLength e = effectiveLengthGeneral(
      braced: true,
      top: ColumnEndCase.one,
      bottom: ColumnEndCase.one,
      alphaTop: 2,
      alphaBottom: 3,
    );
    // 0.7 + 0.05 (2 + 3) = 0.95
    expect(e.ratio, closeTo(0.95, 1e-12));
    expect(e.source, contains('6-33a'));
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

  test('a case-1 end takes omega = 10 where the pair has no cell', () {
    final EffectiveLength e = effectiveLengthRatio(
      braced: false,
      top: ColumnEndCase.one,
      bottom: ColumnEndCase.four,
      alphaBottom: 3,
    );
    // 0.7 + 0.05 (10 + 3) = 1.35, capped at 1: the top end is case 1, so the
    // clause's omega is its alpha and the stated 2 is not used there.
    expect(e.ratio, 1.0);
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
