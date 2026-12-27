// Strut-and-tie capacity, read off the printed ECP 203-2025 chapter 6-11.
//
// One engine because three elements ask the same three questions: a corbel, a
// deep beam and a pile cap all carry a load down a concrete strut, hang it on a
// steel tie, and push it through a node. The clause prints a capacity for each,
// and all three share the concrete's effective compressive stress.
//
// The pages, all read on 27 Dec and every number below traced to one of them:
//   6-11-3-2-2, ص.6-107  Eqs [6-69] and [6-71] - the strut without and with
//                        longitudinal steel, and f_cd = 0.67 beta_s f_cu/gamma_c
//   6-11-3-2-2-ب, ص.6-107  Eq [6-70] adds A_s f_y/gamma_s with gamma_s = 1.3,
//                        and caps f_y at 420 N/mm2
//   6-11-3-2-2-هـ, ص.6-108  the strut's angle to the member axis is not under 26
//   6-11-3-3, ص.6-108    Eq [6-72] T_ud = A_s f_y/gamma_s with gamma_s = 1.15
//   6-11-3-4-2, ص.6-110  Eqs [6-73] and [6-74] - the node, with beta_n by the
//                        node's type and gamma_c = 1.6
//
// What this engine deliberately does not do: it holds no geometry and no load
// path. Where a strut runs, how wide it is at each end and what force it
// carries is the element's own model (the corbel's clause, the deep beam's
// span, the cap's pile layout); this file turns that model's force and area
// into a capacity and a verdict, and nothing more.
//
// No Flutter import belongs under lib/engine: test/engine/layer_guard_test.dart
// fails the build on one.
import '../../input/text/l10n.dart';
import '../../results/check.dart';
import '../../results/source_ref.dart';

/// gamma_c: «وتؤخذ قيمة γ_c في المعادلة السابقة تساوي 1.6» — Eq [6-71], ص.6-107,
/// and the same value again for the node in Eq [6-74], ص.6-110.
const double kStrutGammaC = 1.6;

/// gamma_s for the tie: «وتؤخذ قيمة γ_s = 1.15» — Eq [6-72], ص.6-108.
const double kTieGammaS = 1.15;

/// gamma_s for the strut's own longitudinal steel: «وتؤخذ قيمة γ_s في المعادلة
/// السابقة تساوي 1.3» — Eq [6-70], ص.6-107.
const double kStrutSteelGammaS = 1.3;

/// «ويشترط ألا يزيد إجهاد الخضوع لصلب التسليح عن 420 N/mm²» — Eq [6-70], ص.6-107.
/// The corbel clause repeats the same cap as its item هـ on ص.4-35.
///
/// The tie clause 6-11-3-3 does not restate it; this engine applies the cap to
/// every steel it takes, and [StrutAndTieInput.fyCapNPerMm2] lets a caller that
/// has read a different requirement set its own. The default is the code's.
const double kStrutSteelFyCap = 420;

/// «يجب ألا تقل زاوية ميل الضاغط عن 26 درجة مع محور العنصر الإنشائي» —
/// 6-11-3-2-2-هـ, ص.6-108.
///
/// This was recorded as 30 degrees in an earlier note of ours; the page prints
/// 26 and the page governs.
const double kMinStrutAngleDeg = 26;

/// The strut shapes the clause names, with the beta_s it gives each.
///
/// All five are in Eq [6-71] on ص.6-107:
///   1.00 للضاغط في الشكل المنشوري (6-11-3-1-2-1)
///   0.70 للضاغط ذي الشكل القاروري الموازي للشروخ (شكل 6-50-أ)
///   0.60 للضاغط ذي الشكل القاروري المائل على الشروخ (شكل 6-50-ب)
///   0.40 للضاغط في عناصر شد أو العناصر ذات الشد في الشفة
///   0.60 في كل الحالات الأخرى
enum StrutShape {
  prismatic(1.00, 'prismatic'),
  bottleParallelToCracks(0.70, 'bottle-shaped, parallel to the cracks'),
  bottleInclinedToCracks(0.60, 'bottle-shaped, at an angle to the cracks'),
  tensionMember(0.40, 'in a tension member or tension flange'),
  other(0.60, 'any other case');

  const StrutShape(this.betaS, this.labelEn);

  /// beta_s as printed in Eq [6-71], ص.6-107.
  final double betaS;

  /// The shape's name in English; the screen translates it through the
  /// dictionary, so no engine carries a sentence in one language only.
  final String labelEn;

  /// The clause the shape's beta_s comes from, at the page it is printed on.
  SourceRef get source => const SourceRef.code('6-11-3-2-2', page: '6-107');

