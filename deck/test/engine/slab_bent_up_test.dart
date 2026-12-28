// بند ٣'s bent-up bars in the schedule, and the top steel they may replace.
//
// The clause is read at 400 dpi from PDF 198 (printed 6-7): half the main steel
// may be BENT UP at a fifth of the clear span and run a quarter of the larger of
// the two spans into the next one. Bent up, not cut off - the bar arrives at the
// support as top steel, which is what the clause is for.
//
// The support requirement it is measured against comes from table 6-1 (printed
// 6-8, Eq [6-7c]): the hogging moment over a continuous support is the same
// magnitude as the sagging moment at mid-span, so the top area a support needs
// is the same as the bottom area the panel needs. The bent half is half of what
// the bottom line provides, so on a panel whose bottom line is sized by that
// requirement it covers half of it and the drawn top bars stay.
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
    // 10 @ 200 over the 6.00 m the bars run across: 31 bars, half bent up.
    expect(bent.number + straight.number, 31);
    expect(bent.number, 15, reason: 'half of 31, rounded down');
    // (5000 - 2 x 1000) + 2 x 1500 = 6000.
    expect(bent.cutMm, closeTo(6000, 1e-9));
    expect(straight.cutMm, closeTo(5825, 1e-9));
    expect(bent.ruleSource, contains('item 3'));
    expect(bent.rule, contains('bent up'));
  });

  test('the bent half covers half the support area, so the drawn top bars stay', () {
    final TwoWayDesign d = _design();
    // Table 6-1 at r = 1.2: alpha 0.45; a support moment of alpha w s^2 / 12.
    expect(d.mNegShort, closeTo(0.45 * 11.5 * 25 / 12, 0.01));
    expect(d.asNegShort, closeTo(267, 0.5),
        reason: 'an interior panel has a support moment; it used to be zero');
    expect(d.asPosShort, closeTo(d.asNegShort, 0.5),
        reason: 'Eq [6-7c] gives the support and the mid-span the same magnitude');
    final List<SlabBarRow> rows =
        slabBarSchedule(d, fcu: 25).whereType<SlabBarRow>().toList();
    final SlabBarRow b1 = rows.firstWhere(
        (SlabBarRow r) => r.mark == 'B1' && r.role.contains('bent up'));
    // 15 of the 31 bottom bars arrive at the support: half of 10 @ 200, which is
    // 196 mm2/m against 267 required. Half is not the whole, so B2 stays.
    final double bentArea = 10 * 10 * 3.14159265358979 / 4 * 1000 / 200 * 15 / 31;
    expect(bentArea, closeTo(190, 8));
    expect(bentArea, lessThan(d.asNegShort));
    final SlabBarRow b2 = rows.firstWhere((SlabBarRow r) => r.mark == 'B2');
    expect(b2.number, 62, reason: '31 bars at each of the two supports');
    expect(b2.rule, 'span/4 + 0.15 m past the support axis');
    expect(b1.number, 15);
  });

  test('where the bent half covers the whole support requirement the top bars go', () {
    // A 6.00 x 6.00 panel at 4 kN/m2 on 120 mm: the bottom line is the minimum
    // steel, 12 @ 200 = 393 mm2/m, and half of it - 190 mm2/m - is above the
    // 180 mm2/m the support needs, so the bent bars carry the support alone.
    final TwoWayDesign d = designTwoWaySolid(
      shortSpan: 6.0,
      longSpan: 6.0,
      wuKnm2: 4.0,
      wDeadKnm2: 3.0,
      wLiveKnm2: 1.0,
      fcu: 25,
      fy: 420,
      coverMm: 20,
      barMm: 12,
      shortContinuity: 2,
      longContinuity: 2,
      thicknessOverrideMm: 120,
      adjacentSpanMm: 6000,
    )!;
    expect(d.asNegShort, closeTo(180, 0.5), reason: 'the minimum steel governs');
    final List<SlabBarRow> rows =
        slabBarSchedule(d, fcu: 25).whereType<SlabBarRow>().toList();
    final SlabBarRow b2 = rows.firstWhere((SlabBarRow r) => r.mark == 'B2');
    expect(b2.number, 0);
    expect(b2.rule, contains('covered by the bent-up bars of item 3'));
    expect(b2.rule, contains('190 mm2/m at the support against 180 required'));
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
    expect(b1.first.number, 31);
  });
}
