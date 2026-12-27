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
//   * the minimum column dimension, 6-2-5-2-b, p.6-18: the larger of a twentieth
//     of the panel, a fifteenth of the storey height and 200 mm.
//   * the drop panel's geometry, 6-2-5-2-d, p.6-19: not thinner than a quarter
//     of the slab and extending a sixth of the panel from the column's centre.
//   * the strip widths, 6-2-5-2-e, p.6-19: the column strip is half the smaller
//     panel dimension, the middle strip is the rest.
//   * the three conditions the empirical method is allowed under, 6-2-5-6,
//     p.6-24: three rows of panels in both directions with a side ratio of 1.3
//     at most, adjacent panels within a tenth, and live not over twice dead.
//   * the static moment of the panel, eq 6-18, p.6-24, and only while those
//     three conditions hold.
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

import '../../input/text/l10n.dart';
import '../../input/tools/bar_spacing.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';
import '../punching/punching_engine.dart';
import '../../input/tools/k_limits.dart';
import 'slab_engine.dart' show flexureAs, rhoSFor, maxOf4;

/// A sentence with its slots filled.
///
/// The engine carries the English sentence as the row's key; the screen is what
/// translates it. This used to call the app's dictionary from inside the engine,
/// which is the coupling the deck's layers exist to prevent: a model that reads
/// a dictionary cannot be used by anything but that dictionary.
String _fmt(String template, List<Object> args) {
  var out = template;
  for (var i = 0; i < args.length; i++) {
    out = out.replaceAll('{$i}', '${args[i]}');
  }
  return out;
}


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
/// The conditions that stopped the method, by name.
///
/// "One of its six conditions does not hold" is true and useless: the engineer
/// has to find which one himself. The rows are already on the page, so the
/// refusal names them.
String _failedConditions(List<Check> conditions) {
  final failed = conditions
      .where((c) => c.verdict == CheckVerdict.fail)
      .map((c) => c.nameEn)
      .toList();
  // A condition that was never compared is not a condition that failed: the
  // project does not hold what the method needs, and a reader told "condition 2
  // failed" would go looking for a bad bay instead of a missing field. A saved
  // project from before these fields existed lands here, and the sentence has to
  // say so.
  final missing = conditions
      .where((c) => c.verdict == CheckVerdict.notComputed)
      .map((c) => c.nameEn)
      .toList();
  final parts = <String>[];
  if (missing.isNotEmpty) {
    parts.add('the project does not hold what the method needs, so '
        '${missing.length == 1 ? 'this condition was' : 'these conditions were'} '
        'never compared: ${missing.map((m) => '"$m"').join(', ')}');
  }
  if (failed.isNotEmpty) {
    parts.add(failed.length == 1
        ? 'the condition that does not hold is "${failed.single}"'
        : 'the conditions that do not hold are '
              '${failed.map((f) => '"$f"').join(', ')}');
  }
  return parts.isEmpty ? 'no condition is the cause' : parts.join('; and ');
}

/// One row of the flat slab's answer, in the app's one shape.
///
/// The engine's own five states are mapped here, in one place, and the map is
/// total: each state has its own verdict, so nothing lands on a neighbour. A
/// map spread across a screen is where "the code is silent" turns into "not
/// applicable" and the row keeps looking finished.
Check _check({
  required String name,
  required FlatSlabState state,
  required String note,
  double? value,
  double? limit,
  bool isCheck = true,
}) {
  // The source is the clause the row's own note cites, so the two cannot drift:
  // a row that cites 6-2-5-2-b says 6-2-5-2-b, and a row that cites nothing is
  // the app's own calculation.
  final clause = RegExp(r'^((?:eq )?[0-9]+-[0-9]+(?:-[0-9]+)*)').firstMatch(note);
  final page = RegExp(r'p\.([0-9]+-[0-9]+)').firstMatch(note);
  return Check(
    nameEn: name,
    nameAr: arOf(name),
    id: name.toLowerCase().replaceAll(RegExp('[^a-z0-9]+'), '-'),
    elementId: 'flatSlab',
    qualitative: !isCheck,
    value: value,
    limit: limit,
    verdict: switch (state) {
      FlatSlabState.pass => CheckVerdict.pass,
      FlatSlabState.fail => CheckVerdict.fail,
      FlatSlabState.review => CheckVerdict.review,
      FlatSlabState.notComputed => CheckVerdict.notComputed,
      FlatSlabState.notApplicable => CheckVerdict.notApplicable,
    },
    source: clause == null
        ? const SourceRef.method('the app\'s own arithmetic on the engine\'s inputs')
        : SourceRef.code(clause.group(1)!, page: page?.group(1) ?? ''),
    noteEn: note,
    // The notes carry numbers and clause ids, so they are not dictionary keys:
    // the Arabic side carries the same Latin line rather than a sentence nobody
    // translated.
    noteAr: note,
  );
}

/// Which edge the panel has, which is a column of table 6-3.
enum FlatSlabEdge {
  interior('interior'),
  exteriorWithBeam('exterior with an edge beam'),
  exteriorWithoutBeam('exterior without an edge beam'),

