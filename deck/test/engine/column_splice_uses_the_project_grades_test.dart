// The splice a column bar is cut to is read from the project's two grades.
//
// The schedule computed it at `fy: 400, fcu: 30` written into the file while the
// rows beside it read `c.fcu` and `c.fy` from the project - one sheet at two
// grades, and the lap was the one on the app's. A project at f_cu 25 got a lap
// computed at 30, which is shorter than the clause asks, and the sheet said
// nothing about it.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/schedule/bar_schedules.dart';

void main() {
  test('a weaker concrete asks for a longer splice, and the project says which',
      () {
    final double at30 = columnSpliceMm(16, fcu: 30, fy: 400)!;
    final double at25 = columnSpliceMm(16, fcu: 25, fy: 400)!;
    // L_d grows as the concrete gets weaker, so the lap does too. A project at
    // 25 was being cut to the length of a project at 30.
    expect(at25, greaterThan(at30));
    // The note's own claim, kept: 1040 mm is this rule at f16, f_cu 30, f_y 400.
    expect(at30, 1040);
  });

  test('a grade nobody entered gives no length, not the app\'s', () {
    expect(columnSpliceMm(16, fcu: null, fy: 400), isNull);
    expect(columnSpliceMm(16, fcu: 30, fy: null), isNull);
    expect(columnSpliceMm(16, fcu: null, fy: null), isNull);
  });
}
