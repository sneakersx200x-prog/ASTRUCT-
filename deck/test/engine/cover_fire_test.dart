import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/covers/cover_inputs.dart';

/// جدول ٢-٢٥، ص.٢-٣٩: سمك الغطاء الخرساني للبلاطات عند ٢ ساعة.
///
/// The 2025 print reads, at 1, 1.5, 2, 3 and 4 hours:
///   siliceous  20, 25, 30, 40, 50 mm
///   carbonate or medium weight  20, 25, 30, 40, 40 mm
/// so at two hours **every** aggregate asks 30 mm, and the aggregate only
/// separates the row at four hours (50 against 40).
///
/// His workbook's Fire sheet is headed ECP 203-2018 and reads the carbonate
/// row 20, 20, 25, 30, 40 at 0.5, 1, 1.5, 2 and 3 hours, i.e. 25 mm at two
/// hours: the 2025 print raised it to 30. The 2025 number is the one this
/// test holds, and the sheet's is recorded here so nobody restores it.
void main() {
  double slabFire(AggregateType kind) => CoverInputs(
    aggregate: kind,
    fireHours: 2,
  ).fields.firstWhere((f) => f.key == 'slab').fireMinimumMm;

  test('two hours asks 30 mm of every aggregate', () {
    expect(slabFire(AggregateType.siliceous), 30);
    expect(slabFire(AggregateType.carbonate), 30);
    expect(slabFire(AggregateType.mediumWeight), 30);
  });

  test('the 2018 sheet value of 25 is not what this app prints', () {
    expect(slabFire(AggregateType.carbonate), isNot(25));
  });
}
