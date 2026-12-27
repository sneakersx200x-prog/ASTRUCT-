// The deemed-to-satisfy route for a flight's deflection, and what it is not.
//
// The row that stood here said EXEMPT whenever the waist met the span/30
// thickness minimum of 6-2-1-2-2. That is not what exempts a member from a
// deflection calculation. The exemption is table 4-10 on printed 4-65 (PDF 145),
// whose caption is «نسبة البحر الخالص إلى العمق الكلي (t/h) لما لم يتم حساب
// الترخيم», and item 1 of the minimum-thickness clause on printed 6-4 says the
// calculation may be waived when the slab's thickness is not less than the
// values in that table. The ratio is the clear span over the **total depth**,
// which is the thickness:
//
//   solid slabs, simply supported 25, continuous one side 28, both sides 31,
//   cantilever 10; ribbed slabs 20/23/24/8; joist beams 12/14/16/5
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
// Where the ratio is exceeded, cl. 3-4-1 applies: total deflection under all
// loads, measured from the support level, not more than L/250 (Eq [4-74]) for
// beams and one-way and two-way slabs, L/450 (Eq [4-75]) for a cantilever, with
// the long-term part multiplied by alpha = xi / (1 + 50 mu') (Eq [4-73], printed
// 4-62) and xi = 2.00 at five years or more from figure 4-31. That calculation
// is not made here yet: it needs the sustained share of the live load, which no
// stair input carries, and this module does not invent it.
//
// Pure Dart: no Flutter, no file.
library;

import 'dart:math' as math;


import '../slab/slab_deflection.dart';
import './stair_engine.dart';
import '../../input/tools/concrete_modulus.dart';
import '../../input/tools/steel_modulus.dart';

/// A number and its unit kept left to right inside an Arabic sentence.
String _iso(String v) => '\u2066$v\u2069';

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

  /// Eq [4-81]: 0.40 + f_y / 700. It is 1.00 at f_y = 420, which is the grade
  /// the table was printed for.
  final double steelFactor;

  final double fy;

  /// False when clause د takes the table out of play (span over 6 m for a slab,
  /// over 2 m for a cantilever), and then the ratio is not a verdict at all.
  final bool applies;

  /// Clear span over the total depth, the ratio the table's caption names.
  double get ratio => spanMm / totalDepthMm;

  /// The table value divided by Eq [4-81]'s factor: the ratio this member may
  /// reach and still be exempt.
  double get allowedRatio => tableRatio / steelFactor;

  bool get exempt => applies && ratio <= allowedRatio;

  /// The numbers in the words the sheet prints, so the row cannot show a verdict
  /// without the two quantities it came from.
  String get line =>
      'span/h = ${ratio.toStringAsFixed(1)} against '
      '${allowedRatio.toStringAsFixed(1)} '
      '(${tableRatio.toStringAsFixed(0)} from table 4-10 '
      '${steelFactor == 1.0 ? '' : '÷ (0.40 + f_y/700) = '
          '${steelFactor.toStringAsFixed(3)} '})'
      '${applies ? '' : ', table 4-10 does not apply to this span'}';

  /// The same sentence in Arabic, so the row is not half a language.
  String get lineAr =>
      'span/h = ${_iso(ratio.toStringAsFixed(1))} مقابل '
      '${_iso(allowedRatio.toStringAsFixed(1))} '
      '(${_iso(tableRatio.toStringAsFixed(0))} من جدول 4-10'
      '${steelFactor == 1.0 ? '' : ' ÷ (0.40 + f_y/700) = '
          '${_iso(steelFactor.toStringAsFixed(3))}'})'
      '${applies ? '' : '، وجدول 4-10 مش بينطبق على البحر ده'}';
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

