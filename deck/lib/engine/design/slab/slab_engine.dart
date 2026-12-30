import '../../input/tools/k_limits.dart';
import './slab_thickness_path.dart'
    show
        kMinThicknessDynamicMm,
        kMinThicknessStaticMm,
        kOneWaySpanDepthDivisor,
        kSpanDepthDivisor;
import '../../results/slab_thickness_verdict.dart';
// The deflection waiver of Table 4-10, so the two paths read one function.
import '../layout/layout_engine.dart'
    show DeflectionTableRow, deflectionWaiver;

/// The table's row names travel with the engine, so a caller that designs a
/// panel states its row without a second import of the layout engine.
export '../layout/layout_engine.dart' show DeflectionTableRow;
import './slab_deflection.dart' show SlabDeflectionState;
import './slab_two_way.dart' show BarLine, SlabBarChoice, chooseBar;

/// The deflection answer's own vocabulary, exported with the engine that
/// returns it: exempt, computed, not computed.
export './slab_deflection.dart' show SlabDeflectionState;

// One-way solid slab: per-panel design, transcribed from Slabs rows 24..59.
//
// Coefficients, all from جداول Tables:
//   oc_p0/1/2 = 8/10/12   positive moment denominator by end continuity
//   oc_n1/n2  = 10/12     negative moment denominator
//   oc_ne     = 24        free (non-continuous) edge
//   sl_kpos   = 1.25, sl_red = 0.75   two-way only, not used here
//   K_lim     = 0.223232  Loads!C17, = ad_lim*(1-ad_lim/2)
// Flexure follows AG24: x = d - sqrt(d^2 - 2*M*1e6/(fcd*b)), As = fcd*b*x/fyd.
// Shear follows AN/AO/AW: q = Q*1000/(b*d), q_cu = 0.16*sqrt(fcu/gamma_c).
// The limit printed is the limit the check used, in the failing case too: a
// section that exceeds 0.16 used to be reported against 0.12, which made the
// comparison on the page worse than the clause's own limit.

const List<double> kOcPos = [8, 10, 12];
const List<double> kOcNeg = [0, 10, 12];
const double kOcNe = 24;

/// The minimum thickness of a solid slab, from the two clauses that set one.
///
/// One-way, cl. 6-2-1-2-1 item 2, p. 6-4: L/30 simply supported, L/35 continuous one
/// end, L/40 continuous both ends, on the effective span L, and never under the
/// absolute minimum of that clause - 80 mm for a slab cast in place under
/// static loads, 120 mm under dynamic or moving loads.
///
/// Two-way, cl. 6-2-1-3-2, pp. 6-7 and 6-8: a/35, a/40, a/45 by end continuity
/// on the effective short span a, required «بأية حال» - in any case. The clause
/// gives no second floor of its own, so the absolute minimum above stands in as
/// the floor for a two-way panel too, and [floorIsFromOneWayClause] says so
/// rather than letting a reader believe the two-way page stated it.
class SlabMinThickness {
  const SlabMinThickness({
    required this.requiredMm,
    required this.ratioMm,
    required this.absoluteMm,
    required this.twoWay,
    required this.continuity,
  });

  /// The governing value: the span/depth ratio, or the absolute minimum when
  /// that is larger.
  final double requiredMm;

  /// The span/depth value alone, before the absolute minimum is applied.
  final double ratioMm;

  /// The absolute minimum applied: 80 mm static, 120 mm dynamic.
  final double absoluteMm;

  final bool twoWay;

  /// 0 simply supported, 1 one end continuous, 2 both ends continuous.
  final int continuity;

  bool get floorGoverns => absoluteMm >= ratioMm - 1e-9;

  /// True when the floor came from cl. 6-2-1-2-1 on a two-way panel, i.e. the
  /// two-way page gave no floor and another clause's number is standing in.
  bool get floorIsFromOneWayClause => twoWay;

  String get clause => twoWay ? '6-2-1-3-2' : '6-2-1-2-1 item 2';
  String get page => twoWay ? '6-7, 6-8' : '6-4';

