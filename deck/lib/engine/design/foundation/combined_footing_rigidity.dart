// Rigid or flexible: the test of 6-7-3-2, read off ص.6-74.
//
// 6-7-3-1 (ص.6-73) forbids analysing a combined footing or a raft as a slab of
// 6-2, a flat slab of 6-5-2 or a beam of 6-3, and sends the design to the
// relative stiffness between the footings and the soil. 6-7-3-2 then says when
// the footing may be treated as rigid, with the soil pressure linear:
//
//   أ. «الجساءة النسبية K_r أكبر من أو تساوي 0.05»
//      K_r = E_c I_b / (E_soil b^3)                                    [6-60a]
//   ب. «متوسط المسافة بين أي عمود والأعمدة المجاورة له في الاتجاهين تكون أقل
//      من 1.75/beta»   with   beta = (K b / (4 E_c I))^(1/4)           [6-60b]
//
// and 6-7-3-3 (ص.6-74) sends everything else to a flexible plate on Winkler
// springs or on an elastic half-space, with equilibrium and compatibility met.
//
// The two symbols are different and they sit next to each other on the page.
// K_r of [6-60a] is a ratio; K of [6-60b] is the Winkler modulus of subgrade
// reaction, N/m3. A file that put K_r into [6-60b] cancels the footing's own
// stiffness out of beta and decides the second condition on the soil alone,
// which is what this file did until it was read against the page.
//
// The soil therefore has two inputs and not one: E_soil, N/m2, for [6-60a], and
// K, N/m3, for [6-60b]. Neither stands in for the other.
//
// The symbols are in newtons and metres on the page, so they are in newtons and
// metres here.
//
// The third answer is not "flexible". A footing whose K_r is under 0.05 and
// whose spacing nobody has entered is undecided, and 6-7-3-3 is a verdict on
// the soil that a missing input cannot support.
import 'dart:math' as math;

import 'package:astruct/l10n/l10n.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';

/// «الجساءة النسبية K_r أكبر من أو تساوي 0.05» — 6-7-3-2-أ, ص.6-74.
///
/// 0.05 is the printed floor. It stood at 0.50 in this app for a while, on the
/// argument that 0.05 is lenient: a strip that is not stiff was said to be
/// declared stiff, and a stiff strip is designed on a linear pressure
/// distribution the clause allows for one. The argument may be right about the
/// clause and it is still not the app's to act on - an app that designs to a
/// number the code does not print leaves its user wrong in front of the
/// reviewer, and a lenient number he can see is safer than a strict one he
/// cannot. The leniency is a note for the review report, not a change to the
/// arithmetic.
const double kRigidStiffnessFloor = 0.05;

/// K_r = E_c I_b / (E_soil b^3), Eq [6-60a], ص.6-74. SI: N, m.
double relativeStiffness({
  required double ecNPerM2,
  required double ibM4,
  required double esoilNPerM2,
  required double bM,
}) {
  if (esoilNPerM2 <= 0 || bM <= 0) return double.nan;
  return ecNPerM2 * ibM4 / (esoilNPerM2 * math.pow(bM, 3));
}

/// beta = (K b / (4 E_c I))^(1/4), Eq [6-60b], ص.6-74. SI: N, m.
///
/// [kWinklerNPerM3] is K, the Winkler modulus of subgrade reaction - not K_r of
/// [6-60a], which is a ratio and would cancel the footing's own stiffness out
/// of this expression.
double stiffnessBeta({
  required double kWinklerNPerM3,
  required double bM,
  required double ecNPerM2,
  required double ibM4,
}) {
  final denominator = 4 * ecNPerM2 * ibM4;
  if (denominator <= 0 || bM <= 0 || kWinklerNPerM3 <= 0) return double.nan;
  final inside = kWinklerNPerM3 * bM / denominator;
  if (inside <= 0) return double.nan;
  return math.pow(inside, 0.25).toDouble();
}

/// The spacing below which the second condition of 6-7-3-2 is met: 1.75/beta.
double rigidSpacingLimit(double beta) =>
    beta.isNaN || beta <= 0 ? 0 : 1.75 / beta;

