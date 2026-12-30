// Shear in a stair flight, and the fact that the code has no clause for it.
//
// The slab rule is printed 4-25 (PDF 105), 4-2-2-2 'Slabs and Footings': a slab
// is designed on the basis that the concrete ALONE resists the shear, per
// Eq [4-29] - shear reinforcement is not counted in a slab. Eq [4-29] is on
// printed 4-19 (PDF 99), and 4-2-2-2 was read on printed 4-25: «تصمم البلاطات
// والقواعد ويحدد سمكها على أساس أن تتم مقاومة القص بواسطة الخرسانة فقط وطبقا
// للمعادلة (4-29)».
//
//   q_cu(uncracked) = 0.16 sqrt(f_cu / gamma_c)  N/mm2        Eq [4-29]
//
// and the critical section is d/2 from the face of the support, fig (4-9) on
// printed 4-20 (PDF 100), captioned «توزيع إجهادات القص والقطاعات الحرجة في
// الكمرات»: case (a) a distributed load, case (b) a concentrated load between
// d/2 and 2d from the face, case (c) a concentrated load closer than d/2. The
// two concentrated-load cases are written for a beam.
//
// What the code does not say: nothing in 4-2-2 is written for an inclined
// member. The four assumptions below are therefore this module's own, and they
// are printed with the result rather than left in the code, so an engineer can
// object to the one he disagrees with:
//
//   1. the shear is taken on the flight's own inclined axis, and the effective
//      depth is measured normal to that axis - not the horizontal thickness,
//      which is larger by 1 / cos(theta);
//   2. the critical section is d/2 from the landing face, measured along the
//      inclined axis;
//   3. the vertical reaction is resolved onto the section, V = R cos(theta) -
//      the same cos(theta) the moment of the flight already carries;
//   4. this model has no concentrated load on the flight, so the two cases of
//      fig (4-9) are not reached here. A point load added to the stair later
//      has to bring its own case with it.
//
// Table (4-4) on printed 4-19 prints q_umax, the crushing limit, and its own
// numbers do not agree with its own units: 0.27 at f_cu 30 as printed is below
// the 0.715 N/mm2 that Eq [4-29] gives the same concrete, and a maximum below
// the concrete's own capacity is not a maximum. This module does not use that
// table - the slab clause does not ask for it, because a slab has no shear
// reinforcement to crush the concrete under - and the disagreement is reported
// rather than resolved by picking one of the two readings.

import 'dart:math' as math;

import 'package:astruct/l10n/l10n.dart';

/// What the shear check concluded. PARTIAL is not a pass and not a fail: the
/// grade or the geometry was not there to compute with.
enum StairShearState { passes, fails, notCalculated }

/// The shear check of one flight, with every number the verdict was taken on.
class StairShearResult {
  const StairShearResult({
    required this.state,
    required this.demandKn,
    required this.quNmm2,
    required this.qcuNmm2,
    required this.dMm,
    required this.requiredThicknessMm,
    required this.reason,
    required this.verdict,
  });

  final StairShearState state;

  /// The shear force on the section, normal to the flight's axis, kN per metre
  /// of width. Null when it could not be computed.
  final double? demandKn;

  /// q_u = V / (b d) in N/mm2, and the concrete's capacity from Eq [4-29].
  final double? quNmm2, qcuNmm2;

  /// The effective depth, measured normal to the axis.
  final double? dMm;

  /// The waist that would pass at this load, when the section fails.
  final double? requiredThicknessMm;

  /// Why the check could not be made, when it could not.
  final String reason;

  /// The verdict as one line, for the screen and the sheet: state, the two
  /// stresses, the depth and the load, with the clause and page behind them.
  final String verdict;

  bool get computed => state != StairShearState.notCalculated;
  bool get passes => state == StairShearState.passes;
}

/// The four assumptions, in the words the screen prints. One string, so the
/// screen, the sheet and the test cannot say different things about them.
const String kStairShearAssumptions =
    'Shear is taken on the flight\'s inclined axis, with the effective depth '
    'measured normal to it (not the horizontal thickness, which is larger by '
    '1/cos of the slope); the critical section is d/2 from the landing face '
    'measured along that axis; the reaction is resolved onto the section, '
    'V = R cos(slope); and the flight carries no concentrated load in this '
    'model, so the two concentrated-load cases of fig (4-9) are not reached. '
    'ECP 203 4-2-2 is written for a horizontal slab: these are the assumptions '
    'the inclined member needs, not clauses.';

