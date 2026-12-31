// Ribbed and hollow-block slabs (الهوردي) and waffle slabs: the dimensional
// limits of 6-2-2 and the branch that decides which α/β table a two-way panel
// is distributed with.
//
// Pure Dart: no Flutter, no file, no AppState.
//
// The limits are read from 203-2025:
//   6-2-2-1 p.6-14  ribbed: clear space between ribs e ≤ 700 mm;
//                   rib width b ≥ 100 mm or t/3, whichever is larger;
//                   topping ts ≥ 50 mm or e/10, whichever is larger.
//   6-2-3 p.6-15     waffle: spacing between rib centres ≤ 1500 mm;
//                   ts ≥ 50 mm or e/12; b ≥ 100 mm or t/4.
// A third of the depth in the ribbed slab and a quarter in the waffle: two
// different numbers for the same dimension in two different slabs, and reading
// the wrong one gives a rib too thin.
//
// The branch is read from 6-2-2-3 p.6-15, the ribbed clause: type 1 (a
// complete compression flange) splits on the live load, type 2 (incomplete)
// goes to table (6-2-b) at any live load. 6-2-1-5-2 p.6-9 is the solid slab
// clause and is not cited for a ribbed panel.
//   flange incomplete (type 2)  → table (6-2-b), α + β = 1, at any live load.
//   flange complete (type 1), live load ≤ 5 kN/m² → table (6-2-a), α + β < 1.
//   flange complete, live load > 5 kN/m² → the code sends this case to table
//   (6-3), and table (6-3) is the flat slab's minimum **thickness** table, not
//   an α/β table. There is no printed α/β for it, so it is refused here rather
//   than distributed with (6-2-a), which is a different assumption.
import 'dart:math' as math;

import '../../input/tools/development_length.dart';
import '../layout/layout_engine.dart'
    show DeflectionTableRow, deflectionWaiver;
import './slab_engine.dart';
import '../../input/tools/slab_ribbed_two_way_tables.dart';

/// Which ribbed slab the limits are being checked against.
enum RibbedKind {
  /// 6-2-2-1: hollow blocks between ribs. Rib width a third of the depth.
  ribbed,

  /// 6-2-3 p.6-15: waffle. Rib width a quarter of the depth.
  waffle,
}

/// The stored spacing, converted once when the panel's type changes.
///
/// The project holds one number, and its meaning follows the type: the clear
/// space e for a hollow-block floor, the centre spacing S for a waffle. A
/// project saved at e = 500 and then switched to a waffle used to keep the 500
/// and read it as centres - the floor silently became a 380 mm-clear waffle,
/// and nothing on the page said so.
///
/// So the number is converted when the type changes, once, here: S = e + b
/// going to a waffle, e = S - b coming back. Anything that is not a change
/// between the two block floors leaves the number alone, because a solid slab
/// has no ribs and its stored spacing means nothing.
double ribSpacingAfterTypeChange({
  required int fromType,
  required int toType,
  required double storedMm,
  required double ribWidthMm,
}) {
  if (fromType == toType) return storedMm;
  if (fromType == 1 && toType == 2) return storedMm + ribWidthMm;
  if (fromType == 2 && toType == 1) return storedMm - ribWidthMm;
  return storedMm;
}

/// One dimensional requirement that is not met, with the clause that states it.
class RibLimitFailure {
  const RibLimitFailure({
    required this.clause,
    required this.what,
    required this.required,
    required this.given,
    required this.unit,
  });

  final String clause;

  /// The dimension, as the clause names it.
  final String what;

  /// The limit, as a sentence with the number in it.
  final String required;
  final double given;
  final String unit;

  @override
  String toString() =>
      '$clause: $what is $given $unit, the code requires '
      '$required';
}

/// The dimensions of a ribbed panel that the code puts limits on.
class RibbedDimensions {
  const RibbedDimensions({
    required this.kind,
    required this.ribSpacingMm,
    required this.ribWidthMm,
    required this.toppingMm,
    required this.depthMm,
  });

  final RibbedKind kind;

  /// The spacing as this kind of panel states it: the clear space between ribs,
  /// e, for a ribbed slab; the spacing between rib centres, S, for a waffle.
  ///
  /// One field with two meanings is a trap, and it caught this engine twice:
  /// the rib's own steel took its tributary width from this number (so a ribbed
  /// panel at e = 250 was designed for 250 mm of load instead of the 400 mm
  /// between centres), and the sub-slab subtracted the rib width from it (so
  /// the slab between ribs was designed for 250 - 120 = 130 mm when the clear
  /// space was 250). Both are read through the two getters below now, and the
  /// screen shows both numbers with their names on them.
  final double ribSpacingMm;

  /// The clear space between two ribs, e, whatever the kind was entered as.
  double get clearSpaceMm =>
      kind == RibbedKind.ribbed ? ribSpacingMm : ribSpacingMm - ribWidthMm;

  /// The spacing between rib centres, S = e + b, whatever the kind was entered
  /// as. This is the width of slab one rib carries.
  double get centreSpacingMm =>
      kind == RibbedKind.ribbed ? ribSpacingMm + ribWidthMm : ribSpacingMm;

  /// The rib's own width, b.
  final double ribWidthMm;

  /// The topping, ts.
  final double toppingMm;

  /// The overall depth, t.
  final double depthMm;

  /// e/10 for a ribbed slab, e/12 for a waffle: the topping the spacing asks
  /// for before the 50 mm floor.
  double get toppingFromSpacingMm =>
      ribSpacingMm / (kind == RibbedKind.ribbed ? 10 : 12);

  /// t/3 in the ribbed slab, t/4 in the waffle.
  double get ribWidthFromDepthMm =>
      depthMm / (kind == RibbedKind.ribbed ? 3 : 4);

  /// The largest spacing the code allows: 700 mm ribbed, 1500 mm waffle.
  double get spacingLimitMm => kind == RibbedKind.ribbed ? 700 : 1500;

  /// Every limit this panel does not meet. Empty means it meets all of them.
  List<RibLimitFailure> failures() {
    final out = <RibLimitFailure>[];
    // Before any comparison: a dimension that is zero, negative, infinite or
    // NaN is not a dimension, and every comparison below answers false for a
    // NaN - so the panel would pass every limit it cannot even be measured
    // against.
    for (final (String what, double v) in <(String, double)>[
      ('the clear space between ribs', ribSpacingMm),
      ('the rib width', ribWidthMm),
      ('the topping', toppingMm),
      ('the overall depth', depthMm),
    ]) {
      if (!(v > 0) || !v.isFinite) {
        out.add(
          RibLimitFailure(
            clause: '6-2-2-1 p.6-14',
            what: what,
            required: 'a finite number greater than zero',
            given: v,
            unit: 'mm',
          ),
        );
      }
    }
    final clause = kind == RibbedKind.ribbed
        ? '6-2-2-1 p.6-14'
        : '6-2-3 p.6-15';
    if (ribSpacingMm > spacingLimitMm) {
      out.add(
        RibLimitFailure(
          clause: clause,
          what: kind == RibbedKind.ribbed
              ? 'the clear space between ribs'
              : 'the spacing between rib centres',
          required: 'not more than ${spacingLimitMm.toStringAsFixed(0)} mm',
          given: ribSpacingMm,
          unit: 'mm',
        ),
      );
    }
    final widthFloor = 100.0 > ribWidthFromDepthMm
        ? 100.0
        : ribWidthFromDepthMm;
    if (ribWidthMm < widthFloor) {
      out.add(
        RibLimitFailure(
          clause: clause,
          what: 'the rib width',
          required:
              'at least ${widthFloor.toStringAsFixed(0)} mm '
              '(100 mm or ${kind == RibbedKind.ribbed ? 't/3' : 't/4'}, '
              'whichever is larger)',
          given: ribWidthMm,
          unit: 'mm',
        ),
      );
    }
    final toppingFloor = 50.0 > toppingFromSpacingMm
        ? 50.0
        : toppingFromSpacingMm;
    if (toppingMm < toppingFloor) {
      out.add(
        RibLimitFailure(
          clause: clause,
          what: 'the topping',
          required:
              'at least ${toppingFloor.toStringAsFixed(1)} mm '
              '(50 mm or ${kind == RibbedKind.ribbed ? 'e/10' : 'e/12'}, '
              'whichever is larger)',
          given: toppingMm,
          unit: 'mm',
        ),
      );
    }
    return out;
  }
}

/// Which α/β table a two-way ribbed panel is distributed with.
enum RibbedTwoWayTable {
  /// Table (6-2-a) p.6-9: complete compression flange, α + β < 1.
  completeFlange,

  /// Table (6-2-b) p.6-15: incomplete compression flange, α + β = 1.
  incompleteFlange,
}

/// The branch, or the reason there is none.
class RibbedTwoWayBranch {
  const RibbedTwoWayBranch({
    this.table,
    this.refusal,
    required this.clause,
    required this.caseInWords,
  });

  /// Null when the code prints no α/β table for this case.
  final RibbedTwoWayTable? table;

  /// Why there is no table, in words the screen can print.
  final String? refusal;

  /// The clause the answer comes from. The page prints 6-2-2-3 as «3-2-2-6»,
  /// and the two cases under its item «ب» are numbered 1 and 2 in a plain list,
  /// so there is no printed sub-item number to quote: the case is described in
  /// words instead.
  final String clause;

  /// The case in words, for the screen: which flange, which live load, which
  /// table. A printed sub-item number does not exist for either case.
  final String caseInWords;

  bool get hasTable => table != null;
}

/// The live load above which the code stops pointing at table (6-2-a).
const double kRibbedHeavyLiveKnm2 = 5.0;

/// Which table, and from which clause. See the file header for the reading.
RibbedTwoWayBranch ribbedTwoWayBranch({
  required double liveLoadKnm2,
  required bool flangeComplete,
}) {
  if (!flangeComplete) {
    // Type 2: the incomplete flange, table (6-2-b), whatever the live load.
    return const RibbedTwoWayBranch(
      table: RibbedTwoWayTable.incompleteFlange,
      clause: '6-2-2-3, p.6-15 \u00b7 case (ب)(2)',
      caseInWords:
          'incomplete compression flange, any live load \u2192 Table (6-2 b)',
    );
  }
  if (liveLoadKnm2 <= kRibbedHeavyLiveKnm2) {
    // The page prints this table as (أ-2-6). The print's clause numbers are
    // set in mirror, so that reads 6-2-a, and the printed title names two-way
    // ribbed slabs whose compression flange is complete as well as solid slabs
    // on walls. Read again at 450 dpi on 24 Dec 2026, and the numbers match the
    // transcription row for row.
    return const RibbedTwoWayBranch(
      table: RibbedTwoWayTable.completeFlange,
      clause: '6-2-2-3, p.6-15 \u00b7 case (ب)(1)',
      caseInWords:
          'full compression flange, live load 5 kN/m\u00b2 or less \u2192 '
          'Table (6-2)',
    );
  }
  // The heavy live load with a complete flange: case (ب)(1) of 6-2-2-3
  // sends it to table
  // (6-3), and (6-3) is the flat slab's minimum thickness table. No α/β is
  // printed for this case, and (6-2-a) is a different assumption.
  return const RibbedTwoWayBranch(
    clause: '6-2-2-3, p.6-15 \u00b7 case (ب)(1)',
    caseInWords:
        'full compression flange, live load above 5 kN/m\u00b2 \u2192 '
        'Table (6-3)',
    refusal:
        'The code sends a complete compression flange with a live load above '
        '5 kN/m² to table (6-3), and table (6-3) is the flat slab minimum '
        'thickness table, not an α/β table. No α/β values are printed for this '
        'case, and table (6-2-a) is not used for it: the two rest on different '
        'assumptions. Design the panel as a flat slab, or state the flange as '
        'incomplete and use table (6-2-b).',
  );
}

