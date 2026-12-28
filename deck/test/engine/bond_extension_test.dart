// بند ٢، ص.٦-٧ (PDF ١٩٨) من 6-2-1-2-3 «التسليح»:
//
//   «يتم رص أسياخ التسليح بحيث تغطى كافة مناطق الشد، وتمتد بعد نهايتها لمسافة
//    تساوي الطول اللازم للرباط طبقا للبند (٤-٢-٥).»
//
// The page prints the cross-reference as ٥-٢-٤, every group reversed, so the
// clause it points at is 4-2-5. These tests hold the un-reversed number, the two
// extensions (Ld straight, 0.75 Ld hooked), and the schedule's own rows against
// them - a bar that stops at the support face has to fail.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_bond_extension.dart';
import 'package:astruct/engine/design/slab/slab_schedule.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';
import 'package:astruct/engine/input/tools/development_length.dart';

TwoWayDesign _design() => designTwoWaySolid(
  shortSpan: 4.0,
  longSpan: 5.0,
  wuKnm2: 12.5,
  wLiveKnm2: 3.0,
  wDeadKnm2: 6.5,
  fcu: 30,
  fy: 400,
  coverMm: 25,
  barMm: 12,
  shortContinuity: 1,
  longContinuity: 1,
)!;

void main() {
  test('a straight bar has to develop the whole bond length', () {
    final SlabTensionZoneCoverage c = slabTensionZoneCoverage(
      zoneEndMm: 4000,
      barEndMm: 4500,
      bondMm: 500,
      hooked: false,
    );
    expect(c.requiredExtensionMm, 500);
    expect(c.covers, isTrue);
  });

  test('a hooked bar develops three quarters of it in its straight run', () {
    final SlabTensionZoneCoverage c = slabTensionZoneCoverage(
      zoneEndMm: 4000,
      barEndMm: 4375,
      bondMm: 500,
      hooked: true,
    );
    expect(c.requiredExtensionMm, closeTo(375, 1e-9));
    expect(c.covers, isTrue);
    expect(kSlabHookedBondCredit, 0.75);
  });

  test('a bar that stops at the zone end fails and says what is missing', () {
    final SlabTensionZoneCoverage c = slabTensionZoneCoverage(
      zoneEndMm: 4000,
      barEndMm: 4000,
      bondMm: 500,
      hooked: true,
    );
    expect(c.covers, isFalse);
    expect(c.shortfallMm, closeTo(375, 1e-9));
    expect(c.lineEn, contains('short'));
  });

  test('the line says which bond length it used and whether the bar is hooked', () {
    final SlabTensionZoneCoverage c = slabTensionZoneCoverage(
      zoneEndMm: 4000,
      barEndMm: 4400,
      bondMm: 500,
      hooked: true,
    );
    expect(c.lineEn, contains('4-2-5'));
    expect(c.lineEn, contains('hooked'));
  });

  test('a bond length of zero throws instead of passing everything', () {
    expect(
      () => slabTensionZoneCoverage(
        zoneEndMm: 4000,
        barEndMm: 4400,
        bondMm: 0,
        hooked: true,
      ),
      throwsArgumentError,
    );
  });

  test('the schedule carries the coverage on both bottom rows, and they cover', () {
    final TwoWayDesign d = _design();
    final List<SlabScheduleRow> rows = slabBarSchedule(d);
    final List<SlabBarRow> bars = rows.whereType<SlabBarRow>().toList();
    final SlabBarRow b1 = bars.firstWhere((SlabBarRow r) => r.mark == 'B1');
    final SlabBarRow b3 = bars.firstWhere((SlabBarRow r) => r.mark == 'B3');
    expect(b1.coverage, isNotNull);
    expect(b3.coverage, isNotNull);
    expect(b1.coverage!.covers, isTrue);
    expect(b3.coverage!.covers, isTrue);
    // The extension the bar has is the schedule's own 0.75 Ld, so the clause's
    // requirement and the drawn length are the same number by construction.
    expect(
      b1.coverage!.providedExtensionMm,
      closeTo(b1.coverage!.requiredExtensionMm, 1e-6),
    );
    // A top strip's zone is the moment curve's, which this engine does not plot.
    final SlabBarRow b2 = bars.firstWhere((SlabBarRow r) => r.mark == 'B2');
    expect(b2.coverage, isNull);
  });

  test('the bottom bar length follows table 4-7, not a literal 0.75', () {
    // alpha for a hooked tension bar, table (4-7) printed p.4-52.
    expect(alphaFor(BarEnd.hookU, tension: true), 0.75);
    expect(alphaFor(BarEnd.hookL, tension: true), 0.75);
    // A straight bar takes 1.00, so the schedule's number would change if the
    // hook did: the factor is read from the table, not written into the row.
    expect(alphaFor(BarEnd.straight, tension: true), 1.00);
    expect(alphaFor(BarEnd.straightWithTransverse, tension: true), 0.70);
    // And the schedule's own rule text says where the number came from.
    final SlabBarRow row = slabBarSchedule(
      designTwoWaySolid(
        shortSpan: 4.0,
        longSpan: 5.0,
        wuKnm2: 12.5,
        wDeadKnm2: 8.5,
        wLiveKnm2: 2.0,
        fcu: 30,
        fy: 400,
        coverMm: 25,
        barMm: 10,
        shortContinuity: 2,
        longContinuity: 2,
      )!,
    ).whereType<SlabBarRow>().firstWhere((SlabBarRow r) => r.rule.contains('Ld'));
    expect(row.rule, contains('table 4-7'));
    expect(row.rule, contains('0.75'));
  });
}
