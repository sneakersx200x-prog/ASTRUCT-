import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/covers/cover_inputs.dart';

/// جدول ٢-٢٥، ص.٢-٣٩: سمك الغطاء الخرساني للبلاطات عند ٢ ساعة.
///
/// The 2025 print reads, at 1, 1.5, 2, 3 and 4 hours:
///   siliceous  20, 25, 30, 40, 50 mm
///   carbonate or medium weight  20, 20, 25, 30, 40 mm
/// so at two hours **every** aggregate asks 30 mm, and the two rows separate at
/// 1.5 hours (25 against 20) and at four (50 against 40).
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

  // The two rows agree at 1, 2 and 3 hours and separate at 1.5 and at four, so a
  // test that reads two hours alone never sees the difference between them.
  test('1.5 and 4 hours are where the aggregate separates the row', () {
    double at(AggregateType kind, double hours) => CoverInputs(
      aggregate: kind,
      fireHours: hours,
    ).fields.firstWhere((f) => f.key == 'slab').fireMinimumMm;

    expect(at(AggregateType.siliceous, 4), 50);
    expect(at(AggregateType.carbonate, 4), 40);
    expect(at(AggregateType.mediumWeight, 4), 40);
    // And down the rest of the row, both aggregates together.
    for (final h in [1.0, 2.0, 3.0]) {
      final siliceous = at(AggregateType.siliceous, h);
      expect(at(AggregateType.carbonate, h), siliceous,
          reason: 'at $h hours the two rows print the same cover');
    }
    expect(at(AggregateType.siliceous, 1.5), 25);
    expect(at(AggregateType.carbonate, 1.5), 20);
    expect(at(AggregateType.mediumWeight, 1.5), 20);
    expect([for (final h in [1.0, 1.5, 2.0, 3.0, 4.0]) at(AggregateType.siliceous, h)],
        [20, 25, 30, 40, 50]);
    expect([for (final h in [1.0, 1.5, 2.0, 3.0, 4.0]) at(AggregateType.carbonate, h)],
        [20, 20, 25, 30, 40]);
    // A period the table does not print claims nothing.
    expect(at(AggregateType.carbonate, 2.5), 0);
  });

  // جدول ٢-٢٦، ص.٢-٣٩: the bands are the width's own, and continuity picks the
  // row inside the band. At two hours: continuous 120 dash, 180 30 mm, 250 and
  // up 30 mm; simply supported 120 dash, 180 dash, 250 and up 30 mm.
  test('a beam reaches two hours only in the band and row that print it', () {
    double beamCover(double width, bool continuous) => CoverInputs(
      beamWidthMm: width,
      beamContinuous: continuous,
      fireHours: 2,
    ).fields.firstWhere((f) => f.key == 'beam').fireMinimumMm;

    expect(beamCover(150, true), 0); // 120 band, dash at 2 h
    expect(beamCover(200, true), 30); // 180 band, continuous row prints 30
    expect(beamCover(200, false), 0); // 180 band, simply supported prints a dash
    expect(beamCover(300, true), 30);
    expect(beamCover(300, false), 30);
  });

  // A dash in جدول ٢-٢٦ is not a missing number, it is a refusal: the section
  // and the period are not a combination the table permits. A verdict of its
  // own, so a screen can say so instead of printing a larger cover.
  test('a dash is a verdict, not a zero', () {
    CoverField beam(double width, bool continuous) => CoverInputs(
      beamWidthMm: width,
      beamContinuous: continuous,
      fireHours: 2,
    ).fields.firstWhere((f) => f.key == 'beam');

    final refused = beam(200, false);
    expect(refused.fireNotPermitted, isTrue);
    expect(refused.fireApplies, isFalse);
    expect(refused.fireMinimumMm, 0);

    final allowed = beam(200, true);
    expect(allowed.fireNotPermitted, isFalse);
    expect(allowed.fireApplies, isTrue);
    expect(allowed.fireMinimumMm, 30);

    // A period the table does not print at all is not a refusal either.
    final off = CoverInputs(beamWidthMm: 200, fireHours: 3)
        .fields
        .firstWhere((f) => f.key == 'beam');
    expect(off.fireNotPermitted, isFalse);
  });

  // The screen used to read the beam cover the engineer typed as the fire
  // requirement, so the tables never reached the card. The engine now answers
  // for the members the project holds, and this pins the number it gives.
  test('the governing fire cover comes from the tables, not the entered value', () {
    const entered = CoverInputs(slabMm: 20, beamMm: 25, columnMm: 25);
    expect(entered.governingFireMinimumMm, 40); // the column row asks 40 at 2 h
    expect(entered.beamMm, 25); // what was typed, and not the requirement
    expect(entered.anyFireNotPermitted, isFalse);
    // No period entered is not a two-hour building.
    expect(const CoverInputs(fireHours: 0).governingFireMinimumMm, 0);
  });
}
