// The deemed-to-satisfy route for a flight's deflection, and what it is not.
//
// The row that stood here said EXEMPT whenever the waist met the span/30
// thickness minimum of 6-2-1-2-2. That is not what exempts a member from a
// deflection calculation. The exemption is table 4-10 on printed 4-65 (PDF 145), [[tag:page-from-register:4-65]]
// whose caption is «نسبة البحر الخالص إلى العمق الكلي (t/h) لما لم يتم حساب
// الترخيم», and item 1 of the minimum-thickness clause on printed 6-4 says the
// calculation may be waived when the slab's thickness is not less than the
// values in that table. The ratio is the clear span over the **total depth**,
// which is the thickness:
//
//   solid slabs, simply supported 25, continuous one side 28, both sides 31,
//   cantilever 10; ribbed slabs and buried beams 20/23/24/8; stiff beams
//   12/14/16/5
//
// and clause ب of the same table: those values hold for steel of f_y = 420
// N/mm2, and for another grade they are divided by (0.40 + f_y / 700), Eq
// [4-81]. Clause د: the table does not apply when the span exceeds 6 m, the
// cantilever exceeds 2 m, or the loading is heavy or non-uniform.
//
// The two rules give different answers and the difference is real: a 3.15 m
// flight at t = 110 is 28.6 against the table's 25, so the calculation is
// required - while the same waist is 110 mm against an 83 mm span/30 minimum and
// the old row called it exempt on that basis alone. At the default 150 mm the
// ratio is 21.0 and the member is exempt on both counts.
//
// Where the ratio is exceeded, cl. 4-3-1-3-1 applies: total deflection under all [[tag:page-from-register:4-65]]
// loads, measured from the support level, not more than L/250 (Eq [4-74]) for [[tag:page-from-register:4-63]]
// beams and one-way and two-way slabs, L/450 (Eq [4-75]) for a cantilever, with [[tag:page-from-register:4-63]]
// the long-term part multiplied by alpha = xi / (1 + 50 mu') (Eq [4-73], printed [[tag:page-from-register:4-62]]
// 4-62) and xi = 2.00 at five years or more from figure 4-31. That calculation
// is not made here yet: it needs the sustained share of the live load, which no
// stair input carries, and this module does not invent it.
//
// Pure Dart: no Flutter, no file.
library;

import 'dart:math' as math;


import 'package:astruct/l10n/l10n.dart';

import '../slab/slab_deflection.dart';
import './stair_engine.dart';

/// A number and its unit kept left to right inside an Arabic sentence.
String _iso(String v) => '\u2066$v\u2069';

/// The limit cl. 4-3-1-2 item (ب) sets on the instantaneous deflection under [[tag:page-from-register:4-63]]
/// the live load alone: L/360, on printed 4-63. Eq [4-77] defines the quantity [[tag:page-from-register:4-63]]
/// it governs as the deflection under dead plus live minus the deflection under
/// dead alone - which is not the immediate deflection under all loads, and not
/// the same check as L/250.
///
/// The slab's own [kLimitLiveInstant] is L/360 too, cited to Eq [4-76] for the [[tag:page-from-register:4-63]]
/// case where the non-structural elements do not tolerate deflection. The stair
/// row cites item (ب) and [4-77] because that is the clause it is read from; the
/// number is the same and the source is not.
const DeflectionLimit kLimitStairLiveInstant = DeflectionLimit(
  'live, instantaneous',
  360,
  '4-77',
);

/// Table 4-10's span/depth ratio for the flight's support condition, before the
/// steel grade is allowed for. Clause د's span limit is checked by the caller
/// through [appliesTo].
class StairDeflectionExemption {
  const StairDeflectionExemption({
    required this.spanMm,
    required this.totalDepthMm,
    required this.tableRatio,
    required this.steelFactor,
    required this.fy,
    required this.applies,
  });

  final double spanMm, totalDepthMm;

  /// The table's own number for this element and support condition.
  final double tableRatio;