  /// The divisor behind the ratio, printed so the number can be checked.
  double get divisor => twoWay
      ? kSpanDepthDivisor[continuity.clamp(0, 2)]
      : kOneWaySpanDepthDivisor[continuity.clamp(0, 2)];

  bool passes(double thicknessMm) => thicknessMm + 1e-9 >= requiredMm;

  /// The verdict line, in the same shape the other checks print: PASS or FAIL,
  /// the thickness against the required one, then where the requirement came
  /// from. A failing row names the required thickness, never only the fact of
  /// the failure.
  String verdict(double thicknessMm) {
    final t = thicknessMm.toStringAsFixed(0);
    final req = requiredMm.toStringAsFixed(0);
    final head = passes(thicknessMm)
        ? 'PASS  t = $t ≥ $req mm'
        : 'FAIL  t = $t < $req mm required';
    final basis = floorGoverns
        ? 'the absolute minimum of cl. $clause, p $page'
        : '${twoWay ? 'a' : 'L'}/${divisor.toStringAsFixed(0)}, cl. $clause, p $page';
    return '$head  ($basis)'.trimRight();
  }
}

/// The minimum thickness of a solid slab panel: [spanMm] is the effective span
/// for a one-way panel and the effective short span for a two-way one.
///
/// Solid slabs only. A ribbed slab's rib is cl. 6-2-1-3-1, with its own depth
/// (L/10) and its own topping limits: a rib is a different element, and neither
/// clause is a substitute for the other. Nothing here returns span/10.
SlabMinThickness slabMinThickness({
  required double spanMm,
  required int continuity,
  bool twoWay = false,
  bool dynamicLoads = false,
}) {
  final c = continuity.clamp(0, 2);
  final absolute = dynamicLoads
      ? kMinThicknessDynamicMm
      : kMinThicknessStaticMm;
  if (spanMm <= 0) {
    return SlabMinThickness(
      requiredMm: absolute,
      ratioMm: 0,
      absoluteMm: absolute,
      twoWay: twoWay,
      continuity: c,
    );
  }
  final ratioMm = twoWay
      ? spanMm / kSpanDepthDivisor[c]
      : spanMm / kOneWaySpanDepthDivisor[c];
  return SlabMinThickness(
    requiredMm: ratioMm < absolute ? absolute : ratioMm,
    ratioMm: ratioMm,
    absoluteMm: absolute,
    twoWay: twoWay,
    continuity: c,
  );
}

class PanelResult {
  const PanelResult({
    required this.spanM,
    required this.ratio,
    required this.applicable,
    required this.note,
    required this.mPos,
    required this.mNeg,
    required this.asPos,
    required this.asNeg,
    required this.asMinPerMetreMm2,
    required this.muLim,
    required this.q,
    required this.qcu,
    required this.minThickness,
    required this.thickness,
    this.waiverApplies = false,
    this.waiverRequiredMm = 0,
    this.waiverReason = '',
    this.waiverMissing = '',
  });
  final double spanM;
  final double ratio;
  final bool applicable;
  final String note;
  final double mPos;
  final double mNeg;
  final double asPos;
  final double asNeg;

  /// The minimum steel the floor asks for, per metre, so a test can assert the
  /// floor itself rather than reading it off a panel whose flexure steel
  /// happens to be larger.
  final double asMinPerMetreMm2;
  final double muLim;
  final double q;
  final double qcu;

  /// The minimum thickness this panel's span and continuity require, whether or
  /// not the panel is one this engine designs. A two-way panel is refused a
  /// design, not a thickness check: a 60 mm slab is under the code's minimum in
  /// either direction, and saying so costs nothing.
  final SlabMinThickness minThickness;

  /// The thickness that was entered.
  final double thickness;

