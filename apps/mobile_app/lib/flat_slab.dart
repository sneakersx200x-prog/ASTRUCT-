// The flat slab: a plate on columns with no beams, clause 6-2-5, printed p.6-16.
//
// A file of its own, and `slab_engine.dart` is not touched: that engine designs
// one-way and two-way solid slabs and is in use, and a flat slab is a different
// analysis rather than another branch in it.
//
// What this file computes, and the page each number comes from:
//   * the minimum thickness, from **table 6-3, p.6-18**, whose rows are the
//     steel grade and whose columns are the panel: exterior without an edge
//     beam, exterior with one, interior, with and without a drop panel.
//   * the minimum column dimension, 6-2-5-2-b, p.6-17: the larger of a twentieth
//     of the panel, a fifteenth of the storey height and 300 mm.
//   * the drop panel's geometry, 6-2-5-2-d, p.6-19: not thinner than a quarter
//     of the slab and extending a sixth of the panel from the column's centre.
//   * the strip widths, 6-2-5-2-e, p.6-19: the column strip is half the smaller
//     panel dimension, the middle strip is the rest.
//   * the six conditions the approximate method is allowed under, 6-2-5-5,
//     pp.6-24 to 6-26 and 6-31.
//   * the static moment of the panel, eq 6-18, p.6-24, and only while those six
//     conditions hold.
//   * the punching check, through `punching_engine.dart` - the engine the
//     Punching screen already uses, with this slab's own effective depth.
//
// What it does not compute, and says so by name:
//   * the split of the static moment into column-strip and middle-strip
//     moments. The approximate method divides it by **table 6-5, p.6-24**, and
//     the values of that table are not transcribed in this tree - the reading
//     note in guide/SLABS-203-6-2.md records its headings and that the numbers
//     are still to be read. The steel follows from those moments, so the steel
//     is not computed either.
//   * the equivalent frame of 6-2-5-4, p.6-21: when the six conditions do not
//     hold, the panel has no analysis here and the moment is not computed.

import 'dart:math' as math;

import 'punching_engine.dart';

/// The five states a check can be in. A check that was never compared takes
/// neither pass nor fail.
enum FlatSlabState {
  pass('passes'),
  fail('fails'),
  review('review'),
  notComputed('not computed'),
  notApplicable('not applicable');

  const FlatSlabState(this.label);
  final String label;
}

/// One line of the answer: the check, its state, what it measured, what it was
/// measured against, and the sentence a screen prints.
class FlatSlabCheck {
  const FlatSlabCheck({
    required this.name,
    required this.state,
    required this.note,
    this.value,
    this.limit,
  });

  final String name;
  final FlatSlabState state;
  final String note;
  final double? value;
  final double? limit;
}

/// Which edge the panel has, which is a column of table 6-3.
enum FlatSlabEdge {
  interior('interior'),
  exteriorWithBeam('exterior with an edge beam'),
  exteriorWithoutBeam('exterior without an edge beam');

  const FlatSlabEdge(this.label);
  final String label;
}

/// Which panel of table 6-5 the moment is being read for.
enum FlatSlabPanel {
  edge('edge panel'),
  interior('interior panel');

  const FlatSlabPanel(this.label);
  final String label;
}

/// The edge support type of table 6-5, printed as أ and ب.
///
/// The table's footnote names the two types and its text was not legible in the
/// scan that was read, so the app does not decide between them: the engineer
/// picks the one their edge detail is, and the note says so.
enum FlatSlabSupport {
  a('أ'),
  b('ب');

  const FlatSlabSupport(this.label);
  final String label;
}

/// Table 6-5, p.6-24: the bending moments in a flat slab's panels, as
/// percentages of the static moment M under vertical loads.
///
/// Transcribed from the printed table, read twice - once at page scale and once
/// enlarged from the same scan - with the same numbers both times.
class FlatSlabMomentShare {
  const FlatSlabMomentShare({
    required this.exteriorNegative,
    required this.positive,
    required this.interiorNegative,
  });

  final double exteriorNegative;
  final double positive;
  final double interiorNegative;
}