/// α and β for a two-way ribbed panel, or null when the case has no table or r
/// is outside the printed range.
TwoWayAlphaBeta? ribbedTwoWayAlphaBeta({
  required double r,
  required double liveLoadKnm2,
  required bool flangeComplete,
}) {
  final branch = ribbedTwoWayBranch(
    liveLoadKnm2: liveLoadKnm2,
    flangeComplete: flangeComplete,
  );
  final table = branch.table;
  if (table == null) return null;
  return twoWayAlphaBeta(
    r,
    flange: table == RibbedTwoWayTable.incompleteFlange
        ? CompressionFlange.incomplete
        : CompressionFlange.complete,
  );
}

/// The two-way moments of a ribbed panel, from the table its flange gives it.
class RibbedTwoWayMoments {
  const RibbedTwoWayMoments({
    required this.alpha,
    required this.beta,
    required this.shortSpanM,
    required this.longSpanM,
    required this.mShortKNmPerM,
    required this.mLongKNmPerM,
    required this.interpolated,
    required this.basis,
    required this.factor,
    required this.momentCase,
    required this.momentClause,
  });

  final double alpha, beta;
  final double shortSpanM, longSpanM;

  /// α·wu·Ls²/denominator and β·wu·Ll²/denominator, kNm per metre.
  final double mShortKNmPerM, mLongKNmPerM;

  /// True when α and β were interpolated between two printed rows.
  final bool interpolated;

  /// The table the pair came from.
  final String basis;

  /// The coefficient the moment was taken with, and the case and clause it came
  /// from. All three travel with the moment, so the sheet prints the number and
  /// where it came from: a coefficient the reader cannot trace is a number he
  /// has to take on trust.
  final double factor;
  final SlabMomentCase momentCase;
  final String momentClause;

  /// α + β: below 1 for table (6-2-a), exactly 1 for (6-2-b).
  double get sum => alpha + beta;
}

/// The moment in each direction for a two-way ribbed panel.
///
/// [denominator] is the span denominator the moments are taken with, from
/// 6-2-1-1-1. It is a parameter and not a constant here: this module has not
/// read that clause, and a denominator invented in the engine would be a number
/// with no source behind it.
///
/// Null when the case has no printed α/β (a complete flange above 5 kN/m²), or
/// when the ratio is outside the tables' 1.0 to 2.0.
RibbedTwoWayMoments? ribbedTwoWayMoments({
  required double shortSpanM,
  required double longSpanM,
  required double wuKnm2,
  required double liveLoadKnm2,
  required bool flangeComplete,
  required SlabMomentCase momentCase,
}) {
  if (shortSpanM <= 0 || longSpanM <= 0) return null;
  final f = slabMomentFactorFor(momentCase);
  final r = longSpanM / shortSpanM;
  final ab = ribbedTwoWayAlphaBeta(
    r: r,
    liveLoadKnm2: liveLoadKnm2,
    flangeComplete: flangeComplete,
  );
  if (ab == null) return null;
  return RibbedTwoWayMoments(
    alpha: ab.alpha,
    beta: ab.beta,
    shortSpanM: shortSpanM,
    longSpanM: longSpanM,
    mShortKNmPerM: ab.alpha * f.factor * wuKnm2 * shortSpanM * shortSpanM,
    mLongKNmPerM: ab.beta * f.factor * wuKnm2 * longSpanM * longSpanM,
    interpolated: ab.interpolated,
    basis: ab.basis,
    factor: f.factor,
    momentCase: momentCase,
    momentClause: f.clause,
  );
}

/// The sub-slab the blocks sit under: the topping spanning between the ribs.
///
/// 6-2-2-1 p.6-14 says the blocks are not effective statically, so the load
/// between ribs is carried by the topping over the clear width, designed as a
/// one-way slab on that span. That is the same steel [toppingSteelFor] gives:
/// this record names the span and the moment it is designed for, so the sheet
/// can say which sub-slab it is. The note in 6-2-2-4 that the blocks must be
/// designed as sub-slabs is not read in this app; what is designed is the
/// topping, and the block carries nothing.
class HollowBlockSubSlab {
  const HollowBlockSubSlab({
    required this.clearSpanMm,
    required this.momentKNmPerM,
    required this.steelMm2PerM,
    required this.caveat,
  });

  /// The clear width between the faces of two ribs, mm.
  final double clearSpanMm;

  /// The moment per metre on that span: w l^2 / 8.
  final double momentKNmPerM;

  /// The steel the sub-slab needs, mm2/m.
  final double steelMm2PerM;

  /// What this is and what it is not. Never empty.
  final String caveat;
}

/// The sub-slab between two ribs.
///
/// It spans the CLEAR space between two ribs, e - the slab between the blocks -
/// so this takes e and does not subtract the rib width again. It used to be
/// handed the spacing field and subtract b from it, which on a ribbed panel at
/// e = 500 gave 380 mm: a sub-slab designed for a span 120 mm shorter than the
/// one it has, in the unconservative direction.
HollowBlockSubSlab? hollowBlockSubSlabFor({
  required double clearSpaceMm,
  required double ribWidthMm,
  required double toppingMm,
  required double wuKnm2,
  required double coverMm,
  required double barMm,
  required double fcu,
  required double fy,
}) {
  final clearMm = clearSpaceMm;
  if (clearMm <= 0 || toppingMm <= 0 || wuKnm2 <= 0) return null;
  final clearM = clearMm / 1000;
  final moment = wuKnm2 * clearM * clearM / 8;
  final steel = toppingSteelFor(
    clearBetweenRibsM: clearM,
    toppingMm: toppingMm,
    coverMm: coverMm,
    barMm: barMm,
    wuKnm2: wuKnm2,
    fcu: fcu,
    fy: fy,
    momentCase: SlabMomentCase.simplySupported,
  );
  if (steel == null) return null;
  final provided = steel.asFlexureMm2PerM > steel.asMinMm2PerM
      ? steel.asFlexureMm2PerM
      : steel.asMinMm2PerM;
  return HollowBlockSubSlab(
    clearSpanMm: clearMm,
    momentKNmPerM: moment,
    steelMm2PerM: provided,
    caveat:
        'The blocks are not effective statically (6-2-2-1 p.6-14), so the '
        'sub-slab between two ribs is the topping: '
        '${clearMm.toStringAsFixed(0)} mm clear, w l^2/8 = '
        '${moment.toStringAsFixed(1)} kNm/m, and the steel above is what it '
        'needs. The note in 6-2-2-4 that the blocks must be designed as '
        'sub-slabs is not read in this app, so the block itself carries '
        'nothing here.',
  );
}

/// What the rib's bottom bars are, and where they may stop.
///
/// The note on curtailment in 6-2-2-4 is read in this app: it sets a solid zone
/// over the support and prints no length, so the solid zone is taken as the
/// support width. What is computed here is the bar count the steel asks for, the
/// development length the app already has (4-2-5-4-1), and a cut-off point only
/// where the moment along the span is known: a one-way panel on a uniform load
/// has M(x) = w x (L - x) / 2, so a bar may stop where the bars that run on can
/// still carry M(x), plus the development length. A two-way panel's α and β give
/// the mid-span and support moments and not the distribution between them, so no
/// cut-off is claimed there.
class RibCurtailment {
  const RibCurtailment({
    required this.barsRequired,
    required this.barsToSupport,
    required this.developmentMm,
    required this.cutOffFromFaceMm,
    required this.caveat,
    this.noLongerRequiredFromFaceMm,
  });

  /// The bars one rib needs for the steel the design asks for.
  final int barsRequired;

  /// The bars that run the whole span to the support.
  final int barsToSupport;

  /// The development length of one bar, mm.
  final double developmentMm;

  /// Where the bars that do not run to the support may stop, measured from the
  /// face of the support. Null when the app does not know the moment along the
  /// span.
  final double? cutOffFromFaceMm;

  /// The section where the bars that run on stop being enough, measured from the
  /// face of the support: the point cl 4-2-5-4 item أ calls the section the bars
  /// are no longer required at. [cutOffFromFaceMm] minus this is the length the
  /// clause makes them extend past it.
  final double? noLongerRequiredFromFaceMm;

  /// What this is and what it is not. Never empty.
  final String caveat;
}