  /// A corner panel: two of its edges are free. Table 6-3 has no column for it,
  /// so it reads the exterior-without-an-edge-beam column - the strictest of the
  /// three, which is the reading the app takes rather than interpolating a
  /// column the page does not print. Its column punches as a corner column, and
  /// its tributary is a quarter of the panel.
  corner('corner');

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
  a('a'),
  b('b');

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
  // Table 6-5, printed p.6-24, "توزيع عزوم الانحناء في بواكي البلاطات المسطحة
  // كنسبة مئوية من M" - the share of the static moment each strip takes.
  //
  // read, twice: once by the reader (27 Dec 2026) and once from the page image,
  // and every cell below matches the print - column strip 25 (a) / 20 (b)
  // exterior negative, 30 positive, 50 interior negative; middle strip 5 (a) /
  // 10 (b), 20, 20; interior bay 45 negative and 25 positive on the column
  // strip, 15 and 15 on the middle one.
  //
  // The table does not define the two edge-support types itself: it says "مع
  // مراعاة ما جاء بالبند (٦-٤-٢-٦-٥)", so the definition lives in clause
  // 6-4-2-6-5, which has not been read. That is why the caller chooses a or b
  // and the engine does not choose for him.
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
  // Table 6-3 on printed 6-18, "الحد الأدنى لسمك البلاطات اللا كمرية": five steel
  // grades by six columns - exterior without an edge beam, exterior with one,
  // and interior, each with and without a drop panel.
  //
  // read, twice: all thirty cells were read from the page image on 27 Dec 2026
  // and every one matches the map below. The table's own footnote is the source
  // of the three-thickness edge beam: "الكمرات الطرفية تكون ذات سمك لا يقل عن
  // ٣ مرات سمك البلاطة". A grade the table does not print returns null rather
  // than an interpolated number.
  const table = <int, List<int>>{
    // no drop: exterior without a beam, exterior with one, interior
    350: [32, 35, 35],
    420: [30, 33, 33],
    500: [28, 31, 31],
    600: [24, 26, 26],
    700: [20, 22, 22],
  };
  // The same table's drop-panel block.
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
    FlatSlabEdge.exteriorWithoutBeam || FlatSlabEdge.corner => row[0],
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
    this.nonAdjacentSpanDiff,
    this.edgeBayM,
    this.interiorBayM,
    this.edgeBeamDepthMm,
    this.edgeOverhangM,
    this.hasDropPanel = false,
    this.dropPanelWidthMm,
    this.dropPanelDepthMm,
    this.midspanTopLengthMm,
    this.columnType = 1,
    this.unbalancedMomentKnm,
    this.panel = FlatSlabPanel.interior,
    this.supportManual,
    this.circularColumn = false,
    this.steelClass,
  });

  /// The steel class the minimum-steel floor depends on (cl. 6-2-1-2-3). Null
  /// is the engineer not having said, and then the floor is the mild one as a
  /// stand-in and the row says so. It is not derived here: a derivation is a
  /// suggestion, and the engineer's word overrides it.
  final SlabSteelClass? steelClass;

  /// The two spans of the panel, centre to centre.
  final double spanXM;
  final double spanYM;

  final double thicknessMm;
  final double coverMm;
  final double barDiaMm;

  /// The supporting column's two dimensions.
  final double columnXmm;
  final double columnYmm;

  /// True when the supporting column is round, and `columnXmm` is then its
  /// diameter D. The punching perimeter follows the shape: a rectangle counts
  /// its four sides, a circle is pi (D + d).
  final bool circularColumn;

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

  /// The largest difference between bays that are not adjacent, as a fraction of
  /// the larger of the two. The clause allows a fifth; a project with a bay a
  /// quarter off its neighbour's group is outside the method.
  final double? nonAdjacentSpanDiff;

  /// An edge bay's span, and its interior neighbour's. The clause lets an edge
  /// bay be shorter than an interior one and does not let it be longer, so the
  /// comparison needs both numbers and not a ratio.
  final double? edgeBayM;
  final double? interiorBayM;

  /// The edge beam's depth, and the slab's overhang past the columns: the
  /// method's condition six is one or the other.
  final double? edgeBeamDepthMm;
  final double? edgeOverhangM;

  /// A drop panel, clause 6-2-5-2-d (printed p.6-19). Its width is the full
  /// width of the panel of thicker slab round the column.
  final bool hasDropPanel;
  final double? dropPanelWidthMm;
  final double? dropPanelDepthMm;

  /// The length the engineer gives the top bars at the middle of an interior
  /// span. The clause gives the moment and not the length, so this is the
  /// engineer's number and never the app's: null means none was entered, and the
  /// row says so instead of the drawing showing a length nobody chose.
  final double? midspanTopLengthMm;

  /// 1 interior, 2 edge, 3 corner - the same code the punching engine reads.
  /// It is derived from the panel's edge type unless it is given: an edge panel
  /// punches on an edge column's perimeter, and a check that read "interior" for
  /// an edge panel would measure the wrong perimeter and pass.
  final int columnType;

  final double? unbalancedMomentKnm;

  /// Which panel of table 6-5 this is, and which edge support its detail has.
  final FlatSlabPanel panel;
  /// The engineer's own choice of edge-support type, when he made one. Null is
  /// nobody having chosen, and then [support] derives it from the page's own
  /// definition instead of asking: type b is an edge beam at least three slab
  /// thicknesses deep, and a panel with no edge beam at all is type a. The
  /// derivation is shown on screen and can be overridden; an override wins and
  /// says so.
  final FlatSlabSupport? supportManual;

  /// The edge-support type of table 6-5: the engineer's when he made one, the
  /// page's definition when he did not.
  FlatSlabSupport get support {
    final manual = supportManual;
    if (manual != null) return manual;
    final beam = edgeBeamDepthMm;
    if (beam == null) return FlatSlabSupport.a;
    return beam >= 3 * thicknessMm ? FlatSlabSupport.b : FlatSlabSupport.a;
  }

  /// Whether the type came from the page's definition or from the engineer.
  bool get supportIsDerived => supportManual == null;

  /// The line under the field: which type, and the numbers behind it.
  String get supportNote {
    final manual = supportManual;
    if (manual != null) return 'support ${manual.label}: entered by the engineer';
    final beam = edgeBeamDepthMm;
    if (beam == null) {
      return 'support a: no edge beam in the model, and type b needs one at '
          'least three slab thicknesses deep (${(3 * thicknessMm).toStringAsFixed(0)} mm here)';
    }
    return 'support ${support.label}: the edge beam is '
        '${beam.toStringAsFixed(0)} mm against ${(3 * thicknessMm).toStringAsFixed(0)} mm '
        '(three times the slab)';
  }

  /// True when the project has not entered a cover. A cover of -1 is the
  /// caller saying so: the slab's effective depth is then not the engineer's
  /// number, and nothing measured on it is his.
  bool get coverEntered => coverMm >= 0;

  /// h - cover - bar/2: the depth the punching perimeter is measured on.
  double get effectiveDepthMm =>
      coverEntered ? thicknessMm - coverMm - barDiaMm / 2 : 0;

  double get selfWeightKnm2 => thicknessMm / 1000 * 25;

  /// The clear span between the column faces, in the direction considered.
  double clearSpanXm() => spanXM - columnXmm / 1000;

  double clearSpanYm() => spanYM - columnYmm / 1000;

  /// The column type the punching engine reads, from the panel's own edge type:
  /// an interior panel has an interior column, and either kind of edge panel has
  /// an edge column. A corner panel is not one of the three edge types, so a
  /// caller that has one passes `columnType` itself.
  int get punchingColumnType => columnType != 1
      ? columnType
      : switch (edge) {
          FlatSlabEdge.interior => 1,
          FlatSlabEdge.corner => 3,
          FlatSlabEdge.exteriorWithBeam ||
          FlatSlabEdge.exteriorWithoutBeam => 2,
        };

  /// The share of a panel an interior column carries, as the panel's own
  /// geometry gives it: a whole panel for an interior column, a half for an edge
  /// column, a quarter for a corner. It is the regular grid's share and the
  /// engine says so on the row rather than leaving the demand unstated.
  double get columnTributaryFraction => switch (punchingColumnType) {
    1 => 1.0,
    2 => 0.5,
    3 => 0.25,
    _ => 0.0,
  };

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
    required this.steel,
  });

  final List<Check> checks;

  /// The punching design from the shared engine, or null when it refused.
  final PunchDesign? punching;

  final double effectiveDepthMm;
  final double selfWeightKnm2;
  final double dropPanelDepthMm;

  /// Eq 6-18's static moment in each direction, or null while the approximate
  /// method's conditions are not all met.
  final double? staticMomentXKnm;
  final double? staticMomentYKnm;

  /// Half the smaller panel dimension: the column strip of 6-2-5-2-e, for a
  /// panel with no drop panel. The clause's other case - a drop panel, where the
  /// column strip is the drop's own width - is not applied; see
  /// specs/findings-flat-slab.md.
  final double columnStripWidthMm;

  /// Table 6-5's moments in each direction and each strip, in kNm, or empty
  /// while the static moment is not computed.
  final List<FlatSlabStripMoment> stripMoments;

  /// The bars each of those moments asks for, or empty with them.
  final List<FlatSlabSteel> steel;

  FlatSlabState get state {
    // A panel the approximate method is not allowed on has no design, and no
    // design is not a failure: the equivalent frame that would answer it is not
    // implemented, and the failing condition stays visible on its own row.
    if (staticMomentXKnm == null) return FlatSlabState.notComputed;
    final compared = checks.where((c) => !c.qualitative);
    if (compared.any((c) => c.verdict == CheckVerdict.fail)) {
      return FlatSlabState.fail;
    }
    if (compared.any((c) => c.verdict == CheckVerdict.review)) {
      return FlatSlabState.review;
    }
    if (compared.any((c) => c.verdict == CheckVerdict.notComputed)) {
      return FlatSlabState.notComputed;
    }
    return FlatSlabState.pass;
  }
}