  /// Eq [4-81]: 0.40 + f_y / 700. It is 1.00 at f_y = 420, which is the grade [[tag:page-from-register:4-62]]
  /// the table was printed for.
  final double steelFactor;

  final double fy;

  /// False when clause د takes the table out of play (span over 6 m for a slab,
  /// over 2 m for a cantilever), and then the ratio is not a verdict at all.
  final bool applies;

  /// Clear span over the total depth, the ratio the table's caption names.
  double get ratio => spanMm / totalDepthMm;

  /// The table value divided by Eq [4-81]'s factor: the ratio this member may [[tag:page-from-register:4-62]]
  /// reach and still be exempt.
  double get allowedRatio => tableRatio / steelFactor;

  bool get exempt => applies && ratio <= allowedRatio;

  /// The numbers in the words the sheet prints, so the row cannot show a verdict
  /// without the two quantities it came from.
  /// The exemption sentence, one key read twice, for the same reason the
  /// deflection sentence above is: no Arabic composed in the engine.
  static const String _exempt =
      'span/h = {0} against {1} ({2} from table 4-10 {3}){4}'; // [[tag:page-from-register:4-65]]
  static const String _notApplies = ', table 4-10 does not apply to this span'; // [[tag:page-from-register:4-65]]

  List<String> _exemptArgs({required bool ar}) {
    String n(String v) => ar ? _iso(v) : v;
    final String steel = steelFactor == 1.0
        ? ''
        : (ar
            ? ' ÷ (0.40 + f_y/700) = ${_iso(steelFactor.toStringAsFixed(3))}'
            : '÷ (0.40 + f_y/700) = ${steelFactor.toStringAsFixed(3)} ');
    return <String>[
      n(ratio.toStringAsFixed(1)),
      n(allowedRatio.toStringAsFixed(1)),
      n(tableRatio.toStringAsFixed(0)),
      steel,
      applies ? '' : (ar ? arf(_notApplies, const <String>[]) : _notApplies),
    ];
  }

  String get line => enf(_exempt, _exemptArgs(ar: false));

  String get lineAr => arf(_exempt, _exemptArgs(ar: true));
}

/// Table 4-10 on printed 4-65, read on the total depth.
StairDeflectionExemption stairDeflectionExemption({
  required double spanMm,
  required double totalDepthMm,
  required StairRestraint restraint,
  required double fy,
}) {
  final tableRatio = switch (restraint) {
    StairRestraint.simplySupported => 25.0,
    StairRestraint.continuousOneEnd => 28.0,
    StairRestraint.continuousBothEnds => 31.0,
    StairRestraint.cantilever => 10.0,
  };
  // Clause د: 6 m for a slab, 2 m for a cantilever.
  final spanLimitMm = restraint == StairRestraint.cantilever ? 2000.0 : 6000.0;
  return StairDeflectionExemption(
    spanMm: spanMm,
    totalDepthMm: totalDepthMm,
    tableRatio: tableRatio,
    steelFactor: 0.40 + fy / 700,
    fy: fy,
    applies: spanMm <= spanLimitMm,
  );
}

/// The calculation cl. 4-3-1-3-1 asks for when table 4-10 does not exempt the [[tag:page-from-register:4-65]]
/// member, with every term it used kept on the object so the row can print them.
///
/// What the code gives: the limit (L/250, Eq [4-74], and L/450, Eq [4-75], for [[tag:page-from-register:4-63]]
/// a cantilever), the creep factor alpha = xi / (1 + 50 mu') (Eq [4-73]), and xi [[tag:page-from-register:4-62]]
/// = 2.00 at five years or more. What it does not give: the elastic coefficient
/// of the span, the cracked inertia, and the modular ratio - those are
/// structural analysis, and the row says so instead of citing a clause.
class StairDeflectionCalculation {
  const StairDeflectionCalculation({
    required this.wDeadKnm2,
    required this.wLiveKnm2,
    required this.sustainedShare,
    required this.spanMm,
    required this.thicknessMm,
    required this.effectiveDepthMm,
    required this.igMm4,
    required this.icrMm4,
    required this.mCrNmm,
    required this.maNmm,
    required this.ieMm4,
    required this.ecNmm2,
    required this.elasticFactor,
    required this.deltaTotalImmediateMm,
    required this.deltaSustainedImmediateMm,
    required this.deltaDeadImmediateMm,
    required this.alpha,
    required this.deltaTotalMm,
    required this.limit,
    required this.liveLimit,
    required this.muDash,
    required this.asPrimeMm2PerM,
    required this.cantilever,
  });