/// The bottom bars of a rib and where they may stop.
RibCurtailment? ribCurtailment({
  required double asRequiredMm2,
  required double barMm,
  required double spanMm,
  required double wuKnm2,
  required double ribSpacingM,
  required double ribWidthMm,
  required double depthMm,
  required double coverMm,
  required double fy,
  required double fcu,
  required bool oneWay,
  required bool continuous,
}) {
  // A rib that cannot carry its moment has no steel area: flexureAs returns
  // infinity, and `(infinity / barArea).ceil()` throws before any row is built.
  // The panel is refused by refusalReason instead; nothing here is counted from
  // a number that does not exist.
  if (!(asRequiredMm2 > 0) ||
      !(barMm > 0) ||
      !(spanMm > 0) ||
      !asRequiredMm2.isFinite ||
      !barMm.isFinite ||
      !spanMm.isFinite) {
    return null;
  }
  final barArea = math.pi * barMm * barMm / 4;
  final bars = (asRequiredMm2 / barArea).ceil();
  if (bars <= 0) return null;
  final ld = developmentLengthMm(
    phiMm: barMm,
    fy: fy,
    fcu: fcu,
    surface: BarSurface.deformed,
  );
  // Two bars run the whole span: the least this app can ask for without the
  // clause that says how many must continue.
  final toSupport = math.min(2, bars);
  if (!oneWay || continuous) {
    return RibCurtailment(
      barsRequired: bars,
      barsToSupport: bars,
      developmentMm: ld,
      cutOffFromFaceMm: null,
      noLongerRequiredFromFaceMm: null,
      caveat:
          'The curtailment note in 6-2-2-4 is read: it sets a solid zone over '
          'the support and prints no length, so this app takes the solid zone '
          'as the support width and every bar runs to the support. A two-way '
          'or continuous panel has no moment diagram along the span here: the '
          'tables give the mid-span and support moments, not the distribution '
          'between them, so the development length of ${ld.toStringAsFixed(0)} '
          'mm is the only anchorage this app claims.',
    );
  }
  // One-way, simply supported: the moment at x from the face is
  // w x (L - x) / 2, and the bars that run on carry what is left at the point
  // the others stop.
  final capacity = _ribCapacityKNm(
    bars: toSupport,
    barArea: barArea,
    ribWidthMm: ribWidthMm,
    depthMm: depthMm,
    coverMm: coverMm,
    fcu: fcu,
    fy: fy,
  );
  final wPerRib = wuKnm2 * ribSpacingM;
  // Walk out from the face of the support: the moment rises towards mid-span,
  // and the bars that run on stop being enough at the first point where it
  // passes their capacity. The bars that stop are anchored past that point by
  // the development length.
  // cl 4-2-5-4 item أ, printed p.4-54, read at 600 dpi on 30 December: a bar
  // that stops must extend past the section it is no longer required at by
  // (l_d + 0.30d). The 0.30d is the shift of the moment curve the clause names
  // in the same sentence - "مقاسة من توزيع العزوم قبل الترحيل" - and it was not
  // here: the bars stopped l_d past that section, a bar's length short of where
  // the clause puts them.
  final double d = depthMm - coverMm - barMm / 2;
  final double shift = 0.3 * d;
  // The second condition on the same item, figure (25-4) on printed p.4-55:
  // the tail - the distance from the bar's end back to the section it is no
  // longer required at - is not less than (0.7d or 10 phi) or L/20. The clause's
  // own sentence on p.4-54 puts the same floor as d or (10 phi + 0.3d), so every
  // form the page prints is taken and the largest governs: each of them is a
  // minimum, and a floor that is left out shortens the bar.
  final double tailFloor = <double>[
    0.7 * d,
    10 * barMm,
    spanMm / 20,
    d,
    10 * barMm + shift,
  ].reduce(math.max);
  final double extension = math.max(ld + shift, tailFloor);
  double? required;
  double? cutOff;
  for (var x = 0.0; x <= spanMm / 2; x += 5) {
    final m = wPerRib * (x / 1000) * ((spanMm - x) / 1000) / 2;
    if (m > capacity) {
      required = math.max(0, x - 5);
      cutOff = required + extension;
      break;
    }
  }
  return RibCurtailment(
    barsRequired: bars,
    barsToSupport: toSupport,
    developmentMm: ld,
    cutOffFromFaceMm: cutOff == null ? null : math.min(cutOff, spanMm),
    noLongerRequiredFromFaceMm:
        required == null ? null : math.min(required, spanMm),
    caveat:
        'The curtailment note in 6-2-2-4 is read: it sets a solid zone over the '
        'support and prints no length, so this app takes the solid zone as the '
        'support width. What is computed is where the bars that do not run to '
        'the support stop '
        'carrying the moment of a uniform load '
        '(${required == null ? '-' : '${required.toStringAsFixed(0)} mm'}), plus '
        'the development length of ${ld.toStringAsFixed(0)} mm and the 0.30d '
        'shift of cl 4-2-5-4 item أ (${shift.toStringAsFixed(0)} mm at an '
        'effective depth of ${d.toStringAsFixed(0)} mm), on a span of '
        '${(spanMm / 1000).toStringAsFixed(2)} m.',
  );
}

/// The moment one rib carries with this many bars, kNm.
double _ribCapacityKNm({
  required int bars,
  required double barArea,
  required double ribWidthMm,
  required double depthMm,
  required double coverMm,
  required double fcu,
  required double fy,
}) {
  final as = bars * barArea;
  // The effective depth is h - cover - db/2, as every other element takes it.
  // `depthMm - coverMm` counted the bar's own radius as concrete, so a phi 12
  // rib was given 6 mm of lever arm it does not have: a higher moment capacity
  // from the same bars, which reads as less steel needed. The diameter is not a
  // parameter here, so it comes from the area the caller already passes.
  final dbMm = math.sqrt(4 * barArea / math.pi);
  final d = depthMm - coverMm - dbMm / 2;
  final a = as * fy / (0.67 * fcu * ribWidthMm);
  return as * fy / 1.15 * (d - a / 2) / 1e6;
}

/// How the panel's ends are held, as the engineer enters it.
///
/// The moment cases of 6-2-2 p.6-5 hang off this: a simply supported panel has
/// no support moment, a continuous one has Eq [6-2] (-w l^2/16), and an end
/// span partly fixed at one end has Eq [6-3] (-w l^2/24). The state is entered,
/// never assumed: null here is a panel whose support is not known, and a panel
/// whose support is not known has no support moment.
enum RibbedSupportState {
  simplySupported,
  continuous,
  endSpan;

  /// The hogging case this state gives, or null when it has none.
  SlabMomentCase? get hoggingCase => switch (this) {
    RibbedSupportState.simplySupported => null,
    RibbedSupportState.continuous => SlabMomentCase.continuousSupportHogging,
    RibbedSupportState.endSpan => SlabMomentCase.partiallyFixedEndHogging,
  };

  /// The clause the case comes from.
  String get clause => switch (this) {
    RibbedSupportState.simplySupported => 'no support moment: 6-4-a p.6-5',
    RibbedSupportState.continuous => 'Eq [6-2] p.6-5',
    RibbedSupportState.endSpan => 'Eq [6-3] p.6-5',
  };

  /// The word the screen shows.
  String get label => switch (this) {
    RibbedSupportState.simplySupported => 'simply supported',
    RibbedSupportState.continuous => 'continuous',
    RibbedSupportState.endSpan => 'end span',
  };
}

/// The least bearing 6-2-2-4 p.6-15 allows a ribbed slab to sit on, in mm.
const double kRibbedBearingMm = 200;

/// What the spans entered for a panel give the design, under 6-2-1-1-1 p.6-3.
class RibbedSpanCheck {
  const RibbedSpanCheck({
    required this.clearSpanM,
    required this.ccSpanM,
    required this.effectiveSpanM,
    required this.governedBy,
    required this.impossible,
    required this.inconsistent,
    this.fromColumnWidthsMm,
  });

  /// The clear span the engineer entered, in metres.
  final double clearSpanM;

  /// The centre-to-centre span: from the project grid, or entered.
  final double ccSpanM;

  /// The effective span the design is taken on, in metres.
  final double effectiveSpanM;

  /// Which term of 6-2-1-1-1 set the effective span.
  final String governedBy;

  /// The clear span is longer than the centre-to-centre span.
  final bool impossible;

  /// The column widths given do not add up to the centre-to-centre span.
  final bool inconsistent;

  /// What the column widths give, when they were given.
  final double? fromColumnWidthsMm;

  /// The design span is longer than the entered clear span, which is the
  /// ordinary case: the moment taken on the clear span alone is the smaller.
  bool get underConservative => effectiveSpanM > clearSpanM + 1e-9;

  /// How far under, in per cent of the clear span's moment. The moment goes
  /// with the span squared.
  double get underPercent {
    if (clearSpanM <= 0) return 0;
    final r = effectiveSpanM / clearSpanM;
    return (r * r - 1) * 100;
  }

  /// The sentence for the screen. Never empty.
  String get caveat {
    if (impossible) {
      return 'the clear span ${clearSpanM.toStringAsFixed(2)} m is longer than '
          'the centre-to-centre span ${ccSpanM.toStringAsFixed(2)} m: that '
          'cannot be built, so the panel is not designed.';
    }
    final parts = <String>[
      'the design span is the effective span of 6-2-1-1-1, '
          '${(effectiveSpanM * 1000).toStringAsFixed(0)} mm '
          '(${governedBy}), not the clear span '
          '${(clearSpanM * 1000).toStringAsFixed(0)} mm',
    ];
    if (underConservative) {
      parts.add(
        'a moment taken on the clear span alone would be '
        '${underPercent.toStringAsFixed(1)}% under this one',
      );
    }
    if (inconsistent) {
      parts.add(
        'the centre-to-centre span ${(ccSpanM * 1000).toStringAsFixed(0)} mm '
        'is not the clear span plus half of each column: the widths give '
        '${fromColumnWidthsMm!.toStringAsFixed(0)} mm, so one of the two is '
        'wrong',
      );
    }
    // Each part after the first starts a sentence, so it starts with a capital.
    final out = <String>[parts.first];
    for (final part in parts.skip(1)) {
      out.add('${part[0].toUpperCase()}${part.substring(1)}');
    }
    return '${out.join('. ')}.';
  }
}

/// The span check of a panel, from the clear span, the centre-to-centre span
/// and the column widths when they are known.
///
/// The centre-to-centre span is the project grid's when it has one; the widths
/// are only used to check that the two agree, never to replace the grid.
RibbedSpanCheck? ribbedSpanCheck({
  required double clearSpanM,
  required double ccSpanM,
  required double depthMm,
  List<double> columnWidthsMm = const [],
}) {
  if (!(clearSpanM > 0) ||
      !(ccSpanM > 0) ||
      !(depthMm > 0) ||
      !clearSpanM.isFinite ||
      !ccSpanM.isFinite ||
      !depthMm.isFinite) {
    return null;
  }
  final impossible = clearSpanM > ccSpanM + 1e-9;
  double? fromWidths;
  var inconsistent = false;
  if (columnWidthsMm.length >= 2) {
    fromWidths =
        clearSpanM * 1000 + (columnWidthsMm.first + columnWidthsMm.last) / 2;
    inconsistent = (fromWidths - ccSpanM * 1000).abs() > 5;
  }
  final span = effectiveSpanMm(
    clearSpanMm: clearSpanM * 1000,
    slabThicknessMm: depthMm,
    centreToCentreMm: ccSpanM * 1000,
  );
  return RibbedSpanCheck(
    clearSpanM: clearSpanM,
    ccSpanM: ccSpanM,
    effectiveSpanM: (span?.mm ?? clearSpanM * 1000) / 1000,
    governedBy: span?.governedBy ?? 'the clear span',
    impossible: impossible,
    inconsistent: inconsistent,
    fromColumnWidthsMm: fromWidths,
  );
}

/// A transverse rib requirement and the clause line that goes with it.
class TransverseRibs {
  const TransverseRibs({required this.count, required this.basis});

  /// How many transverse ribs the clause asks for at mid-span.
  final int count;

  /// The clause and page the count comes from. The clause prints its spans in
  /// METRES - «5.00 م», and «4.00 م و7.00 م» - so there is no reading to warn
  /// about here: this is the code's own sentence, printed as it prints it.
  final String basis;
}

/// The transverse ribs of 6-2-2-2, printed pp.6-14 and 6-15, from the live load
/// and the span.
///
/// One rib at mid-span when the live load is 3 kN/m² or less. Above it, one rib
/// for a span of 4.00 to 7.00 m and three for a span over 7.00 m.
///
/// CODE, not an inference: the clause prints ٣ كيلو نيوتن/م٢ and the spans
/// ٥٫٠٠ م / ٤٫٠٠ م و٧٫٠٠ م, and these thresholds are that sentence. An earlier
/// version carried a caveat saying the print was in millimetres and that
/// reading it as metres was an inference; the print is in metres, so the caveat
/// was wrong and it is gone.
TransverseRibs transverseRibsFor({
  required double liveLoadKnm2,
  required double spanM,
}) {
  const basis =
      'CODE | 6-2-2-2 pp.6-14, 6-15: with a live load of 3 kN/m² or less AND a '
      'span over 5.00 m, one transverse rib at mid-span; with a live load above '
      '3 kN/m², one rib for a span of 4.00 to 7.00 m and three over 7.00 m. A '
      'span below those is a case the clause does not reach, and it asks for '
      'none.';
  // A panel the clause does not reach gets none, and none is not a refusal: the
  // panel is still designed, and the schedule prints no transverse-rib row.
  // Until 29 Dec 2026 this answered one rib for every panel with a light live
  // load whatever its span, which counted steel the page does not ask for.
  if (!(liveLoadKnm2 > 0) ||
      !(spanM > 0) ||
      !liveLoadKnm2.isFinite ||
      !spanM.isFinite) {
    return const TransverseRibs(count: 0, basis: basis);
  }
  if (liveLoadKnm2 <= 3.0) {
    // the clause's "longer than 5.00 m": 5.00 m exactly is not longer than 5.00 m.
    return TransverseRibs(count: spanM > 5.0 ? 1 : 0, basis: basis);
  }
  if (spanM > 7.0) {
    return const TransverseRibs(count: 3, basis: basis);
  }
  if (spanM >= 4.0) {
    return const TransverseRibs(count: 1, basis: basis);
  }
  return const TransverseRibs(count: 0, basis: basis);
}