const String kStairShearAssumptionsAr =
    'القص بيتحسب على محور الرحلة المايل، والعمق الفعال بيتقاس عمودي على المحور '
    'ده \u2066(مش السماكة الأفقية، اللي أكبر بـ 1/cos الميل)\u2069؛ والمقطع الحرج على مسافة '
    'd/2 من وش البسطة على المحور ده؛ ورد الفعل بيتحلل على المقطع، '
    'V = ⁦R⁩ ⁦cos(⁩الميل)؛ والرحلة مفيهاش حمل مركز في الموديل ده، فحالتين الحمل '
    'المركز في شكل (4-9) مش واصلين. البند 4-2-2 في الكود مكتوب لبلاطة أفقية: دي '
    'افتراضات العنصر المايل، مش بنود.';

/// A number and its unit kept left to right inside an Arabic sentence.
String iso(String v) => isArabic ? '\u2066$v\u2069' : v;

/// The assumptions in the reader's language: the sheet and the screen print one
/// of these, and an English paragraph under an Arabic verdict is the same leak
/// as an English row.
String stairShearAssumptionsText() =>
    isArabic ? kStairShearAssumptionsAr : kStairShearAssumptions;


/// Eq [4-29] on printed 4-19 (PDF 99): the shear stress the concrete takes
/// before it cracks, N/mm2.
double stairQcuNmm2({required double fcu, double gammaC = 1.5}) =>
    0.16 * math.sqrt(fcu / gammaC);