  final double wDeadKnm2, wLiveKnm2, sustainedShare;
  final double spanMm, thicknessMm, effectiveDepthMm;
  final double igMm4, icrMm4, mCrNmm, maNmm, ieMm4, ecNmm2;
  final double elasticFactor;
  final double deltaTotalImmediateMm, deltaSustainedImmediateMm;

  /// The immediate deflection under the dead load alone. It is what makes
  /// Eq [4-77]'s difference a number rather than an assertion: the live-load [[tag:page-from-register:4-63]]
  /// part is this quantity subtracted from the total immediate deflection, not
  /// a separate analysis with its own assumptions.
  final double deltaDeadImmediateMm;

  final double alpha, deltaTotalMm;

  /// L/250, Eq [4-74], or L/450, Eq [4-75], for a cantilever. [[tag:page-from-register:4-63]]
  final DeflectionLimit limit;

  /// L/360, cl. 4-3-1-2 item (ب), on printed 4-63. [[tag:page-from-register:4-63]]
  final DeflectionLimit liveLimit;

  /// mu-prime = A_s' / (b d), the compression steel ratio Eq [4-73] asks for. [[tag:page-from-register:4-62]]
  final double muDash;

  /// The compression steel the ratio came from, or null when it was not given
  /// and the ratio is the stated assumption 0.
  final double? asPrimeMm2PerM;

  final bool cantilever;

  /// False when no compression steel was stated: mu-prime is then 0 by
  /// assumption, and every sentence this object prints says so.
  bool get muDashStated => asPrimeMm2PerM != null;

  double get allowedMm => limit.of(spanMm);

  /// The instantaneous deflection under the live load alone, Eq [4-77]: [[tag:page-from-register:4-63]]
  /// delta under dead plus live, minus delta under dead.
  double get deltaLiveMm => deltaTotalImmediateMm - deltaDeadImmediateMm;

  double get liveAllowedMm => liveLimit.of(spanMm);

  bool get liveOk => deltaLiveMm <= liveAllowedMm;

  /// Both limits have to hold. The heavier check passing on its own used to be
  /// the whole verdict, and a flight that passed L/250 while failing L/360 read
  /// green.
  bool get ok => deltaTotalMm <= allowedMm && liveOk;

  /// The sustained live load, kN/m2.
  double get wSustainedKnm2 => sustainedShare * wLiveKnm2;

  /// The deflection sentence, as one key.
  ///
  /// The engine holds the English key and the dictionary holds the Arabic
  /// twin, so no sentence in one language is composed here: the numbers are
  /// the key's slots, filled in the order it names them, and the two getters
  /// below are the same key read twice.
  static const String _sentence =
      'delta {0} against {1} (L/{2}, Eq [{3}]). The terms: w = {4} dead + '
      '{5} live, of which {6}% is sustained; I_g = {7}, I_cr = {8}, M_cr = '
      '{9}, M_a = {10}, I_e = {11}; immediate under all loads {12}, immediate '
      'under the sustained part {13}, alpha = {14} (Eq [4-73], xi = 2.00, '
      'mu-prime = {15} {16}), so {17} + ({18} - 1) x {19} = {20}. The '
      'live-load part of Eq [4-77] is the total immediate less the dead-only '
      'immediate: {21} - {22} = {23} against {24} (L/360, cl. 4-3-1-2 item '
      '(ب) on printed 4-63), and it {25}. Both limits are checks: the heavier '
      'one passing alone does not carry the lighter.'; // [[tag:page-from-register:4-62]] [[tag:page-from-register:4-63]]

