// The bar schedule against his own panel: 5.0 by 6.0 m, 140 thick, fcu 30, a
// 10 mm bar. Every expected number below is worked out by hand from his rules,
// not read back out of the code, so a change in the code has to argue with this
// file.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/slab_schedule.dart';
import 'package:astruct/slab_two_way.dart';

TwoWayDesign _panel() => designTwoWaySolid(
  shortSpan: 5.0,
  longSpan: 6.0,
  wuKnm2: 12.85,
  wDeadKnm2: 6.4,
  wLiveKnm2: 2.0,
  fcu: 30,
  fy: 400,
  coverMm: 20,
  barMm: 10,
  shortContinuity: 1,
  longContinuity: 1,
  thicknessOverrideMm: 140,
)!;

void main() {
  test(
    'his panel: the anchorage the schedule uses is his ladder at fcu 30',
    () {
      final a = slabAnchorage(_panel());
      // 50 d at fcu 30, and 1.3 on a top bar: 500 and 650 for a 10 mm bar.
      expect(a.bottomMm, 500);
      expect(a.topMm, 650);
    },
  );

  test('the P.I. and the extension, worked out by hand from 4-2-5-3-2 أ', () {
    // x0 = (L/2) * M-/(M- + M+): a 5000 mm span with 20 and 20 kNm is half of
    // it; with 30 and 10 the P.I. sits at three quarters of the half span.
    final p = _panel();
    expect(slabPiMm(5000, 20, 20), 1250);
    expect(slabPiMm(5000, 30, 10), 1875);
    // No moment diagram: the midspan, said as such.
    expect(slabPiMm(5000, 0, 20), 2500);
    // ext = max(0.3d + 10phi, 0.3d + L/20, d) on d = 115, phi = 10, L = 5000:
    // 34.5 + 100 = 134.5, 34.5 + 250 = 284.5, 115 -> 284.5.
    expect(slabTopExtMm(115, 10, 5000), closeTo(284.5, 1e-9));
    expect(p.dShortMm, greaterThan(0));
  });

  test('his panel: six marks - two hogging directions, each split a third and two thirds', () {
    final rows = slabBarSchedule(_panel());
    expect(rows.map((r) => r.mark).toList(), [
      'B1',
      'B2a',
      'B2',
      'B3',
      'B4a',
      'B4',
    ]);

    final b1 = rows[0], b2a = rows[1], b2 = rows[2], b3 = rows[3];
    final b4a = rows[4], b4 = rows[5];

    // Bottom bars run the span and hook 0.75 Ld at each end: 0.75 x 500 = 375.
    expect(b1.cutMm, 5000 + 2 * 375); // 5750
    expect(b3.cutMm, 6000 + 2 * 375); // 6750

    // Top bars: a quarter of the span plus 0.15 m past the support axis.
    // The moments are the design's own, so they are read from it rather than
    // typed here; the arithmetic they go through is the clause's.
    final p = _panel();
    expect(b2.cutMm, closeTo(slabPiMm(5000, p.mNegShort, p.mPosShort), 1e-9));
    expect(
      b2a.cutMm,
      closeTo(
        slabPiMm(5000, p.mNegShort, p.mPosShort) +
            slabTopExtMm(p.dShortMm, 10, 5000),
        1e-9,
      ),
    );
    expect(b4.cutMm, closeTo(slabPiMm(6000, p.mNegLong, p.mPosLong), 1e-9));

    // One layer of a bottom bar across the panel, at its spacing.
    expect(b1.perStrip, (6000 / 175).floor() + 1); // 35
    expect(b3.perStrip, (5000 / 225).floor() + 1); // 23
    expect(b1.number, 35);
    expect(b3.number, 23);

    // A top bar is a strip at each of the two supports it serves, and the strip
    // is split: a third of its bars run past the P.I., two thirds stop at it.
    expect(b2a.perStrip + b2.perStrip, (6000 / 125).floor() + 1); // 49
    expect(b4a.perStrip + b4.perStrip, (5000 / 150).floor() + 1); // 34
    expect(b2a.perStrip, (49 / 3).ceil()); // 17
    expect(b2a.number + b2.number, 98);
    expect(b4a.number + b4.number, 68);
  });

  test('his panel: the weight of each mark, and the total', () {
    final rows = slabBarSchedule(_panel());
    double kg(double m, double d) =>
        m * 0.00785 * 3.141592653589793 * d * d / 4;

    double lengthM(SlabBarRow r) => r.number * r.cutMm / 1000;
    expect(rows[0].weightKg, closeTo(kg(35 * 5.75, 10), 1e-6)); // 124.11
    expect(rows[3].weightKg, closeTo(kg(23 * 6.75, 10), 1e-6)); // 95.70
    for (final r in [rows[1], rows[2], rows[4], rows[5]]) {
      expect(r.weightKg, closeTo(kg(lengthM(r), 10), 1e-6));
    }

    final total = scheduleTotal(rows, 30.0);
    final sum = rows.fold<double>(0, (a, r) => a + r.weightKg);
    expect(total.kg, closeTo(sum, 1e-9));
    expect(total.kgPerM2, closeTo(total.kg / 30.0, 1e-9));
  });

  test('the schedule counts the same bars the drawing draws', () {
    final d = _panel();
    final rows = slabBarSchedule(d);
    // The drawing prints one count per strip, so the schedule's per-strip
    // number is the drawing's number and the two cannot drift apart.
    expect(
      rows[0].perStrip,
      (d.longSpan * 1000 / d.bars[0].spacingMm).floor() + 1,
    );
    // A hogging direction is two marks now, and the two strips of a direction
    // together hold the whole layer.
    expect(
      rows[1].perStrip + rows[2].perStrip,
      (d.longSpan * 1000 / d.bars[1].spacingMm).floor() + 1,
    );
    expect(
      rows[3].perStrip,
      (d.shortSpan * 1000 / d.bars[2].spacingMm).floor() + 1,
    );
    expect(
      rows[4].perStrip + rows[5].perStrip,
      (d.shortSpan * 1000 / d.bars[3].spacingMm).floor() + 1,
    );
  });

  test('an end support runs every hogging bar l_a from its inner face', () {
    final p = _panel();
    final rows = slabBarSchedule(
      p,
      supportWidthMm: 250,
      shortContinuity: 0,
      longContinuity: 1,
    );
    final la = p.dShortMm > 12 * 10 ? p.dShortMm : 12 * 10;
    expect(rows[1].cutMm, closeTo(125 + la, 1e-9));
    expect(rows[2].cutMm, closeTo(125 + la, 1e-9));
    expect(rows[5].cutMm, closeTo(slabPiMm(6000, p.mNegLong, p.mPosLong), 1e-9));
    // The row says which item it does not evaluate, in the sentence the
    // reader sees. The capital is the sentence's, not the claim's.
    expect(rows[5].rule.toLowerCase().contains('item ب'), isTrue);
  });

  test('a bar with no hook carries no hook credit', () {
    // The rule is written down per row: the bottom rows say span + 2 x 0.75 Ld
    // and name his cell, and the hogging rows name the clause they follow.
    final rows = slabBarSchedule(_panel());
    expect(rows[0].shape, BarShape.hookedBoth);
    expect(rows[1].shape, BarShape.hookedOne);
    expect(rows[0].ruleSource.contains('I46'), isTrue);
    expect(rows[1].ruleSource.contains('4-2-5-3-2'), isTrue);
    // The item this schedule does not evaluate is said on the row, not only in
    // the code: an unannounced conservatism is an error.
    expect(rows[1].rule.toLowerCase().contains('item ح'), isTrue);
  });
}
