// cl. 4-3-2-3, p.4-70: "f_s shall not exceed the value given in Table (4-1)".
// Table (4-1), p.4-6, prints one stress: the grade of the steel, read by its
// own footnote as the yield or proof stress in N/mm2. So the cap is f_s <= f_y,
// and these tests pin both sides of it.
import 'package:astruct/engine/input/tools/crack_width.dart';
import 'package:flutter_test/flutter_test.dart';

CrackWidthInput input({required double fy, required double fS}) =>
    CrackWidthInput(
      section: ExposureSection.second,
      fcu: 30,
      fy: fy,
      bMm: 250,
      hMm: 600,
      coverMm: 40,
      barDiaMm: 16,
      barCount: 4,
      serviceMomentKnm: 120,
      igMm4: 250 * 600 * 600 * 600 / 12,
      ytMm: 300,
      crackingMomentKnm: 45,
      steelStressMpa: fS,
    );

void main() {
  test('a stress below the grade is used as it is', () {
    final below = crackWidth(input(fy: 420, fS: 250));
    expect(below.fSMpa, 250);
    expect(below.fSRawMpa, 250);
    // Same width as a run with no cap at all.
    final uncapped = crackWidth(input(fy: 700, fS: 250));
    expect(below.wkMm, closeTo(uncapped.wkMm, 1e-12));
  });

  test('a stress above the grade is computed at the grade', () {
    final over = crackWidth(input(fy: 420, fS: 600));
    expect(over.fSRawMpa, 600);
    expect(over.fSMpa, 420);
    expect(over.notes.any((String n) => n.contains('capped')), isTrue);

    // The capped width is exactly the width at f_s = f_y, and smaller than the
    // width the uncapped stress would have given: the cap is what keeps the
    // computed crack smaller than the real one from being reported.
    final atGrade = crackWidth(input(fy: 700, fS: 420));
    final uncapped = crackWidth(input(fy: 700, fS: 600));
    expect(over.wkMm, closeTo(atGrade.wkMm, 1e-12));
    expect(over.wkMm, lessThan(uncapped.wkMm));
  });

  test('a section with no grade refuses the cap instead of assuming one', () {
    final noGrade = crackWidth(input(fy: 0, fS: 600));
    expect(noGrade.fSMpa, 600);
  });

  test('the note names the table the clause names, and not the exposure one', () {
    final capped = crackWidth(input(fy: 420, fS: 600));
    final String notes = capped.notes.join(' | ');
    // p.4-70 sends f_s to Table (4-1). Table 4-11 is the exposure table on
    // p.4-68, which carries no stress at all: citing it was a reference to the
    // wrong table, and it read as though the page had been checked.
    expect(notes, contains('Table (4-1)'));
    expect(notes, isNot(contains('4-11')));
    expect(notes, contains('p.4-6'));
  });

  test('the cap prints the grade, and says the table carries no f_s value', () {
    final capped = crackWidth(input(fy: 420, fS: 600));
    final String notes = capped.notes.join(' | ');
    // The number on the row is the grade, which the page prints, and the
    // sentence says the table carries no stress value in this edition: the
    // reading is named as the app's, not presented as the page's.
    expect(notes, contains('420'));
    expect(notes, contains('no f_s value'));
    expect(capped.fSMpa, 420);
    // A stress inside the grade is left alone, and the note says the cap is the
    // grade rather than leaving the reader to guess where the ceiling came from.
    final inside = crackWidth(input(fy: 420, fS: 250));
    expect(inside.notes.join(' | '), contains('the grade'));
    expect(inside.fSMpa, 250);
  });

  test('the note says the ceiling does not bind at service loads', () {
    // The grade is an absolute ceiling, and f_s at service loads sits well
    // below it. A row that says "capped" and stops reads as a limit that bit;
    // the difference between a cap that binds and one that cannot is the
    // difference between a check and a reassurance.
    for (final double fS in <double>[250, 600]) {
      final String notes = crackWidth(input(fy: 420, fS: fS)).notes.join(' | ');
      expect(notes, contains('does not bind at service loads'),
          reason: 'the row says what the ceiling does, at f_s $fS');
      expect(notes, contains('no service-stress limit'),
          reason: 'and that this edition states none');
    }
  });
}