/// One rib's shear at the support, with the two increases of 6-1 (د).
///
/// The clause, printed p.6-1: continuity may be neglected for the reactions of
/// continuous slabs within 10 % on spans and loads, **with the reaction at the
/// first support raised by 10 % and the shear at the face of the first interior
/// support of an end span raised by 20 %.** Those two are the clause's numbers,
/// not this file's, and they apply to a continuous or end-span panel and to
/// nothing else.
class RibbedShear {
  const RibbedShear({
    required this.reactionPerRibKN,
    required this.shearAtFaceKN,
    required this.shearAtDKnm,
    required this.stressNmm2,
    required this.qcuNmm2,
    required this.reactionIncrease,
    required this.shearIncrease,
    required this.basis,
  });

  /// The reaction one rib puts on its support, kN, after the clause's increase.
  final double reactionPerRibKN;
  final double shearAtFaceKN;

  /// The shear at d from the face of the support, kN: the section the check is
  /// taken at.
  final double shearAtDKnm;

  /// That shear as a stress on the rib's own width, N/mm2.
  final double stressNmm2;

  /// The concrete's own limit, 0.16 sqrt(fcu/gamma_c), N/mm2 - the same limit
  /// the solid slab's sheet prints, cl. 6-2-1-2-4.
  final double qcuNmm2;

  /// The factors the clause added, 1.0 when it did not apply.
  final double reactionIncrease;
  final double shearIncrease;

  final String basis;

  bool get ok => stressNmm2 <= qcuNmm2;

  /// What the engineer does about a section that is not enough, in words.
  ///
  /// Empty when the stress is inside the limit. When it is not, the code asks
  /// for no shear reinforcement in a rib: 6-2-2-4 p.6-15 sends rib shear to
  /// 6-2-1-3-1, the solid two-way slab clause, and neither carries a stirrup
  /// rule. So the answer is a bigger section, and saying so is the difference
  /// between a row that fails and a row that tells him what to change.
  String get advice => ok
      ? ''
      : 'the section is not enough: ${stressNmm2.toStringAsFixed(3)} N/mm2 '
            'against a limit of ${qcuNmm2.toStringAsFixed(3)}. Deepen the rib '
            'before widening it: depth buys more capacity per kilogram of steel '
            'than width does. The code asks for no shear reinforcement in a rib - '
            '6-2-2-4 p.6-15 sends rib shear to 6-2-1-3-1, the solid two-way '
            'slab clause, and neither carries a stirrup rule - so a bigger '
            'section is the answer.';
}

RibbedShear? ribbedShearFor({
  required double wuKnm2,
  required double clearSpaceMm,
  required double ribWidthMm,
  required double spanM,
  required double depthMm,
  required double coverMm,

  /// The rib's bar. The critical section is taken d from the face of the
  /// support, and d is the effective depth: h - cover - db/2, as the rib's own
  /// steel takes it. Counting the bar's radius as concrete moved the critical
  /// section further from the face, which lowers the shear at it and would
  /// under-count the shear steel the section needs.
  required double barMm,
  required double fcu,
  required RibbedSupportState? support,
}) {
  // The stress below is divided by `ribWidthMm * d`, so the guard is on those
  // two, not on the pitch: a zero rib width left `pitchM` positive and the
  // division by zero came out as an infinity in the row.
  if (!(wuKnm2 > 0) ||
      !(clearSpaceMm >= 0) ||
      !(ribWidthMm > 0) ||
      !(spanM > 0) ||
      !(depthMm > 0) ||
      !(coverMm >= 0) ||
      !(barMm > 0) ||
      !(fcu > 0) ||
      !wuKnm2.isFinite ||
      !clearSpaceMm.isFinite ||
      !ribWidthMm.isFinite ||
      !spanM.isFinite ||
      !depthMm.isFinite ||
      !coverMm.isFinite ||
      !barMm.isFinite ||
      !fcu.isFinite) {
    return null;
  }
  final double pitchM = (clearSpaceMm + ribWidthMm) / 1000;
  final double d = depthMm - coverMm - barMm / 2;
  if (!(pitchM > 0) || !(d > 0)) return null;
  final double wPerRib = wuKnm2 * pitchM;
  final double atFace = wPerRib * spanM / 2;
  // The critical section is d from the face.
  final double atD = atFace - wPerRib * (d / 1000);
  final bool continuous = support == RibbedSupportState.continuous;
  final bool endSpan = support == RibbedSupportState.endSpan;
  final double reactionFactor = continuous || endSpan ? 1.10 : 1.0;
  final double shearFactor = endSpan ? 1.20 : 1.0;
  final double stress = (atD * shearFactor * 1000) / (ribWidthMm * d);
  return RibbedShear(
    reactionPerRibKN: atFace * reactionFactor,
    shearAtFaceKN: atFace * shearFactor,
    shearAtDKnm: atD * shearFactor,
    stressNmm2: stress,
    qcuNmm2: 0.16 * math.sqrt(fcu / 1.5),
    reactionIncrease: reactionFactor,
    shearIncrease: shearFactor,
    basis: continuous || endSpan
        ? '6-1 (d), printed p.6-1: reaction at the first support +10%, shear at '
            'the face of the first interior support of an end span +20%'
        : 'no increase: the panel is stated simply supported, and 6-1 (d) is '
            'about continuous slabs',
  );
}

/// The steel of one rib, and whether the minimum governs it.
class RibSteel {
  const RibSteel({
    required this.momentPerRibKNm,
    required this.effectiveDepthMm,
    required this.asRequiredMm2,
    required this.asMinMm2,
    required this.governedByMinimum,
    required this.overStressed,
    required this.basis,
  });

  /// The moment one rib carries: the moment per metre times its tributary
  /// width, which is the rib spacing.
  final double momentPerRibKNm;
  final double effectiveDepthMm;

  /// The steel the moment asks for, or the minimum when that is larger.
  final double asRequiredMm2;
  final double asMinMm2;

  /// True when the minimum, not the moment, set [asRequiredMm2].
  final bool governedByMinimum;

  /// True when the section cannot carry the moment at all: the concrete is
  /// exhausted before the steel yields, so there is no area to report.
  final bool overStressed;

  /// The clause and the reading the minimum comes from.
  final String basis;
}

/// How many ribs cross a panel, counted over the run the ribs are SPACED
/// along.
///
/// A rib spans the panel one way and is repeated across it the other way, so
/// the count is read on the side PERPENDICULAR to the span the rib carries:
/// a 4.75 x 5.75 m bay with ribs on the short span has them spread over the
/// 5.75 m, not the 4.75. The drawing and the schedule both ask here, so a plate
/// and a bill cannot disagree about how many ribs a panel has.
int ribCountAcross({required double widthMm, required double pitchMm}) {
  if (!(widthMm > 0) || !(pitchMm > 0)) return 0;
  if (!widthMm.isFinite || !pitchMm.isFinite) return 0;
  return (widthMm / pitchMm).floor() + 1;
}

/// Whether the bars a rib asks for fit across the rib, and how many do.
///
/// A rib is not a beam: it has no links, its bars sit between two faces with
/// the cover on each, and they are laid in ONE row - a second row in a 240 mm
/// rib leaves no concrete under it and the clause designs the rib as a
/// T-section in one row. So the width the bars can use is b - 2c, and a count
/// that does not fit it is a rib that cannot be built, not a bar to schedule.
class RibBarFit {
  const RibBarFit({
    required this.barsRequired,
    required this.barsPerLayer,
    required this.usableMm,
    required this.gapMm,
    required this.widthMm,
    required this.coverMm,
    required this.barMm,
    required this.areaMm2,
    required this.aggregateMm,
  });

  /// The bars the steel area needs, at [barMm].
  final int barsRequired;

  /// The bars that fit across the rib in one row.
  final int barsPerLayer;

  /// The width the bars can use, b - 2c.
  final double usableMm;

  /// The clear gap the code asks between two of them.
  final double gapMm;
  final double widthMm, coverMm, barMm;

  /// The mix's nominal maximum aggregate the gap was read with, mm. Zero when
  /// the panel was designed without one, and then [gapMm] is the bar's own
  /// diameter with a 25 mm floor - an assumption the sheet has to print.
  final double aggregateMm;

  /// The area the count was made for, mm2.
  final double areaMm2;

  bool get fits => barsRequired <= barsPerLayer;

  /// The rib width the count would need, mm: the bars, the gaps between them,
  /// and the cover on each side. The number the refusal asks the engineer for.
  double get widthRequiredMm => barsRequired <= 0
      ? widthMm
      : barsRequired * barMm + (barsRequired - 1) * gapMm + 2 * coverMm;
}

/// The bars of [areaMm2] laid across a rib of [widthMm], in one row.
///
/// The clear gap is the code's own, cl. 7-3-3-1 item ب printed p.7-6: the
/// greater of the bar's diameter and 25 mm - the same gap the schedules check,
/// read through [spacingRequirement] so a rib and a beam cannot ask for two
/// different pours. The aggregate is not entered in the slab's inputs, so the
/// gap here is the bar's diameter with 25 mm as the floor, which is the rule
/// without the aggregate's term and never smaller than the rule with it.
RibBarFit ribBarFitFor({
  required double areaMm2,
  required double widthMm,
  required double coverMm,
  required double barMm,
  double aggregateMm = 0,
}) {
  // With the mix's aggregate the gap is the clause's own: the greater of the
  // bar and one and a half times the aggregate. Without it the bar's diameter
  // stands, with 25 mm as the floor the schedules already use - and that is an
  // assumption, not the clause, so [RibBarFit.aggregateMm] stays zero and the
  // sheet says which gap it was checked against.
  final double gap = aggregateMm > 0 && aggregateMm.isFinite
      ? math.max(barMm, 1.5 * aggregateMm)
      : math.max(25.0, barMm);
  final double barArea = math.pi * barMm * barMm / 4;
  final bool areaOk = areaMm2 > 0 && areaMm2.isFinite;
  final bool barOk = barMm > 0 && barMm.isFinite;
  final int bars = areaOk && barOk ? (areaMm2 / barArea).ceil() : 0;
  final double usable = widthMm - 2 * coverMm;
  final int perLayer = barOk && usable > 0
      ? ((usable + gap) / (barMm + gap)).floor()
      : 0;
  return RibBarFit(
    barsRequired: bars,
    barsPerLayer: perLayer,
    usableMm: usable,
    gapMm: gap,
    widthMm: widthMm,
    coverMm: coverMm,
    barMm: barMm,
    areaMm2: areaMm2,
    aggregateMm: aggregateMm > 0 && aggregateMm.isFinite ? aggregateMm : 0,
  );
}