  /// The bars the design calls for, chosen by the app.
  ///
  /// The panel used to hand out an area and stop there: the schedule had no
  /// diameter and no spacing to print, the drawing had nothing to draw, and a
  /// check on the spacing had nothing to read. It is the same picker the
  /// two-way panel uses - one rule for a slab's bars - so the two designs
  /// cannot drift apart on how a 437 mm2/m becomes a bar.
  ///
  /// Bottom steel first, then the top steel over the support when the panel
  /// carries one (a simply supported panel has none, and `asNeg` is zero).
  List<BarLine> get bars {
    final List<BarLine> out = <BarLine>[];
    final BarLine? bottom = chooseBar(asPos).line;
    if (bottom != null) out.add(bottom);
    if (asNeg > 0) {
      final BarLine? top = chooseBar(asNeg).line;
      if (top != null) out.add(top);
    }
    return out;
  }

  /// The first area the schedule cannot build at a spacing a slab bar may be
  /// called at, or null when every one of them can. A refused panel has no
  /// bars, and this is what says why instead of leaving an empty list.
  SlabBarChoice? get barRefusal {
    final SlabBarChoice bottom = chooseBar(asPos);
    if (bottom.refused) return bottom;
    if (asNeg > 0) {
      final SlabBarChoice top = chooseBar(asNeg);
      if (top.refused) return top;
    }
    return null;
  }

  bool get flexureOk => mPos <= muLim;
  bool get shearOk => q <= qcu;

  /// False when the entered thickness is under the minimum. The panel used to
  /// pass this without a check: a 60 mm slab came back with its moments, its
  /// steel and no word about the section being under the code's floor.
  bool get thicknessOk => slabThicknessVerdict(
    thicknessMm: thickness,
    requiredMm: minThickness.requiredMm,
    clause: 'cl. 6-2-1-2-1 and the span/depth rule that set it',
  ).meets;

  /// The thickness verdict, naming the required thickness when it fails.
  /// Table 4-10's waiver, computed by the same function the layout engine
  /// uses: true when the slab is thick enough to skip the deflection
  /// calculation, and the thickness that would earn it.
  final bool waiverApplies;
  final double waiverRequiredMm;

  /// Why Table 4-10 did or did not apply, in the function's own words. Empty
  /// when the table applied with nothing to add.
  final String waiverReason;

  /// The value the table could not be read for, when one is missing. It is not
  /// the same as a refusal: a table nobody could read is not a table that said
  /// no, and the row prints the two differently.
  final String waiverMissing;

  /// The deflection answer: exempt where the table waives the calculation, and
  /// not computed where it does not - which is not a pass. An exemption and a
  /// pass are two different sentences and used to be one row.
  SlabDeflectionState get deflectionState => waiverApplies
      ? SlabDeflectionState.exempt
      : SlabDeflectionState.notComputed;

  /// True when this panel's deflection was actually calculated. **False, and
  /// it is false on purpose:** `slab_deflection.dart` computes it, and nothing
  /// in this path calls it yet. The flag exists so a screen cannot imply the
  /// calculation ran, and it turns true the day the call is made.
  bool get deflectionComputed => false;

  String get thicknessVerdict {
    final base = minThickness.verdict(thickness);
    // Three sentences, because there are three answers: the table waived the
    // calculation, the table refused it, or the table could not be read. The
    // middle and the last both leave the number not computed, and neither is a
    // pass; the last is not even a verdict about the clause.
    if (waiverApplies) {
      return '$base  ·  the deflection is EXEMPT: Table 4-10 waives the '
          'calculation at ${waiverRequiredMm.toStringAsFixed(0)} mm'
          '${waiverReason.isEmpty ? '' : ' ($waiverReason)'}';
    }
    if (waiverMissing.isNotEmpty) {
      return '$base  ·  the deflection is NOT COMPUTED: Table 4-10 could not be '
          'read (${waiverMissing} is not entered), and this path does not run '
          'the calculation that replaces the waiver';
    }
    return '$base  ·  the deflection is NOT COMPUTED: Table 4-10 does not waive '
        'the calculation at this thickness (it would need '
        '${waiverRequiredMm.toStringAsFixed(0)} mm: $waiverReason), and this '
        'path does not run the calculation that replaces the waiver';
  }
}