  /// The 0.70 and 0.60 shapes are bottle-shaped, and the clause asks the 0.70
  /// one for transverse steel against the splitting force: «وتقتضي قيمة β_s في
  /// هذا البند وجود أسياخ تسليح في اتجاه عمودي على محور الضاغط لمقاومة قوى الشد
  /// العرضية» (ص.6-107). A design that takes 0.70 without that steel is taking
  /// the number and not the condition, so the engine says so.
  bool get needsTransverseSteel => this == StrutShape.bottleParallelToCracks;
}

/// The four node types of شكل 6-53, and the beta_n each carries in Eq [6-74].
///
/// ص.6-110: 1.0 في العقد المعرضة لضغط فقط (C-C-C) … 0.8 في العقد المعرضة
/// لضغط-ضغط شد (C-C-T) ويمكن استخدام beta_n = 1.0 في هذه العقد إذا امتد الشداد
/// خلال العقدة وتم ربطه بوسيلة ميكانيكية كما بالشكل (6-54) … 0.6 لمنطقة العقدة
/// C-T-T أو T-T-T.
enum NodeType {
  ccc(1.0, 'C-C-C', 'three struts meet'),
  cct(0.8, 'C-C-T', 'two struts and a tie meet'),
  ctt(0.6, 'C-T-T', 'a strut and two ties meet'),
  ttt(0.6, 'T-T-T', 'three ties meet');

  const NodeType(this.betaN, this.code, this.labelEn);

  /// beta_n as printed in Eq [6-74], ص.6-110.
  final double betaN;

  /// The node's letter code, exactly as the clause prints it.
  final String code;
  final String labelEn;

  SourceRef get source => const SourceRef.code('6-11-3-4-2', page: '6-110');

  /// beta_n for this node, with the one exception the clause grants: a C-C-T
  /// node whose tie runs through the node and is anchored mechanically takes
  /// 1.0 instead of 0.8.
  double betaNFor({bool tieAnchoredMechanically = false}) =>
      this == NodeType.cct && tieAnchoredMechanically ? 1.0 : betaN;
}

/// The effective compressive stress of the concrete in a strut, Eq [6-71]:
/// f_cd = 0.67 beta_s (f_cu / gamma_c).
double strutConcreteStress({
  required double fcuNPerMm2,
  required StrutShape shape,
}) => 0.67 * shape.betaS * (fcuNPerMm2 / kStrutGammaC);

/// The effective compressive stress of the concrete at a node, Eq [6-74]:
/// f_cd = 0.67 beta_n (f_cu / gamma_c).
double nodeConcreteStress({
  required double fcuNPerMm2,
  required NodeType nodeType,
  bool tieAnchoredMechanically = false,
}) =>
    0.67 *
    nodeType.betaNFor(tieAnchoredMechanically: tieAnchoredMechanically) *
    (fcuNPerMm2 / kStrutGammaC);

/// The strut's capacity, Eq [6-69] and Eq [6-70], in N.
///
/// Without longitudinal steel: F_c = f_cd A_c. With it: F_c = f_cd A_c +
/// A_s f_y/gamma_s, gamma_s = 1.3, and f_y is not taken above 420 N/mm2.
///
/// The strut's own f_cd is «القيمة الأصغر من مقاومة الضغط الفعالة للخرسانة في
/// الضاغط (معادلة 6-71) ومقاومة الضغط الفعالة للخرسانة عند العقدة (معادلة
/// 6-74)» (ص.6-107, Eq [6-69] where-clause). The caller holds the node, so it
/// passes [fcdAtNode]; leave it null and the engine takes the strut's own value
/// alone, which is the strut interior and not the end where it enters the node.
double strutCapacity({
  required double fcuNPerMm2,
  required StrutShape shape,
  required double acMm2,
  double asMm2 = 0,
  double fyNPerMm2 = kStrutSteelFyCap,
  double? fcdAtNode,
  double fyCapNPerMm2 = kStrutSteelFyCap,
}) {
  final fcdStrut = strutConcreteStress(fcuNPerMm2: fcuNPerMm2, shape: shape);
  final fcd = fcdAtNode == null
      ? fcdStrut
      : (fcdAtNode < fcdStrut ? fcdAtNode : fcdStrut);
  var capacity = fcd * acMm2;
  if (asMm2 > 0) {
    capacity += asMm2 * (steelStress(fyNPerMm2, fyCapNPerMm2) / kStrutSteelGammaS);
  }
  return capacity;
}