/// The steel of a rib at one section.
///
/// The moment per metre becomes a moment per rib through the rib's tributary
/// width, which is the spacing between ribs. The flexure steel and the minimum
/// use the app's own slab functions (flexureAs, and the four-term floor of
/// 6-2-1-2-3 read on the gross rib section b·t, not on d), so a rib and a solid
/// strip of the same depth cannot end up with two different minimums.
///
/// Null when a dimension is not positive: a section that is not described
/// cannot be designed, and a zero here would print a number that looks like a
/// design.
RibSteel? ribSteelFor({
  required double momentKNmPerM,
  required double ribSpacingM,
  required double ribWidthMm,
  required double depthMm,
  required double coverMm,
  required double barMm,
  required double fcu,
  required double fy,
}) {
  // `!(x > 0)` and not `x <= 0`: a NaN input passes every `<= 0` test and then
  // travels into the arithmetic as a NaN row. A guard that lets the value it
  // guards against through is not a guard.
  if (!(ribSpacingM > 0) ||
      !(ribWidthMm > 0) ||
      !(depthMm > 0) ||
      !(coverMm >= 0) ||
      !(barMm > 0) ||
      !(fcu > 0) ||
      !(fy > 0) ||
      !ribSpacingM.isFinite ||
      !ribWidthMm.isFinite ||
      !depthMm.isFinite ||
      !coverMm.isFinite ||
      !barMm.isFinite ||
      !fcu.isFinite ||
      !fy.isFinite) {
    return null;
  }
  final d = depthMm - coverMm - barMm / 2;
  if (!(d > 0)) return null;
  final fcd = 0.67 * fcu / 1.5;
  final fyd = fy / 1.15;
  final mRib = momentKNmPerM * ribSpacingM;
  // The four-term floor of 6-2-1-2-3, on the gross rib section b·t.
  final asMin = [
    0.6 * ribWidthMm * depthMm / fy,
    0.0015 * ribWidthMm * depthMm,
    0.6 * ribWidthMm * depthMm / fy,
    rhoSFor(fy, fcu) * ribWidthMm * depthMm,
  ].reduce((a, b) => a > b ? a : b);
  final asFlex = flexureAs(mRib, d, fcd, fyd, b: ribWidthMm);
  final over = asFlex.isInfinite || asFlex.isNaN;
  return RibSteel(
    momentPerRibKNm: mRib,
    effectiveDepthMm: d,
    asRequiredMm2: over ? double.infinity : (asFlex > asMin ? asFlex : asMin),
    asMinMm2: asMin,
    governedByMinimum: !over && asFlex <= asMin,
    overStressed: over,
    basis:
        'flexure: the app\'s flexureAs at b = rib width; minimum: 6-2-1-2-3 '
        'on b·t',
  );
}

/// The moment cases the code prints a coefficient for, as a closed set.
///
/// A free denominator was the wrong shape: it let any number in, and a number a
/// caller chose is a number nobody can trace. These four are the ones the code
/// writes, and there is no fifth.
enum SlabMomentCase {
  /// +w·l²/8, Eq [6-4-a] p.6-5: the largest positive moment of a single span.
  simplySupported,

  /// -w·l²/16, Eq [6-2] p.6-5: hogging over a continuous support.
  continuousSupportHogging,

  /// -w·l²/24, Eq [6-3] p.6-5: hogging at the end of a slab partly fixed on a
  /// beam.
  partiallyFixedEndHogging,

  /// +w·l²/16, clause 3 p.6-5: the positive moment is never less than this.
  continuousSaggingMinimum,
}

/// A coefficient and the clause it is printed in.
class SlabMomentFactor {
  const SlabMomentFactor({
    required this.factor,
    required this.clause,
    required this.isHogging,
  });

  /// The signed coefficient the moment is taken with: w·l²·factor.
  final double factor;
  final String clause;
  final bool isHogging;
}

/// The coefficient of a moment case. Every case in the enum has one: there is
/// no unresolved case to answer with a zero, because the enum is the table.
SlabMomentFactor slabMomentFactorFor(SlabMomentCase c) => switch (c) {
  SlabMomentCase.simplySupported => const SlabMomentFactor(
    factor: 1 / 8,
    clause: 'Eq 6-4-a p.6-5',
    isHogging: false,
  ),
  SlabMomentCase.continuousSupportHogging => const SlabMomentFactor(
    factor: -1 / 16,
    clause: 'Eq 6-2 p.6-5',
    isHogging: true,
  ),
  SlabMomentCase.partiallyFixedEndHogging => const SlabMomentFactor(
    factor: -1 / 24,
    clause: 'Eq 6-3 p.6-5',
    isHogging: true,
  ),
  SlabMomentCase.continuousSaggingMinimum => const SlabMomentFactor(
    factor: 1 / 16,
    clause: 'clause 3 p.6-5',
    isHogging: false,
  ),
};

/// The effective span of a slab, and which of the three limits governed it.
class EffectiveSpan {
  const EffectiveSpan({
    required this.mm,
    required this.governedBy,
    required this.caveat,
  });

  final double mm;

  /// Which term set the value: the clear span plus the slab, 1.05 times the
  /// clear span, or the centre-to-centre distance.
  final String governedBy;

  /// The reading this was computed on, in words, for the sheet.
  final String caveat;
}

/// The effective span of 6-2-1-1-1 p.6-3.
///
/// The clause adds the **slab thickness** to the clear span, not the beam's
/// width: the beam's width only enters the centre-to-centre ceiling.
///
/// The printed sentence is "the clear span between supports plus the slab
/// thickness or 1.05 times the clear span, whichever is **greater**, and not
/// more than the centre-to-centre distance". "Whichever is greater" stands
/// between two whole expressions, so the value is the larger of
/// (clear + t) and (1.05 * clear), capped by centre to centre. Read on the 2025
/// scan at 600 dpi. A reading of "whichever is smaller" is possible in other
/// printings and would give a span 2 per cent shorter and moments 4 per cent
/// lower; that is recorded as a printing conflict, not as a reading of this one.
EffectiveSpan? effectiveSpanMm({
  required double clearSpanMm,
  required double slabThicknessMm,
  required double centreToCentreMm,
}) {
  if (clearSpanMm <= 0 || slabThicknessMm <= 0 || centreToCentreMm <= 0) {
    return null;
  }
  final plusSlab = clearSpanMm + slabThicknessMm;
  final byRatio = 1.05 * clearSpanMm;
  var value = plusSlab;
  var governed = 'clear span plus the slab thickness';
  if (byRatio > value) {
    value = byRatio;
    governed = '1.05 times the clear span';
  }
  if (centreToCentreMm < value) {
    value = centreToCentreMm;
    governed = 'the centre-to-centre distance';
  }
  return EffectiveSpan(
    mm: value,
    governedBy: governed,
    caveat:
        '6-2-1-1-1 p.6-3: the greater of the clear span plus the slab thickness '
        'and 1.05 times the clear span, never more than centre to centre. The '
        'slab thickness is the number added; the beam width only enters the '
        'ceiling.',
  );
}

/// The topping's steel and the distribution mesh of 6-2-2-2 p.6-14.
class ToppingSteel {
  const ToppingSteel({
    this.overStressed = false,
    this.secondaryFloorMm2PerM = 0,
    required this.momentKNmPerM,
    required this.asFlexureMm2PerM,
    required this.asMinMm2PerM,
    required this.governedByMinimum,
    required this.distributionMeshMm2PerM,
    required this.basis,
    required this.missing,
  });

  /// The moment the topping carries between two ribs, per metre of width.
  final double momentKNmPerM;
  final double asFlexureMm2PerM;

  /// The floor 6-2-1-3-4-أ p.6-9 puts on the secondary direction: a quarter of
  /// the main steel per metre. Read there because 6-2-2-2 p.6-14 sends the
  /// perpendicular distribution steel to «القيم المغطاة في البند (6-2-1-3-1)»
  /// and 6-2-1-3-1 p.6-7 carries no values at all - it is three items on
  /// classification, elastic analysis and scope. The clause's reference is
  /// loose; this is the only printed number for that steel, and the row that
  /// uses it says so.
  final double secondaryFloorMm2PerM;

  /// The area the topping is actually detailed with: the moment, the minimum of
  /// 6-2-1-2-3, or the quarter of the main steel, whichever is largest. The
  /// spacing cap of 200 mm in the mesh helper is what satisfies the same
  /// clause's five bars a metre.
  double get asRequiredMm2PerM => math.max(
        math.max(asFlexureMm2PerM, asMinMm2PerM),
        secondaryFloorMm2PerM,
      );

  /// True when the quarter of the main steel, not the moment and not the
  /// minimum, is what sets the area.
  bool get governedBySecondaryFloor =>
      secondaryFloorMm2PerM > asFlexureMm2PerM &&
      secondaryFloorMm2PerM > asMinMm2PerM;

  /// True when the topping cannot carry its moment: the concrete is exhausted
  /// before the steel yields, so [asFlexureMm2PerM] is infinity and there is no
  /// area to schedule. A caller that saw only the infinity read it as an area
  /// that needs a closer mesh, which is a different problem with a different
  /// answer.
  final bool overStressed;

  /// The floor the topping's own steel is taken against.
  final double asMinMm2PerM;
  final bool governedByMinimum;

  /// The distribution mesh parallel to the ribs: 3 φ6 per metre, the clause's
  /// own floor, 84.8 mm²/m.
  final double distributionMeshMm2PerM;

  final String basis;

  /// What this does not include, in words, so the sheet can print it.
  final String missing;
}

