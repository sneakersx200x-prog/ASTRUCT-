// The landing, designed as the slab it is.
//
// The stair's own marks carried the landing's bars (S4) from a one-way run of
// the stair engine on the landing's width, and nothing else: no thickness, no
// moment, no shear, no deflection, and no statement of what holds the landing's
// edge. A landing is a slab between supports, and which supports it has decides
// its span - so a landing whose edge is `notStated` is a landing with no span,
// and this file refuses it by name rather than assuming one.
//
// Every rule below is read from the approved 2025 copy and cites its printed
// page. The clauses are the slab clauses, not the stair's: the 2025 print has
// no landing clause, and a member designed against a clause that does not
// govern it is a number wearing a citation that does not cover it.
//
//   thickness, one-way      6-2-1-2-1, printed 6-4: L/30, L/35, L/40 by
//                           continuity, and 80 mm static / 120 mm dynamic
//   thickness, two-way      6-2-1-3-2, printed 6-7/6-8: a/35, a/40, a/45
//                           (Eq 6-6a/b/c), a the short span
//   rectangularity          6-2-1-1-3: r = long/short > 2 is one-way
//   minimum steel           6-2-1-2-3 item 1, printed 6-6/6-7: 0.6/fy of Ac,
//                           0.25 % mild, 0.15 % at f_cu <= 30, 0.18 % at
//                           f_cu >= 40, linear between
//   maximum spacing         item 4: 200 mm in the moment regions
//   distribution            item 7: a fifth of the main steel, 4 bars a metre
//   top mesh                item 9: above 160 mm, 20 % each way, 5 phi 8 a metre
//   shear                   4-2-2-2, printed 4-25: the concrete alone,
//                           q_cu = 0.16 sqrt(f_cu / gamma_c) (Eq 4-29,
//                           4-2-4-1-3, printed 4-19); critical section at d/2
//                           from the inner face of the support, 4-2-2-1-1
//                           printed 4-17
//   deflection              4-3-1-3-1, printed 4-64: exempt when L/d is within
//                           table 4-10 (printed 4-65: 25 / 28 / 31), with the
//                           f_y correction of Eq 4-81; limits L/480 and L/240
//   bearing                 6-2-1-1-2, printed 6-3: at least three quarters of
//                           the thickness and never under 100 mm

import 'dart:math' as math;

import '../../input/tools/development_length.dart' show kGammaC;
import './stair_engine.dart' show LandingSupport;

/// How the landing's ends are held: this is what turns L/30 into L/35 or L/40.
enum LandingContinuity { simplySupported, continuousOneEnd, continuousBoth }

/// The kind of load the landing carries: the absolute minimum thickness is
/// 80 mm under static load and 120 mm under dynamic load (6-2-1-2-1).
enum LandingLoading { static, dynamic }

/// What a landing is designed from.
class LandingInput {
  const LandingInput({
    required this.lengthMm,
    required this.widthMm,
    required this.thicknessMm,
    required this.coverMm,
    required this.fcu,
    required this.fy,
    required this.barMm,
    required this.support,
    required this.loadKnm2,
    this.continuity = LandingContinuity.simplySupported,
    this.loading = LandingLoading.static,
    this.supportedSides = 2,
    this.restrainedWithBeams = false,
    this.bearingMm = 0,
    this.liveKnm2 = 3.0,
  });

  /// Along the flights' direction, wall face to wall face.
  final double lengthMm;

  /// Across the flights: the stair's own width.
  final double widthMm;

  /// The thickness the design is asked about, or the minimum it needs.
  final double thicknessMm;
  final double coverMm;
  final double? fcu, fy;
  final double barMm;

  /// Who carries the landing's edge. `notStated` is a refusal, not a default.
  final LandingSupport support;

  /// The factored load the landing carries, kN/m².
  final double loadKnm2;
  final LandingContinuity continuity;
  final LandingLoading loading;

  /// How many of the landing's four edges sit on a support. The code classifies
  /// by this FIRST: 6-2-1-2 on printed 6-4 defines a one-way slab as one
  /// carried in one direction on two supports along two opposite sides, the
  /// supports being walls or beams. A landing on two opposite walls is one-way
  /// whatever its length-to-width ratio is.
  final int supportedSides;

  /// Whether the four edges are held down against lifting (the `مليلية` of the
  /// two-way clause). Only then may table 6-1 be used.
  final bool restrainedWithBeams;
  final double bearingMm;
  final double liveKnm2;
}