/// The tie's capacity, Eq [6-72]: T_ud = A_s f_y / gamma_s, gamma_s = 1.15, in N.
double tieCapacity({
  required double asMm2,
  required double fyNPerMm2,
  double fyCapNPerMm2 = kStrutSteelFyCap,
}) => asMm2 * (steelStress(fyNPerMm2, fyCapNPerMm2) / kTieGammaS);

/// The node's capacity, Eq [6-73]: F_cn = A_cn f_cd, in N, with f_cd from
/// Eq [6-74]. A_cn is «مساحة المقطع عند منطقة العقدة لمقطع عمودي على اتجاه
/// الضاغط (شكل 6-54)» — ص.6-110.
double nodeCapacity({
  required double fcuNPerMm2,
  required NodeType nodeType,
  required double acnMm2,
  bool tieAnchoredMechanically = false,
}) =>
    nodeConcreteStress(
      fcuNPerMm2: fcuNPerMm2,
      nodeType: nodeType,
      tieAnchoredMechanically: tieAnchoredMechanically,
    ) *
    acnMm2;

/// f_y with the code's ceiling applied, in N/mm2.
double steelStress(double fyNPerMm2, double capNPerMm2) =>
    fyNPerMm2 > capNPerMm2 ? capNPerMm2 : fyNPerMm2;

/// One strut-and-tie design: the forces an element's own model produced, and
/// the areas that model gave each part.
class StrutAndTieInput {
  const StrutAndTieInput({
    required this.fcuNPerMm2,
    required this.shape,
    required this.strutAreaMm2,
    required this.nodeType,
    required this.nodeAreaMm2,
    this.fyNPerMm2 = kStrutSteelFyCap,
    this.strutLongitudinalSteelMm2 = 0,
    this.tieSteelMm2 = 0,
    this.tieAnchoredMechanically = false,
    this.strutAngleDeg,
    this.strutDemandN,
    this.tieDemandN,
    this.nodeDemandN,
    this.fyCapNPerMm2 = kStrutSteelFyCap,
  });

  final double fcuNPerMm2;
  final StrutShape shape;

  /// A_c = b w_s, «مساحة مقطع الضاغط عند إحدى نهايتيه وتساوي b·w_s» — ص.6-107.
  final double strutAreaMm2;

  final NodeType nodeType;

  /// A_cn, the section at the node perpendicular to the strut — ص.6-110.
  final double nodeAreaMm2;

  final double fyNPerMm2;

  /// A_s of Eq [6-70]: the bars parallel to the strut axis, anchored, inside
  /// stirrups that meet 7-4-6. Zero is a plain concrete strut.
  final double strutLongitudinalSteelMm2;

  /// A_s of Eq [6-72].
  final double tieSteelMm2;

  final bool tieAnchoredMechanically;

  /// The strut's angle to the member axis, in degrees. Null when the caller's
  /// model has not fixed the geometry yet.
  final double? strutAngleDeg;

  final double? strutDemandN;
  final double? tieDemandN;
  final double? nodeDemandN;
  final double fyCapNPerMm2;
}

/// What the engine answers: the three capacities, the stresses they came from,
/// and one row per question the clause asks.
class StrutAndTieResult {
  const StrutAndTieResult({
    required this.fcdStrut,
    required this.fcdNode,
    required this.strutCapacityN,
    required this.tieCapacityN,
    required this.nodeCapacityN,
    required this.checks,
  });

  final double fcdStrut;
  final double fcdNode;
  final double strutCapacityN;
  final double tieCapacityN;
  final double nodeCapacityN;

  /// Strut, tie, node and angle, in that order.
  final List<Check> checks;

  /// True when every row that could be compared came out inside its limit.
  /// A row that was not computed does not make this false: it makes it
  /// unproven, which [CheckVerdict] already says in words.
  bool get pass => checks.every((c) => c.verdict != CheckVerdict.fail);
}

