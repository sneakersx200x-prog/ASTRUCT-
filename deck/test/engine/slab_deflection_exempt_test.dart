// The exemption is a state of the panel, and the row has to be able to say it.
//
// `slab_deflection_check.dart` builds the row and `slab_clause_checks` adds it
// for every panel, so the row is what the dashboard, the assistant and the
// report print. It had no branch for the exemption: a panel the span/depth rule
// covers came out NOT COMPUTED, with a fill-in naming the panel's inputs - a
// demand for numbers that would change nothing, because the code asks for no
// calculation at all.
//
// `slab_deflection_row_test.dart` already holds the row through
// `slabClauseChecks` (a panel with no sustained share says NOT COMPUTED) and the
// layout's waiver. What is tested here is the third state, and the two numbers
// a computed row prints beside its verdict.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_deflection_check.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/results/check.dart';

TwoWayDesign _panel({
  double shortSpan = 5.0,
  double longSpan = 5.0,
  double? sustainedLiveFraction,
  double? zeta1,
  double? zeta2,
  bool stiffnessChecked = true,
}) {
  final d = designTwoWaySolid(
    shortSpan: shortSpan,
    longSpan: longSpan,
    wuKnm2: 12.853,
    wDeadKnm2: 6.895,
    wLiveKnm2: 2.0,
    fcu: 30,
    fy: 400,
    coverMm: 20,
    barMm: 10,
    shortContinuity: 2,
    longContinuity: 2,
    sustainedLiveFraction: sustainedLiveFraction,
    zeta1: zeta1,
    zeta2: zeta2,
    stiffnessChecked: stiffnessChecked,
  );
  expect(d, isNotNull, reason: 'the panel should design');
  return d!;
}

void main() {
  test('an exempt panel is NOT APPLICABLE, and it asks for no input', () {
    final TwoWayDesign d = _panel();
    expect(
      d.deflectionState,
      SlabDeflectionState.exempt,
      reason: 'a 5 m panel is inside the span/depth rule',
    );
    final Check row = slabDeflectionCheck(design: d, elementId: 'S1');
    expect(row.id, 'deflection');
    expect(row.elementId, 'S1');
    expect(
      row.verdict,
      CheckVerdict.notApplicable,
      reason: 'the code exempted the panel: not a pass, and nothing measured',
    );
    expect(row.noteEn, contains('exempt'));
    expect(
      row.fillInEn,
      isEmpty,
      reason: 'nothing is missing - the rule exempts the panel',
    );
  });

  test('a computed panel carries the sum, its limit, and a verdict on them', () {
    final TwoWayDesign d = _panel(
      shortSpan: 7.0,
      longSpan: 7.0,
      sustainedLiveFraction: 0.3,
      zeta1: 2.0,
      zeta2: 1.4,
    );
    expect(
      d.deflectionState,
      SlabDeflectionState.computed,
      reason: 'with the sustained share and both duration factors entered the '
          'whole calculation runs',
    );
    final Check row = slabDeflectionCheck(design: d);
    expect(row.value, isNotNull);
    expect(row.limit, isNotNull);
    expect(row.value! > 0, isTrue);
    expect(row.limit! > 0, isTrue);
    expect(row.valueText, endsWith('mm'));
    expect(row.limitText, endsWith('mm'));
    expect(
      row.verdict,
      anyOf(CheckVerdict.pass, CheckVerdict.fail),
      reason: 'a computed row is compared, so it is a pass or a failure',
    );
    expect(
      row.verdict == CheckVerdict.pass,
      row.value! <= row.limit!,
      reason: 'the verdict has to agree with the two numbers it is printed '
          'beside',
    );
  });
}