double flexureAs(
  double momentKnm,
  double d,
  double fcd,
  double fyd, {
  double b = 1000,
}) {
  if (momentKnm <= 0) return 0;
  final disc = d * d - 2 * momentKnm * 1e6 / (fcd * b);
  if (disc <= 0) return double.infinity;
  final x = d - sqrtOf(disc);
  return fcd * b * x / fyd;
}

double sqrtOf(double v) {
  if (v <= 0) return 0;
  var g = v > 1 ? v / 2 : 1.0;
  for (var i = 0; i < 60; i++) {
    final n = 0.5 * (g + v / g);
    if ((n - g).abs() < 1e-12) return n;
    g = n;
  }
  return g;
}

/// Designs one panel. [continuity] is 0 simply supported, 1 one end
/// continuous, 2 both ends continuous, matching the sheet's R column.
///
/// The minimum thickness of the panel's span and continuity is computed for
/// every panel, one-way or two-way, and carried on the result. A panel under
/// that minimum is a failing verdict, not a design with a small note beside it:
/// the section is under the code's floor whatever its steel works out to.
PanelResult designOneWayPanel({
  required double spanM,
  required double otherSpanM,
  required double wu,
  required double fcu,
  required double fy,
  required double thickness,
  required double cover,
  required double barDiameter,
  required int continuity,

  /// The live load the deflection waiver is checked against, kN/m2, from the
  /// project's loads. **Required and nullable:** the table stops at 5 kN/m2 and
  /// a stand-in 2.0 gave its exemption to slabs nobody checked. Null is "he has
  /// not entered it", and then the table is not applied and the row names it.
  required double? liveKnm2,

  /// Which row of Table (4-10) this element is read against.
  required DeflectionTableRow waiverRow,

  /// The para (هـ) section factor, 1.00 for the solid rectangular slab this
  /// engine designs.
  required double? teeFactor,

  /// The two declarations cl 4-3-2's waiver rests on. **Optional on purpose:**
  /// null is nobody having said, and then the exemption is not granted. A
  /// required parameter would have said "you must decide", which stops every
  /// caller that builds a panel to draw it and has nothing to decide; optional
  /// with no default says "if you did not decide, there is no exemption",
  /// which stops the exemption and nothing else.
  bool? ordinaryUse,
  bool? finishesTolerate,
  bool dynamicLoads = false,
}) {
  final fcd = 0.67 * fcu / 1.5;
  final fyd = fy / 1.15;
  final d = thickness - cover - barDiameter / 2;
  // The minimum-steel floor is a ratio of the gross concrete section, 1000 t
  // for a metre strip, not of d1: clause 6-2-1-2-3 names Ac. Both terms that
  // carry a ratio use the gross section; only the flexure steel uses d.
  final asMinPerMetreMm2 = maxOf4(
    0.6 * 1000 * thickness / fy,
    0.0015 * 1000 * thickness,
    0.6 * 1000 * thickness / fy,
    _rhoS(fy, fcu) * 1000 * thickness,
  );
  final ratio = otherSpanM <= 0
      ? 0.0
      : (otherSpanM > spanM ? otherSpanM / spanM : spanM / otherSpanM);
  final twoWay = ratio < 2;
  final minThickness = slabMinThickness(
    spanMm: spanM * 1000,
    continuity: continuity,
    twoWay: twoWay,
    dynamicLoads: dynamicLoads,
  );
  // cl. 6-2-1-2-1 item 1: the deflection calculation may be skipped when the
  // slab is at least as thick as Table 4-10 says. The layout engine has had
  // this since the table was read; this path had nothing, so the same slab got
  // a verdict from one engine that the other never computed. One function now,
  // called from both.
  final waiver = deflectionWaiver(
    shortSpanM: spanM,
    fyMpa: fy,
    shortContinuity: continuity,
    row: waiverRow,
    liveKnm2: liveKnm2,
    ordinaryUse: ordinaryUse,
    finishesTolerate: finishesTolerate,
    teeFactor: teeFactor,
  );
  if (twoWay) {
    return PanelResult(
      spanM: spanM,
      ratio: ratio,
      applicable: false,
      note:
          'لوح اتجاهين | two-way panel \u2066(L/S < 2)\u2069: outside this module. '
          'Thickness checked against a/${minThickness.divisor.toStringAsFixed(0)} '
          '(cl. ${minThickness.clause}, p ${minThickness.page}); '
          'the load distribution and the moments are not designed here.',
      mPos: 0,
      mNeg: 0,
      asPos: 0,
      asNeg: 0,
      asMinPerMetreMm2: 0,
      muLim: 0,
      q: 0,
      qcu: 0,
      minThickness: minThickness,
      waiverApplies: waiver.applies,
      waiverRequiredMm: waiver.requiredMm,
      waiverReason: waiver.reason,
      waiverMissing: waiver.missing,
      thickness: thickness,
    );
  }
  final c = continuity.clamp(0, 2);
  final mPos = wu * spanM * spanM / kOcPos[c];
  final mNeg = c == 0 ? 0.0 : wu * spanM * spanM / kOcNeg[c];
  final asPos = maxOf2(flexureAs(mPos, d, fcd, fyd), asMinPerMetreMm2);
  final asNeg = mNeg <= 0
      ? 0.0
      : maxOf2(flexureAs(mNeg, d, fcd, fyd), asMinPerMetreMm2);
  final muLim = kKlimFor(fy) * fcd * 1000 * d * d / 1e6;
  final q = wu * spanM / 2 * (c >= 1 ? 1.15 : 1.0);
  final qNmm = q * 1000 / (1000 * d);
  final sqFc = sqrtOf(fcu / 1.5);
  // 0.16 sqrt(fcu/gamma_c) is the limit, whether or not the demand passes it.
  // 0.12 is the beam value in this code and does not belong on a solid slab.
  final qcu = 0.16 * sqFc;
  return PanelResult(
    spanM: spanM,
    ratio: ratio,
    applicable: true,
    note: '',
    mPos: mPos,
    mNeg: mNeg,
    asPos: asPos,
    asNeg: asNeg,
    asMinPerMetreMm2: asMinPerMetreMm2,
    muLim: muLim,
    q: qNmm,
    qcu: qcu,
    minThickness: minThickness,
    // `applies` from the waiver means the table covers this slab, not that
    // this slab is thick enough for it: the comparison is here, once.
    waiverApplies: waiver.applies && thickness + 1e-9 >= waiver.requiredMm,
    waiverRequiredMm: waiver.requiredMm,
    waiverReason: waiver.applies && thickness + 1e-9 < waiver.requiredMm
        ? 'the table applies, and this slab is thinner than the '
              '${waiver.requiredMm.toStringAsFixed(0)} mm it asks for'
        : waiver.reason,
    waiverMissing: waiver.missing,
    thickness: thickness,
  );
}

