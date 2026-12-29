import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/covers/cover_inputs.dart';

/// جدول ٢-٢٥، ص.٢-٣٩: سمك الغطاء الخرساني للبلاطات عند ٢ ساعة.
///
/// The 2025 print reads, at 1, 1.5, 2, 3 and 4 hours:
///   siliceous  20, 25, 30, 40, 50 mm
///   carbonate or medium weight  20, 20, 25, 30, 40 mm
/// The rows agree at one hour only; after it the siliceous row is one step
/// ahead, so every period after the first separates them: 1.5 h 25/20, 2 h
/// 30/25, 3 h 40/30, 4 h 50/40.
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

  test('two hours asks 30 mm of siliceous and 25 of the other two', () {
    expect(slabFire(AggregateType.siliceous), 30);
    expect(slabFire(AggregateType.carbonate), 25);
    expect(slabFire(AggregateType.mediumWeight), 25);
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
    // The two rows agree at one hour and nowhere else: at every period after it
    // the siliceous row is one step ahead of the carbonate row.
    final hours = [1.0, 1.5, 2.0, 3.0, 4.0];
    expect(at(AggregateType.siliceous, 1), at(AggregateType.carbonate, 1));
    for (final h in hours.skip(1)) {
      expect(at(AggregateType.siliceous, h),
          greaterThan(at(AggregateType.carbonate, h)),
          reason: 'at $h hours siliceous asks more cover than carbonate');
    }
    expect(at(AggregateType.carbonate, 1.5), at(AggregateType.mediumWeight, 1.5));
    expect([for (final h in hours) at(AggregateType.siliceous, h)],
        [20, 25, 30, 40, 50]);
    expect([for (final h in hours) at(AggregateType.carbonate, h)],
        [20, 20, 25, 30, 40]);
    // A period the table does not print claims nothing.
    expect(at(AggregateType.carbonate, 2.5), 0);
  });

  // جدول ٢-٢٦، ص.٢-٣٩: the bands are the width's own, and continuity picks the
  // row inside the band. At two hours: continuous 120 dash, 180 30 mm, 250 and
  // up 30 mm; simply supported 120 dash, 180 dash, 250 and up 35 mm. The simply
  // supported row asks five more than the continuous one from two hours on.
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
    expect(beamCover(300, false), 35);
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

    // A period the table does not print at all is not a refusal either: six
    // hours is outside the five columns the table carries, which is a gap in
    // the code's coverage, not a dash in the table.
    final off = CoverInputs(beamWidthMm: 200, fireHours: 6)
        .fields
        .firstWhere((f) => f.key == 'beam');
    expect(off.fireNotPermitted, isFalse);
    expect(off.fireValueTranscribed, isFalse);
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

  // The three fire tables read in full, every period, from
  // docs/references/cover-tables.tsv (pdf 67, printed 2-39, and pdf 69,
  // printed 2-41, read at 1200 dpi). The app carried one row of the beam table
  // and three of the column's, and a dash was the only thing the screen could
  // say about the rest.
  test('every period of the beam table is carried, by band and continuity', () {
    Map<double, double> beam(double width, bool continuous) => <double, double>{
      for (final double h in <double>[1, 1.5, 2, 3, 4])
        h: CoverInputs(
          beamWidthMm: width,
          beamContinuous: continuous,
          fireHours: h,
        ).fields.firstWhere((f) => f.key == 'beam').fireMinimumMm,
    };

    // Simply supported: 25 at one hour everywhere, and from two hours only the
    // 250 mm band carries a rating.
    expect(beam(150, false), <double, double>{1: 25, 1.5: 0, 2: 0, 3: 0, 4: 0});
    expect(beam(200, false), <double, double>{1: 25, 1.5: 25, 2: 0, 3: 0, 4: 0});
    expect(beam(300, false),
        <double, double>{1: 25, 1.5: 25, 2: 35, 3: 45, 4: 60});
    // Continuous: the 120 band reaches 1.5 h, the 180 band 2 h, the 250 band
    // all five.
    expect(beam(150, true), <double, double>{1: 25, 1.5: 25, 2: 0, 3: 0, 4: 0});
    expect(beam(200, true), <double, double>{1: 25, 1.5: 25, 2: 30, 3: 0, 4: 0});
    expect(beam(300, true),
        <double, double>{1: 25, 1.5: 25, 2: 30, 3: 40, 4: 50});
  });

  test('every period of the column table is carried, and the least dimension '
      'follows the aggregate', () {
    double columnCover(double h, AggregateType a) => CoverInputs(
          fireHours: h,
          aggregate: a,
        ).fields.firstWhere((f) => f.key == 'column').fireMinimumMm;

    expect(
        <double>[0.5, 1, 1.5, 2, 3, 4]
            .map((h) => columnCover(h, AggregateType.carbonate)),
        <double>[20, 25, 35, 40, 45, 50]);
    expect(columnCover(2, AggregateType.siliceous), 40); // one row, every aggregate

    double least(double h, AggregateType a) =>
        CoverInputs(fireHours: h, aggregate: a).columnMinimumLeastDimensionMm;
    expect(
        <double>[0.5, 1, 1.5, 2, 3, 4]
            .map((h) => least(h, AggregateType.carbonate)),
        <double>[200, 200, 250, 250, 300, 400]);
    expect(
        <double>[0.5, 1, 1.5, 2, 3, 4]
            .map((h) => least(h, AggregateType.siliceous)),
        <double>[200, 200, 250, 300, 400, 450]);
  });

  // The note under جدول ٢-٢٥: 100 mm carries one to two hours, 150 mm carries
  // three to four. The app read the note as "from two hours, 150", and refused
  // a 140 mm slab at two hours that the table lets carry the period.
  test('the slab thickness note puts two hours in the 100 mm band', () {
    double least(double h) => CoverInputs(fireHours: h).slabMinimumThicknessMm;
    expect(<double>[1, 1.5, 2].map(least), <double>[100, 100, 100]);
    expect(<double>[3, 4].map(least), <double>[150, 150]);
    expect(CoverInputs(fireHours: 2, slabThicknessMm: 140).slabThicknessOk,
        isTrue);
  });
}