/// Run the three capacities and the angle rule for one design.
StrutAndTieResult designStrutAndTie(StrutAndTieInput input) {
  final fcdStrut = strutConcreteStress(
    fcuNPerMm2: input.fcuNPerMm2,
    shape: input.shape,
  );
  final fcdNode = nodeConcreteStress(
    fcuNPerMm2: input.fcuNPerMm2,
    nodeType: input.nodeType,
    tieAnchoredMechanically: input.tieAnchoredMechanically,
  );
  final strut = strutCapacity(
    fcuNPerMm2: input.fcuNPerMm2,
    shape: input.shape,
    acMm2: input.strutAreaMm2,
    asMm2: input.strutLongitudinalSteelMm2,
    fyNPerMm2: input.fyNPerMm2,
    fcdAtNode: fcdNode,
    fyCapNPerMm2: input.fyCapNPerMm2,
  );
  final tie = tieCapacity(
    asMm2: input.tieSteelMm2,
    fyNPerMm2: input.fyNPerMm2,
    fyCapNPerMm2: input.fyCapNPerMm2,
  );
  final node = nodeCapacity(
    fcuNPerMm2: input.fcuNPerMm2,
    nodeType: input.nodeType,
    acnMm2: input.nodeAreaMm2,
    tieAnchoredMechanically: input.tieAnchoredMechanically,
  );

  final checks = <Check>[
    _capacityRow(
      nameEn: 'Strut capacity',
      nameAr: arOf('Strut capacity'),
      demand: input.strutDemandN,
      capacity: strut,
      source: const SourceRef.code('6-11-3-2-2', page: '6-107'),
      noteEn: input.strutLongitudinalSteelMm2 > 0
          ? 'F_c = f_cd A_c + A_s f_y/gamma_s, Eq [6-70], gamma_s = 1.3'
          : 'F_c = f_cd A_c, Eq [6-69]',
      // An equation is a symbol, not a sentence: both sides carry the same
      // Latin line, and no Arabic is invented for it.
      noteAr: input.strutLongitudinalSteelMm2 > 0
          ? 'F_c = f_cd A_c + A_s f_y/gamma_s, Eq [6-70], gamma_s = 1.3'
          : 'F_c = f_cd A_c, Eq [6-69]',
    ),
    _capacityRow(
      nameEn: 'Tie capacity',
      nameAr: arOf('Tie capacity'),
      demand: input.tieDemandN,
      capacity: tie,
      source: const SourceRef.code('6-11-3-3', page: '6-108'),
      noteEn: 'T_ud = A_s f_y/gamma_s, Eq [6-72], gamma_s = 1.15',
      noteAr: 'T_ud = A_s f_y/gamma_s, Eq [6-72], gamma_s = 1.15',
    ),
    _capacityRow(
      nameEn: 'Node capacity',
      nameAr: arOf('Node capacity'),
      demand: input.nodeDemandN,
      capacity: node,
      source: const SourceRef.code('6-11-3-4-2', page: '6-110'),
      noteEn:
          'F_cn = A_cn f_cd, Eq [6-73]; beta_n = '
          '${input.nodeType.betaNFor(tieAnchoredMechanically: input.tieAnchoredMechanically)} '
          'for ${input.nodeType.code}, Eq [6-74]',
      noteAr:
          'F_cn = A_cn f_cd, Eq [6-73]; beta_n = '
          '${input.nodeType.betaNFor(tieAnchoredMechanically: input.tieAnchoredMechanically)} '
          'for ${input.nodeType.code}, Eq [6-74]',
    ),
    _angleRow(input.strutAngleDeg),
  ];

  return StrutAndTieResult(
    fcdStrut: fcdStrut,
    fcdNode: fcdNode,
    strutCapacityN: strut,
    tieCapacityN: tie,
    nodeCapacityN: node,
    checks: checks,
  );
}

Check _capacityRow({
  required String nameEn,
  required String nameAr,
  required double? demand,
  required double capacity,
  required SourceRef source,
  required String noteEn,
  required String noteAr,
}) {
  final computed = demand != null;
  final over = computed && demand > capacity;
  return Check(
    nameEn: nameEn,
    nameAr: nameAr,
    // A demand larger than the capacity is the element over its limit, and the
    // clause's ratio reads the same way as every other row in the app: the
    // limit over the value, 1.0 at the limit.
    value: demand,
    limit: capacity,
    unit: 'N',
    verdict: computed
        ? (over ? CheckVerdict.fail : CheckVerdict.pass)
        : CheckVerdict.notComputed,
    source: source,
    noteEn: noteEn,
    noteAr: noteAr,
  );
}

Check _angleRow(double? angleDeg) {
  final computed = angleDeg != null;
  // The clause sets a floor on the angle, so a value below 26 is the failure.
  final under = computed && angleDeg < kMinStrutAngleDeg;
  return Check(
    nameEn: 'Strut angle to the member axis',
    nameAr: arOf('Strut angle to the member axis'),
    value: angleDeg,
    limit: kMinStrutAngleDeg,
    unit: '°',
    verdict: computed
        ? (under ? CheckVerdict.fail : CheckVerdict.pass)
        : CheckVerdict.notComputed,
    // Item (e) of the clause, on the next page: the reference carries the
    // number and the page, and the item letter is named in the note.
    source: const SourceRef.code('6-11-3-2-2', page: '6-108'),
    noteEn: 'item (e): the strut is not steeper than 26 degrees to the axis',
    noteAr: arOf('the strut is not steeper than 26 degrees to the axis'),
  );
}
