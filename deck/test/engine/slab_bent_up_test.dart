// بند ٣'s bent-up bars in the schedule, and the top steel they may replace.
//
// The clause is read at 400 dpi from PDF 198 (printed 6-7): half the main steel
// may be BENT UP at a fifth of the clear span and run a quarter of the larger of
// the two spans into the next one. Bent up, not cut off - the bar arrives at the
// support as top steel, which is what the clause is for.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_schedule.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

TwoWayDesign _design({double adjacent = 5000}) => designTwoWaySolid(
      shortSpan: 5.0,
      longSpan: 6.0,
      wuKnm2: 11.5,
      wDeadKnm2: 8.5,
      wLiveKnm2: 2.0,
      fcu: 25,
      fy: 420,
      coverMm: 20,
      barMm: 10,
      shortContinuity: 2,
      longContinuity: 2,
      thicknessOverrideMm: 140,
      adjacentSpanMm: adjacent,
    )!;

void main() {
  test('half the bottom bars are bent up when the clause permits it', () {
    final TwoWayDesign d = _design();
    expect(d.curtailment!.permitted, isTrue);
    final List<SlabBarRow> rows =
        slabBarSchedule(d, fcu: 25).whereType<SlabBarRow>().toList();
    final List<SlabBarRow> b1 = rows.where((SlabBarRow r) => r.mark == 'B1').toList();
    expect(b1.length, 2, reason: 'the bent half and the straight half');
    final SlabBarRow bent =
        b1.firstWhere((SlabBarRow r) => r.role.contains('bent up'));
    final SlabBarRow straight =
        b1.firstWhere((SlabBarRow r) => !r.role.contains('bent up'));
    expect(bent.number + straight.number, 43);
    expect(bent.number, 21, reason: 'half of 43, rounded down');
    // (5000 - 2 x 1000) + 2 x 1500 = 6000.
    expect(bent.cutMm, closeTo(6000, 1e-9));
    expect(straight.cutMm, closeTo(5825, 1e-9));
    expect(bent.ruleSource, contains('item 3'));
    expect(bent.rule, contains('bent up'));
  });

  test('the bent bars replace the top steel where they cover the requirement', () {
    final TwoWayDesign d = _design();
    // Table 6-1 at r = 1.2: alpha 0.45; a support moment of alpha w s^2 / 12.
    expect(d.mNegShort, closeTo(0.45 * 11.5 * 25 / 12, 0.01));
    expect(d.asNegShort, greaterThan(0),
        reason: 'an interior panel has a support moment; it used to be zero');
    final List<SlabBarRow> rows =
        slabBarSchedule(d, fcu: 25).whereType<SlabBarRow>().toList();
    final SlabBarRow b2 = rows.firstWhere((SlabBarRow r) => r.mark == 'B2');
    // Half the bottom steel is 10 @ 125 -> 314 mm2/m at the support, against
    // 267 required, so the bent bars carry it and the separate top bars go.
    expect(b2.number, 0);
    expect(b2.rule, contains('covered by the bent-up bars'));
  });

  test('a span simply supported at both ends has no support moment, and the top bars stay',
      () {
    final TwoWayDesign d = designTwoWaySolid(
      shortSpan: 5.0,
      longSpan: 6.0,
      wuKnm2: 11.5,
      wDeadKnm2: 8.5,
      wLiveKnm2: 2.0,
      fcu: 25,
      fy: 420,
      coverMm: 20,
      barMm: 10,
      shortContinuity: 0,
      longContinuity: 0,
      thicknessOverrideMm: 140,
      adjacentSpanMm: 5000,
    )!;
    expect(d.mNegShort, 0);
    expect(d.asNegShort, 0);
    final List<SlabBarRow> rows =
        slabBarSchedule(d, fcu: 25).whereType<SlabBarRow>().toList();
    final SlabBarRow b2 = rows.firstWhere((SlabBarRow r) => r.mark == 'B2');
    expect(b2.number, greaterThan(0),
        reason: 'a zero requirement here is a real zero - no continuity, no '
            'support moment - and the top bars are his sheet rule, not a replacement');
  });

  test('no clause, no bent bars: the bottom line is one row again', () {
    final TwoWayDesign d = _design(adjacent: 7000);
    expect(d.curtailment!.permitted, isFalse);
    final List<SlabBarRow> b1 = slabBarSchedule(d, fcu: 25)
        .whereType<SlabBarRow>()
        .where((SlabBarRow r) => r.mark == 'B1')
        .toList();
    expect(b1.length, 1);
    expect(b1.first.number, 43);
  });
}