/// The steel one strip moment asks for, chosen by the app's own bar rules.
///
/// The rules are not new: the area is `flexureAs` from the slab engine, the floor
/// under it is the minimum steel of cl 6-2-1-2-3 as that engine computes it, the
/// spacing comes from `bar_spacing.dart` (rounded down to the 25 mm grid, capped,
/// floored at 50 mm), and the cap is the 200 mm the app already sets main bars
/// at in the stairs and the shop sheets - tighter than the clause's 3t or 400 on
/// a 200 mm slab, so it never claims more than the code allows.
class FlatSlabSteel {
  const FlatSlabSteel({
    required this.moment,
    required this.asRequiredMm2,
    required this.asProvidedMm2,
    required this.barDiaMm,
    required this.spacingMm,
    required this.note,
    this.classAssumed = false,
  });

  final FlatSlabStripMoment moment;
  final double asRequiredMm2;
  final double asProvidedMm2;
  final double barDiaMm;
  final double spacingMm;
  final String? note;

  /// True when the minimum steel under this row used the mild floor as a
  /// stand-in, because the grade has no steel class of its own. The row is then
  /// a review and not a pass: the number is the safe one, but it rests on a
  /// floor nobody chose.
  final bool classAssumed;

  bool get ok => note == null && asProvidedMm2 + 1e-9 >= asRequiredMm2;
}