  /// mu-prime's own sentence: a key of its own, because it is a sentence and
  /// not a number, and a slot is never translated after the fact.
  static const String _muAssumed =
      'as a stated assumption: no compression steel is given at mid-span, and '
      'at mu-prime = 0.01 alpha would be 1.33';
  static const String _muStated = 'from A_s-prime = {0}';

  List<String> _sentenceArgs({required bool ar}) {
    String n(String v) => ar ? _iso(v) : v;
    final String muNote = muDashStated
        ? (ar
            ? arf(_muStated, <String>[
                n('${asPrimeMm2PerM!.toStringAsFixed(0)} mm2/m'),
              ])
            : enf(_muStated, <String>[
                n('${asPrimeMm2PerM!.toStringAsFixed(0)} mm2/m'),
              ]))
        : (ar ? arf(_muAssumed, const <String>[]) : _muAssumed);
    final String verdict = liveOk ? 'holds' : 'fails';
    return <String>[
      n('${deltaTotalMm.toStringAsFixed(1)} mm'),
      n('${allowedMm.toStringAsFixed(1)} mm'),
      n(limit.divisor.toStringAsFixed(0)),
      n(limit.eq),
      n(wDeadKnm2.toStringAsFixed(2)),
      n(wLiveKnm2.toStringAsFixed(2)),
      n((sustainedShare * 100).toStringAsFixed(0)),
      n('${(igMm4 / 1e6).toStringAsFixed(1)}e6'),
      n('${(icrMm4 / 1e6).toStringAsFixed(1)}e6'),
      n('${(mCrNmm / 1e6).toStringAsFixed(1)} kNm'),
      n('${(maNmm / 1e6).toStringAsFixed(1)} kNm'),
      n('${(ieMm4 / 1e6).toStringAsFixed(1)}e6 mm4'),
      n('${deltaTotalImmediateMm.toStringAsFixed(1)} mm'),
      n('${deltaSustainedImmediateMm.toStringAsFixed(1)} mm'),
      n(alpha.toStringAsFixed(2)),
      n(muDash.toStringAsFixed(4)),
      muNote,
      n(deltaTotalImmediateMm.toStringAsFixed(1)),
      n(alpha.toStringAsFixed(2)),
      n(deltaSustainedImmediateMm.toStringAsFixed(1)),
      n('${deltaTotalMm.toStringAsFixed(1)} mm'),
      n(deltaTotalImmediateMm.toStringAsFixed(1)),
      n(deltaDeadImmediateMm.toStringAsFixed(1)),
      n('${deltaLiveMm.toStringAsFixed(1)} mm'),
      n('${liveAllowedMm.toStringAsFixed(1)} mm'),
      ar ? arf(verdict, const <String>[]) : verdict,
    ];
  }

  String get line => enf(_sentence, _sentenceArgs(ar: false));

  String get lineAr => arf(_sentence, _sentenceArgs(ar: true));
}