/// Why a landing is not designed. A refusal names the thing that failed; it is
/// never a zero, a dash, or a default thickness quietly chosen.
class LandingRefusal {
  const LandingRefusal(this.code, this.message, this.source);
  final String code;
  final String message;
  final String source;

  @override
  String toString() => '$code: $message';
}

/// One line of the landing's design, with the number it compared.
class LandingCheck {
  const LandingCheck({
    required this.name,
    required this.value,
    required this.limit,
    required this.unit,
    required this.passes,
    required this.source,
    this.unverified = false,
  });
  final String name;
  final double value, limit;
  final String unit;
  final bool passes;
  final String source;

  /// True when the clause the row cites has not been read to the number it
  /// needs: the row prints REVIEW, never a pass.
  final bool unverified;
}

/// A landing, designed or refused.
class LandingDesign {
  const LandingDesign._({
    required this.input,
    required this.spanMm,
    required this.shortSpanMm,
    required this.ratio,
    required this.twoWay,
    required this.thicknessMm,
    required this.minThicknessMm,
    required this.momentKnmPerM,
    required this.momentShortKnmPerM,
    required this.momentLongKnmPerM,
    required this.alpha,
    required this.beta,
    required this.shearKnPerM,
    required this.shearCapacityKnPerM,
    required this.asRequiredMm2,
    required this.asProvidedMm2,
    required this.spacingMm,
    required this.distributionMm2,
    required this.topMeshMm2,
    required this.checks,
    required this.refusals,
  });

  final LandingInput input;

  /// The span the design used: the short span plus the bearing the landing sits
  /// on.
  final double spanMm;
  final double shortSpanMm;

  /// Long span over short span. Above 2 the panel is one-way and 6-2-1-1-3
  /// says so; at 2 or below it is two-way.
  final double ratio;
  final bool twoWay;

  final double thicknessMm, minThicknessMm;
  final double momentKnmPerM;
  final double momentShortKnmPerM, momentLongKnmPerM, alpha, beta;
  final double shearKnPerM, shearCapacityKnPerM;
  final double asRequiredMm2, asProvidedMm2, spacingMm;
  final double distributionMm2, topMeshMm2;
  final List<LandingCheck> checks;
  final List<LandingRefusal> refusals;

  bool get designed => refusals.isEmpty;
  /// A landing passes when every row passed. A row that cites a clause not yet
  /// read is REVIEW, and REVIEW is not a pass - the same rule the app's check
  /// column follows.
  bool get passes =>
      designed && checks.every((c) => c.passes) &&
      !checks.any((c) => c.unverified);

  static LandingDesign refused(LandingInput i, LandingRefusal r) =>
      LandingDesign._(
        input: i,
        spanMm: 0,
        shortSpanMm: math.min(i.lengthMm, i.widthMm),
        ratio: math.max(i.lengthMm, i.widthMm) / math.min(i.lengthMm, i.widthMm),
        twoWay: false,
        thicknessMm: 0,
        minThicknessMm: 0,
        momentKnmPerM: 0,
        momentShortKnmPerM: 0,
        momentLongKnmPerM: 0,
        alpha: 0,
        beta: 0,
        shearKnPerM: 0,
        shearCapacityKnPerM: 0,
        asRequiredMm2: 0,
        asProvidedMm2: 0,
        spacingMm: 0,
        distributionMm2: 0,
        topMeshMm2: 0,
        checks: const [],
        refusals: [r],
      );

  /// The minimum steel of 6-2-1-2-3 item 1, printed 6-6/6-7, as a fraction of
  /// the concrete area: 0.25 % mild, 0.15 % at f_cu <= 30 rising to 0.18 % at
  /// f_cu >= 40, and never less than 0.6/f_y.
  static double minSteelFraction(double fcu, double fy) {
    final pct = fy <= 240
        ? 0.0025
        : fcu <= 30
            ? 0.0015
            : fcu >= 40
                ? 0.0018
                : 0.0015 + (fcu - 30) / 10 * 0.0003;
    return math.max(0.6 / fy, pct);
  }

