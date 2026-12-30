// cl. 6-2-1-3-4, printed p.6-9: the detailing rows the slab card prints.
//
// The clause states three numbers in branch أ and one allowance in branch ب.
// The rows are checked against arithmetic done here, not against the engine's
// own output: the spacing row must equal the bars the design chose, the count
// row must equal 1000 divided by that spacing, and the share row must equal the
// weaker direction over the stronger. A row that agreed with itself would pass
// a test that only asked it what it thought.
//
// The allowance in ب is the one row that is not a condition: the engine does
// not take the quarter off, so the row says "not taken" and meets nothing.
// A row that printed a pass for an allowance would be claiming a check that
// was never made - the same defect as printing "passes" for a method that was
// not used.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_detailing.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

/// A 5.00 m by 6.00 m solid panel on beams, designed by the coefficient route.
TwoWayDesign _panel({
  double shortSpan = 5.0,
  double longSpan = 6.0,
  double live = 2.0,
  int shortContinuity = 2,
  int longContinuity = 2,
}) {
  // Every input the design needs is given below, so a null here is a defect and
  // the test says so instead of a bare `!` swallowing it.
  final TwoWayDesign? d = designTwoWaySolid(
      shortSpan: shortSpan,
      longSpan: longSpan,
      wuKnm2: 8.13,
      wDeadKnm2: 8.13 - live,
      wLiveKnm2: live,
      fcu: 30,
      fy: 400,
      coverMm: 20,
      barMm: 10,
      shortContinuity: shortContinuity,
      longContinuity: longContinuity,
      thicknessOverrideMm: 140,
    zeta1: 2.0,
    zeta2: 1.2,
  );
  expect(d, isNotNull, reason: 'the panel designs with every input given');
  return d!;
}

SlabDetailingRow _row(List<SlabDetailingRow> rows, String label) =>
    rows.firstWhere((SlabDetailingRow r) => r.label.startsWith(label));

void main() {
  test('the spacing row is the bars the design chose, judged at 200 mm', () {
    final TwoWayDesign d = _panel();
    final List<SlabDetailingRow> rows = slabDetailing(d);
    final SlabDetailingRow spacing =
        _row(rows, 'Largest main-bar spacing in the moment regions');
    final double widest = d.bars
        .map((BarLine b) => b.spacingMm)
        .reduce((double a, double b) => a > b ? a : b);
    // The row prints the widest spacing the design chose, in mm.
    expect(spacing.unit, 'mm');
    expect(spacing.value.split(' / ').map(double.parse).reduce(
            (double a, double b) => a > b ? a : b),
        closeTo(widest, 1e-9),
        reason: 'the row prints the widest chosen spacing, not an average');
    expect(spacing.meets, widest <= kSlabMainBarSpacingMaxMm + 1e-9,
        reason: 'the verdict is the comparison with 200 mm, at $widest mm');
    expect(widest, lessThanOrEqualTo(kSlabMainBarSpacingMaxMm),
        reason: 'the engine does not choose a spacing above the clause cap');
  });

  test('the count row is 1000 over that spacing, judged at 5 per metre', () {
    final TwoWayDesign d = _panel();
    final List<SlabDetailingRow> rows = slabDetailing(d);
    final SlabDetailingRow count =
        _row(rows, 'Bars per metre in the moment regions');
    final double widest = d.bars
        .map((BarLine b) => b.spacingMm)
        .reduce((double a, double b) => a > b ? a : b);
    expect(double.parse(count.value), closeTo(1000 / widest, 0.05),
        reason: 'the count is 1000 / $widest, printed to one decimal');
    expect(count.meets, (1000 / widest) >= kSlabMainBarCountMin - 1e-9);
  });

  test('the share row is the weaker direction over the stronger, at a quarter',
      () {
    for (final TwoWayDesign d in <TwoWayDesign>[
      _panel(),
      _panel(shortSpan: 3, longSpan: 6, live: 6),
    ]) {
      final SlabDetailingRow share =
          _row(slabDetailing(d), 'Secondary steel as a share of the main');
      final double main =
          d.asPosShort > d.asPosLong ? d.asPosShort : d.asPosLong;
      final double secondary =
          d.asPosShort > d.asPosLong ? d.asPosLong : d.asPosShort;
      expect(double.parse(share.value), closeTo(secondary / main, 0.005),
          reason: 'the row prints the ratio of the two areas the design '
              'computed: ${d.asPosShort} and ${d.asPosLong}');
      expect(share.meets, (secondary / main) >= kSlabSecondaryShareMin - 1e-9,
          reason: 'the verdict is the comparison with a quarter');
    }
  });

  test('the allowance of ب is not a condition: not taken, or not applicable',
      () {
    final SlabDetailingRow withEdge = _row(
        slabDetailing(_panel(shortContinuity: 2, longContinuity: 2)),
        'Positive steel cut next to a continuous edge');
    expect(withEdge.value, 'not taken',
        reason: 'the engine designs on the full moment, so the quarter is not '
            'taken: the row says so instead of printing a pass');
    expect(withEdge.meets, isNull,
        reason: 'an allowance is not a condition, so it has no verdict');

    final SlabDetailingRow noEdge = _row(
        slabDetailing(_panel(shortContinuity: 0, longContinuity: 0)),
        'Positive steel cut next to a continuous edge');
    expect(noEdge.value, 'not applicable',
        reason: 'a panel with no continuous edge has no edge to cut steel at');
    expect(noEdge.meets, isNull);
  });
}