/// The steel ratio of 6-2-1-2-3, as this engine reads it. Public so another
/// element (a rib) takes the same minimum instead of a second copy of the
/// formula: two copies drift, and the one that drifts is the one nobody reads.
double rhoSFor(double fy, double fcu) => _rhoS(fy, fcu);

double _rhoS(double fy, double fcu) {
  final base = 0.6 / fy;
  if (fy <= 280) return base;
  final v = 0.0015 + 0.00003 * ((fcu - 30).clamp(0.0, 10.0));
  return base > v ? base : v;
}

double maxOf2(double a, double b) => a > b ? a : b;
double minOf2(double a, double b) => a < b ? a : b;
double minOf4(double a, double b, double c, double d) {
  var m = a;
  for (final v in [b, c, d]) {
    if (v < m) m = v;
  }
  return m;
}

double maxOf4(double a, double b, double c, double d) {
  var m = a;
  for (final v in [b, c, d]) {
    if (v > m) m = v;
  }
  return m;
}

/// Whether a row's own source names a clause **and** the printed page it was
/// read on.
///
/// The page is not a detail: a clause number with no page is a number that was
/// written down, not one that was read, and a reader who wants to check it has
/// nowhere to look. The digits may be Arabic-Indic, because half of this tree's
/// citations are, and the page is written three ways here: `printed 4-63`,
/// `(4-50)` after an equation number, and `ص.٢-٣٩`.
bool provesAClauseAndPage(String source) {
  final clause = RegExp(r'\d-\d');
  final page = RegExp(
    r'(printed\s+\d-\d)|(\(\d-\d+\))|(pp?\.?\s*\d)|(PDF\s+\d)'
    r'|(ص\.\s*[\u0660-\u0669])',
  );
  return clause.hasMatch(source) && page.hasMatch(source);
}