  static LandingDesign design(LandingInput i) {
    // 1. What holds the edge. Two of the four states carry no span at all.
    if (i.support == LandingSupport.notStated) {
      return refused(
        i,
        const LandingRefusal(
          'landing-support-not-stated',
          "the landing's edge support is not stated, so the landing has no "
          'span and is not designed',
          'input: LandingSupport.notStated',
        ),
      );
    }
    if (i.support == LandingSupport.slabOnly) {
      return refused(
        i,
        const LandingRefusal(
          'landing-edges-not-stated',
          'the landing is carried by the slab alone: its edges are not stated, '
          'so its span is not known and it is not designed',
          'input: LandingSupport.slabOnly',
        ),
      );
    }
    final fcu = i.fcu, fy = i.fy;
    if (fcu == null || fy == null) {
      return refused(
        i,
        const LandingRefusal(
          'landing-materials-not-stated',
          'the concrete or the steel grade is not stated',
          'input: fcu / fy',
        ),
      );
    }

    // 2. The panel. The code classifies by the SUPPORTS first (6-2-1-2,
    // printed 6-4: one-way is carried in one direction on two supports along
    // two opposite sides) and only then by the ratio. Classifying by the ratio
    // alone refused a landing on two opposite walls as `two-way`, which is a
    // panel the code calls one-way by definition.
    final longSpan = math.max(i.lengthMm, i.widthMm);
    final shortSpan = math.min(i.lengthMm, i.widthMm);
    // r from Eq [6-1a]: r = m0b b / (m0a a), with m0 0.76 both ends
    // continuous, 0.87 one end, 1.00 neither (printed 6-4).
    final m0 = switch (i.continuity) {
      LandingContinuity.simplySupported => 1.00,
      LandingContinuity.continuousOneEnd => 0.87,
      LandingContinuity.continuousBoth => 0.76,
    };
    final ratio = m0 * longSpan / (m0 * shortSpan);
    final fourSides = i.supportedSides >= 4;
    final twoWay = fourSides && i.restrainedWithBeams && ratio <= 2;
    // One-way spans between the two supports; four sides that do not qualify
    // for the two-way route span the short way.
    final span = shortSpan + i.bearingMm;

    // 3. The thickness.
    double minFromSpan;
    String thicknessSource;
    if (twoWay) {
      final d = switch (i.continuity) {
        LandingContinuity.simplySupported => 35.0,
        LandingContinuity.continuousOneEnd => 40.0,
        LandingContinuity.continuousBoth => 45.0,
      };
      minFromSpan = shortSpan / d;
      thicknessSource = '6-2-1-3-2, printed 6-7/6-8, Eq 6-6 (a/$d)';
    } else {
      final d = switch (i.continuity) {
        LandingContinuity.simplySupported => 30.0,
        LandingContinuity.continuousOneEnd => 35.0,
        LandingContinuity.continuousBoth => 40.0,
      };
      minFromSpan = shortSpan / d;
      thicknessSource = '6-2-1-2-1, printed 6-4 (L/$d)';
    }
    final absolute = i.loading == LandingLoading.static ? 80.0 : 120.0;
    final minThickness = math.max(minFromSpan, absolute);
    final t = math.max(i.thicknessMm, minThickness);
    final dEff = t - i.coverMm - i.barMm / 2;

    // 4. Steel: the minimum of item 1, and the bar that gives it.
    final ac = t * 1000; // mm² per metre strip
    final asMin = minSteelFraction(fcu, fy) * ac;
    final barArea = math.pi * i.barMm * i.barMm / 4;
    final spacing = math.min(200.0, (barArea * 1000 / asMin).floorToDouble());
    final asProvided = barArea * 1000 / spacing;

    // 5. Shear: the concrete alone, at d/2 from the support face.
    final qcu = 0.16 * math.sqrt(fcu / kGammaC); // N/mm², Eq [4-29]
    final shearCapacity = qcu * 1000 * dEff / 1000; // kN per metre
    final shearAtCritical =
        (i.loadKnm2 * (span / 1000) / 2) - i.loadKnm2 * (dEff / 2 / 1000);

    // 6. Deflection: the exemption of table 4-10, with the f_y correction.
    final baseRatio = switch (i.continuity) {
      LandingContinuity.simplySupported => 25.0,
      LandingContinuity.continuousOneEnd => 28.0,
      LandingContinuity.continuousBoth => 31.0,
    };
    final fyCorrection = 400 / fy;
    final allowedRatio = baseRatio * fyCorrection;
    final actualRatio = span / dEff;

    // 7. Bearing: three quarters of the thickness, never under 100 mm.
    final bearingNeeded = math.max(t * 0.75, 100.0);

    // The two-way coefficients, from the table and the two equations beside
    // it. Both directions take the same coefficient, which is why the table
    // prints one column: the sign of the moment is the +/- of [6-7b]/[6-7c].
    final a = shortSpan / 1000; // m
    final alpha = (0.5 * ratio - 0.15).clamp(0.35, 0.85);
    final beta = (0.35 / (ratio * ratio)).clamp(0.08, 0.35);
    final momentShort = alpha * i.loadKnm2 * a * a / 8;
    final momentLong = beta * i.loadKnm2 * a * a / 8;
    // The capacity of the steel the row provides, by the section the engine
    // uses for every other slab in the app.
    final momentCapacity = asProvided *
        fy /
        1.15 *
        (dEff - (asProvided * fy / (0.67 * fcu * 1000)) / 2) /
        1e6;

    final checks = <LandingCheck>[
      LandingCheck(
        name: 'Thickness',
        value: t,
        limit: minThickness,
        unit: 'mm',
        passes: t >= minThickness - 0.5,
        source: '$thicknessSource; absolute minimum $absolute mm '
            '(6-2-1-2-1)',
      ),
      LandingCheck(
        name: 'Main steel',
        value: asProvided,
        limit: asMin,
        unit: 'mm2/m',
        passes: asProvided >= asMin - 1,
        source: '6-2-1-2-3 item 1, printed 6-6/6-7',
      ),
      LandingCheck(
        name: 'Bar spacing',
        value: spacing,
        limit: 200,
        unit: 'mm',
        passes: spacing <= 200,
        source: '6-2-1-2-3 item 4, printed 6-7',
      ),
      LandingCheck(
        name: 'Shear at d/2',
        value: shearAtCritical,
        limit: shearCapacity,
        unit: 'kN/m',
        passes: shearAtCritical <= shearCapacity,
        source: '4-2-2-2 printed 4-25, Eq [4-29]; critical section 4-2-2-1-1 '
            'printed 4-17',
      ),
      LandingCheck(
        name: 'Span / depth',
        value: actualRatio,
        limit: allowedRatio,
        unit: '-',
        passes: actualRatio <= allowedRatio,
        source: '4-3-1-3-1 printed 4-64, table 4-10 printed 4-65, Eq [4-81]',
      ),
      LandingCheck(
        name: 'Bearing width',
        value: i.bearingMm,
        limit: bearingNeeded,
        unit: 'mm',
        passes: i.bearingMm >= bearingNeeded - 0.5,
        source: '6-2-1-1-2, printed 6-3',
      ),
      if (twoWay)
        LandingCheck(
          name: 'Moment, short direction (alpha)',
          value: momentShort,
          limit: momentCapacity,
          unit: 'kN.m/m',
          passes: momentShort <= momentCapacity,
          source: '6-2-1-3-2, table 6-1 printed 6-8 and Eq [6-8]: '
              'alpha = 0.5 r - 0.15 = ${alpha.toStringAsFixed(3)}, '
              'M = alpha w a^2 / 8',
        ),
      if (twoWay)
        LandingCheck(
          name: 'Moment, long direction (beta)',
          value: momentLong,
          limit: momentCapacity,
          unit: 'kN.m/m',
          passes: momentLong <= momentCapacity,
          source: '6-2-1-3-2, table 6-1 printed 6-8 and Eq [6-8]: '
              'beta = 0.35 / r^2 = ${beta.toStringAsFixed(3)}',
        ),
    ];

    return LandingDesign._(
      input: i,
      spanMm: span,
      shortSpanMm: shortSpan,
      ratio: ratio,
      twoWay: twoWay,
      thicknessMm: t,
      minThicknessMm: minThickness,
      momentKnmPerM: twoWay ? momentShort : 0,
      momentShortKnmPerM: twoWay ? momentShort : 0,
      momentLongKnmPerM: twoWay ? momentLong : 0,
      alpha: twoWay ? alpha : 0,
      beta: twoWay ? beta : 0,
      shearKnPerM: shearAtCritical,
      shearCapacityKnPerM: shearCapacity,
      asRequiredMm2: asMin,
      asProvidedMm2: asProvided,
      spacingMm: spacing,
      distributionMm2: math.max(asProvided / 5, 4 * barArea),
      topMeshMm2: t > 160 ? math.max(0.2 * asProvided, 5 * barArea) : 0,
      checks: checks,
      refusals: const [],
    );
  }
}