/// The bars that carry one strip moment, or the reason none do.
FlatSlabSteel flatSlabSteelFor({
  required FlatSlabStripMoment moment,
  required double thicknessMm,
  required double dMm,
  required double fcu,
  required double fy,
  double capMm = 200,
  SlabSteelClass? steelClass,
}) {
  // The bars are set out on the app's own 25 mm grid (BarGrid.setout25 in
  // input/tools/bar_spacing.dart). That number is the app's convention, not one
  // read off a page: no clause read so far names a bar setout grid.
  // unverified: transcribed
  final fcd = 0.67 * fcu / 1.5;
  final fyd = fy / 1.15;
  // cl. 6-2-1-2-3 through the one function in k_limits.dart. The deformed-bar
  // floor is applied because the app has no steel-class input; the mild-steel
  // floor is 0.25% and is not applied.
  final resolvedClass = steelClass ?? slabSteelClassForFy(fy);
  final assumed = steelClass == null && slabSteelClassAssumed(fy);
  final asMin = minimumSlabSteelPerMeterMm2(
    thicknessMm: thicknessMm,
    fy: fy,
    fcu: fcu,
    steelClass: steelClass,
  );
  if (asMin == null) {
    // The grade is not one the clause prints a class for, and the class picks
    // the floor: 0.25% for mild, 0.15 to 0.18% for deformed. A grade between
    // them is refused rather than given the smaller of the two.
    return FlatSlabSteel(
      moment: moment,
      asRequiredMm2: 0,
      asProvidedMm2: 0,
      barDiaMm: 0,
      spacingMm: 0,
      note: _fmt(
        'the minimum steel is not computed: f_y {0} is not a grade the code '
        'sorts into mild or high-strength steel, and the class decides whether '
        'the floor is 0.25% or 0.15 to 0.18% of A_c',
        [fy.toStringAsFixed(0)],
      ),
    );
  }
  final asFlex = flexureAs(moment.momentPerMetreKnm, dMm, fcd, fyd);
  if (asFlex.isInfinite) {
    return FlatSlabSteel(
      moment: moment,
      asRequiredMm2: double.infinity,
      asProvidedMm2: 0,
      barDiaMm: 0,
      spacingMm: 0,
      note: _fmt(
        'the section is too thin for this moment: the flexure equation has no '
        'solution at d = {0} mm',
        [dMm.toStringAsFixed(0)],
      ),
    );
  }
  final required = asFlex > asMin ? asFlex : asMin;
  // A bar set out at 100 mm or wider first: the spacing floor in
  // bar_spacing.dart is 50 mm, the tightest a bar can be set by hand, and a
  // design that reaches it on a 200 mm slab is one an engineer would deepen
  // rather than build. The tightest spacing is still reported when nothing
  // else carries the moment, with the note that says so.
  for (final minSpacing in const [100.0, 50.0]) {
    for (final dia in const [8.0, 10.0, 12.0, 16.0, 20.0]) {
      final spacing =
          spacingFor(required, dia, capMm: capMm, grid: BarGrid.setout25);
      final provided = providedMm2PerM(dia, spacing);
      if (provided + 1e-9 >= required && spacing + 1e-9 >= minSpacing) {
        return FlatSlabSteel(
          moment: moment,
          asRequiredMm2: required,
          asProvidedMm2: provided,
          barDiaMm: dia,
          spacingMm: spacing,
          classAssumed: assumed,
          note: minSpacing < 100
              ? 
                  'no bar at a spacing of 100 mm or wider carries this moment '
                  'at this thickness: the bars below are at the tightest the '
                  'app allows'
              : null,
        );
      }
    }
  }
  final spacing = spacingFor(required, 20, capMm: 50, grid: BarGrid.setout25);
  return FlatSlabSteel(
    moment: moment,
    asRequiredMm2: required,
    asProvidedMm2: providedMm2PerM(20, spacing),
    barDiaMm: 20,
    spacingMm: spacing,
    note: 
      'even 20 mm bars at the tightest spacing do not carry this moment: the '
      'section needs to be deeper',
  );
}

/// One moment of table 6-5 in one strip and one direction.
class FlatSlabStripMoment {
  const FlatSlabStripMoment({
    required this.direction,
    required this.strip,
    required this.kind,
    required this.share,
    required this.momentKnm,
    required this.stripWidthM,
  });

  /// 'X' or 'Y'.
  final String direction;

  /// 'column strip' or 'middle strip'.
  final String strip;

  /// 'exterior negative', 'positive' or 'interior negative'.
  final String kind;

  /// The percentage of M the table prints.
  final double share;

  /// The whole strip's moment, kNm.
  final double momentKnm;

  /// The strip's width across the direction of bending, m. Table 6-5's
  /// percentage is of the panel's total moment, so the moment that reaches one
  /// metre of strip is this one over that width - and the steel is per metre.
  final double stripWidthM;

  double get momentPerMetreKnm =>
      stripWidthM <= 0 ? 0 : momentKnm / stripWidthM;
}

