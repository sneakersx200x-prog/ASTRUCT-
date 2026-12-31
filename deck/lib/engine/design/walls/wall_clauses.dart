// The two wall clauses whose answer is a state and not a number: 6-8-3-6 and
// 6-8-3-7, both printed on p.6-93 with items on p.6-94.
//
// They live in their own file because both wall engines need them - the step
// engine that prints one row per clause, and the design engine that builds the
// wall - and a clause answered twice is two truths about one wall. The file
// carries the arithmetic and the state; the sentence a reader sees is built by
// the engine that prints it, because the two print to different audiences.
//
// Pure Dart, no Flutter import.
import 'dart:math' as math;

/// The state of a clause that prints no number to compute.
///
/// The distinction this enum exists for is the one between a clause that
/// passed and a clause nobody checked: [met] and [notMet] are verdicts on the
/// wall, [undetermined] is a verdict on the input, and [notApplicable] says the
/// clause is not about this element at all. A row that printed a number for any
/// of these would be read as a computed check.
enum ClauseState {
  met,
  notMet,
  undetermined,
  notApplicable;

  /// The state as the row prints it, in the words an engineer reads.
  String get ar => switch (this) {
    ClauseState.met => 'محقق',
    ClauseState.notMet => 'غير محقق',
    ClauseState.undetermined => 'مش محدد',
    ClauseState.notApplicable => 'مش منطبق',
  };
}

/// cl 6-8-3-6, printed p.6-93: an element that was not taken as part of the
/// seismic-resisting system is not exempt.
///
/// The clause asks for three things and prints no number for any of them:
///   أ  a minimum ductility in elements exposed to the same deformations as
///      the system;
///   ب  a design for the moments and shears produced by the lateral
///      displacement, or detailing that lets a plastic hinge form;
///   ج  transverse ties to 6-8-2-2-2 or 6-8-2-2-2-1 so the hinge can form.
///
/// None of the three is arithmetic, so the engine cannot reach [ClauseState.met]
/// on its own: it can only say whether the clause is about this wall
/// ([ClauseState.notApplicable] when the wall is in the system,
/// [ClauseState.undetermined] when nobody has said) and, when it is about this
/// wall, that the three demands are the engineer's and have not been verified
/// here ([ClauseState.notMet]).
///
/// [notMet] is therefore "not verified", not "proven wrong": the row says so,
/// because a reader who takes it for a failure will go looking for a defect the
/// engine never found.
class NonSeismicElement {
  const NonSeismicElement({required this.state, required this.demands});

  final ClauseState state;

  /// The three demands of the clause, in the order the page prints them. They
  /// are carried as data so the row can name them without a second copy of the
  /// clause's text in the engine.
  final List<String> demands;

  /// Whether the clause is about a wall that has been stated as outside the
  /// seismic-resisting system.
  static const List<String> printedDemands = [
    'أ. حد أدنى من المطاولة في العناصر المعرضة لنفس تشكيلات النظام',
    'ب. تصميم على العزوم وقوى القص الناتجة من الإزاحة الجانبية، أو تفاصيل تسمح بتكوين مفصل لدن',
    'ج. كانات عرضية طبقا للبند 6-8-2-2-2 أو البند 6-8-2-2-2-1 حتى يتكون مفصل لدن',
  ];

  /// [seismicWall] is the wall's own statement: true when it was taken as part
  /// of the seismic-resisting system, false when it was stated as outside it,
  /// and null when nobody has said - which is not the same as false.
  factory NonSeismicElement.of({required bool? seismicWall}) {
    if (seismicWall == true) {
      return const NonSeismicElement(
        state: ClauseState.notApplicable,
        demands: printedDemands,
      );
    }
    if (seismicWall == null) {
      return const NonSeismicElement(
        state: ClauseState.undetermined,
        demands: printedDemands,
      );
    }
    return const NonSeismicElement(
      state: ClauseState.notMet,
      demands: printedDemands,
    );
  }
}

/// Which route cl 6-8-3-7 sends a tie beam down.
///
/// The clause divides tie beams by the ratio of clear span to total depth, and
/// the two ends are inclusive: «تساوي أو تزيد على 4» is [beams], «تساوي أو تقل
/// عن 2» is [diagonal], and the span between them may take either route, item
/// ج on p.6-94.
enum CouplingRoute { beams, either, diagonal, undetermined }

