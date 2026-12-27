// cl 6-7-1 sizes a footing: 300 mm, the smaller column side, punching and
// shear. cl 4-2-5-1-ج sizes the BAR. The thickness carried the bar's 40 phi as
// a fourth term and made a 450 mm pad 714 mm, which shortened every column and
// put 12.3 kN under the building's loads. The bar's answer is the bent dowel's
// tail, and these two cases pin both halves of that: a pad where the minimum
// governs and the dowel is bent, and a pad where punching governs.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/footings_project.dart';

import 'full_project_fixture.dart';

void main() {
  setUp(installFullProject);
  tearDown(clearFullProject);

  test('a 450 mm pad is not made 714 mm for a bar: the dowel is bent', () {
    final d = FootingsProject.shared.design();
    final c1 = d.results.firstWhere((r) => r.code == 'C1');
    expect(c1.thicknessMm, 450);
    expect(c1.thicknessGoverns, 'minimum');
    // The straight 40 phi is NOT met, and nothing may read it as met.
    expect(c1.anchorageSatisfied, isFalse);
    expect(c1.dowelTailMm, 264);
    expect(c1.dowelBent, isTrue);
    expect(d.maxThicknessMm, lessThanOrEqualTo(550));
  });

  test('punching, not the dowel, is what makes a pad thicker', () {
    final row = FootingsProject.shared.columns.first;
    row.puKN = 6000;
    final d = FootingsProject.shared.design();
    final c1 = d.results.firstWhere((r) => r.code == 'C1');
    expect(c1.thicknessMm, greaterThan(550));
    expect(c1.thicknessGoverns, anyOf('punching', 'shear', 'flexure'));
  });
}