/// The topping between two ribs, designed as a one-metre strip spanning the
/// clear space between ribs.
///
/// The distribution mesh is the clause's own floor of 3 φ6 per metre. The
/// clause also points at the distribution-steel rule of 6-1 (one clause with lettered items, no numbered sub-clauses) for the perpendicular distribution steel,
/// and that clause is not read here, so the result says so rather than taking a
/// number for it.
ToppingSteel? toppingSteelFor({
  required double clearBetweenRibsM,
  required double toppingMm,
  required double coverMm,
  required double barMm,
  required double wuKnm2,
  required double fcu,
  required double fy,
  required SlabMomentCase momentCase,

  /// The rib's steel per metre of width: the quarter of it is the floor of
  /// 6-2-1-3-4-أ p.6-9 for the steel perpendicular to the ribs. Zero when the
  /// caller has no rib to take it from, and then no floor is claimed.
  double mainSteelPerM = 0,
}) {
  if (!(clearBetweenRibsM > 0) ||
      !(toppingMm > 0) ||
      !(coverMm >= 0) ||
      !(barMm > 0) ||
      !(wuKnm2 > 0) ||
      !(fcu > 0) ||
      !(fy > 0) ||
      !clearBetweenRibsM.isFinite ||
      !toppingMm.isFinite ||
      !coverMm.isFinite ||
      !barMm.isFinite ||
      !wuKnm2.isFinite ||
      !fcu.isFinite ||
      !fy.isFinite) {
    return null;
  }
  final d = toppingMm - coverMm - barMm / 2;
  if (!(d > 0)) return null;
  final fcd = 0.67 * fcu / 1.5;
  final fyd = fy / 1.15;
  final f = slabMomentFactorFor(momentCase);
  final m = f.factor * wuKnm2 * clearBetweenRibsM * clearBetweenRibsM;
  final asFlex = flexureAs(m.abs(), d, fcd, fyd);
  final asMin = [
    0.6 * 1000 * toppingMm / fy,
    0.0015 * 1000 * toppingMm,
    rhoSFor(fy, fcu) * 1000 * toppingMm,
  ].reduce((a, b) => a > b ? a : b);
  final over = asFlex.isInfinite || asFlex.isNaN;
  return ToppingSteel(
    momentKNmPerM: m,
    asFlexureMm2PerM: over ? double.infinity : asFlex,
    overStressed: over,
    secondaryFloorMm2PerM:
        mainSteelPerM > 0 && mainSteelPerM.isFinite ? mainSteelPerM / 4 : 0,
    asMinMm2PerM: asMin,
    governedByMinimum: !over && asFlex <= asMin,
    distributionMeshMm2PerM: 3 * 3.141592653589793 * 3 * 3,
    basis:
        'topping: the app flexureAs on a one-metre strip spanning the clear '
        'space between ribs, ${f.clause}; mesh: 6-2-2-2 p.6-14, 3 phi 6 per '
        'metre; perpendicular steel: 6-2-2-2 p.6-14 sends it to «القيم '
        'المغطاة في البند (6-2-1-3-1)» ⁦and⁩ 6-2-1-3-1 ⁦p.6-7⁩ ⁦carries⁩ ⁦no⁩ ⁦values⁩ - '
        'three items on classification, elastic analysis and scope - so the '
        'only printed numbers for that steel are 6-2-1-3-4-أ p.6-9: a quarter '
        'of the main steel, five bars a metre and 200 mm, and those are what '
        'this row applies',
    missing:
        'the distribution steel perpendicular to the ribs is the distribution-steel rule of 6-1 (one clause with lettered items, no numbered sub-clauses) and '
        'that clause is not read in this app, so it is not included',
  );
}

/// The transverse rib of 6-2-2-2 p.6-15, sized from the main rib it crosses.
///
/// The clause asks for one transverse rib at mid-span, and for its section and
/// its bottom steel to be no less than the main ribs', with its top steel at
/// least half its bottom. Nothing here is a new calculation: the numbers are the
/// main rib's own, so a transverse rib cannot come out lighter than the ribs it
/// ties.
class TransverseRib {
  const TransverseRib({
    required this.count,
    required this.bottomSteelMm2,
    required this.topSteelMm2,
    required this.widthMm,
    required this.depthMm,
    required this.caveat,
    required this.spanM,
    required this.spanLabel,
  });

  final int count;

  /// The span the count was taken on, in metres, and which span that is in
  /// words: 6-2-2-2 counts on the span of the MAIN ribs, and in a one-way slab
  /// the ribs run the short way. The screen prints this, because a count with
  /// no span beside it is a count the reader has to guess at.
  final double spanM;
  final String spanLabel;
  final double bottomSteelMm2;
  final double topSteelMm2;
  final double widthMm;
  final double depthMm;
  final String caveat;
}

/// The transverse ribs for this panel: how many, and the steel each carries.
///
/// Null when the main rib has no steel to copy, which is a panel that was not
/// designed rather than a panel that needs nothing.
TransverseRib? transverseRibFor({
  required RibSteel mainRib,
  required double mainRibWidthMm,
  required double mainRibDepthMm,
  required double liveLoadKnm2,
  required double spanM,
  String spanLabel = 'the span of the main ribs',
}) {
  if (mainRib.overStressed || !mainRib.asRequiredMm2.isFinite) return null;
  if (mainRibWidthMm <= 0 || mainRibDepthMm <= 0) return null;
  final ribs = transverseRibsFor(liveLoadKnm2: liveLoadKnm2, spanM: spanM);
  return TransverseRib(
    count: ribs.count,
    // No rib asked for, no steel for one: an area on a rib that is not there is
    // steel the schedule would count and nobody would place.
    bottomSteelMm2: ribs.count == 0 ? 0 : mainRib.asRequiredMm2,
    topSteelMm2: ribs.count == 0 ? 0 : mainRib.asRequiredMm2 / 2,
    widthMm: mainRibWidthMm,
    depthMm: mainRibDepthMm,
    caveat: ribs.basis,
    spanM: spanM,
    spanLabel: spanLabel,
  );
}

/// The T-section coefficient of Table (4-10) item هـ, from Fig (4-32), read on
/// the print at 700 dpi: pp.4-64 and 4-65.
///
/// The figure is a curve on b/B, the web width over the spacing between ribs.
/// It is flat at 0.80 from 0 to 0.30 and then a straight line to 1.00 at 1.00:
///
///   delta = 0.80                          b/B <= 0.30
///   delta = 0.80 + (2/7)(b/B - 0.30)      0.30 < b/B <= 1.00
///
/// A flat 0.80 is the curve's left-hand leg only. Above b/B 0.30 the figure
/// gives a higher coefficient, and a higher coefficient lowers the required
/// ln/t - so a constant 0.80 asked a wide rib for a depth the clause does not.
/// Null b/B is neither a wide rib nor a narrow one: it is nobody having said,
/// and then the row takes 0.80 and says on the page that b/B was assumed at or
/// below 0.30 rather than entered.
double teeFactorFromRibRatio(double? bOverB) {
  if (bOverB == null || !bOverB.isFinite || bOverB <= 0) return 0.80;
  if (bOverB <= 0.30) return 0.80;
  if (bOverB >= 1.00) return 1.00;
  return 0.80 + (2 / 7) * (bOverB - 0.30);
}

/// Table (4-10) row (ب), printed p.4-65, read against a ribbed panel.
///
/// The row is 20 for a simply supported panel, 23 with one end continuous, 24
/// with both, and 8 for a cantilever, and it covers «البلاطات ذات الأعصاب
/// والكمرات المدفونة» in one row: ribbed slabs and buried beams together. It is
/// not the solid slab's row (25/28/31/10) and not the stiff beam's
/// (12/14/16/5); read against the solid row a ribbed panel is allowed a depth a
/// quarter thinner than the page allows.
///
/// Clause ب of the table divides those values by Eq [4-81], 0.40 + fy/700, for
/// a grade other than 420 N/mm2. Clause د stops the table at a span over 6 m, a
/// cantilever over 2 m, or heavy or non-uniform loading; past those the
/// deflection is calculated, and this app does not calculate the deflection of a
/// ribbed section, so the row says the table was not applied instead of claiming
/// an exemption nobody checked.
///
/// Item هـ of the table modifies the values of row (ب) by a coefficient C taken
/// from Fig (4-32), which runs 0.80 to 1.00 on the ratio of web width to flange
/// width (b/B) - read on p.4-65 and recorded in docs/ch4-page-reads.md. C = 1.00
/// is the rectangular section, and every value below it lowers the permitted
/// ln/t, so the row asks for a deeper slab: the coefficient makes the
/// requirement stricter, it does not buy a thinner panel.
///
/// Fig (4-32) is not read in this app, so C cannot be computed from the panel's
/// own b/B, and the row takes **0.80**: the conservative end of the clause's
/// range, not the middle and not the top. Every panel that carries the row says
/// which value it took and why, so a pass here is a pass at the strict end and
/// nothing is hidden behind an assumed 1.00.
class RibbedThicknessWaiver {
  const RibbedThicknessWaiver({
    required this.ratio,
    required this.requiredMm,
    required this.depthMm,
    required this.applies,
    required this.reason,
    required this.atSixMetreBoundary,
    required this.fyCorrectionPending,
  });

  /// The ln/t ratio the table allows for this panel's ends and grade.
  final double ratio;

  /// The total depth the table asks for: the clear span over [ratio], mm.
  final double requiredMm;

  /// The depth the panel was entered with, mm.
  final double depthMm;

  /// False when the table does not reach this panel. [reason] says why, and no
  /// exemption from a deflection calculation is claimed.
  final bool applies;

  final String reason;
  final bool atSixMetreBoundary;
  final bool fyCorrectionPending;

  /// True when the table applies and the depth meets it. A panel the table does
  /// not reach is never "met": [applies] is the flag for that, and a boolean
  /// that answered true for an unchecked panel would read as a pass.
  bool get met => applies && depthMm + 1e-9 >= requiredMm;

  /// True when the table applies and the panel is thinner than it asks.
  bool get fails => applies && !met;

  /// The clause and page the row is printed on.
  static const String clause = 'Table (4-10) p.4-65, cl. 4-3-1-3';

  String get caveat => applies
      ? 'the depth is held to Table (4-10) row (ب) p.4-65 at the ratio of '
            '${ratio.toStringAsFixed(2)}, which is the table\'s value times '
            '0.80: item هـ modifies the row by the coefficient of Fig (4-32), '
            'pp.4-64 and 4-65, read on the print at the panel\'s own b/B. '
            'between 0.80 and 1.00 on b/B, the figure is not read in this app, '
            'and 0.80 is the conservative end of that range - the coefficient '
            'lowers the permitted ln/t, so 0.80 asks for the deepest panel the '
            'clause can ask for'
      // The words are the sentence, not one isolate each. They were written
            // out with a \u2066/\u2069 pair around every English word, which
            // reads as Latin on a page but is not the sentence any more: a
            // search for "not applied" finds nothing, a copy pastes the marks
            // into the next document, and the numbers between them were left
            // outside the isolates so they took the paragraph's direction
            // anyway. The isolate belongs to the whole run, and the display
            // path (`ltrRefs`) puts one there.
      : 'Table (4-10) row (ب) p.4-65 is not applied to this panel: $reason. '
            'No exemption from a deflection calculation is claimed, and the '
            'deflection of a ribbed section is not calculated in this app.';
}

/// The table's row for a ribbed panel, from the panel's own numbers.
///
/// [continuity] is how many of the panel's ends are continuous across the short
/// span: 0 simply supported, 1 one end continuous, 2 both.
RibbedThicknessWaiver ribbedThicknessWaiver({
  required double clearSpanM,
  required double depthMm,
  required int continuity,
  required double fyMpa,
  required double liveKnm2,
  /// cl 4-3-2's two declarations. They were missing from this call entirely,
  /// and `deflectionWaiver` answers an absent declaration with applies: false
  /// and requiredMm: 0 - so every ribbed panel carried a row saying the table
  /// was not applied, whatever its depth, and a zero read as "no requirement".
  bool? ordinaryUse,
  bool? finishesTolerate,
  /// The rib's web width over the spacing between ribs: the abscissa of Fig
  /// (4-32). Null when the panel has not stated both, and then the coefficient
  /// is 0.80 with the assumption printed on the row.
  double? ribWidthOverSpacing,
}) {
  final w = deflectionWaiver(
    shortSpanM: clearSpanM,
    fyMpa: fyMpa,
    shortContinuity: continuity,
    row: DeflectionTableRow.ribbedOrBuried,
    liveKnm2: liveKnm2,
    ordinaryUse: ordinaryUse,
    finishesTolerate: finishesTolerate,
    // Item هـ, Fig (4-32): the coefficient is read off the panel's own b/B.
    teeFactor: teeFactorFromRibRatio(ribWidthOverSpacing),
  );
  return RibbedThicknessWaiver(
    ratio: w.ratio,
    requiredMm: w.requiredMm,
    depthMm: depthMm,
    applies: w.applies,
    reason: w.reason.isNotEmpty ? w.reason : w.missing,
    atSixMetreBoundary: w.atSixMetreBoundary,
    fyCorrectionPending: w.fyCorrectionPending,
  );
}

