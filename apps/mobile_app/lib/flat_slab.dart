// The flat slab: a plate on columns with no beams, clause 6-2-5, printed p.6-16.
//
// This file holds what the app can compute from the clause readings it already
// has, and it names what it cannot. It does not touch `slab_engine.dart`: that
// engine designs one-way and two-way solid slabs and is in use, and a flat slab
// is a different analysis (the equivalent frame) rather than another branch in
// it.
//
// What is computed here:
//   * the punching check at the column, through `punching_engine.dart` - the
//     same engine the Punching screen calls, with this slab's own effective
//     depth and this column's own size. One punching engine, not two.
//   * the slab's own weight, from its thickness and the concrete density.
//   * the effective depth, from the thickness, the cover and the bar.
//
// What is NOT computed, and says so by name:
//   * the minimum thickness: clause 6-2-5 sends it to table 6-6, and the values
//     of that table are not in this tree. A thickness nobody checked is printed
//     as not computed, never as a pass.
//   * the strip moments: clause 6-2-5 analyses the slab as an equivalent frame,
//     and no equivalent-frame analysis exists here. The panel's moment and the
//     steel that follows from it are therefore not computed, and neither is a
//     number that would stand in for them.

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
    this.hasDropPanel = false,
    this.dropPanelWidthMm,
    this.dropPanelDepthMm,
    this.columnType = 1,
    this.unbalancedMomentKnm,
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

  /// A drop panel, clause 6-2-5 (printed p.6-19). Its width and its depth below
  /// the slab's soffit are the engineer's; nothing here invents them.
  final bool hasDropPanel;
  final double? dropPanelWidthMm;
  final double? dropPanelDepthMm;

  /// 1 interior, 2 edge, 3 corner - the same code the punching engine reads.
  final int columnType;

  final double? unbalancedMomentKnm;

  /// h - cover - bar/2: the depth the punching perimeter is measured on.
  double get effectiveDepthMm => thicknessMm - coverMm - barDiaMm / 2;

  double get selfWeightKnm2 => thicknessMm / 1000 * 25;

  /// The shorter span, which the thickness rules are written against.
  double get shortSpanM => math.min(spanXM, spanYM);
}

class FlatSlabResult {
  const FlatSlabResult({
    required this.checks,
    required this.punching,
    required this.effectiveDepthMm,
    required this.selfWeightKnm2,
    required this.dropPanelDepthMm,
  });

  final List<FlatSlabCheck> checks;

  /// The punching design from the shared engine, or null when the grade is
  /// missing and it refused to design.
  final PunchDesign? punching;

  final double effectiveDepthMm;
  final double selfWeightKnm2;

  /// The thickness of the slab inside the drop panel: the slab plus the panel's
  /// own depth, or the slab's own thickness when there is no panel.
  final double dropPanelDepthMm;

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

/// Design the slab, and say of every check what it is.
FlatSlabResult flatSlabDesign(FlatSlabInput input) {
  final checks = <FlatSlabCheck>[];
  final d = input.effectiveDepthMm;

  // The drop panel, where the engineer has one: the punching perimeter is taken
  // on the deeper section, which is the whole reason a panel is there.
  final panelDepth = input.hasDropPanel
      ? input.thicknessMm + (input.dropPanelDepthMm ?? 0)
      : input.thicknessMm;
  final dPanel = panelDepth - input.coverMm - input.barDiaMm / 2;

  // Punching, through the engine the Punching screen already uses.
  PunchDesign? punching;
  final hasGrade = input.fcu > 0;
  if (!hasGrade) {
    checks.add(
      const FlatSlabCheck(
        name: 'punching',
        state: FlatSlabState.notComputed,
        note: 'the concrete grade is not entered, and the punching capacity goes with the square root of it',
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
          note: 'the punching engine refused the section: the grade or the depth is missing',
        ),
      );
    } else {
      // The reaction in kN against the capacity in kN. `qupConcentric` is the
      // stress the engine also reports, and a row that printed it against the
      // capacity in kN would compare a stress with a force: 0.78 against 543,
      // a pass for two numbers that are not the same quantity.
      final ratio = punching.ratioConcentric;
      checks.add(
        FlatSlabCheck(
          name: 'punching',
          state: ratio <= 1.0 ? FlatSlabState.pass : FlatSlabState.fail,
          value: input.columnReactionKn,
          limit: punching.capacityKn,
          note:
              'the column reaction against the punching capacity of the perimeter '
              'at d = ${(dPanel > 0 ? dPanel : d).toStringAsFixed(0)} mm, through the '
              'punching engine the Punching screen uses',
        ),
      );
    }
  }

  // The minimum thickness: table 6-6, and its values are not in this tree.
  checks.add(
    const FlatSlabCheck(
      name: 'minimum thickness',
      state: FlatSlabState.notComputed,
      note: 'clause 6-2-5 sends the minimum thickness of a flat slab to table 6-6, and the values of that table are not transcribed in the app, so no thickness is checked against them',
    ),
  );

  // The strip moments: the equivalent frame of clause 6-2-5.
  checks.add(
    const FlatSlabCheck(
      name: 'strip moments',
      state: FlatSlabState.notComputed,
      note: 'clause 6-2-5 analyses a flat slab as an equivalent frame, and no equivalent-frame analysis exists in the app: the panel moment and the steel that follows are not computed',
    ),
  );

  // The effective depth itself, which everything above stands on.
  checks.add(
    FlatSlabCheck(
      name: 'effective depth',
      state: d > 0 ? FlatSlabState.pass : FlatSlabState.notComputed,
      value: d,
      limit: null,
      note: d > 0
          ? 'h - cover - bar/2, the depth the punching perimeter and the steel both use'
          : 'the thickness, the cover or the bar leaves no effective depth',
    ),
  );

  return FlatSlabResult(
    checks: checks,
    punching: punching,
    effectiveDepthMm: d,
    selfWeightKnm2: input.selfWeightKnm2,
    dropPanelDepthMm: panelDepth,
  );
}