enum Verification {
  codeVerified('CODE-VERIFIED'),

  /// The number is the workbook table's, and the code has no opinion on
  /// it: the table it came from is not a printed code table, so nothing
  /// in the code confirms the value or offers a second one to compare
  /// with. It is not `codeVerified` - that would claim a check the code
  /// never made - and it is not `definition`, which says a number is what
  /// it is by definition and says nothing about where it came from.
  sheetTable('SHEET TABLE'),

  /// A definition, not a check: effective depth is h - cover - bar/2 by
  /// definition, so calling it verified or unverified would be noise. It
  /// neither raises nor lowers a verdict.
  definition('DEFINITION'),
  arithmeticOnly('ARITHMETIC ONLY'),
  review('REVIEW'),

  /// A check that was computed and failed. Not `invalid`: the input was a
  /// number, the arithmetic ran, and the answer is that the section is short.
  /// An engineer who entered the right number has to be able to see a failure
  /// that is not his input's fault.
  fail('FAIL'),
  invalid('INVALID INPUT');

  const Verification(this.label);
  final String label;
}

class Computed {
  const Computed(
    this.label,
    this.value,
    this.unit,
    this.formula,
    this.state,
    this.note,
  );

  /// A row whose badge is read from its own source.
  ///
  /// The badge used to be the word written at the call site, and a badge
  /// written by hand is a claim about the paper that nothing checks - the stair
  /// sheet's rows wore CODE-VERIFIED for a limit that came out of another code,
  /// and the test that should have caught it had been changed with the code.
  /// Here the row's own source decides: CODE-VERIFIED when it names a clause
  /// and the printed page, REVIEW when it names a clause with no page, and
  /// REVIEW when there is no value to badge at all.
  factory Computed.checked(
    String label,
    String value,
    String unit,
    String formula, {
    required String source,
    required bool hasValue,
  }) => Computed(
    label,
    value,
    unit,
    formula,
    !hasValue
        ? Verification.review
        : (provesAClauseAndPage(source)
              ? Verification.codeVerified
              : Verification.review),
    source,
  );
  final String label;
  final String value;
  final String unit;
  final String formula;
  final Verification state;
  final String note;
}

class SlabInputs {
  const SlabInputs({
    required this.fcu,
    required this.fy,
    required this.cover,
    required this.barDiameter,
    required this.thickness,
    this.durabilityCoverMm,
  });
  final double fcu;
  final double fy;
  final double cover;
  final double barDiameter;
  final double thickness;

  /// The durability cover from the project's cover card (the durability table for
  /// its exposure class). Null when the project has not set one, which is not
  /// the same as zero: the workbook's cov_s is MAX(durability, fire), and a MAX
  /// with a missing leg cannot be taken. The sheet says so instead of pretending
  /// the fire value is the answer.
  final double? durabilityCoverMm;

  /// Fire period carried from the workbook (Inputs!C1877 = 2 h). Not an input
  /// on this screen yet, and stated on screen rather than hidden.
  static const double firePeriodHours = 2.0;

  /// Slab type 1 and aggregate 2, the workbook's current selection
  /// (Inputs!D1877 = 1, E1877 = 2).
  static const int slabType = 1;
  static const int aggregateType = 2;

  bool get isValid =>
      fcu > 0 && fy > 0 && cover >= 0 && barDiameter > 0 && thickness > 0;

