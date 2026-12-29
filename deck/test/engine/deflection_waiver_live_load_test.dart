// The waiver is a permission granted under a limit, and the limit needs the
// load he entered.
//
// Table (4-10) stops at 5 kN/m2, p. 4-65: above it the table does not apply and
// the deflection is calculated. `deflectionWaiver` carried `liveKnm2 = 2.0` as a
// default, and the one-way slab path called it with three arguments, so every
// panel was read against 2.0 whatever it carried: a slab on 6 kN/m2 was given an
// exemption the page refuses above 5, and the row printed a thickness verdict
// over a check that had not run.
//
// The same shape applies to the T-section factor of para (هـ) and to which row
// of the table the element belongs to: a default here is a value nobody stated
// deciding a verdict.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';

/// A one-way panel at [span] m carrying [live] kN/m2 of live load.
///
/// cl 4-3-2's two declarations are made by default here, because every case in
/// this file is about ONE other input - the live load, the section factor, the
/// table row - and a case that also left the declarations unstated would be
/// refused for that reason instead, and would test nothing about its own
/// subject. The one case that is about the declarations passes them as null.
PanelResult _panel({
  required double span,
  required double thickness,
  required double? live,
  double? teeFactor = 1.0,
  DeflectionTableRow row = DeflectionTableRow.solid,
  bool? ordinaryUse = true,
  bool? finishesTolerate = true,
}) => designOneWayPanel(
  spanM: span,
  otherSpanM: span * 2.5,
  wu: 12,
  fcu: 30,
  fy: 420,
  thickness: thickness,
  cover: 25,
  barDiameter: 12,
  continuity: 2,
  liveKnm2: live,
  waiverRow: row,
  teeFactor: teeFactor,
  ordinaryUse: ordinaryUse,
  finishesTolerate: finishesTolerate,
);

void main() {
  test('a slab on 6 kN/m2 of live load is not waived, at any thickness', () {
    // 4 m both ends continuous: the table asks 4000/31 = 129 mm, so 200 mm is
    // well over it. On the old default of 2.0 this panel was exempt. On the load
    // it actually carries it is outside the table, and the row has to say the
    // number is not there rather than let the thickness carry it.
    final p = _panel(span: 4.0, thickness: 200, live: 6.0);
    expect(
      p.waiverApplies,
      isFalse,
      reason: 'the table stops at 5 kN/m2: «${p.thicknessVerdict}»',
    );
    expect(p.thicknessVerdict, contains('NOT COMPUTED'));
    expect(p.thicknessVerdict, isNot(contains('EXEMPT')));
    expect(p.thicknessVerdict, contains('over 5 kN/m2'));
    expect(
      p.deflectionState,
      SlabDeflectionState.notComputed,
      reason: 'neither exempt nor computed, and a pass is not one of the three',
    );
    expect(p.deflectionComputed, isFalse);
  });

  test('the same panel on 4 kN/m2 is exempt, so the 6 was the difference', () {
    // The control. If this one failed too, the test above would prove nothing
    // about the live load: it would only show that no panel is ever waived.
    final p = _panel(span: 4.0, thickness: 200, live: 4.0);
    expect(p.waiverApplies, isTrue);
    expect(p.thicknessVerdict, contains('EXEMPT'));
  });

  test('a live load he has not entered is named, not filled in', () {
    final p = _panel(span: 4.0, thickness: 200, live: null);
    expect(p.waiverApplies, isFalse);
    expect(p.thicknessVerdict, contains('NOT COMPUTED'));
    expect(p.thicknessVerdict, contains('the live load'));
    expect(
      p.thicknessVerdict,
      contains('could not be read'),
      reason: 'a table nobody could read is not a table that said no',
    );
  });

  test('an unstated section factor is named too', () {
    final p = _panel(span: 4.0, thickness: 200, live: 2.0, teeFactor: null);
    expect(p.waiverApplies, isFalse);
    expect(p.thicknessVerdict, contains('para (هـ)'));
  });

  test('a ribbed slab is read against its own row, not the solid one', () {
    // Row (ب) prints 24 at both ends continuous where row (أ) prints 31: the
    // solid row would ask 4000/31 = 129 mm and waive a 150 mm ribbed slab the
    // page asks 4000/24 = 167 mm for.
    final solid = _panel(span: 4.0, thickness: 150, live: 2.0);
    final ribbed = _panel(
      span: 4.0,
      thickness: 150,
      live: 2.0,
      row: DeflectionTableRow.ribbedOrBuried,
    );
    expect(solid.waiverApplies, isTrue);
    expect(ribbed.waiverApplies, isFalse);
    expect(ribbed.waiverRequiredMm, closeTo(4000 / 24, 1e-9));
  });
}