/// One ribbed panel, designed or refused, in one object.
class RibbedPanelDesign {
  const RibbedPanelDesign({
    required this.dimensions,
    required this.limitFailures,
    required this.branch,
    required this.moments,
    required this.rib,
    required this.topping,
    required this.transverse,
    required this.oneWay,
    this.longRib,
    this.ribFit,
    this.longRibFit,
    required this.bayRatio,
    required this.thicknessWaiver,
    this.spanCheck,
    this.bearingMm,
    this.support,
    this.topSteel,
    this.hoggingKNmPerM,
    this.curtailment,
    this.subSlab,
  });

  final RibbedDimensions dimensions;

  /// The dimensional limits of 6-2-2 this panel does not meet. Empty means it
  /// meets all of them.
  ///
  /// A failure refuses the panel: these are the dimensions that make a panel a
  /// ribbed slab at all (6-2-2-1 p.6-14), and a panel outside them is not one
  /// this engine can design. The panel used to be designed anyway, with the
  /// failure recorded and read by nobody, which is a limit that does not exist.
  final List<RibLimitFailure> limitFailures;

  /// Table (4-10) row (ب) p.4-65, the depth at which a ribbed slab needs no
  /// deflection calculation. The table's own conditions decide whether it
  /// reaches this panel; when it does and the depth is short, the panel is
  /// refused, because the deflection calculation it would need is not made here.
  final RibbedThicknessWaiver thicknessWaiver;

  /// The effective span of 6-2-1-1-1 and what it costs the moment, when the
  /// centre-to-centre span is known.
  final RibbedSpanCheck? spanCheck;

  /// The bearing the panel sits on, when it is known. 6-2-2-4 asks for 200 mm.
  final double? bearingMm;

  /// How the panel's ends are held, or null when it has not been entered.
  final RibbedSupportState? support;

  /// The steel over the support, from the hogging case the support state
  /// gives. Null when the panel has no support moment, or no support is known.
  final RibSteel? topSteel;

  /// The hogging moment per metre over the support, or null.
  final double? hoggingKNmPerM;

  /// The rib's bottom bars and where they may stop.
  final RibCurtailment? curtailment;

  /// The sub-slab between two ribs: the topping over the clear width.
  final HollowBlockSubSlab? subSlab;

  /// The two-way branch, when the panel is two-way. Null for a one-way panel.
  final RibbedTwoWayBranch? branch;

  /// The rib in the LONG direction of a two-way panel, designed from beta of the
  /// same table the short direction's alpha comes from. Null for a one-way
  /// panel, which has no ribs that way at all.
  final RibSteel? longRib;

  /// Whether the steel each rib asks for fits across the rib's width, in one
  /// row. Null when the rib itself was not designed.
  final RibBarFit? ribFit;
  final RibBarFit? longRibFit;
  final RibbedTwoWayMoments? moments;
  final RibSteel? rib;
  final ToppingSteel? topping;
  final TransverseRib? transverse;

  /// True when the panel runs in one direction only.
  final bool oneWay;

  /// The bay's own ratio, long side over short side, of the clear spans the
  /// panel was designed on. 0 when the spans are not both positive.
  final double bayRatio;

  /// True when the bay's own ratio makes it a two-way panel by 6-2-1-2 p.6-4
  /// (long side no more than twice the short one), whatever way it was designed.
  /// A one-way design on such a bay is not wrong - a ribbed slab's ribs run one
  /// way by construction - but it is not what the code calls the panel, and the
  /// panel says so instead of leaving the reader to work it out.
  bool get twoWayByRatio => bayRatio > 0 && bayRatio <= 2 + 1e-9;

  /// True when nothing could be designed: a value the panel needs is missing,
  /// the code prints no α/β for its case, or the transverse rib has no main rib
  /// to copy. All three leave the panel without a number a sheet can carry.
  /// Refused when a part is missing, and when a clause or an identified table
  /// stops the design: a panel that cannot be designed shows no figure at all,
  /// so the reason has to reach the screen the same way a missing part does.
  bool get refused =>
      rib == null ||
      topping == null ||
      transverse == null ||
      (!oneWay && longRib == null) ||
      (ribFit != null && !ribFit!.fits) ||
      (longRibFit != null && !longRibFit!.fits) ||
      refusalReason.isNotEmpty;

  /// Everything the sheet must say above the numbers, in the order it matters:
  /// what is not included, what was inferred, and what was interpolated.
  ///
  /// The screen prints these at the top. A caveat under a table is a caveat the
  /// reader has already used the table without.
  List<String> get caveats => [
    if (twoWayByRatio && oneWay)
      'the bay is ${bayRatio.toStringAsFixed(2)}:1, '
          'so 6-2-1-2 p.6-4 makes it a two-way panel, and this design is one way '
          'on the short span: the ribs and the steel below are the short '
          'direction\'s, and the long direction has no ribs. A two-way ribbed '
          'panel is the branch of 6-2-2-3, and the long direction\'s steel is '
          'not designed in this app.',
    if (!oneWay && longRib != null)
      'the bay is two-way by 6-2-1-2 p.6-4, so the panel carries ribs in both '
          'directions: the short way is designed from alpha and the long way '
          'from beta of the table 6-2-2-3 names, and each direction carries its '
          'own steel.',
    thicknessWaiver.caveat,
    if (spanCheck != null) spanCheck!.caveat,
    if (topping != null && topping!.missing.isNotEmpty) topping!.missing,
    if (transverse != null) transverse!.caveat,
    if (ribFit != null && ribFit!.aggregateMm <= 0)
      'the clear gap between the rib\'s bars is checked against the bar\'s own '
          'diameter with 25 mm as the floor: the mix\'s nominal maximum '
          'aggregate is not entered or not above zero for this panel, and '
          '7-3-3-1 item ب p.7-6 '
          'asks the greater of the bar and one and a half times the aggregate. '
          'A 20 mm aggregate asks 30 mm and a 25 mm one asks 37.5 mm, so a '
          'coarser mix can refuse a rib this check passes.',
    if (moments != null && moments!.interpolated)
      'alpha and beta were interpolated between two printed rows of '
          '${moments!.basis}: the sheet says so because the code prints no '
          'value for this ratio.',
  ];

  /// Why it is refused, in words for the screen. Empty when it is not.
  String get refusalReason {
    // The rib itself cannot carry the moment. This comes before every "the
    // parts are here" branch: a rib with no steel area is not a designed panel,
    // and its infinity must not reach a row, a schedule or a .ceil().
    if (rib != null && rib!.overStressed) {
      return 'The rib cannot carry the moment at this depth: the concrete is '
          'exhausted before the steel yields, so there is no steel area to '
          'report and no bar to schedule. The panel is refused, and the answer '
          'is a deeper rib or a shorter span, not a number.';
    }
    if (topping != null && topping!.overStressed) {
      return 'The topping between two ribs cannot carry its moment at '
          '${dimensions.toppingMm.toStringAsFixed(0)} mm: the concrete is '
          'exhausted before the steel yields, so there is no area to schedule '
          'and no mesh to call. The panel is refused; the answer is a thicker '
          'topping, not a closer mesh.';
    }
    if (limitFailures.isNotEmpty) {
      final RibLimitFailure f = limitFailures.first;
      return '$f. The panel is refused rather than designed: the dimensions of '
          '6-2-2 are what make a panel a ribbed slab, and a panel outside them '
          'is not one this engine can design.';
    }
    if (thicknessWaiver.fails) {
      return '${RibbedThicknessWaiver.clause} asks for a total depth of at '
          'least ${thicknessWaiver.requiredMm.toStringAsFixed(0)} mm at a ratio '
          'of ${thicknessWaiver.ratio.toStringAsFixed(2)} (clear span over '
          'depth) for a ribbed slab with these ends and this grade; the panel '
          'is ${thicknessWaiver.depthMm.toStringAsFixed(0)} mm. A ribbed slab '
          'thinner than the table asks for needs a deflection calculation, and '
          'this app does not calculate one for a ribbed section, so no number '
          'is given for it.';
    }
    if (spanCheck != null && spanCheck!.impossible) return spanCheck!.caveat;
    if (bearingMm != null && bearingMm! < kRibbedBearingMm) {
      return 'The bearing is ${bearingMm!.toStringAsFixed(0)} mm. 6-2-2-4 '
          'p.6-15 asks for a bearing of at least '
          '${kRibbedBearingMm.toStringAsFixed(0)} mm, so the panel is not '
          'designed on this one.';
    }
    // The table the case needs comes first: a panel with no alpha/beta has no
    // two-way design at all, and "no long rib" would name the symptom instead
    // of the reason.
    if (branch != null && !branch!.hasTable) {
      return '${branch!.clause}: ${branch!.refusal ?? ''}';
    }
    // The bars have to get into the rib. A count that does not fit the width
    // is not a number to print: the rib on site takes the bars someone can put
    // in it, and the sheet would be asking for a rib nobody can build.
    String? tightRib(RibBarFit? f, String who) {
      if (f == null || f.fits) return null;
      return '$who ${f.barsRequired} bars of '
          '${f.barMm.toStringAsFixed(0)} mm (${f.areaMm2.toStringAsFixed(0)} '
          'mm2), and only ${f.barsPerLayer} fit across a '
          '${f.widthMm.toStringAsFixed(0)} mm rib with '
          '${f.coverMm.toStringAsFixed(0)} mm cover each side: '
          '${f.barsRequired} bars and the ${f.gapMm.toStringAsFixed(0)} mm gap '
          'between them (${f.aggregateMm > 0 ? '1.5 x the ${f.aggregateMm.toStringAsFixed(0)} mm aggregate' : 'the bar\'s diameter with a 25 mm floor: the mix\'s aggregate is not entered'}) need '
          '${(f.barsRequired * f.barMm + (f.barsRequired - 1) * f.gapMm).toStringAsFixed(0)} '
          'mm of the ${f.usableMm.toStringAsFixed(0)} mm the cover leaves. The '
          'rib must be at least ${f.widthRequiredMm.ceil()} mm wide, or the '
          'design changed - a rib that cannot hold its bars is refused rather '
          'than scheduled.';
    }

    final String? tight = tightRib(ribFit, 'The rib asks') ??
        tightRib(longRibFit, 'The rib in the long direction asks');
    if (tight != null) return tight;
    if (!oneWay && longRib == null) {
      if (moments == null) {
        return 'The panel is called two-way and the alpha/beta tables print no '
            'row for it: tables 6-2-a and 6-2-b cover a long-to-short ratio of '
            '1.00 to 2.00, and this panel is outside that range. A panel whose '
            'long side is more than twice its short side is a one-way panel by '
            '6-2-1-2 p.6-4, and this one was handed in as two-way, so it is '
            'refused rather than designed one way behind the caller\'s back.';
      }
      return 'The panel is two-way by its bay ratio and has no rib in the long '
          'direction: a two-way ribbed panel carries ribs both ways, and a '
          'number for one direction only is half a design.';
    }
    if (rib != null && topping != null && transverse != null) return '';
    if (rib != null && topping != null && transverse == null) {
      return 'The transverse rib cannot be sized: the main rib it copies has no '
          'steel, because the panel itself was not designed.';
    }
    return 'The panel has no design: a dimension or a material it needs is '
        'missing or not positive.';
  }
}

