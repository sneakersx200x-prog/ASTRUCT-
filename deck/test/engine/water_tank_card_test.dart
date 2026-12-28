// The tank's card, against the numbers the sheet prints.
//
// The sheet's own section is b x t = 1000 x 850 mm, M_w 280 kN.m, N_w 160 kN,
// f_cu 35, f_y 420, and its print reads f_ct = 2.51 against a limit of 2.54.
// Those two numbers are the test: every step below is worked by hand and the
// card has to land on them, so a change in a formula moves a number this file
// already holds.
import 'package:astruct/engine/design/misc/water_section_engine.dart';
import 'package:astruct/engine/input/tools/concrete_strength.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/source_ref.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the section the sheet prints: 2.51 against 2.54', () {
    // f_ctr = 0.6 sqrt(35) = 3.5496 N/mm2, Eq [4-71-b] p.4-61.
    final double fctr = fctrNmm2(fcu: 35, fy: 420);
    expect(fctr, closeTo(3.5496, 0.0001));

    // A = 1000 x 850 = 850 000 mm2, S = 1000 x 850^2 / 6 = 120 416 667 mm3.
    final ({double axial, double bending}) s = waterSectionStresses(
      bMm: 1000,
      tMm: 850,
      axialKn: 160,
      momentKnm: 280,
    );
    expect(s.axial, closeTo(0.1882, 0.0001)); // 160 000 / 850 000
    expect(s.bending, closeTo(2.3253, 0.0001)); // 280e6 / 120 416 667

    // t_v = 850 (1 + 0.1882/2.3253) = 918.8 mm, Eq [4-89] p.4-75.
    final double tv = waterEffectiveThickness(
      tMm: 850,
      axialStressNPerMm2: s.axial,
      bendingStressNPerMm2: s.bending,
    );
    expect(tv, closeTo(918.8, 0.1));
    // Above 600 mm table (4-16) p.4-75 gives 1.40.
    expect(waterEtaFromTable(tv), 1.40);

    final List<Check> checks = waterSectionChecks(
      fctrNPerMm2: fctr,
      axialStressNPerMm2: s.axial,
      bendingStressNPerMm2: s.bending,
      tMm: 850,
      providedSteelRatioPercent: 0.30,
    );

    // Demand 2.5135, limit 3.5496 / 1.40 = 2.5354: the sheet's 2.51 and 2.54.
    expect(checks[0].value, closeTo(2.5135, 0.0005));
    expect(checks[0].limit, closeTo(2.5354, 0.0005));
    expect(checks[0].verdict, CheckVerdict.pass);
    // 850 mm is past the 600 mm end of 4-3-2-7 item هـ, so rho_min is 0.30 %.
    expect(checks[1].limit, closeTo(0.30, 1e-9));
    expect(checks[1].verdict, CheckVerdict.pass);
  });

  test('a steel ratio below rho_min fails rather than reading as not computed', () {
    final List<Check> checks = waterSectionChecks(
      fctrNPerMm2: fctrNmm2(fcu: 35, fy: 420),
      axialStressNPerMm2: 0.1882,
      bendingStressNPerMm2: 2.3253,
      tMm: 850,
      providedSteelRatioPercent: 0.25,
    );
    expect(checks[1].verdict, CheckVerdict.fail);
    // And a section with no steel entered is not a failure.
    final List<Check> none = waterSectionChecks(
      fctrNPerMm2: fctrNmm2(fcu: 35, fy: 420),
      axialStressNPerMm2: 0.1882,
      bendingStressNPerMm2: 2.3253,
      tMm: 850,
    );
    expect(none[1].verdict, CheckVerdict.notComputed);
    expect(none[1].value, isNull);
  });

  test('the classification is the table\'s section 3, and the structure is office practice', () {
    // Table (4-11) p.4-68: water tanks sit in the third section, which is
    // inside the scope of 4-3-2-7 p.4-73 (sections 3 and 4).
    expect(kWaterTankExposureSection, 3);
    final List<WaterCardRow> rows = waterTankClassificationRows();
    expect(rows.length, 2);
    expect(rows[0].value, 3);
    expect(rows[0].verdict, isNull); // a statement, not a judgement
    // The 2025 code has no chapter for a tank as a structure: the row says so
    // with the code-silent verdict and an office source, not an invented clause.
    expect(rows[1].verdict, CheckVerdict.silent);
    expect(rows[1].source.kind, SourceKind.office);
  });
}