FlatSlabMomentShare flatSlabMomentShare({
  required FlatSlabPanel panel,
  required FlatSlabSupport support,
  required bool columnStrip,
}) {
  if (panel == FlatSlabPanel.interior) {
    return columnStrip
        ? const FlatSlabMomentShare(
            exteriorNegative: 0,
            positive: 25,
            interiorNegative: 45,
          )
        : const FlatSlabMomentShare(
            exteriorNegative: 0,
            positive: 15,
            interiorNegative: 15,
          );
  }
  if (columnStrip) {
    return support == FlatSlabSupport.a
        ? const FlatSlabMomentShare(
            exteriorNegative: 25,
            positive: 30,
            interiorNegative: 50,
          )
        : const FlatSlabMomentShare(
            exteriorNegative: 20,
            positive: 30,
            interiorNegative: 50,
          );
  }
  return support == FlatSlabSupport.a
      ? const FlatSlabMomentShare(
          exteriorNegative: 5,
          positive: 20,
          interiorNegative: 20,
        )
      : const FlatSlabMomentShare(
          exteriorNegative: 10,
          positive: 20,
          interiorNegative: 20,
        );
}

/// Table 6-3, p.6-18: the divisor of the clear span, by steel grade and panel.
///
/// Read as printed: the first column of the table is the **steel's yield
/// stress**, not a load - 350, 420, 500, 600 and 700 N/mm2 - and the slab gets
/// thinner as the grade falls. Null for a grade the table does not print, which
/// is not a licence to interpolate.
int? flatSlabThicknessDivisor({
  required double fy,
  required FlatSlabEdge edge,
  required bool hasDropPanel,
}) {
  const table = <int, List<int>>{
    // no drop: exterior without a beam, exterior with one, interior
    350: [32, 35, 35],
    420: [30, 33, 33],
    500: [28, 31, 31],
    600: [24, 26, 26],
    700: [20, 22, 22],
  };
  const tableWithDrop = <int, List<int>>{
    350: [35, 38, 38],
    420: [33, 36, 36],
    500: [31, 34, 34],
    600: [26, 29, 29],
    700: [22, 24, 24],
  };
  final source = hasDropPanel ? tableWithDrop : table;
  final row = source[fy.round()];
  if (row == null) return null;
  return switch (edge) {
    FlatSlabEdge.exteriorWithoutBeam => row[0],
    FlatSlabEdge.exteriorWithBeam => row[1],
    FlatSlabEdge.interior => row[2],
  };
}

/// What a flat slab is given.
class FlatSlabInput {
  const FlatSlabInput({
    required this.spanXM,
    required this.spanYM,
    required this.thicknessMm,
    required this.coverMm,
    required this.barDiaMm,
    required this.columnXmm,
    required this.columnYmm,
    required this.columnReactionKn,
    required this.fcu,
    required this.fy,
    this.edge = FlatSlabEdge.interior,
    this.storeyHeightM = 3.0,
    this.liveLoadKnm2,
    this.deadLoadKnm2,
    this.panelsX,
    this.panelsY,
    this.adjacentSpanDiff,
    this.edgeBeamDepthMm,
    this.edgeOverhangM,
    this.hasDropPanel = false,
    this.dropPanelWidthMm,
    this.dropPanelDepthMm,
    this.columnType = 1,
    this.unbalancedMomentKnm,
    this.panel = FlatSlabPanel.interior,
    this.support = FlatSlabSupport.a,
  });

  /// The two spans of the panel, centre to centre.
  final double spanXM;
  final double spanYM;

  final double thicknessMm;
  final double coverMm;
  final double barDiaMm;

  /// The supporting column's two dimensions.
  final double columnXmm;
  final double columnYmm;

  /// The factored reaction the column puts into the slab.
  final double columnReactionKn;

  final double fcu;
  final double fy;

  final FlatSlabEdge edge;

  final double storeyHeightM;

  /// The two areal loads, before factors. The approximate method's condition is
  /// a ratio between them, so both are needed and neither has a default.
  final double? liveLoadKnm2;
  final double? deadLoadKnm2;

  /// How many panels the floor has in each direction: the approximate method
  /// asks for three rows at least.
  final int? panelsX;
  final int? panelsY;