  /// Effective depth, mm.
  double get d => thickness - cover - barDiameter / 2;

  /// The sheet's d_u1: effective depth less one bar diameter, mm.
  double get d1 => d - barDiameter;

  /// Fire band index used by the cover table: 1, 1.5, 2, 3, 4 -> 1..5.
  ///
  /// Null, not 0, for a fire period the table does not carry: 0 is not a band,
  /// and a band of 0 would have read the first row of the table - a 20 mm cover
  /// - for a fire period nobody looked up. The caller refuses on null.
  int? get _fireBand {
    switch (firePeriodHours) {
      case 1:
        return 1;
      case 1.5:
        return 2;
      case 2:
        return 3;
      case 3:
        return 4;
      case 4:
        return 5;
      default:
        return null;
    }
  }

  /// Required cover for the fire period, mm (Inputs!C1886).
  /// Returns null when the chain cannot resolve, which the screen shows as
  /// REVIEW rather than as a pass.
  double? get requiredCover {
    const type1Aggregate1 = [20.0, 25.0, 30.0, 40.0, 50.0];
    const type1Aggregate2 = [20.0, 20.0, 25.0, 30.0, 40.0];
    final band = _fireBand;
    if (band == null) return null;
    if (slabType == 1 && aggregateType == 2) return type1Aggregate2[band - 1];
    if (slabType == 1 && aggregateType == 1) return type1Aggregate1[band - 1];
    return null; // slab type 2 table not transcribed yet
  }

  /// The cover the sheet must be built to: the greater of the durability value
  /// and the fire value, as the workbook's cov_s = MAX(durability, fire) does.
  /// Null when either leg is unknown, because the greater of a number and an
  /// unknown is not a number.
  double? get governingCover {
    final fire = requiredCover;
    final durab = durabilityCoverMm;
    if (fire == null || durab == null || durab <= 0) return null;
    return fire > durab ? fire : durab;
  }

  /// The sheet's rho_s (Loads!C19), the fourth term of the minimum-steel MAX.
  /// The fy <= 280 branch uses sl_pm, which is not transcribed, so that branch
  /// returns null and the screen says REVIEW.
  double? get rhoS {
    const slPh = 0.0015;
    final base = 0.6 / fy;
    if (fy <= 280) return null;
    final variable = slPh + 0.00003 * ((fcu - 30).clamp(0.0, 10.0));
    return base > variable ? base : variable;
  }

  double? get asMinPerMetreMm2 {
    final rho = rhoS;
    if (rho == null) return null;
    const slK = 0.6;
    // Gross section, not d1: 6-2-1-2-3 states the ratios against Ac.
    final terms = <double>[
      0.6 * 1000 * thickness / fy,
      0.0015 * 1000 * thickness,
      slK * 1000 * thickness / fy,
      rho * 1000 * thickness,
    ];
    return terms.reduce((a, b) => a > b ? a : b);
  }