/// Rigid when either condition holds.
///
/// True when K_r reaches the floor, or when the average spacing is under
/// 1.75/beta. False when the first fails and the second is outside its limit.
/// Null when the first fails and the second cannot be decided: the spacing is
/// not held, or beta is not a number. Null is not "flexible" - 6-7-3-3 sends a
/// footing that fails BOTH conditions to a stiffness model, and that is a
/// verdict the missing input does not support.
bool? isRigid({
  required double kr,
  required double? spacingM,
  required double beta,
}) {
  if (kr.isNaN) return null;
  if (kr >= kRigidStiffnessFloor) return true;
  if (spacingM == null) return null;
  final limit = rigidSpacingLimit(beta);
  if (limit <= 0) return null;
  return spacingM < limit;
}

/// The rows a combined-footing screen shows: the stiffness ratio against its
/// floor, the spacing against its limit, and the verdict the two produce.
List<Check> combinedFootingRigidityChecks({
  required double ecNPerM2,
  required double ibM4,
  required double esoilNPerM2,
  required double kWinklerNPerM3,
  required double bM,
  double? spacingM,
}) {
  final kr = relativeStiffness(
    ecNPerM2: ecNPerM2,
    ibM4: ibM4,
    esoilNPerM2: esoilNPerM2,
    bM: bM,
  );
  final beta = stiffnessBeta(
    kWinklerNPerM3: kWinklerNPerM3,
    bM: bM,
    ecNPerM2: ecNPerM2,
    ibM4: ibM4,
  );
  final limit = rigidSpacingLimit(beta);
  final rigid = isRigid(kr: kr, spacingM: spacingM, beta: beta);

  const String spacingKey =
      'the average spacing from a column to its neighbours in both directions';

  return <Check>[
    Check(
      nameKey: 'Relative stiffness K_r',
      value: kr,
      limit: kRigidStiffnessFloor,
      verdict: kr.isNaN
          ? CheckVerdict.notComputed
          : (kr >= kRigidStiffnessFloor ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.code('6-7-3-2-أ', page: '6-74'),
      noteEn:
          'K_r = E_c I_b/(E_soil b^3), Eq [6-60a]; 0.05 or more is rigid, and '
          'either condition is enough',
      noteAr:
          'K_r = E_c I_b/(E_soil b^3)، معادلة [6-60a]؛ 0.05 أو أكثر يعني جاسئة، وأي من الشرطين يكفي',
    ),
    Check(
      nameKey: 'Column spacing against 1.75/beta',
      value: spacingM,
      limit: limit,
      unit: 'm',
      atMost: true,
      verdict: spacingM == null || limit <= 0
          ? CheckVerdict.notComputed
          : (spacingM < limit ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.code('6-7-3-2-ب', page: '6-74'),
      noteEn:
          'beta = (K b/(4 E_c I))^(1/4), Eq [6-60b], with K the Winkler modulus '
          'in N/m3 and not K_r; a spacing under the limit is rigid',
      noteAr:
          'beta = (K b/(4 E_c I))^(1/4)، معادلة [6-60b]، و K هو معامل وتكلر للتربة بوحدة ن/م3 وليس K_r؛ والمسافة الأقل من الحد تعني جاسئة',
      fillInEn: spacingKey,
      fillInAr:
          'متوسط المسافة بين أي عمود والأعمدة المجاورة له في الاتجاهين',
    ),
    Check(
      nameKey: 'The footing is treated as',
      qualitative: true,
      value: null,
      limit: null,
      verdict: rigid == null
          ? CheckVerdict.notComputed
          : (rigid ? CheckVerdict.pass : CheckVerdict.review),
      source: const SourceRef.code('6-7-3-3', page: '6-74'),
      noteEn: rigid == null
          ? 'not decided: condition (b) needs the average spacing to the '
                'neighbouring columns, and the project does not hold it'
          : rigid
          ? 'rigid: the soil pressure is linear'
          : 'flexible: a plate on Winkler springs or an elastic half-space, and '
                'a stiffness model has to be chosen - the clause gives none',
      noteAr: rigid == null
          ? 'غير محسوم: الشرط (ب) يحتاج متوسط المسافة للأعمدة المجاورة، والمشروع لا يحمله'
          : rigid
          ? 'جاسئة: توزيع ضغط التربة خطي'
          : 'مرنة: بلاطة على يايات وتكلر أو على وسط مرن نصف لا نهائي، ولا بد من اختيار موديل جساءة، والبند لا يعطي واحدا',
      fillInEn: rigid == null ? spacingKey : '',
      fillInAr: rigid == null
          ? 'متوسط المسافة بين أي عمود والأعمدة المجاورة له في الاتجاهين'
          : '',
    ),
  ];
}