/// The whole ribbed panel: the limits, the branch, the moments, the rib, the
/// topping and the transverse ribs.
///
/// [oneWay] takes the panel down one direction: the moment is the short span's
/// alone and no α/β is read, which is what a panel whose long side is twice the
/// short side or more is.
RibbedPanelDesign ribbedPanelDesign({
  required RibbedDimensions dimensions,
  required double shortSpanM,
  required double longSpanM,
  required double wuKnm2,
  required double liveLoadKnm2,
  required bool flangeComplete,
  required double toppingMm,
  required double coverMm,
  required double barMm,
  required double fcu,
  required double fy,
  required bool oneWay,
  /// The mix's nominal maximum aggregate, mm. Zero when the caller has none:
  /// the fit is then checked against the bar's own diameter and the sheet says
  /// so, because a gap nobody entered is not a gap the code asked for.
  double aggregateMm = 0,
  double? ccSpanShortM,
  double? ccSpanLongM,
  List<double> columnWidthsShortMm = const [],
  List<double> columnWidthsLongMm = const [],
  double? bearingMm,
  RibbedSupportState? support,
  /// cl 4-3-2's two declarations, from the project. Null is "nobody said", and
  /// then the table is not applied and the row says which one is missing.
  bool? ordinaryUse,
  bool? finishesTolerate,
}) {
  final spanCheck = ccSpanShortM == null
      ? null
      : ribbedSpanCheck(
          clearSpanM: shortSpanM,
          ccSpanM: ccSpanShortM,
          depthMm: dimensions.depthMm,
          columnWidthsMm: columnWidthsShortMm,
        );
  final spanCheckLong = ccSpanLongM == null
      ? null
      : ribbedSpanCheck(
          clearSpanM: longSpanM,
          ccSpanM: ccSpanLongM,
          depthMm: dimensions.depthMm,
          columnWidthsMm: columnWidthsLongMm,
        );
  // The moment is taken on the effective span, not the clear span: the clear
  // span is the smaller of the two and gives the smaller moment.
  final designShortM = spanCheck == null || spanCheck.impossible
      ? shortSpanM
      : spanCheck.effectiveSpanM;
  final designLongM = spanCheckLong == null || spanCheckLong.impossible
      ? longSpanM
      : spanCheckLong.effectiveSpanM;
  // The depth the table asks for. The row is chosen by the panel's ends, so a
  // panel whose ends are not stated has no row and says so instead of taking
  // the middle one.
  final int? continuity = switch (support) {
    RibbedSupportState.simplySupported => 0,
    RibbedSupportState.endSpan => 1,
    RibbedSupportState.continuous => 2,
    null => null,
  };
  final thicknessWaiver = continuity == null
      ? RibbedThicknessWaiver(
          ratio: 0,
          requiredMm: 0,
          depthMm: dimensions.depthMm,
          applies: false,
          reason: 'the panel\'s ends are not stated, and which row of the '
              'table applies depends on them',
          atSixMetreBoundary: false,
          fyCorrectionPending: false,
        )
      : ribbedThicknessWaiver(
          clearSpanM: shortSpanM,
          depthMm: dimensions.depthMm,
          continuity: continuity,
          fyMpa: fy,
          liveKnm2: liveLoadKnm2,
          ordinaryUse: ordinaryUse,
          finishesTolerate: finishesTolerate,
          ribWidthOverSpacing: dimensions.ribSpacingMm > 0
              ? dimensions.ribWidthMm / dimensions.ribSpacingMm
              : null,
        );
  final branch = oneWay
      ? null
      : ribbedTwoWayBranch(
          liveLoadKnm2: liveLoadKnm2,
          flangeComplete: flangeComplete,
        );
  final moments = oneWay
      ? null
      : ribbedTwoWayMoments(
          shortSpanM: designShortM,
          longSpanM: designLongM,
          wuKnm2: wuKnm2,
          liveLoadKnm2: liveLoadKnm2,
          flangeComplete: flangeComplete,
          momentCase: SlabMomentCase.simplySupported,
        );
  // One-way: the rib carries the short span's moment on its own.
  final momentPerM = oneWay
      ? wuKnm2 * designShortM * designShortM / 8
      : (moments?.mShortKNmPerM.abs() ?? 0);
  final rib = oneWay || moments != null
      ? ribSteelFor(
          momentKNmPerM: momentPerM,
          ribSpacingM: dimensions.centreSpacingMm / 1000,
          ribWidthMm: dimensions.ribWidthMm,
          depthMm: dimensions.depthMm,
          coverMm: coverMm,
          barMm: barMm,
          fcu: fcu,
          fy: fy,
        )
      : null;
  // The long direction of a two-way panel: beta of the same table, on the long
  // span, with the same section. A ribbed panel with ribs one way only is a
  // one-way panel whatever the bay ratio, and this is null for it.
  final longRib = oneWay || moments == null
      ? null
      : ribSteelFor(
          momentKNmPerM: moments.mLongKNmPerM.abs(),
          ribSpacingM: dimensions.ribSpacingMm / 1000,
          ribWidthMm: dimensions.ribWidthMm,
          depthMm: dimensions.depthMm,
          coverMm: coverMm,
          barMm: barMm,
          fcu: fcu,
          fy: fy,
        );
  // Whether those bars fit across the rib, in one row.
  final ribFit = rib == null
      ? null
      : ribBarFitFor(
          areaMm2: rib.asRequiredMm2,
          widthMm: dimensions.ribWidthMm,
          coverMm: coverMm,
          barMm: barMm,
          aggregateMm: aggregateMm,
        );
  final longRibFit = longRib == null
      ? null
      : ribBarFitFor(
          areaMm2: longRib.asRequiredMm2,
          widthMm: dimensions.ribWidthMm,
          coverMm: coverMm,
          barMm: barMm,
          aggregateMm: aggregateMm,
        );
  // The support moment: the case the entered support state gives, and none
  // when the state is not entered. A panel whose support is unknown has no
  // support moment, and the screen names the missing field rather than
  // designing the support on a guess.
  final hoggingCase = support?.hoggingCase;
  final hoggingPerM = hoggingCase == null
      ? null
      : oneWay
      ? wuKnm2 *
            designShortM *
            designShortM *
            slabMomentFactorFor(hoggingCase).factor.abs()
      : ribbedTwoWayMoments(
          shortSpanM: designShortM,
          longSpanM: designLongM,
          wuKnm2: wuKnm2,
          liveLoadKnm2: liveLoadKnm2,
          flangeComplete: flangeComplete,
          momentCase: hoggingCase,
        )?.mShortKNmPerM.abs();
  final topSteel = hoggingPerM == null
      ? null
      : ribSteelFor(
          momentKNmPerM: hoggingPerM,
          ribSpacingM: dimensions.centreSpacingMm / 1000,
          ribWidthMm: dimensions.ribWidthMm,
          depthMm: dimensions.depthMm,
          coverMm: coverMm,
          barMm: barMm,
          fcu: fcu,
          fy: fy,
        );
  final curtailment = rib == null
      ? null
      : ribCurtailment(
          asRequiredMm2: rib.asRequiredMm2,
          barMm: barMm,
          spanMm: designShortM * 1000,
          wuKnm2: wuKnm2,
          ribSpacingM: dimensions.centreSpacingMm / 1000,
          ribWidthMm: dimensions.ribWidthMm,
          depthMm: dimensions.depthMm,
          coverMm: coverMm,
          fy: fy,
          fcu: fcu,
          oneWay: oneWay,
          continuous: support == RibbedSupportState.continuous,
        );
  final subSlab = hollowBlockSubSlabFor(
    clearSpaceMm: dimensions.clearSpaceMm,
    ribWidthMm: dimensions.ribWidthMm,
    toppingMm: toppingMm,
    wuKnm2: wuKnm2,
    coverMm: coverMm,
    barMm: barMm,
    fcu: fcu,
    fy: fy,
  );
  final topping = toppingSteelFor(
    // The rib's steel per metre of width, which the topping's perpendicular
    // steel is held against: a quarter of it, 6-2-1-3-4-أ p.6-9.
    mainSteelPerM: rib == null || !(dimensions.ribSpacingMm > 0)
        ? 0
        : rib!.asRequiredMm2 * 1000 / dimensions.ribSpacingMm,
    clearBetweenRibsM: dimensions.clearSpaceMm / 1000,
    toppingMm: toppingMm,
    coverMm: coverMm,
    barMm: barMm,
    wuKnm2: wuKnm2,
    fcu: fcu,
    fy: fy,
    momentCase: SlabMomentCase.simplySupported,
  );
  return RibbedPanelDesign(
    dimensions: dimensions,
    limitFailures: dimensions.failures(),
    branch: branch,
    moments: moments,
    rib: rib,
    topping: topping,
    transverse: rib == null
        ? null
        : !oneWay
        ? const TransverseRib(
            count: 0,
            bottomSteelMm2: 0,
            topSteelMm2: 0,
            widthMm: 0,
            depthMm: 0,
            caveat: '6-2-2-2 pp.6-14 and 6-15 is the ONE-WAY ribbed slab: its '
                'transverse rib stands in for the ribs a one-way panel does not '
                'have the other way. A two-way panel has main ribs in both '
                'directions, designed from the alpha and beta of 6-2-2-3, so no '
                'transverse rib is asked for and none is counted.',
            spanM: 0,
            spanLabel: 'not applicable: a two-way panel has ribs both ways',
          )
        : transverseRibFor(
            mainRib: rib,
            mainRibWidthMm: dimensions.ribWidthMm,
            mainRibDepthMm: dimensions.depthMm,
            liveLoadKnm2: liveLoadKnm2,
            // 6-2-2-2 counts the transverse ribs on the span of the MAIN ribs,
            // and in a one-way panel the ribs run the SHORT way. This passed
            // longSpanM unconditionally, so a one-way slab 5 m by 9 m was
            // counted on 9 m - the span its ribs do not span - and got three
            // ribs where the clause asks for one.
            spanM: oneWay ? shortSpanM : longSpanM,
            spanLabel: oneWay
                ? 'the short span, which is the way the ribs run in a one-way '
                      'panel'
                : 'the long span, which is the way the main ribs run',
          ),
    oneWay: oneWay,
    longRib: longRib,
    ribFit: ribFit,
    longRibFit: longRibFit,
    bayRatio: shortSpanM <= 0 ? 0 : longSpanM / shortSpanM,
    thicknessWaiver: thicknessWaiver,
    spanCheck: spanCheck,
    bearingMm: bearingMm,
    support: support,
    topSteel: topSteel,
    hoggingKNmPerM: hoggingPerM,
    curtailment: curtailment,
    subSlab: subSlab,
  );
}
