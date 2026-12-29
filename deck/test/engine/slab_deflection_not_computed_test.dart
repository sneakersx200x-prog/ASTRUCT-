// The slab's thickness verdict says what the app did, not only what the table
// said.
//
// The sentence used to read «the deflection calculation is not waived: Table
// 4-10 would need 180 mm». Every word of it is about the table. A reader took
// it to mean the calculation had run and the table had refused to excuse it -
// which is the opposite of the truth: `slab_deflection.dart` computes that
// number and nothing in the slab path calls it, so the deflection of a slab in
// this app is not calculated at all.
//
// "Not waived" is not "not computed". The beam says the honest version in its
// own assumption list (`beam_design.dart`: «no deflection number is claimed»);
// this file holds the slab to the same sentence, and holds the flag that says
// so, so a screen cannot print a verdict that reads like a result.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';

/// A one-way panel: the other span is well over twice this one, so the ratio
/// puts it in the one-way branch where the waiver is a thickness comparison and
/// not only a table that covers the type.
PanelResult _panel({required double thickness, required double span}) =>
    designOneWayPanel(
      spanM: span,
      otherSpanM: span * 2.5,
      wu: 12,
      fcu: 30,
      fy: 400,
      thickness: thickness,
      cover: 25,
      barDiameter: 12,
      continuity: 2,
      liveKnm2: 2.0,
      waiverRow: DeflectionTableRow.solid,
      teeFactor: 1.0,
      // cl 4-3-2's two declarations, declared here: this test is about the
      // thickness the table asks for, so the declarations are made and the
      // exemption is not refused for the other reason.
      ordinaryUse: true,
      finishesTolerate: true,
    );

void main() {
  test('an undeclared 4-3-2 declaration is not an answer, and no exemption', () {
    // The same panel that takes the exemption when both declarations are made,
    // with one of them unstated: cl 4-3-2 grants the exemption only where the
    // finishes tolerate the deflection and the use is ordinary, so an unstated
    // declaration is not a yes. The row names the one that is missing.
    final PanelResult declared = _panel(thickness: 160, span: 4.5);
    expect(declared.waiverApplies, isTrue,
        reason: 'the table covers this slab at this thickness');
    final PanelResult undeclared = designOneWayPanel(
      spanM: 4.5,
      otherSpanM: 11.25,
      wu: 12,
      fcu: 30,
      fy: 400,
      thickness: 160,
      cover: 25,
      barDiameter: 12,
      continuity: 2,
      liveKnm2: 2.0,
      waiverRow: DeflectionTableRow.solid,
      teeFactor: 1.0,
      ordinaryUse: true,
      finishesTolerate: null,
    );
    expect(undeclared.waiverApplies, isFalse,
        reason: 'one declaration unstated, so the calculation is not waived');
    expect(undeclared.waiverMissing, contains('finishes tolerate'));
    expect(undeclared.thicknessVerdict, contains('NOT COMPUTED'));
  });

  test('a slab the table does not waive says NOT COMPUTED, in those words', () {
    // A 6 m span needs a thick slab for Table 4-10; 120 mm is far under it.
    final p = _panel(thickness: 120, span: 6.0);
    expect(
      p.waiverApplies,
      isFalse,
      reason: 'the table does not reach this thickness at this span',
    );
    expect(
      p.thicknessVerdict,
      contains('NOT COMPUTED'),
      reason:
          'the verdict must say the calculation was not run, not only that the '
          'table did not waive it: «${p.thicknessVerdict}»',
    );
    expect(
      p.thicknessVerdict,
      contains('does not waive'),
      reason: 'and it still says why the waiver did not apply',
    );
    expect(
      p.deflectionComputed,
      isFalse,
      reason: 'the flag a screen reads: nothing computed it',
    );
  });

  test('a waived slab does not claim a number either', () {
    // Well over the table's thickness for a 4 m span.
    final p = _panel(thickness: 300, span: 4.0);
    expect(p.waiverApplies, isTrue);
    expect(
      p.thicknessVerdict,
      contains('EXEMPT'),
      reason:
          'the row says the deflection is exempt, which is the table '
          'waiving the calculation - not a pass and not a computed number',
    );
    expect(
      p.thicknessVerdict,
      contains('waives the calculation'),
      reason: 'and it names what waived it',
    );
    expect(
      p.deflectionState,
      SlabDeflectionState.exempt,
      reason: 'an exemption is its own answer, not a pass',
    );
    expect(
      p.deflectionComputed,
      isFalse,
      reason:
          'a waived slab has no number because none is needed, not because '
          'one was computed',
    );
  });
}
