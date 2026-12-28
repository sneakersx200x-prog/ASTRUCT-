// Rigid or flexible: the test of 6-7-3-2, read off ص.6-74.
//
// 6-7-3-1 (ص.6-73) forbids analysing a combined footing or a raft as a slab of
// 6-2, a flat slab of 6-2-5 or a beam of 6-3, and sends the design to the
// relative stiffness between the footings and the soil. 6-7-3-2 then says when
// the footing may be treated as rigid, with the soil pressure linear:
//
//   أ. «الجساءة النسبية K_r أكبر من أو تساوي 0.50»
//      K_r = E_c I_b / (E_soil b^3)                                    [6-60a]
//   ب. «متوسط المسافة بين أي عمود والأعمدة المجاورة له في الاتجاهين تكون أقل
//      من 1.75/beta»   with   beta = (K_r b / (4 E_c I))^(1/4)          [6-60b]
//
// and 6-7-3-3 (ص.6-74) sends everything else to a stiffness model, and gives
// none: the clause names no spring model and no modulus for one. The spring
// model this engine carries is called Winkler here, and that is this engine's
// word and not the clause's.
//
// The symbols are in newtons and metres on the page, so they are in newtons and
// metres here.
//
// One thing the two equations together say, and it is worth knowing before a
// screen is built on them: substitute K_r into beta and E_c I cancels,
//
//   beta = (K_r b / (4 E_c I))^(1/4) = (1 / (4 E_soil b^2))^(1/4)
//
// so the second condition of 6-7-3-2 does not depend on the footing's own
// stiffness at all - only on the soil's modulus and the strip's width. On
// E_soil 20 MN/m2 and a 3 m strip the limit comes out at 286 m, which no real
// column spacing reaches; the condition only bites on a soft soil and a narrow
// strip. That is the code's arithmetic and not a mistake in it, and a design
// that reports "rigid" through this condition alone is reporting the soil.
import 'dart:math' as math;

import 'package:astruct/l10n/l10n.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';

/// «الجساءة النسبية K_r أكبر من أو تساوي 0.50» — 6-7-3-2-أ, ص.6-74.
const double kRigidStiffnessFloor = 0.50;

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

/// beta = (K_r b / (4 E_c I))^(1/4), Eq [6-60b], ص.6-74.
double stiffnessBeta({
  required double kr,
  required double bM,
  required double ecITimesIM,
}) {
  if (ecITimesIM <= 0 || bM <= 0) return double.nan;
  final inside = kr * bM / (4 * ecITimesIM);
  if (inside <= 0) return double.nan;
  return math.pow(inside, 0.25).toDouble();
}

/// The spacing below which the second condition of 6-7-3-2 is met: 1.75/beta.
double rigidSpacingLimit(double beta) =>
    beta.isNaN || beta <= 0 ? 0 : 1.75 / beta;

/// Rigid when either condition holds. A footing that fails both is the flexible
/// plate of 6-7-3-3.
bool isRigid({required double kr, required double spacingM, required double beta}) {
  if (kr >= kRigidStiffnessFloor) return true;
  final limit = rigidSpacingLimit(beta);
  return limit > 0 && spacingM < limit;
}

/// What the verdict row says on top of the model it names, because both
/// conditions are computed from E_soil and from I_b, and neither is the
/// engine's to assume. 6-7-3-3 (printed 6-74) requires the soil properties
/// «بعد تعيينها معمولياً أو حقلياً» - determined in the lab or in the field -
/// so a default modulus is a missing input, not a value. And 6-7-3-2 defines
/// I_b as the moment of inertia of the foundation «أو الأساس والإطارات وحوائط
/// القص» for the unit of strip length, while this file runs the spacing test
/// with I_b = I, the strip section alone: a project with shear walls makes I_b
/// larger and the footing more rigid than the row reports.
const String _measuredSoilAndIb =
    ' E_soil is a measured value, not a default: 6-7-3-3, printed 6-74, requires '
    'the soil properties determined in the lab or in the field. The spacing test '
    'runs with I_b = I, the strip section alone; 6-7-3-2 takes I_b to include the '
    'frames and shear walls of the unit length, so a project with shear walls is '
    'stiffer than this row reports.';

