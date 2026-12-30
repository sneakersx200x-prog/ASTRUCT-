import './slab_two_way.dart';

// cl. 6-2-1-3-4, printed p.6-9 (PDF 200), read at 800 dpi and recorded in
// docs/references/clause-state.tsv: «تسليح البلاطات ذات الاتجاهين».
//
// The clause states three numbers in branch أ and one allowance in branch ب:
//
//   أ  the largest spacing between the main bars in the moment regions does not
//      exceed 200 mm; the steel in the secondary direction is at least a
//      quarter of the main direction's; the count is at least 5 bars per metre;
//      the rest of the detailing is 6-2-1-3-2's.
//   ب  the positive steel may be cut by a quarter next to continuous edges.
//
// أ's first and third items are one limit in two forms: 1000 / 200 mm is
// exactly 5 bars per metre. Both are printed here because the clause states
// both, and the row says they are the same limit, so a reader who sees two rows
// does not go looking for a second condition that is not there.
//
// ب is an allowance, not a condition. The engine does not take it: the positive
// steel is the full moment's, so a panel is never designed on less steel than
// the moment asks for. The row says that in words rather than printing a pass,
// because "we did not take the reduction" is not a condition being met.
//
// Nothing here is a default: every number is read off the design that was
// computed, and a row the design cannot answer says which number is missing.

/// One row of cl. 6-2-1-3-4 as the card prints it.
class SlabDetailingRow {
  const SlabDetailingRow({
    required this.label,
    required this.value,
    required this.unit,
    required this.meets,
    required this.basis,
  });

  /// The English label, looked up through the dictionary by the caller.
  final String label;

  /// The number the row prints, already formatted with its station.
  final String value;

  final String unit;

  /// True when the clause's limit is met, false when it is not, and null when
  /// the row is not a condition (an allowance, or a clause that does not reach
  /// this panel).
  final bool? meets;

  /// The sentence under the row: what the number was compared with.
  final String basis;
}

/// The largest spacing the clause allows between the main bars, mm.
const double kSlabMainBarSpacingMaxMm = 200;

/// The bars per metre the same limit is when it is counted instead of measured.
const double kSlabMainBarCountMin = 5;

/// The secondary direction's share of the main direction's steel.
const double kSlabSecondaryShareMin = 0.25;

/// The quarter the clause allows off the positive steel next to a continuous
/// edge. Carried as the clause's number so the row can state it.
const double kSlabPositiveCutFraction = 0.25;

/// The rows of cl. 6-2-1-3-4 for one panel.
///
/// The spacing rows read the bars the design chose, not the area it needs: the
/// clause limits the spacing of the bars that are drawn, and a required area
/// says nothing about how it is arranged.
List<SlabDetailingRow> slabDetailing(TwoWayDesign design) {
  final List<BarLine> bars = design.bars;
  if (bars.isEmpty) {
    return const <SlabDetailingRow>[
      SlabDetailingRow(
        label: 'Detailing · 6-2-1-3-4',
        value: 'not computed',
        unit: '',
        meets: null,
        basis: 'the design chose no bars, so there is no spacing to judge',
      ),
    ];
  }
  final double spacingShort = bars[0].spacingMm;
  final double spacingLong = bars.length > 1 ? bars[1].spacingMm : spacingShort;
  final double widest = spacingShort > spacingLong ? spacingShort : spacingLong;
  final String spacingValue = spacingShort == spacingLong
      ? spacingShort.toStringAsFixed(0)
      : '${spacingShort.toStringAsFixed(0)} / ${spacingLong.toStringAsFixed(0)}';
  final double count = 1000 / widest;

  // The weaker direction against the stronger: a clause that asks the secondary
  // steel to be a quarter of the main one is not asking the short direction to
  // be a quarter of itself.
  final double main = design.asPosShort > design.asPosLong
      ? design.asPosShort
      : design.asPosLong;
  final double secondary = design.asPosShort > design.asPosLong
      ? design.asPosLong
      : design.asPosShort;
  final double share = main > 0 ? secondary / main : 0;

  return <SlabDetailingRow>[
    SlabDetailingRow(
      label: 'Largest main-bar spacing in the moment regions',
      value: spacingValue,
      unit: 'mm',
      meets: widest <= kSlabMainBarSpacingMaxMm + 1e-9,
      basis: 'cl. 6-2-1-3-4-أ, p.6-9: not more than 200 mm between the main '
          'bars in the moment regions, short / long',
    ),
    SlabDetailingRow(
      label: 'Bars per metre in the moment regions',
      value: count.toStringAsFixed(1),
      unit: '/m',
      meets: count >= kSlabMainBarCountMin - 1e-9,
      basis: 'cl. 6-2-1-3-4-أ, p.6-9: at least 5 bars per metre. The same limit '
          'as the 200 mm above, stated as a count: 1000 / 200 = 5',
    ),
    SlabDetailingRow(
      label: 'Secondary steel as a share of the main',
      value: share.toStringAsFixed(2),
      unit: '',
      meets: share >= kSlabSecondaryShareMin - 1e-9,
      basis: 'cl. 6-2-1-3-4-أ, p.6-9: the secondary direction is at least a '
          'quarter of the main one, on the areas the design computed',
    ),
    SlabDetailingRow(
      label: 'Positive steel cut next to a continuous edge · 6-2-1-3-4-ب',
      value: design.continuousEdgeCount == 0
          ? 'not applicable'
          : 'not taken',
      unit: '',
      meets: null,
      basis: design.continuousEdgeCount == 0
          ? 'the clause allows a quarter off the positive steel next to a '
              'continuous edge, and this panel has none'
          : 'the clause allows a quarter off the positive steel next to a '
              'continuous edge. This engine does not take it: the steel is the '
              'full moment\'s, so the row is an allowance not taken, not a '
              'condition met',
    ),
  ];
}