/// The shear check of a flight.
///
/// [wuKnm2] is the factored load per square metre of plan, [spanM] the plan
/// span the flight is designed on, [slopeDeg] the angle of the flight,
/// [designThicknessMm] the waist the section is designed on, and [cantilever]
/// picks the shear of a cantilever (w L, at the support) over that of a flight
/// bearing at both ends (w L / 2).
StairShearResult stairShearCheck({
  required double wuKnm2,
  required double spanM,
  required double slopeDeg,
  required double designThicknessMm,

  /// The cover the stair is built to. **Null is "not known"**, and it is not a
  /// default: the stair used to take `const CoverInputs().slab.governingCoverMm`
  /// - 20 mm - whatever the project's fire and durability tables asked, and the
  /// cover goes straight into d and the steel. A null stops the check by name.
  required double? coverMm,
  required double barMm,
  required double? fcu,
  required bool cantilever,
  double gammaC = 1.5,
}) {
  if (fcu == null) {
    return StairShearResult(
      state: StairShearState.notCalculated,
      demandKn: null,
      quNmm2: null,
      qcuNmm2: null,
      dMm: null,
      requiredThicknessMm: null,
      reason: tpl(
        'the concrete grade is not stated, so there is no q_cu to compare '
            'with. Enter fcu in the project.',
        'رتبة الخرسانة مش مذكورة، فمفيش ⁦q_cu⁩ نقارن بيه. اكتب ⁦fcu⁩ في المشروع.',
        const [],
      ),
      verdict: tpl(
        'NOT CALCULATED  the concrete grade is not stated',
        'مش محسوب — رتبة الخرسانة مش مذكورة',
        const [],
      ),
    );
  }
  final cover = coverMm;
  if (cover == null) {
    return StairShearResult(
      state: StairShearState.notCalculated,
      demandKn: null,
      quNmm2: null,
      qcuNmm2: null,
      dMm: null,
      requiredThicknessMm: null,
      // The sentence is the dictionary's, not the engine's: an engine file
      // carries no Arabic, and `tpl` here put the Arabic inside one.
      reason: tr(
        'the cover is not stated, so the effective depth is not known and the '
        'shear is not calculated.',
      ),
      verdict: tr('NOT CALCULATED  the cover is not stated'),
    );
  }
  final theta = slopeDeg * math.pi / 180;
  final cosT = math.cos(theta);
  final d = designThicknessMm - cover - barMm / 2;
  if (d <= 0) {
    return StairShearResult(
      state: StairShearState.notCalculated,
      demandKn: null,
      quNmm2: null,
      qcuNmm2: null,
      dMm: d,
      requiredThicknessMm: null,
      reason: tpl(
        'the effective depth is {0}: the cover and half the bar are thicker '
            'than the waist, so there is no section to check.',
        'العمق الفعال {0}: الغطاء ونص القطر أتخن من السماكة، فمفيش قطاع '
            'نتحقق منه.',
        [iso('${d.toStringAsFixed(0)} mm')],
      ),
      verdict: tpl(
        'NOT CALCULATED  d = {0} mm, no section',
        'مش محسوب — ⁦d⁩ = {0} ⁦mm⁩، مفيش قطاع',
        [iso(d.toStringAsFixed(0))],
      ),
    );
  }
  final qcu = stairQcuNmm2(fcu: fcu, gammaC: gammaC);
  // The reaction at the face, vertical, then resolved onto the inclined axis.
  final reaction = cantilever ? wuKnm2 * spanM : wuKnm2 * spanM / 2;
  // The critical section sits d/2 along the axis from the face, so the load over
  // that length is already off the section: d/2 mm along the axis projects to
  // (d/2) cos(theta) mm on the plan.
  final removed = cantilever
      ? 0.0
      : wuKnm2 * (d / 2 * cosT) / 1000;
  final v = (reaction - removed) * cosT;
  final qu = v * 1000 / (1000 * d);
  final passes = qu <= qcu;
  final required = passes
      ? null
      : _thicknessToPass(
          wuKnm2: wuKnm2,
          spanM: spanM,
          cosT: cosT,
          qcu: qcu,
          coverMm: cover,
          barMm: barMm,
          cantilever: cantilever,
        );
  final head = passes
      ? tpl('PASS', 'عدى', const [])
      : tpl('FAIL', 'فشل', const []);
  final tail = passes
      ? ''
      : tpl(
          '  a waist of {0} mm would pass - the concrete carries the shear in '
              'a slab (4-2-2-2), so the thickness is what moves, not shear '
              'links',
          '  سماكة {0} ⁦mm⁩ كانت هتعدي — الخرسانة هي اللي شايلة القص في البلاطة '
              '(4-2-2-2)، فاللي بيتحرك هو السماكة مش الكانات',
          [iso(required!.toStringAsFixed(0))],
        );
  return StairShearResult(
    state: passes ? StairShearState.passes : StairShearState.fails,
    demandKn: v,
    quNmm2: qu,
    qcuNmm2: qcu,
    dMm: d,
    requiredThicknessMm: required,
    reason: '',
    verdict: tpl(
      '{0}  q_u = {1} N/mm2 against q_cu = {2} N/mm2 (0.16 sqrt(f_cu/gamma_c), '
          'Eq [4-29] on 4-19; slabs resist shear in the concrete alone, 4-2-2-2 '
          'on 4-25). V = {3} kN at d/2 from the face, d = {4} mm normal to the '
          'slope ({5} deg), f_cu = {6}{7}',
      '{0} — q_u = {1} N/mm2 مقابل q_cu = {2} N/mm2 \u2066(0.16 جذر(f_cu/gamma_c)\u2069، '
          'معادلة [4-29] في 4-19؛ البلاطات بتقاوم القص بالخرسانة لوحدها، 4-2-2-2 '
          'في 4-25). ⁦V⁩ = {3} ⁦kN⁩ على ⁦d/2⁩ من الوش، و ⁦d⁩ = {4} ⁦mm⁩ عمودي على الميل '
          '({8})، و f_cu = {6}{7}',
      [
        head,
        iso(qu.toStringAsFixed(3)),
        iso(qcu.toStringAsFixed(3)),
        iso(v.toStringAsFixed(1)),
        iso(d.toStringAsFixed(0)),
        iso(slopeDeg.toStringAsFixed(1)),
        iso(fcu.toStringAsFixed(0)),
        tail,
        iso('${slopeDeg.toStringAsFixed(1)}°'),
      ],
    ),
  );
}

/// The waist that passes: q_u falls as d rises, and the section's own load also
/// falls as d/2 moves out, so the depth is found by walking up in 5 mm steps
/// rather than by inverting the expression.
double _thicknessToPass({
  required double wuKnm2,
  required double spanM,
  required double cosT,
  required double qcu,
  required double coverMm,
  required double barMm,
  required bool cantilever,
}) {
  final reaction = cantilever ? wuKnm2 * spanM : wuKnm2 * spanM / 2;
  for (var t = coverMm + barMm; t <= 2000; t += 5) {
    final d = t - coverMm - barMm / 2;
    if (d <= 0) continue;
    final removed = cantilever ? 0.0 : wuKnm2 * (d / 2 * cosT) / 1000;
    final v = (reaction - removed) * cosT;
    if (v * 1000 / (1000 * d) <= qcu) return t;
  }
  return 2000;
}