/// The rows a combined-footing screen shows: the stiffness ratio against its
/// floor, the spacing against its limit, and the verdict the two produce.
/// [iM4] is the strip's own moment of inertia and [ibM4] is the I_b of
/// [6-60a]. They are not the same symbol: the clause lets I_b be the equivalent
/// inertia of the footing together with the frames and the shear walls that
/// stiffen it, and the substitution that makes beta independent of E_c I -
///
///   beta = (K_r b/(4 E_c I))^(1/4) = (I_b/(4 E_soil I b^2))^(1/4)
///
/// - collapses to (1/(4 E_soil b^2))^(1/4) only when I_b = I. A project with
/// shear walls can carry an I_b several times the strip's own, and then a beta
/// taken from the strip alone overstates the spacing limit and calls a flexible
/// footing rigid. [iM4] null is the caller saying it has only the strip, and the
/// row's own note says so.
List<Check> combinedFootingRigidityChecks({
  required double ecNPerM2,
  required double ibM4,
  required double esoilNPerM2,
  required double bM,
  required double spacingM,
  double? iM4,
}) {
  final kr = relativeStiffness(
    ecNPerM2: ecNPerM2,
    ibM4: ibM4,
    esoilNPerM2: esoilNPerM2,
    bM: bM,
  );
  final double ownI = iM4 ?? ibM4;
  final beta = stiffnessBeta(kr: kr, bM: bM, ecITimesIM: ecNPerM2 * ownI);
  final limit = rigidSpacingLimit(beta);
  final rigid = isRigid(kr: kr, spacingM: spacingM, beta: beta);

  return <Check>[
    Check(
      nameKey: 'Relative stiffness K_r',
      value: kr,
      limit: kRigidStiffnessFloor,
      verdict: kr.isNaN
          ? CheckVerdict.notComputed
          : (kr >= kRigidStiffnessFloor ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.code('6-7-3-2-أ', page: '6-74'),
      noteEn: 'K_r = E_c I_b/(E_soil b^3), Eq [6-60a]; 0.50 or more is rigid',
      noteAr: 'K_r = E_c I_b/(E_soil b^3), Eq [6-60a]; 0.50 or more is rigid',
    ),
    Check(
      nameKey: 'Column spacing against 1.75/beta',
      value: spacingM,
      limit: limit,
      unit: 'm',
      atMost: true,
      verdict: limit <= 0
          ? CheckVerdict.notComputed
          : (spacingM < limit ? CheckVerdict.pass : CheckVerdict.fail),
      source: const SourceRef.code('6-7-3-2-ب', page: '6-74'),
      noteEn:
          'beta = (K_r b/(4 E_c I))^(1/4), Eq [6-60b]; under the limit is rigid. '
          '${iM4 == null ? 'I is taken as I_b here: the clause lets I_b carry the frames and the shear walls, so a project with shear walls can classify this footing wrongly' : "I is the strip's own, I_b the equivalent of [6-60a]"}',
      noteAr:
          'beta = (K_r b/(4 E_c I))^(1/4), Eq [6-60b]; under the limit is rigid. '
          '${iM4 == null ? 'I is taken as I_b here: the clause lets I_b carry the frames and the shear walls, so a project with shear walls can classify this footing wrongly' : "I is the strip's own, I_b the equivalent of [6-60a]"}',
    ),
    Check(
      nameKey: 'The footing is treated as',
      qualitative: true,
      value: null,
      limit: null,
      // The comparison is the row above, on beta; this row says which model
      // the clause then puts the footing in, and a classification is not a
      // check that passed.
      verdict: CheckVerdict.review,
      source: const SourceRef.code('6-7-3-3', page: '6-74'),
      noteEn: (rigid
              ? 'rigid: the soil pressure is linear'
              : 'flexible: 6-7-3-3 sends the footing to a stiffness model and '
                  'names none. A plate on springs (called Winkler in this '
                  'engine, not in the clause) or an elastic half-space, with '
                  'equilibrium and compatibility met, and the model is the '
                  'engineer\'s choice') +
          _measuredSoilAndIb,
      noteAr: (rigid
              ? 'جاسئة: توزيع الإجهادات أسفلها خطي'
              : 'مرنة: بلاطة على أساس وتكرر أو على أساس وسط مرن نصف لا نهائي، '
                  'ولازم اختيار موديل جساءة - البند مش بيحدده') +
          _measuredSoilAndIb,
    ),
  ];
}