/// cl 6-8-3-7, printed p.6-93 and p.6-94: the tie beams between coupled shear
/// walls.
///
/// The numbers the page prints, and the ones this carries:
///   أ  clear span / total depth >= 4  -> the beam satisfies 6-8-2-3-1
///   ب  clear span / total depth <= 2  -> two crossing sets of symmetric
///      diagonal steel about mid-span, figure 6-44
///   ج  2 < ratio < 4                  -> either of the two, the engineer's
///      choice (p.6-94)
///   د  with diagonal steel: each set is not fewer than 4 bars, each set is
///      tied to the ties of 6-8-2-2-3, the bars run into the wall by the
///      tension development length, and
///        q_u = (2 A_sd / (b d)) (f_y / gamma_s) sin(alpha)
///              <= 0.7 sqrt(f_cu / gamma_c)
///      equation 6-66, p.6-94. The page prints gamma_s under f_y, read off the
///      page on 30 Dec at 400 dpi: the denominator of the first fraction is
///      b d and the second is gamma_s, and a q_u computed without it is 1.15
///      times the paper. The 2 counts the two crossing sets, so A_sd is the
///      area of one set.
///
///      q_u is a stress the page CAPS - «الحد الأقصى لإجهادات القص» - and not a
///      resistance to design against. Leaving gamma_s out raises q_u, which
///      makes the cap harder to meet, so the missing factor was conservative
///      where it stood and would turn unsafe the moment anyone read q_u as a
///      capacity. It is stated as a limit wherever it is used.
///
/// Items هـ and و were not read, and nothing here speaks for them.
class CouplingBeam {
  const CouplingBeam({
    required this.route,
    required this.ratio,
    required this.barsPerSet,
    required this.barsOk,
    required this.qU,
    required this.qCap,
    required this.qOk,
    required this.missing,
  });

  final CouplingRoute route;

  /// Clear span over total depth, or null when either was not entered.
  final double? ratio;

  /// The diagonal bars in one set, and whether the set reaches the four the
  /// clause prints.
  final int? barsPerSet;
  final bool? barsOk;

  /// q_u in N/mm2, the cap 0.7 sqrt(f_cu / gamma_c), and whether q_u is under
  /// it. All null until the area, the width, the effective depth and the angle
  /// are all entered - a q_u computed from three of the four is a number
  /// nobody can check.
  final double? qU;
  final double? qCap;
  final bool? qOk;

  /// The inputs that are missing before the row can go further, named so the
  /// row can ask for them instead of assuming them.
  final List<String> missing;

  /// The ratio the clause prints for the beams route.
  static const double beamsRatio = 4.0;

  /// The ratio the clause prints for the diagonal route.
  static const double diagonalRatio = 2.0;

  /// The least number of diagonal bars in one set, item د.
  static const int minBarsPerSet = 4;

  factory CouplingBeam.of({
    required double? clearSpanMm,
    required double? totalDepthMm,
    required int? diagonalBarsPerSet,
    required double? diagonalSetAreaMm2,
    required double? angleDeg,
    required double? beamWidthMm,
    required double? effectiveDepthMm,
    required double fy,
    required double fcu,
    required double gammaC,
    /// gamma_s, the partial factor on the steel. The code's value is 1.15 and
    /// the page prints it in equation 6-66, p.6-94.
    double gammaS = 1.15,
  }) {
    final missing = <String>[];
    if (clearSpanMm == null) missing.add('البحر الخالص للكمرة الرابطة (مم)');
    if (totalDepthMm == null) missing.add('السمك الكلي للكمرة الرابطة (مم)');

    double? ratio;
    var route = CouplingRoute.undetermined;
    if (clearSpanMm != null && totalDepthMm != null && totalDepthMm > 0) {
      ratio = clearSpanMm / totalDepthMm;
      if (ratio >= beamsRatio) {
        route = CouplingRoute.beams;
      } else if (ratio <= diagonalRatio) {
        route = CouplingRoute.diagonal;
      } else {
        route = CouplingRoute.either;
      }
    }

    final barsOk = diagonalBarsPerSet == null
        ? null
        : diagonalBarsPerSet >= minBarsPerSet;

    // q_u needs the four numbers that make it a stress on a section: the area
    // of one diagonal set, the beam's width, its effective depth and the angle
    // of the bars. Anything less is not a partial answer, it is no answer.
    final qMissing = <String>[
      if (diagonalSetAreaMm2 == null) 'مساحة القطرية في المجموعة الواحدة ⁦A_sd⁩ (مم²)',
      if (beamWidthMm == null) 'عرض الكمرة الرابطة b (مم)',
      if (effectiveDepthMm == null) 'العمق الفعال للكمرة الرابطة d (مم)',
      if (angleDeg == null) 'زاوية الأسياخ القطرية α (درجة)',
    ];
    double? qU;
    double? qCap;
    bool? qOk;
    if (qMissing.isEmpty) {
      final sinA = math.sin(angleDeg! * math.pi / 180.0);
      qU = 2.0 * diagonalSetAreaMm2! /
          (beamWidthMm! * effectiveDepthMm!) *
          (fy / gammaS) *
          sinA;
      qCap = 0.7 * math.sqrt(fcu / gammaC);
      // The direction of this comparison is the clause's, and it is easy to
      // read backwards: q_u is an UPPER LIMIT on the shear stress and not a
      // resistance, so a larger q_u makes the check harder, not easier. Nobody
      // may read qU as a capacity this design leans on - eq 6-66 is a ceiling.
      // (The page calls it the maximum shear stress, p.6-94.)
      qOk = qU <= qCap;
    }

    return CouplingBeam(
      route: route,
      ratio: ratio,
      barsPerSet: diagonalBarsPerSet,
      barsOk: barsOk,
      qU: qU,
      qCap: qCap,
      qOk: qOk,
      missing: [...missing, ...qMissing],
    );
  }
}
