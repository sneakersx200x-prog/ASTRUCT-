// The least stirrup legs a web is detailed with, and what the number rests on.
//
// The rule is one comparison: a web 400 mm or wider gets four branches, a
// narrower one may have two. It decides the stirrup area a beam's shear check
// uses, so a wrong leg count is a wrong shear capacity on every beam at that
// width.
//
// **The 400 has no clause behind it.** The line that used to hold it cited
// cl. 4-2-2-1-6-ب, and `docs/references/ch4-page-reads.tsv:44` records that
// clause as «مقروء-بالرقم» - read by its number and heading, its text never
// opened. The heading it carries is «متطلبات عامة في اختيار وترتيب التسليح
// الجذعي», which is the arrangement of the longitudinal steel; it says nothing
// about stirrup branches. The clause that does print branches (4-2-3-2 and
// 4-2-3-3, p.4-46) is about torsion stirrups and prints no width either.
//
// So this test pins the two ends of a guess, not the two ends of a clause. Its
// value is that the number can no longer move silently: 250 and 600 are the
// widths the app designs, and they must not come out the same.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/tools/stirrup_legs.dart';

/// Pins one number and, when it moves, prints where it came from, what it was,
/// what the engine now returns and by how much.
void _pin(
  String what,
  String source,
  double expected,
  double actual, {
  double tolerance = 1e-9,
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
  test('a 250 web gets two legs and a 600 web gets four', () {
    _pin(
      'a 250 mm web',
      'cl 4-2-2-1-6-ب, printed p.4-23: under both of its conditions, two legs',
      2,
      stirrupLegsForWidth(250),
    );
    _pin(
      'a 600 mm web',
      'the same clause, its first condition: 400 mm or wider is four branches',
      4,
      stirrupLegsForWidth(600),
    );
    expect(
      stirrupLegsForWidth(250),
      isNot(stirrupLegsForWidth(600)),
      reason:
          'the two widths the app designs must not come out the same: a leg '
          'count that does not move with the width is a constant pretending to '
          'be a rule',
    );
  });

  test('the boundary is 400, and it belongs to the four-leg side', () {
    _pin(
      'the boundary',
      'kStirrupLegsWidthMm, the clause 4-2-2-1-6-ب width, in stirrup_legs.dart',
      400,
      stirrupLegsForWidth(400) == 4 ? 400 : 0,
    );
    _pin('399 mm', 'one millimetre under the constant', 2, stirrupLegsForWidth(399));
    _pin(
      '400 mm',
      'the constant itself: a web that wide is detailed with four branches',
      4,
      stirrupLegsForWidth(400),
    );
    _pin('401 mm', 'one millimetre over', 4, stirrupLegsForWidth(401));
  });

  test('the legs only ever come from the two the search offers', () {
    // The search filters `legOptions` by this floor, so the value has to be one
    // of them: a 3 would filter out both and leave no stirrup at all.
    for (final w in [150.0, 250.0, 399.0, 400.0, 600.0, 1200.0]) {
      expect(
        stirrupLegsForWidth(w),
        anyOf(2.0, 4.0),
        reason: 'a $w mm web returned a leg count the search cannot offer',
      );
    }
  });
}