/// The calculation cl. 3-4-1 asks for when table 4-10 does not exempt the
/// member, with every term it used kept on the object so the row can print them.
///
/// What the code gives: the limit (L/250, Eq [4-74], and L/450, Eq [4-75], for
/// a cantilever), the creep factor alpha = xi / (1 + 50 mu') (Eq [4-73]), and xi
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
    required this.alpha,
    required this.deltaTotalMm,
    required this.limit,
    required this.cantilever,
  });

  final double wDeadKnm2, wLiveKnm2, sustainedShare;
  final double spanMm, thicknessMm, effectiveDepthMm;
  final double igMm4, icrMm4, mCrNmm, maNmm, ieMm4, ecNmm2;
  final double elasticFactor;
  final double deltaTotalImmediateMm, deltaSustainedImmediateMm;
  final double alpha, deltaTotalMm;
  final DeflectionLimit limit;
  final bool cantilever;

  double get allowedMm => limit.of(spanMm);
  bool get ok => deltaTotalMm <= allowedMm;

  /// The sustained live load, kN/m2.
  double get wSustainedKnm2 => sustainedShare * wLiveKnm2;

  String get line =>
      'delta ${deltaTotalMm.toStringAsFixed(1)} mm against '
      '${allowedMm.toStringAsFixed(1)} mm (L/${limit.divisor.toStringAsFixed(0)}, '
      'Eq [${limit.eq}]). The terms: w = ${wDeadKnm2.toStringAsFixed(2)} dead + '
      '${wLiveKnm2.toStringAsFixed(2)} live, of which '
      '${(sustainedShare * 100).toStringAsFixed(0)}% is sustained; I_g = '
      '${(igMm4 / 1e6).toStringAsFixed(1)}e6, I_cr = '
      '${(icrMm4 / 1e6).toStringAsFixed(1)}e6, M_cr = '
      '${(mCrNmm / 1e6).toStringAsFixed(1)} kNm, M_a = '
      '${(maNmm / 1e6).toStringAsFixed(1)} kNm, I_e = '
      '${(ieMm4 / 1e6).toStringAsFixed(1)}e6 mm4; immediate under all loads '
      '${deltaTotalImmediateMm.toStringAsFixed(1)} mm, immediate under the '
      'sustained part ${deltaSustainedImmediateMm.toStringAsFixed(1)} mm, '
      'alpha = ${alpha.toStringAsFixed(2)} (Eq [4-73], xi = 2.00, mu-prime = 0 '
      'because no compression steel is designed at mid-span), so '
      '${deltaTotalImmediateMm.toStringAsFixed(1)} + '
      '(${alpha.toStringAsFixed(2)} - 1) x '
      '${deltaSustainedImmediateMm.toStringAsFixed(1)} = '
      '${deltaTotalMm.toStringAsFixed(1)} mm';

  /// The same calculation in Arabic: the numbers are the same ones, and the
  /// sentence is written as the Arabic sentence, not translated word by word.
  String get lineAr =>
      'الترخيم ${_iso('${deltaTotalMm.toStringAsFixed(1)} mm')} مقابل '
      '${_iso('${allowedMm.toStringAsFixed(1)} mm')} '
      '(L/${_iso(limit.divisor.toStringAsFixed(0))}، المعادلة '
      '[${_iso(limit.eq)}]). الحدود: w = ${_iso(wDeadKnm2.toStringAsFixed(2))} '
      'حمل ميت + ${_iso(wLiveKnm2.toStringAsFixed(2))} حمل حي، منهم '
      '${_iso((sustainedShare * 100).toStringAsFixed(0))}٪ مستمر؛ '
      'I_g = ${_iso('${(igMm4 / 1e6).toStringAsFixed(1)}e6')}، '
      'و I_cr = ${_iso('${(icrMm4 / 1e6).toStringAsFixed(1)}e6')}، '
      'و M_cr = ${_iso('${(mCrNmm / 1e6).toStringAsFixed(1)} kNm')}، '
      'و M_a = ${_iso('${(maNmm / 1e6).toStringAsFixed(1)} kNm')}، '
      'و I_e = ${_iso('${(ieMm4 / 1e6).toStringAsFixed(1)}e6 mm4')}؛ '
      'الترخيم الفوري تحت كل الأحمال '
      '${_iso('${deltaTotalImmediateMm.toStringAsFixed(1)} mm')}، والفوري تحت '
      'الجزء المستمر ${_iso('${deltaSustainedImmediateMm.toStringAsFixed(1)} mm')}، '
      'و alpha = ${_iso(alpha.toStringAsFixed(2))} (المعادلة [4-73]، '
      'xi = 2.00، و mu-prime = 0 لأن مفيش حديد ضغط مصمم في منتصف البحر)، يعني '
      '${_iso(deltaTotalImmediateMm.toStringAsFixed(1))} + '
      '(${_iso(alpha.toStringAsFixed(2))} - 1) × '
      '${_iso(deltaSustainedImmediateMm.toStringAsFixed(1))} = '
      '${_iso('${deltaTotalMm.toStringAsFixed(1)} mm')}';
}

/// The cl. 3-4-1 calculation for a flight, or null when an input it needs is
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
}) {
  if (sustainedShare == null) return null;
  if (sustainedShare < 0 || sustainedShare > 1) return null;
  if (spanMm <= 0 || thicknessMm <= 0 || effectiveDepthMm <= 0) return null;
  final ec = ecMpaFromCode(fcu: fcu);
  final b = 1000.0;
  final ig = b * math.pow(thicknessMm, 3) / 12;
  final yt = thicknessMm / 2;
  final mCr = mCrNmm(fcu: fcu, fy: fy, igMm4: ig, ytMm: yt);
  final icr = crackedInertiaMm4(
    bMm: b,
    dMm: effectiveDepthMm,
    asMm2: asMm2PerM,
    modularRatio: kEsMpa / ec,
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
  final alpha = creepFactor(zeta: 2.00, muDash: 0);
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
    alpha: alpha,
    deltaTotalMm: dTotal + (alpha - 1) * dSustained,
    limit: cantilever ? kLimitCantilever : kLimitTotal,
    cantilever: cantilever,
  );
}