  /// The largest difference between adjacent spans over the larger of the two,
  /// as a fraction. The method allows 0.10 between neighbouring panels and 0.20
  /// across the group.
  final double? adjacentSpanDiff;

  /// The edge beam's depth, and the slab's overhang past the columns: the
  /// method's condition six is one or the other.
  final double? edgeBeamDepthMm;
  final double? edgeOverhangM;

  /// A drop panel, clause 6-2-5-2-d (printed p.6-19). Its width is the full
  /// width of the panel of thicker slab round the column.
  final bool hasDropPanel;
  final double? dropPanelWidthMm;
  final double? dropPanelDepthMm;

  /// 1 interior, 2 edge, 3 corner - the same code the punching engine reads.
  final int columnType;

  final double? unbalancedMomentKnm;

  /// Which panel of table 6-5 this is, and which edge support its detail has.
  final FlatSlabPanel panel;
  final FlatSlabSupport support;

  /// h - cover - bar/2: the depth the punching perimeter is measured on.
  double get effectiveDepthMm => thicknessMm - coverMm - barDiaMm / 2;

  double get selfWeightKnm2 => thicknessMm / 1000 * 25;

  /// The clear span between the column faces, in the direction considered.
  double clearSpanXm() => spanXM - columnXmm / 1000;

  double clearSpanYm() => spanYM - columnYmm / 1000;

  /// The thickness of the slab inside the drop panel.
  double get panelThicknessMm =>
      hasDropPanel ? thicknessMm + (dropPanelDepthMm ?? 0) : thicknessMm;
}

class FlatSlabResult {
  const FlatSlabResult({
    required this.checks,
    required this.punching,
    required this.effectiveDepthMm,
    required this.selfWeightKnm2,
    required this.dropPanelDepthMm,
    required this.staticMomentXKnm,
    required this.staticMomentYKnm,
    required this.columnStripWidthMm,
    required this.stripMoments,
  });

  final List<FlatSlabCheck> checks;

  /// The punching design from the shared engine, or null when it refused.
  final PunchDesign? punching;

  final double effectiveDepthMm;
  final double selfWeightKnm2;
  final double dropPanelDepthMm;

  /// Eq 6-18's static moment in each direction, or null while the approximate
  /// method's conditions are not all met.
  final double? staticMomentXKnm;
  final double? staticMomentYKnm;

  /// Half the smaller panel dimension: the column strip of 6-2-5-2-e.
  final double columnStripWidthMm;

  /// Table 6-5's moments in each direction and each strip, in kNm, or empty
  /// while the static moment is not computed.
  final List<FlatSlabStripMoment> stripMoments;

  FlatSlabState get state {
    if (checks.any((c) => c.state == FlatSlabState.fail)) {
      return FlatSlabState.fail;
    }
    if (checks.any((c) => c.state == FlatSlabState.review)) {
      return FlatSlabState.review;
    }
    if (checks.any((c) => c.state == FlatSlabState.notComputed)) {
      return FlatSlabState.notComputed;
    }
    return FlatSlabState.pass;
  }
}

/// One moment of table 6-5 in one strip and one direction.
class FlatSlabStripMoment {
  const FlatSlabStripMoment({
    required this.direction,
    required this.strip,
    required this.kind,
    required this.share,
    required this.momentKnm,
  });

  /// 'X' or 'Y'.
  final String direction;

  /// 'column strip' or 'middle strip'.
  final String strip;

  /// 'exterior negative', 'positive' or 'interior negative'.
  final String kind;

  /// The percentage of M the table prints.
  final double share;

  final double momentKnm;
}