/// The cl. 4-3-1-3-1 calculation for a flight, or null when an input it needs is [[tag:page-from-register:4-65]]
/// not there. The caller names what is missing; nothing here is assumed.
///
/// The flight is treated as a one-way member on its horizontal span, at its
/// waist section, carrying its own dead load and the live load of the stair.
/// That is not a clause: the code has no stair clause at all, and the
/// assumption is printed with the numbers so a reader can object to it.
StairDeflectionCalculation? stairDeflectionCalculation({
  required double deadKnm2,
  required double liveKnm2,
  required double? sustainedShare,
  required double spanMm,
  required double thicknessMm,
  required double effectiveDepthMm,
  required double asMm2PerM,
  /// cos of the flight's slope: the cut normal to the slope carries M cos(theta).
  required double cosTheta,
  required double fcu,
  required double fy,
  required StairRestraint restraint,
  /// A_s-prime, the compression steel at the section, mm2 per metre. Left out,
  /// mu-prime is 0 by stated assumption and the row says so; given, alpha is
  /// read from the steel the section actually has.
  double? asPrimeMm2PerM,
}) {
  if (sustainedShare == null) return null;
  if (sustainedShare < 0 || sustainedShare > 1) return null;
  if (spanMm <= 0 || thicknessMm <= 0 || effectiveDepthMm <= 0) return null;
  final ec = 4400 * math.sqrt(fcu);
  final b = 1000.0;
  final ig = b * math.pow(thicknessMm, 3) / 12;
  final yt = thicknessMm / 2;
  final mCr = mCrNmm(fcu: fcu, fy: fy, igMm4: ig, ytMm: yt);
  final icr = crackedInertiaMm4(
    bMm: b,
    dMm: effectiveDepthMm,
    asMm2: asMm2PerM,
    modularRatio: 200000 / ec,
  );
  // The service moment, from the service loads: the engine's moment is already
  // factored (1.4 D + 1.6 L), and a factored moment here would crack the section
  // harder than it cracks in service and print a deflection nobody has. The
  // section of the flight is cut normal to the slope, so the moment the cut
  // carries is M cos(theta), as the engine's own design moment does.
  final wService = deadKnm2 + liveKnm2;
  final mService = (restraint == StairRestraint.cantilever)
      ? wService * math.pow(spanMm / 1000, 2) / 2
      : wService * math.pow(spanMm / 1000, 2) / 8;
  final ma = mService * 1e6 * cosTheta;
  final ie = effectiveInertiaMm4(
    mCrNmmValue: mCr,
    maNmm: ma,
    igMm4: ig,
    icrMm4: icr,
  );
  // 5/384 simply supported, 1/8 fixed at one end (the cantilever). Analysis,
  // not a code number.
  final cantilever = restraint == StairRestraint.cantilever;
  final factor = cantilever ? 1 / 8 : 5 / 384;
  final dTotal = elasticDeflectionMm(
    wKnm2: deadKnm2 + liveKnm2,
    spanMm: spanMm,
    eNmm2: ec,
    inertiaMm4: ie,
    factor: factor,
  );
  final dSustained = elasticDeflectionMm(
    wKnm2: deadKnm2 + sustainedShare * liveKnm2,
    spanMm: spanMm,
    eNmm2: ec,
    inertiaMm4: ie,
    factor: factor,
  );
  if (dTotal.isNaN || dSustained.isNaN) return null;
  // The dead-load deflection on its own, so Eq [4-77]'s difference is measured [[tag:page-from-register:4-63]]
  // and not asserted. Same section, same I_e: the difference is the load's, not
  // the analysis's.
  final dDead = elasticDeflectionMm(
    wKnm2: deadKnm2,
    spanMm: spanMm,
    eNmm2: ec,
    inertiaMm4: ie,
    factor: factor,
  );
  if (dDead.isNaN) return null;
  // mu-prime is a ratio of the section, not a constant of the code: 0 was
  // printed as though the clause said it, and it does not. Given the steel, it
  // is read; not given, it is 0 and every sentence says it was assumed.
  final muDash = asPrimeMm2PerM == null ? 0.0 : asPrimeMm2PerM / (b * effectiveDepthMm);
  final alpha = creepFactor(zeta: 2.00, muDash: muDash);
  return StairDeflectionCalculation(
    wDeadKnm2: deadKnm2,
    wLiveKnm2: liveKnm2,
    sustainedShare: sustainedShare,
    spanMm: spanMm,
    thicknessMm: thicknessMm,
    effectiveDepthMm: effectiveDepthMm,
    igMm4: ig,
    icrMm4: icr,
    mCrNmm: mCr,
    maNmm: ma,
    ieMm4: ie,
    ecNmm2: ec,
    elasticFactor: factor,
    deltaTotalImmediateMm: dTotal,
    deltaSustainedImmediateMm: dSustained,
    deltaDeadImmediateMm: dDead,
    alpha: alpha,
    deltaTotalMm: dTotal + (alpha - 1) * dSustained,
    limit: cantilever ? kLimitCantilever : kLimitTotal,
    liveLimit: kLimitStairLiveInstant,
    muDash: muDash,
    asPrimeMm2PerM: asPrimeMm2PerM,
    cantilever: cantilever,
  );
}