/// Design the slab, and say of every check what it is.
FlatSlabResult flatSlabDesign(FlatSlabInput input) {
  final checks = <Check>[];
  final d = input.effectiveDepthMm;
  if (!input.coverEntered) {
    // The cover is the project's, and a project without one has no effective
    // depth: every number below would be measured from a cover the engineer
    // never gave. The sheet says INVALID INPUT for the same reason.
    checks.add(
      _check(
        name: 'cover',
        state: FlatSlabState.notComputed,
        note: 
          'the cover is not entered for the project, so the effective depth '
          'and every number measured on it are not the engineer\'s',
      ),
    );
  }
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
      _check(
        name: 'minimum thickness',
        state: FlatSlabState.notComputed,
        note: _fmt(
          'table 6-3 prints five steel grades - 350, 420, 500, 600 and 700 '
          'N/mm2 - and the project\'s f_y = {0} is not one of them; the table '
          'is not interpolated',
          [input.fy.toStringAsFixed(0)],
        ),
      ),
    );
  } else {
    final required = clearShortM * 1000 / divisor;
    checks.add(
      _check(
        name: 'minimum thickness',
        state: input.thicknessMm >= required
            ? FlatSlabState.pass
            : FlatSlabState.fail,
        value: input.thicknessMm,
        limit: required,
        note: _fmt(
          'table 6-3, p.6-18: Ln/{0} for f_y {1}, {2} {3}, on the clear span '
          '{4} mm',
          [
            divisor.toString(),
            input.fy.toStringAsFixed(0),
            input.edge.label,
            input.hasDropPanel ? 'with a drop panel' : 'without a drop panel',
            (clearShortM * 1000).toStringAsFixed(0),
          ],
        ),
      ),
    );
  }

  // ---- 6-2-5-2-b: the minimum column dimension ---------------------------
  // The floor is 200 mm, not 300: the page prints "٢٠٠ مم" under ب, beside
  // Ln/20 and the storey's 1/15. A 300 mm floor refused a 250 mm column that
  // the code allows, and a refusal of a compliant section is a wrong reading,
  // not a conservative one.
  final minColumnMm = math.max(
    math.max(input.spanXM * 1000 / 20, input.storeyHeightM * 1000 / 15),
    200.0,
  );
  final columnMm = math.min(input.columnXmm, input.columnYmm);
  checks.add(
    _check(
      name: 'column dimension',
      state: columnMm >= minColumnMm ? FlatSlabState.pass : FlatSlabState.fail,
      value: columnMm,
      limit: minColumnMm,
      note: 
        '6-2-5-2-b, p.6-18: the larger of a twentieth of the panel, a '
        'fifteenth of the storey height and 200 mm',
    ),
  );

  // ---- 6-2-5-2-d: the drop panel's geometry ------------------------------
  if (input.hasDropPanel) {
    final minDepth = input.thicknessMm / 4;
    final minWidth = input.spanXM * 1000 / 6 * 2; // a sixth each side
    final depth = input.dropPanelDepthMm;
    final width = input.dropPanelWidthMm;
    checks.add(
      _check(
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
      _check(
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

  // ---- the empirical method's conditions, cl. 6-2-5-6, printed p.6-24 ------
  //
  // The page prints three conditions under "حدود استعمال الطريقة": three rows of
  // panels in both directions with a side ratio of 1.3 at most; adjacent panels
  // within a tenth and adjacent spans within a fifth; and the live load not over
  // twice the dead load. Every row below is one of those, and each cites the
  // clause that prints it. A row citing 6-2-5-5 was citing the solid slab's
  // method for a flat slab's condition.
  final conditions = <Check>[];
  conditions.add(
    _check(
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
        '6-2-5-6, p.6-24: three rows of panels at least in both directions',
    ),
  );
  final spanRatio =
      math.max(input.spanXM, input.spanYM) /
      math.min(input.spanXM, input.spanYM);
  conditions.add(
    _check(
      name: 'condition 1: the panel ratio',
      // 1.3, not 1.2: the page prints "وألا تزيد نسبة طول الباكية إلى عرضها على
      // ١٫٣". A 1.2 limit refused a panel of 1.25 that the code allows, and a
      // refusal of a compliant slab is not a conservative reading - it is a
      // wrong one, and it sends the engineer looking for a fix he does not need.
      state: spanRatio <= 1.3 ? FlatSlabState.pass : FlatSlabState.fail,
      value: spanRatio,
      limit: 1.3,
      note: 
        '6-2-5-6, p.6-24: the longer side over the shorter, 1.3 at most',
    ),
  );
  conditions.add(
    _check(
      name: 'condition 2: adjacent spans',
      state: input.adjacentSpanDiff == null
          ? FlatSlabState.notComputed
          : (input.adjacentSpanDiff! <= 0.10
                ? FlatSlabState.pass
                : FlatSlabState.fail),
      value: input.adjacentSpanDiff,
      limit: 0.10,
      note: 
        '6-2-5-6, p.6-24: neighbouring panels within a tenth, and the group '
        'within a fifth',
    ),
  );
  conditions.add(
    _check(
      name: 'condition 2: bays that are not adjacent',
      state: input.nonAdjacentSpanDiff == null
          ? FlatSlabState.notComputed
          : (input.nonAdjacentSpanDiff! <= 0.20
                ? FlatSlabState.pass
                : FlatSlabState.fail),
      value: input.nonAdjacentSpanDiff,
      limit: 0.20,
      note:
          '6-2-5-6, p.6-24: the bays that are not next to each other within a '
          'fifth of the larger, on top of the tenth between neighbours',
    ),
  );
  conditions.add(
    _check(
      name: 'condition 2: the edge bay is not longer',
      state: (input.edgeBayM == null || input.interiorBayM == null)
          ? FlatSlabState.notComputed
          : (input.edgeBayM! <= input.interiorBayM!
                ? FlatSlabState.pass
                : FlatSlabState.fail),
      value: input.edgeBayM,
      limit: input.interiorBayM,
      note:
          '6-2-5-6, p.6-24: an edge bay may be shorter than an interior one and '
          'may not be longer, so a longer edge bay is outside the method',
    ),
  );
  final live = input.liveLoadKnm2;
  final dead = input.deadLoadKnm2;
  conditions.add(
    _check(
      name: 'condition 3: live against dead',
      state: (live == null || dead == null)
          ? FlatSlabState.notComputed
          : (live <= 2 * dead ? FlatSlabState.pass : FlatSlabState.fail),
      value: live,
      limit: dead == null ? null : 2 * dead,
      note: 
        '6-2-5-6, p.6-24: the live load not over twice the dead load',
    ),
  );
  final beamDepth = input.edgeBeamDepthMm;
  final overhang = input.edgeOverhangM;
  final edgeOk =
      input.edge == FlatSlabEdge.interior ||
      (beamDepth != null && beamDepth >= 3 * input.thicknessMm) ||
      (overhang != null && overhang >= input.spanXM / 4);
  // Not a condition of cl. 6-2-5-6: the page prints three, and an edge beam is
  // not one of them. The row stays on screen because the depth of an edge beam
  // and the reach of a slab past its columns are things a reader wants to see -
  // but it is named for the clause that asks for it, and the static moment is
  // not gated on it. A condition that is not ours but still governs refuses a
  // slab the code allows, which is as wrong as dropping one that is ours.
  final edgeRow = _check(
      name: 'edge support: not a 6-2-5-6 condition (6-2-5-5-6, p.6-31, solid '
          'slabs)',
      state: input.edge == FlatSlabEdge.interior
          ? FlatSlabState.notApplicable
          : (edgeOk ? FlatSlabState.pass : FlatSlabState.fail),
      // Both sides of the row are millimetres. The overhang is entered in
      // metres, so a row that printed it against a quarter of the panel in mm
      // compared 1.5 with 1500 and read as a fail on a panel that passed.
      value: beamDepth ?? (overhang == null ? null : overhang * 1000),
      limit: beamDepth != null
          ? 3 * input.thicknessMm
          : input.spanXM * 1000 / 4,
      note: 
        '6-2-5-5-6, p.6-31: an edge beam three slab thicknesses deep, or a '
        'slab reaching a quarter of the panel past the columns',
  );
  checks.addAll(conditions);
  checks.add(edgeRow);

  // ---- eq 6-18: the static moment, while the six conditions hold ---------
  final conditionsMet = conditions.every(
    (c) =>
        c.verdict == CheckVerdict.pass ||
        c.verdict == CheckVerdict.notApplicable,
  );
  // W is the total factored load per unit area, and it is the engineer's: the
  // dead and live loads entered, with the app's own factors. The static moment
  // and the punching force both come from it.
  final w = (dead ?? 0) * 1.4 + (live ?? 0) * 1.6 + input.selfWeightKnm2 * 1.4;
  double? momentX;
  double? momentY;
  if (!conditionsMet) {
    checks.add(
      _check(
        name: 'static moment',
        state: FlatSlabState.notComputed,
        note: 
          'the approximate method of 6-2-5-5 is not allowed on this panel: '
          '${_failedConditions(conditions)}, and the equivalent frame of '
          '6-2-5-4 is not implemented here, so the moment is not computed',
      ),
    );
  } else {
    final l2x = input.spanYM;
    final l2y = input.spanXM;
    final l1x = input.spanXM - 2 * input.columnXmm / 3000;
    final l1y = input.spanYM - 2 * input.columnYmm / 3000;
    momentX = w * l2x / 8 * l1x * l1x;
    momentY = w * l2y / 8 * l1y * l1y;
    checks.add(
      _check(
        name: 'static moment',
        state: FlatSlabState.pass,
        isCheck: false,
        value: momentX,
        limit: null,
        note: _fmt(
          'eq 6-18, p.6-24: W L2/8 times [L1 - 2D/3] squared, on W = {0} '
          'kN/m2. D is the column\'s dimension along L1: the page defines L1, '
          'L2 and W and leaves D, so that is the app\'s reading of an undefined '
          'symbol, not a printed definition. It is a computed value, not a '
          'check: the check on it is the steel below',
          [w.toStringAsFixed(2)],
        ),
      ),
    );
  }

  // 6-2-5-2-e divides the bays' slabs into strips as shape 6-7 does: the column
  // strip is half the smaller bay dimension, "except where a drop panel is used,
  // when its width is taken equal to the width of the drop panel". So a panel
  // with a drop panel takes the drop's own width, and one without a drop width
  // entered is left undivided rather than divided by the wrong width.
  final dropWidthMm = input.hasDropPanel ? input.dropPanelWidthMm : null;
  final columnStripMm = dropWidthMm ??
      math.min(input.spanXM, input.spanYM) * 1000 / 2;
  final stripsDivided = !input.hasDropPanel || dropWidthMm != null;

  // ---- table 6-5: the moments in each strip ------------------------------
  final stripMoments = <FlatSlabStripMoment>[];
  if (momentX != null && momentY != null && stripsDivided) {
    for (final (direction, m) in [('X', momentX), ('Y', momentY)]) {
      // The strip widths of 6-2-5-2-e: the column strip is half the smaller
      // panel dimension, the middle strip is what is left of the panel across
      // the direction of bending.
      final acrossM = direction == 'X' ? input.spanYM : input.spanXM;
      for (final columnStrip in [true, false]) {
        final stripWidthM = columnStrip
            ? math.min(columnStripMm / 1000, acrossM)
            : math.max(acrossM - columnStripMm / 1000, 0.0);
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
              stripWidthM: stripWidthM,
            ),
          );
        }
      }
    }
    checks.add(
      _check(
        name: 'strip moments',
        state: FlatSlabState.pass,
        isCheck: false,
        value: stripMoments.length.toDouble(),
        note: _fmt(
          'table 6-5, p.6-24: {0} moments from the static moment, for a {1} '
          'with edge support type {2}. The type is read off the page\'s own '
          'definition on p.6-25: a is no edge beams, b is edge beams at least '
          'three slab thicknesses deep',
          [
            stripMoments.length.toString(),
            input.panel.label,
            _fmt('support {0}', [input.support.label]),
          ],
        ),
      ),
    );
  } else {
    checks.add(
      _check(
        name: 'strip moments',
        state: FlatSlabState.notComputed,
        note: 
          'table 6-5 divides the static moment, and the static moment is not '
          'computed: the approximate method does not apply to this panel and '
          'the equivalent frame of 6-2-5-4 is not implemented',
      ),
    );
  }

  if (input.hasDropPanel && dropWidthMm == null && momentX != null) {
    checks.add(
      _check(
        name: 'strip widths',
        state: FlatSlabState.notComputed,
        note:
            '6-2-5-2-e, p.6-19 takes the column strip as the drop panel\'s own '
            'width where a drop panel is used, and this panel has a drop panel '
            'with no width entered: the strips are not divided, so table 6-5\'s '
            'moments are not put into them',
      ),
    );
  }

  // ---- eqs 6-19a and 6-19b: a fourth kind, at the middle of an interior span --
  //
  // Printed p.6-25: "يجب ألا تقل عزوم الانحناء السالبة في منتصف البحور الداخلية
  // عن القيم التالية" for a heavy live load, p > 1.5 g -
  //
  //   M = [g - (2p/3)] (L2/40)  [L1 - (2/3)D]^2   column strip, [6-19a]
  //   M = [g - (2p/3)] (L2/100) [L1 - (2/3)D]^2   middle strip, [6-19b]
  //
  // This is not the interior negative moment of table 6-5, which sits at the
  // support: it is a hogging moment at the middle of the span, and the steel for
  // it is top steel in the span. Putting it in the support's row would put the
  // bars in the wrong place on the drawing, so it is its own kind.
  //
  // The bracket is negative under its own trigger - p > 1.5 g makes 2p/3 > g -
  // because the moment is hogging; the magnitude is what the steel carries.
  // The two clauses overlap in a window: the empirical method is allowed while
  // p <= 2 g (condition 3 of 6-2-5-6) and this floor starts at p > 1.5 g, so
  // between 1.5 g and 2 g both apply. Above 2 g the method itself is refused and
  // there is no design to floor, so the rows are not added to a design that does
  // not exist.
  final heavyLive = momentX != null &&
      live != null &&
      dead != null &&
      dead > 0 &&
      live > 1.5 * dead;
  if (heavyLive) {
    // D is the column's dimension in the direction of the span it is subtracted
    // from: [6-18] takes L1 and D in the same direction, and the text on p.6-24
    // defines L1, L2 and W and leaves D to the equation's own reading. So the X
    // direction takes columnXmm and the Y direction columnYmm, which is the same
    // choice the static moment above already makes.
    for (final (direction, l1, l2, dCol) in [
      ('X', input.spanXM, input.spanYM, input.columnXmm),
      ('Y', input.spanYM, input.spanXM, input.columnYmm),
    ]) {
      final bracket =
          (dead - 2 * live / 3).abs() * math.pow(l1 - 2 * dCol / 3000, 2).toDouble();
      for (final columnStrip in [true, false]) {
        final acrossM = direction == 'X' ? input.spanYM : input.spanXM;
        final stripWidthM = columnStrip
            ? math.min(columnStripMm / 1000, acrossM)
            : math.max(acrossM - columnStripMm / 1000, 0.0);
        final divisor = columnStrip ? 40.0 : 100.0;
        stripMoments.add(
          FlatSlabStripMoment(
            direction: direction,
            strip: columnStrip ? 'column strip' : 'middle strip',
            kind: 'interior span midspan negative',
            share: 0,
            momentKnm: bracket * l2 / divisor,
            stripWidthM: stripWidthM,
          ),
        );
      }
    }
  }

  // The length of the span-middle top bars is not in the clause: [6-19] gives the
  // moment. So the row carries the engineer's length when there is one and says
  // it is missing when there is not, rather than a drawing with an invented
  // length on it.
  if (heavyLive) {
    final len = input.midspanTopLengthMm;
    checks.add(
      _check(
        name: 'span-middle top bar length',
        state: len == null ? FlatSlabState.notComputed : FlatSlabState.pass,
        isCheck: false,
        value: len,
        note: len == null
            ? '6-19, p.6-25 gives the moment at the middle of the span and not '
                  'the length of the bar: no length is entered, so the drawing '
                  'shows none rather than a number the app made up'
            : 'the length of the span-middle top bars is the engineer\'s: '
                  '6-19, p.6-25 gives the moment only',
      ),
    );
  }

  // ---- the steel, by the app's own bar rules -----------------------------
  final steel = <FlatSlabSteel>[];
  if (stripMoments.isNotEmpty && input.fy > 0 && input.fcu > 0) {
    for (final m in stripMoments) {
      steel.add(
        flatSlabSteelFor(
          steelClass: input.steelClass,
          moment: m,
          thicknessMm: input.thicknessMm,
          dMm: d,
          fcu: input.fcu,
          fy: input.fy,
        ),
      );
    }
    final worst = steel.reduce(
      (a, b) =>
          (b.asRequiredMm2 - b.asProvidedMm2) >
              (a.asRequiredMm2 - a.asProvidedMm2)
          ? b
          : a,
    );
    final failing = steel.where((s) => !s.ok).toList();
    final assumedClass = steel.any((s) => s.classAssumed);
    checks.add(
      _check(
        name: 'steel',
        state: failing.isNotEmpty
            ? FlatSlabState.fail
            : assumedClass
            ? FlatSlabState.review
            : FlatSlabState.pass,
        value: worst.asProvidedMm2,
        limit: worst.asRequiredMm2,
        note: assumedClass && failing.isEmpty
            ? 'the minimum steel rests on the mild-steel floor as a stand-in: '
                  'f_y ${input.fy.toStringAsFixed(0)} is not a grade the code sorts '
                  'into mild or high-strength steel, and the class decides '
                  'whether the floor is 0.25% or 0.15 to 0.18% of A_c '
                  '(cl. 6-2-1-2-3)'
            : failing.isEmpty
            ? _fmt(
                'the tightest row: {0}, {1} in {2} ({3} kNm/m), φ{4} @ {5} mm '
                'gives {6} mm2/m against {7} asked for',
                [
                  worst.moment.strip,
                  worst.moment.kind,
                  worst.moment.direction,
                  worst.moment.momentPerMetreKnm.toStringAsFixed(1),
                  worst.barDiaMm.toStringAsFixed(0),
                  worst.spacingMm.toStringAsFixed(0),
                  worst.asProvidedMm2.toStringAsFixed(0),
                  worst.asRequiredMm2.toStringAsFixed(0),
                ],
              )
            : _fmt('{0} of {1} rows are short: {2}', [
                failing.length.toString(),
                steel.length.toString(),
                failing.first.note ??
                    'the bars at the cap do not carry the moment',
              ]),
      ),
    );
  }

  // ---- 6-2-5-2-e: the strips --------------------------------------------
  // Half the smaller panel dimension: the column strip. It is computed here
  // because table 6-5's moments are per strip and the steel is per metre.
  checks.add(
    _check(
      name: 'column strip',
      state: FlatSlabState.pass,
      isCheck: false,
      value: columnStripMm,
      note: 
        input.hasDropPanel
            ? '6-2-5-2-e, p.6-19: with a drop panel the column strip is the '
                  'drop panel\'s own width and the middle strip is the rest of '
                  'the bay across the direction of bending'
            : '6-2-5-2-e, p.6-19: with no drop panel the column strip is half '
                  'the smaller panel dimension and the middle strip is the rest',
    ),
  );

  // ---- the punching check, through the shared engine ---------------------
  PunchDesign? punching;
  if (input.fcu <= 0) {
    checks.add(
      _check(
        name: 'punching',
        state: FlatSlabState.notComputed,
        note: 
          'the concrete grade is not entered, and the punching capacity goes '
          'with the square root of it',
      ),
    );
  } else {
    // The punching force. The engineer's reaction when he entered one; otherwise
    // the panel's own factored load over the tributary of an interior column,
    // which is the panel: L1 x L2. An edge or corner column's tributary depends
    // on the layout around it and is not guessed here.
    final derivedReactionKn = (w > 0 && input.spanXM > 0 && input.spanYM > 0)
        ? w * input.spanXM * input.spanYM * input.columnTributaryFraction
        : 0.0;
    final qupKn = input.columnReactionKn > 0
        ? input.columnReactionKn
        : derivedReactionKn;
    punching = PunchInput(
      columnType: input.punchingColumnType,
      aMm: input.columnXmm,
      bMm: input.columnYmm,
      dMm: dPanel > 0 ? dPanel : d,
      qupKn: qupKn,
      momentKnm: input.unbalancedMomentKnm,
      circular: input.circularColumn,
    ).design(PunchConfig(fcu: input.fcu));
    if (punching == null) {
      checks.add(
        _check(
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
      // A reaction of zero is not a punching shear that passed: the ratio is
      // 0/capacity = 0, and 0 <= 1 reads as a check. Nothing on the perimeter,
      // nothing to compare.
      final reactionEntered = qupKn > 0;
      final derived = input.columnReactionKn <= 0 && qupKn > 0;
      checks.add(
        _check(
          name: 'punching',
          state: !reactionEntered
              ? FlatSlabState.notComputed
              : (ratio <= 1.0 ? FlatSlabState.pass : FlatSlabState.fail),
          value: reactionEntered ? qupKn : null,
          limit: reactionEntered ? punching.capacityKn : null,
          note: !reactionEntered
              ? 'the column reaction is not entered and the factored load is '
                    'not either, so there is no punching demand to compare with '
                    'the capacity of the perimeter: a reaction of zero would '
                    'read as a shear of zero and pass'
              : derived
              ? _fmt(
                  'the app\'s own demand, not the engineer\'s: the factored '
                  'load W = {0} kN/m2 over {1} of the panel L1 x L2 - the '
                  'tributary of this column - against the punching capacity of '
                  'the perimeter at d = {2} mm',
                  [
                    w.toStringAsFixed(2),
                    input.columnTributaryFraction == 1.0
                        ? 'the whole'
                        : input.columnTributaryFraction == 0.5
                        ? 'half'
                        : 'a quarter',
                    d.toStringAsFixed(0),
                  ],
                )
              : _fmt(
                  input.circularColumn
                      ? 'the column reaction against the punching capacity of '
                            'the round perimeter pi (D + d) = {0} mm at d = {1} mm, '
                            'through the punching engine the Punching screen uses'
                      : 'the column reaction against the punching capacity of the '
                            'perimeter at d = {0} mm, through the punching engine '
                            'the Punching screen uses',
                  input.circularColumn
                      ? [
                          punching.boMm.toStringAsFixed(0),
                          (dPanel > 0 ? dPanel : d).toStringAsFixed(0),
                        ]
                      : [(dPanel > 0 ? dPanel : d).toStringAsFixed(0)],
                ),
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
    steel: steel,
  );
}