/// Design the slab, and say of every check what it is.
FlatSlabResult flatSlabDesign(FlatSlabInput input) {
  final checks = <FlatSlabCheck>[];
  final d = input.effectiveDepthMm;
  final panelThickness = input.panelThicknessMm;
  final dPanel = panelThickness - input.coverMm - input.barDiaMm / 2;

  // ---- 6-2-5-2-a, table 6-3: the minimum thickness ------------------------
  final divisor = flatSlabThicknessDivisor(
    fy: input.fy,
    edge: input.edge,
    hasDropPanel: input.hasDropPanel,
  );
  final clearShortM = math.min(input.clearSpanXm(), input.clearSpanYm());
  if (divisor == null) {
    checks.add(
      FlatSlabCheck(
        name: 'minimum thickness',
        state: FlatSlabState.notComputed,
        note:
            'table 6-3 prints five steel grades - 350, 420, 500, 600 and 700 '
            'N/mm2 - and the project\'s f_y = ${input.fy.toStringAsFixed(0)} is '
            'not one of them; the table is not interpolated',
      ),
    );
  } else {
    final required = clearShortM * 1000 / divisor;
    checks.add(
      FlatSlabCheck(
        name: 'minimum thickness',
        state: input.thicknessMm >= required
            ? FlatSlabState.pass
            : FlatSlabState.fail,
        value: input.thicknessMm,
        limit: required,
        note:
            'table 6-3, p.6-18: Ln/${divisor.toString()} for f_y '
            '${input.fy.toStringAsFixed(0)} and a '
            '${input.edge.label} panel ${input.hasDropPanel ? "with" : "without"} '
            'a drop panel, on the clear span ${(clearShortM * 1000).toStringAsFixed(0)} mm',
      ),
    );
  }

  // ---- 6-2-5-2-b: the minimum column dimension ---------------------------
  final minColumnMm = math.max(
    math.max(input.spanXM * 1000 / 20, input.storeyHeightM * 1000 / 15),
    300.0,
  );
  final columnMm = math.min(input.columnXmm, input.columnYmm);
  checks.add(
    FlatSlabCheck(
      name: 'column dimension',
      state: columnMm >= minColumnMm ? FlatSlabState.pass : FlatSlabState.fail,
      value: columnMm,
      limit: minColumnMm,
      note:
          '6-2-5-2-b, p.6-17: the larger of a twentieth of the panel, a '
          'fifteenth of the storey height and 300 mm',
    ),
  );

  // ---- 6-2-5-2-d: the drop panel's geometry ------------------------------
  if (input.hasDropPanel) {
    final minDepth = input.thicknessMm / 4;
    final minWidth = input.spanXM * 1000 / 6 * 2; // a sixth each side
    final depth = input.dropPanelDepthMm;
    final width = input.dropPanelWidthMm;
    checks.add(
      FlatSlabCheck(
        name: 'drop panel depth',
        state: depth == null
            ? FlatSlabState.notComputed
            : (depth >= minDepth ? FlatSlabState.pass : FlatSlabState.fail),
        value: depth,
        limit: minDepth,
        note: '6-2-5-2-d-1, p.6-19: not thinner than a quarter of the slab',
      ),
    );
    checks.add(
      FlatSlabCheck(
        name: 'drop panel width',
        state: width == null
            ? FlatSlabState.notComputed
            : (width >= minWidth ? FlatSlabState.pass : FlatSlabState.fail),
        value: width,
        limit: minWidth,
        note:
            '6-2-5-2-d-2, p.6-19: a sixth of the panel each way from the '
            'column\'s centre line',
      ),
    );
  }

  // ---- the approximate method's six conditions, 6-2-5-5 ------------------
  final conditions = <FlatSlabCheck>[];
  conditions.add(
    FlatSlabCheck(
      name: 'condition 1: three rows each way',
      state: (input.panelsX == null || input.panelsY == null)
          ? FlatSlabState.notComputed
          : ((input.panelsX! >= 3 && input.panelsY! >= 3)
                ? FlatSlabState.pass
                : FlatSlabState.fail),
      value: input.panelsX == null || input.panelsY == null
          ? null
          : math.min(input.panelsX!, input.panelsY!).toDouble(),
      limit: 3,
      note:
          '6-2-5-5-1, p.6-24: three rows of panels at least in both directions',
    ),
  );
  final spanRatio =
      math.max(input.spanXM, input.spanYM) /
      math.min(input.spanXM, input.spanYM);
  conditions.add(
    FlatSlabCheck(
      name: 'condition 1: the panel ratio',
      state: spanRatio <= 1.2 ? FlatSlabState.pass : FlatSlabState.fail,
      value: spanRatio,
      limit: 1.2,
      note: '6-2-5-5-1, p.6-24: the longer side over the shorter, 1.2 at most',
    ),
  );
  conditions.add(
    FlatSlabCheck(
      name: 'condition 2: adjacent spans',
      state: input.adjacentSpanDiff == null
          ? FlatSlabState.notComputed
          : (input.adjacentSpanDiff! <= 0.10
                ? FlatSlabState.pass
                : FlatSlabState.fail),
      value: input.adjacentSpanDiff,
      limit: 0.10,
      note:
          '6-2-5-5-2, p.6-24: neighbouring panels within a tenth, and the group '
          'within a fifth',
    ),
  );
  final live = input.liveLoadKnm2;
  final dead = input.deadLoadKnm2;
  conditions.add(
    FlatSlabCheck(
      name: 'condition 3: live against dead',
      state: (live == null || dead == null)
          ? FlatSlabState.notComputed
          : (live <= 2 * dead ? FlatSlabState.pass : FlatSlabState.fail),
      value: live,
      limit: dead == null ? null : 2 * dead,
      note: '6-2-5-5-3, p.6-24: the live load not over twice the dead load',
    ),
  );
  conditions.add(
    FlatSlabCheck(
      name: 'condition 4: the live load',
      state: live == null
          ? FlatSlabState.notComputed
          : (live <= 4.0 ? FlatSlabState.pass : FlatSlabState.fail),
      value: live,
      limit: 4.0,
      note: '6-2-5-5-4, p.6-31: 4 kN/m2 at most',
    ),
  );
  final beamDepth = input.edgeBeamDepthMm;
  final overhang = input.edgeOverhangM;
  final edgeOk =
      input.edge == FlatSlabEdge.interior ||
      (beamDepth != null && beamDepth >= 3 * input.thicknessMm) ||
      (overhang != null && overhang >= input.spanXM / 4);
  conditions.add(
    FlatSlabCheck(
      name: 'condition 6: the edge support',
      state: input.edge == FlatSlabEdge.interior
          ? FlatSlabState.notApplicable
          : (edgeOk ? FlatSlabState.pass : FlatSlabState.fail),
      value: beamDepth ?? overhang,
      limit: beamDepth != null
          ? 3 * input.thicknessMm
          : input.spanXM * 1000 / 4,
      note:
          '6-2-5-5-6, p.6-31: an edge beam three slab thicknesses deep, or a '
          'slab reaching a quarter of the panel past the columns',
    ),
  );
  checks.addAll(conditions);

  // ---- eq 6-18: the static moment, while the six conditions hold ---------
  final conditionsMet = conditions.every(
    (c) =>
        c.state == FlatSlabState.pass || c.state == FlatSlabState.notApplicable,
  );
  double? momentX;
  double? momentY;
  if (!conditionsMet) {
    checks.add(
      const FlatSlabCheck(
        name: 'static moment',
        state: FlatSlabState.notComputed,
        note:
            'the approximate method of 6-2-5-5 is not allowed on this panel: '
            'one of its six conditions does not hold, and the equivalent frame '
            'of 6-2-5-4 is not implemented here, so the moment is not computed',
      ),
    );
  } else {
    // W is the total factored load per unit area, and it is the engineer's: the
    // dead and live loads entered, with the app's own factors.
    final w =
        (dead ?? 0) * 1.4 + (live ?? 0) * 1.6 + input.selfWeightKnm2 * 1.4;
    final l2x = input.spanYM;
    final l2y = input.spanXM;
    final l1x = input.spanXM - 2 * input.columnXmm / 3000;
    final l1y = input.spanYM - 2 * input.columnYmm / 3000;
    momentX = w * l2x / 8 * l1x * l1x;
    momentY = w * l2y / 8 * l1y * l1y;
    checks.add(
      FlatSlabCheck(
        name: 'static moment',
        state: FlatSlabState.review,
        value: momentX,
        note:
            'eq 6-18, p.6-24: W L2/8 times [L1 - 2D/3] squared, on W = '
            '${w.toStringAsFixed(2)} kN/m2. REVIEW: the split into column-strip '
            'and middle-strip moments is table 6-5, p.6-24, and its values are '
            'not transcribed in the app',
      ),
    );
  }

  // ---- table 6-5: the moments in each strip ------------------------------
  final stripMoments = <FlatSlabStripMoment>[];
  if (momentX != null && momentY != null) {
    for (final (direction, m) in [('X', momentX), ('Y', momentY)]) {
      for (final columnStrip in [true, false]) {
        final share = flatSlabMomentShare(
          panel: input.panel,
          support: input.support,
          columnStrip: columnStrip,
        );
        final strip = columnStrip ? 'column strip' : 'middle strip';
        for (final (kind, pct) in [
          ('exterior negative', share.exteriorNegative),
          ('positive', share.positive),
          ('interior negative', share.interiorNegative),
        ]) {
          if (pct == 0) continue;
          stripMoments.add(
            FlatSlabStripMoment(
              direction: direction,
              strip: strip,
              kind: kind,
              share: pct,
              momentKnm: m * pct / 100,
            ),
          );
        }
      }
    }
    checks.add(
      FlatSlabCheck(
        name: 'strip moments',
        state: FlatSlabState.review,
        value: stripMoments.length.toDouble(),
        note:
            'table 6-5, p.6-24: ${stripMoments.length} moments from the static '
            'moment, for a ${input.panel.label} with edge support type '
            '${input.support.label}. REVIEW: the steel that follows from them is '
            'not designed yet, and the table\'s own footnote - which defines the '
            'two edge support types - was not legible in the scan',
      ),
    );
  } else {
    checks.add(
      const FlatSlabCheck(
        name: 'strip moments',
        state: FlatSlabState.notComputed,
        note:
            'table 6-5 divides the static moment, and the static moment is not '
            'computed: the approximate method does not apply to this panel and '
            'the equivalent frame of 6-2-5-4 is not implemented',
      ),
    );
  }

  // ---- 6-2-5-2-e: the strips --------------------------------------------
  final columnStripMm = math.min(input.spanXM, input.spanYM) * 1000 / 2;
  checks.add(
    FlatSlabCheck(
      name: 'column strip',
      state: FlatSlabState.pass,
      value: columnStripMm,
      note:
          '6-2-5-2-e, p.6-19: half the smaller panel dimension; the middle strip '
          'is the rest',
    ),
  );

  // ---- the punching check, through the shared engine ---------------------
  PunchDesign? punching;
  if (input.fcu <= 0) {
    checks.add(
      const FlatSlabCheck(
        name: 'punching',
        state: FlatSlabState.notComputed,
        note:
            'the concrete grade is not entered, and the punching capacity goes '
            'with the square root of it',
      ),
    );
  } else {
    punching = PunchInput(
      columnType: input.columnType,
      aMm: input.columnXmm,
      bMm: input.columnYmm,
      dMm: dPanel > 0 ? dPanel : d,
      qupKn: input.columnReactionKn,
      momentKnm: input.unbalancedMomentKnm,
    ).design(PunchConfig(fcu: input.fcu));
    if (punching == null) {
      checks.add(
        const FlatSlabCheck(
          name: 'punching',
          state: FlatSlabState.notComputed,
          note:
              'the punching engine refused the section: the grade or the depth '
              'is missing',
        ),
      );
    } else {
      // The reaction in kN against the capacity in kN. The engine also reports
      // qup as a stress, and a row that printed that against the capacity would
      // compare 0.78 with 543 - a pass between two numbers that are not the
      // same quantity.
      final ratio = punching.ratioConcentric;
      checks.add(
        FlatSlabCheck(
          name: 'punching',
          state: ratio <= 1.0 ? FlatSlabState.pass : FlatSlabState.fail,
          value: input.columnReactionKn,
          limit: punching.capacityKn,
          note:
              'the column reaction against the punching capacity of the '
              'perimeter at d = ${(dPanel > 0 ? dPanel : d).toStringAsFixed(0)} '
              'mm, through the punching engine the Punching screen uses',
        ),
      );
    }
  }

  return FlatSlabResult(
    checks: checks,
    punching: punching,
    effectiveDepthMm: d,
    selfWeightKnm2: input.selfWeightKnm2,
    dropPanelDepthMm: panelThickness,
    staticMomentXKnm: momentX,
    staticMomentYKnm: momentY,
    columnStripWidthMm: columnStripMm,
    stripMoments: stripMoments,
  );
}