  List<Computed> get results {
    if (!isValid) {
      return const [
        Computed(
          'Inputs',
          '',
          '',
          '',
          Verification.invalid,
          'كل القيم لازم تكون أكبر من صفر | every value must be greater than zero',
        ),
      ];
    }
    final covReq = requiredCover;
    final as = asMinPerMetreMm2;
    return [
      Computed(
        'العمق الفعال | Effective depth d',
        d.toStringAsFixed(1),
        'mm',
        'd = t - cover - db/2',
        Verification.definition,
        'Slabs!I17',
      ),
      Computed(
        'العمق ⁦d1⁩ لمعادلة الحد الأدنى | ⁦d1⁩ ⁦for⁩ ⁦minimum⁩ ⁦steel⁩',
        d1.toStringAsFixed(1),
        'mm',
        'd1 = d - db',
        Verification.definition,
        'Slabs!I18',
      ),
      Computed(
        'الحد الأدنى للتسليح | Minimum steel As,min',
        as == null ? '—' : as.toStringAsFixed(1),
        'mm²/m',
        'MAX(0.6·1000·t/fy, 0.0015·1000·t, sl_k·1000·t, rho_s·1000·t)',
        // The clause is cited, and the row stays REVIEW: two points of the rule
        // are not applied as written. Saying CODE-VERIFIED here would claim a
        // rule the app does not follow.
        as == null ? Verification.review : Verification.review,
        as == null
            ? 'فرع fy ≤ 280 غير منقول | the fy ≤ 280 branch of rho_s is not transcribed'
            : 'Slabs!I19; sl_k = Tables!C22, rho_s = Loads!C19; '
                  'cl 6-2-1-2-3 item 1, pp 6-6 to 6-7. REVIEW: the steel class is taken from fy rather '
                  'than from the steel type, which is open until the steel-type read lands. The area is '
                  'the actual concrete section Ac - 1000 t for a metre strip - as the clause states it.',
      ),
      Computed.checked(
        'الغطاء المطلوب لفترة الحريق | \u2066Required\u2069 \u2066cover\u2069, ${firePeriodHours.toStringAsFixed(firePeriodHours == firePeriodHours.roundToDouble() ? 0 : 1)} \u2066h\u2069',
        covReq == null ? '—' : covReq.toStringAsFixed(0),
        'mm',
        'CHOOSE(fire band, 20,25,30,40,50)',
        hasValue: covReq != null,
        source: covReq == null
            ? 'السلسلة لم تحل | the cover chain did not resolve'
            : 'Inputs!C1886; cl 2-4-4-3-2-1, Table 2-25, pp 2-38 and 2-39. The prose on 2-38 says 30 mm '
                  'gives two hours while the table gives 25 mm for carbonate aggregate at 2 h; the table is '
                  'the operative one.',
      ),
      Computed.checked(
        'الغطاء المطلوب للدوام | Required cover, durability',
        durabilityCoverMm == null || durabilityCoverMm! <= 0
            ? '—'
            : durabilityCoverMm!.toStringAsFixed(0),
        'mm',
        durabilityCoverMm == null || durabilityCoverMm! <= 0
            ? 'the durability table is not established in this tree yet'
            : 'the durability table for the exposure class; the cover card holds it',
        hasValue: durabilityCoverMm != null && durabilityCoverMm! > 0,
        source: durabilityCoverMm == null || durabilityCoverMm! <= 0
            ? 'الغطاء للدوام بييجي من جدول الدوام، والخلية محتاجة (فئة التعرض × العضو × الشرط). رقم الجدول نفسه لسه مش مثبت في الشجرة، فالرقم بيتقرا من النسخة المطبوعة على صفحة الغطاء، والفحص واقف لحد ما يتكتب | the durability cover comes from the durability table, and the cell it needs is \u2066(exposure class × member × condition)\u2069. The table\'s own number is not established in this tree yet, so the value is read off the printed copy on the cover page and this check waits for it'
            : 'cov_s = MAX\u2066(durability, fire)\u2069, بند 2-4-4-3-2-1، جدول (٢-٢٥) ص.٢-٣٩',
      ),
      Computed.checked(
        'حكم الغطاء | Cover verdict',
        governingCover == null
            ? 'REVIEW'
            : (cover >= governingCover!
                  ? 'PASS'
                  : 'FAIL  $cover < ${governingCover!.toStringAsFixed(0)}'),
        '',
        governingCover == null
            ? 'cover ≥ MAX(durability, fire), the durability cell is not established yet'
            : 'cover ≥ MAX(durability, fire)',
        hasValue: governingCover != null,
        source: governingCover == null
            ? 'حكم الغطاء موقوف: خلية الغطاء للدوام مش مقروءة، وجدول الدوام نفسه لسه مش مثبت في الشجرة | the cover verdict is held open because the durability cell is not read here yet - the durability table is not established in this tree'
            : 'Slabs!M13; the comparison is cover against the greater of the durability table and Table 2-25, cl 2-4-4-3-2-1, pp 2-38 and 2-39',
      ),
    ];
  }
}
