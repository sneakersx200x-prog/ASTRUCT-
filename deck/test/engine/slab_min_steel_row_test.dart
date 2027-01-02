// The minimum-steel row, and the sentence that says which of the two governed.
//
// The row is a check now, not a printed number: it carries the floor as the
// required side and the steel the panel carries as the available side, and its
// note says which of the two decided the steel, with both numbers. The note is
// a dictionary key resolved when the row is printed, so the tab and the sheet
// print the same sentence - a sentence written in the engine would be a second
// copy, in a language the engine does not hold.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_clause_checks.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/input/text/language.dart';
import 'package:astruct/engine/results/check.dart';

TwoWayDesign _panel({
  required double shortSpan,
  required double longSpan,
  required double wu,
  required double wDead,
  required double wLive,
  required double thickness,
}) =>
    designTwoWaySolid(
      shortSpan: shortSpan,
      longSpan: longSpan,
      wuKnm2: wu,
      wDeadKnm2: wDead,
      wLiveKnm2: wLive,
      fcu: 30,
      fy: 400,
      coverMm: 20,
      barMm: 12,
      shortContinuity: 0,
      longContinuity: 0,
      thicknessOverrideMm: thickness,
    )!;

Check _row(TwoWayDesign d) =>
    slabClauseChecks(d).firstWhere((Check c) => c.id == 'slab_min_steel');

void main() {
  setUpAll(() => useLanguageForSession('ar'));

  test('the row carries the floor and the steel, and the moment governs', () {
    final TwoWayDesign d = _panel(shortSpan: 4, longSpan: 5, wu: 12, wDead: 9, wLive: 3, thickness: 140);
    final Check c = _row(d);

    expect(c.limit, closeTo(d.asMinPerMetreMm2, 1e-9),
        reason: 'the required side is the clause floor');
    expect(c.value, closeTo(d.asPosShort, 1e-9),
        reason: 'the available side is the steel the panel carries');
    expect(c.verdict, CheckVerdict.pass);
    expect(d.minGovernsShortPos, isFalse, reason: 'the fixture: the moment is the larger');
    expect(c.note(), contains('210'), reason: 'the floor is in the sentence');
    expect(c.note(), contains(d.flexureAsShortPos.toStringAsFixed(0)),
        reason: 'and the moment route number is beside it: "${c.note()}"');
    expect(c.note(), contains('زيادة على الحد الأدنى'),
        reason: 'the sentence says the steel is above the floor: "${c.note()}"');
  });

  test('a panel the floor governs says so, and says the steel is the floor', () {
    final TwoWayDesign d = _panel(shortSpan: 2, longSpan: 2, wu: 5, wDead: 4, wLive: 1, thickness: 200);
    final Check c = _row(d);

    expect(d.minGovernsShortPos, isTrue, reason: 'the fixture has to reach the floor');
    expect(c.note(), contains('هو الحاكم'),
        reason: 'the sentence names the floor as the one that decided: "${c.note()}"');
    expect(c.note(), contains('الحديد المسلّح هو الحد الأدنى نفسه'),
        reason: 'and says the steel IS the floor, so a reader who sees the two '
            'numbers match is not left doubting the arithmetic: "${c.note()}"');
  });
}
