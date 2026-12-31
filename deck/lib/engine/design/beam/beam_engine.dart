import '../slab/slab_engine.dart';
import 'doubly_reinforced.dart';
import '../../input/project/element_fields.dart';
import '../../input/tools/k_limits.dart';
import '../../input/tools/stirrup_detail.dart';
import '../seismic/seismic_engine.dart';
import '../torsion/torsion_engine.dart';

// ---- beam flexure and shear, rectangular section (Beams rows 8..93) --------
// Transcribed: AN8 d = t - cov_b - d_bs - d_bb/2;
// AS8 As,min = MAX(bm_k1*sqrt(fcu)/fy, bm_k2/fy)*b*d  (bm_k1 0.225, bm_k2 1.1,
// Tables!C17/C18); AZ8 Mu,lim = K_lim*fcd*b*d_top^2/1e6;
// BL8 Q = MAX(Qu left, Qu right); BM8 qu = Q*1000/(b*d).
// Torsion is designed here now, not deferred: the block in lib/torsion_engine.dart
// carries the stress, the two limits, the closed stirrups and the extra
// longitudinal steel, each number with its source. A beam with no torsion takes
// exactly the path it took before, so no shear number moves.
//
// Boundaries, stated rather than approximated: the T-section flange branch of
// AT8 needs the effective flange width and is not migrated.

// ---- two checks the engine did not make, added because a beam that passes
// flexure and shear can still be laterally unstable or crush the concrete it
// sits on. Both are stated with their clause, and a check whose inputs are not
// held says so instead of passing quietly.

/// The lateral slenderness limit of a beam, cl 6-3-1-7, printed p.6-38.
///
/// The unbraced lateral length may not exceed MIN(40 b_c, 200 b_c^2 / d) for a
/// simply supported or continuous beam, and MIN(20 b_c, 80 b_c^2 / d) for a
/// cantilever, every length in mm. b_c is the web width and d the effective
/// depth. Which of the two terms governs is named, so a card can print the
/// number that decided it rather than a bare verdict.
class LateralSlenderness {
  const LateralSlenderness({
    required this.unbracedMm,
    required this.limitMm,
    required this.term,
    required this.cantilever,
  });

  final double unbracedMm;
  final double limitMm;

  /// '40 b_c' or '200 b_c^2/d' for a span, '20 b_c' or '80 b_c^2/d' for a
  /// cantilever: the term that produced [limitMm].
  final String term;
  final bool cantilever;

  bool get ok => unbracedMm <= limitMm;
  double get ratio => limitMm <= 0 ? double.infinity : unbracedMm / limitMm;
}

LateralSlenderness lateralSlendernessCheck({
  required double webWidthMm,
  required double effectiveDepthMm,
  required double unbracedLengthMm,
  bool cantilever = false,
}) {
  final b = webWidthMm;
  final d = effectiveDepthMm > 0 ? effectiveDepthMm : 0.0;
  // cl. 6-3-1-7, printed p.6-38: MIN(40 b, 200 b^2/d) for a simply supported or
  // continuous beam and MIN(20 b, 80 b^2/d) for a cantilever held against side
  // sway at its support - half the span's limit on both terms, and only for
  // that cantilever. The names carry `limit` so the ledger can see the numbers.
  final limitFirst = cantilever ? 20 * b : 40 * b;
  // b^2/d is unbounded as d goes to zero, so a missing depth leaves the width
  // term as the limit rather than dividing by it.
  const limitBarsSpan = 200;
  const limitBarsCantilever = 80;
  final limitSecond = d > 0
      ? (cantilever
            ? limitBarsCantilever * b * b / d
            : limitBarsSpan * b * b / d)
      : double.infinity;
  final limit = minOf2(limitFirst, limitSecond);
  final term = limit == limitFirst
      ? (cantilever ? '20 b_c' : '40 b_c')
      : (cantilever ? '80 b_c^2/d' : '200 b_c^2/d');
  return LateralSlenderness(
    unbracedMm: unbracedLengthMm,
    limitMm: limit,
    term: term,
    cantilever: cantilever,
  );
}

/// Bearing at a support, cl 4-2-4-1.
///
/// The ultimate bearing is 0.67 A1 (f_cu / gamma_c), multiplied by
/// sqrt(A2/A1) capped at 2 where the resisting area A2 below the loaded area A1
/// is larger, the load spreading at 1 vertical to 2 horizontal (figure 4-3).
/// A2 is only used when the caller holds it: an area nobody measured is not
/// invented, and the factor is 1.00 then, which is the conservative side.
class BearingAtSupport {
  const BearingAtSupport({
    required this.loadedAreaMm2,
    required this.resistingAreaMm2,
    required this.areaFactor,
    required this.capacityKN,
    required this.reactionKN,
  });

  final double loadedAreaMm2;
  final double resistingAreaMm2;
  final double areaFactor;
  final double capacityKN;
  final double reactionKN;

  bool get ok => reactionKN <= capacityKN;
  double get ratio =>
      capacityKN <= 0 ? double.infinity : reactionKN / capacityKN;
}

BearingAtSupport bearingAtSupport({
  required double reactionKN,
  required double fcu,
  required double bearingLengthMm,
  required double beamWidthMm,
  double resistingAreaMm2 = 0,
  double gammaC = 1.5,
}) {
  final a1 = beamWidthMm * bearingLengthMm;
  final factor = resistingAreaMm2 > a1 && a1 > 0
      ? minOf2(sqrtOf(resistingAreaMm2 / a1), 2.0)
      : 1.0;
  final capacityKN = 0.67 * a1 * (fcu / gammaC) * factor / 1000;
  return BearingAtSupport(
    loadedAreaMm2: a1,
    resistingAreaMm2: resistingAreaMm2 > a1 ? resistingAreaMm2 : a1,
    areaFactor: factor,
    capacityKN: capacityKN,
    reactionKN: reactionKN,
  );
}

class BeamResult {
  const BeamResult(
    this.dBottom,
    this.dTop,
    this.asMinTotalMm2,
    this.asMinTopMm2,
    this.asNegFlexMm2,
    this.asPos,
    this.asNegLeft,
    this.asNegRight,
    this.muLimTop,
    this.muLimBottom,
    this.muTop,
    this.muBottom,
    this.q,
    this.qcu,
    this.qBoundary,
    this.asBoundary,
    this.sSupport,
    this.sCalc,
    this.sMax,
    this.asv,
    this.asvReq,
    this.count,
    this.linkBarLength,
    this.stirrupKg,
    this.qUmax,
    this.tie,
    this.legs, [
    this.torsion,
    this.lateral,
    this.bearing,
    this.review,
    this.flangeConditions = const [],
    this.sideBarsPerFace = 0,
    this.sideBarDiaMm = 0,
    this.flangeSteelLine,
    this.unbracedNote,
    this.seismicStirrups,
    this.supportWidthAssumed = false,
    this.supportWidthMm = 0,
    this.asPrimePos = 0,
    this.asPrimeNegLeft = 0,
    this.asPrimeNegRight = 0,
    this.doublyNote = '',
    this.doublyTopOk = false,
    this.doublyBottomOk = false,
    this.compressionStirrupLimitMm = 0,
    this.steelLimitMm2 = 0,
    this.steelProvidedMm2 = 0,
    this.sideBarLine,
    this.sideBarFromSpacing = 0,
    this.sideBarFromArea = 0,
    this.sideBarAreaRequiredMm2 = 0,
    this.sideBarGoverns = '',

    /// cl 6-8-2-3-1 is written for a beam of a ductile frame, and its items are
    /// a requirement on that beam and on nothing else. Carried on the result so
    /// the check row can say NOT APPLICABLE on every other beam instead of
    /// judging one against a clause that does not govern it.
    this.ductileFrameBeam = false,
  ]);
  final double dBottom, dTop, asMinTotalMm2, asPos, asNegLeft, asNegRight;

  /// The clause's minimum on the hogging face, mm2, and the steel the moment
  /// alone needs there. Both are carried so the card can print the floor and,
  /// when the floor is what the steel is, the number it replaced: a row that
  /// showed only the steel would hide which of the two governed.
  final double asMinTopMm2, asNegFlexMm2;

  /// The moment the section can take at each face, at the lever arm its own
  /// steel leaves. They are different numbers - the top steel sits lower in the
  /// section than the bottom steel, so dT is larger than dB - and a sagging
  /// moment is carried on the bottom face, a hogging one on the top. Comparing
  /// a sagging moment against [muLimTop] accepted a 350 mm web for a moment its
  /// bottom face could not carry.
  final double muLimTop, muLimBottom, q, qcu;

  /// The moments the section is asked to carry, on the face that carries them:
  /// [muBottom] is the sagging moment and [muTop] the larger of the two hogging
  /// moments. They were not on this result at all, which is why [flexureOk] had
  /// nothing to compare and degenerated into "the limit exists".
  final double muTop, muBottom;
  final String qBoundary, asBoundary;
  final double sCalc, sMax, asv, stirrupKg;

  /// The stirrup spacing at the support, the shear steel it needs and the
  /// number of links. Null when the section could not be designed. A zero here
  /// reads as a designed section - "0 links at the support" - and a number that
  /// is not a design must not be printable as one.
  final double? sSupport;
  final double? asvReq;
  final double? count;

  /// The developed length of ONE stirrup bar: the perimeter of the link plus
  /// its two hooks, in metres. It is not a development length and it has no
  /// anchorage meaning; it is only ever multiplied by the count and the bar
  /// weight. Named for what it is so nothing downstream can read it as Ld.
  final double linkBarLength;

  /// Eq 4-27: the ceiling on the shear stress a section may carry at all,
  /// MIN(0.70 sqrt(fcu/gamma_c), 4.4) N/mm2. Above it the concrete itself is
  /// the failure and no stirrup spacing saves the section, so the design stops
  /// instead of printing an s under a green tick.
  final double qUmax;

  /// True only for a beam of a frame stated as seismic and detailed to adequate
  /// ductility: the two conditions cl 6-8-2-3-1 is written for.
  final bool ductileFrameBeam;

  /// The closed tie as a detail: the same object the column screen draws, and
  /// the same one [linkBarLength] and [stirrupKg] are read off, so the drawing
  /// and the weight cannot disagree.
  final StirrupDetail tie;

  /// How many legs the tie has. The closed tie is the outer two; a four-legged
  /// tie has inner legs whose steel CF8 does not carry, and the detail says so
  /// rather than adding a weight his sheet does not have.
  final double legs;

  /// Which of the numbers the spacing at the support is the smallest of set it:
  /// 'shear', 'maximum', 'minimum', 'compression' or 'torsion'.
  ///
  /// The spacing is the smallest of four numbers - what the shear asks for, the
  /// 15-diameter limit over the compression bars, the torsion's own spacing, and
  /// the clause maximum - and the row used to print only the spacing and the
  /// maximum. Three different meanings printed identically there: the maximum
  /// governing with the shear asking three times as much, the shear's own
  /// requirement governing inside the maximum, and a beam whose concrete alone
  /// carries the shear, where [sCalc] is the guard 9999 and no spacing is asked
  /// for at all. A reader cannot tell those apart from "200 / 200", and the
  /// first reads as a requirement sitting exactly on its limit.
  String get stirrupGovernor {
    final bool cracked = q > qcu;
    final double asked = cracked ? sCalc : double.infinity;
    final double compression =
        compressionStirrupLimitMm > 0 ? compressionStirrupLimitMm : double.infinity;
    final double torsionSpacing = torsion?.steel?.spacingMm ?? double.infinity;
    if (torsionSpacing < asked && torsionSpacing < compression && torsionSpacing < sMax) {
      return 'torsion';
    }
    if (compression < asked && compression < sMax) return 'compression';
    if (!cracked) return 'minimum';
    if (asked < sMax) return 'shear';
    return 'maximum';
  }

  /// [stirrupGovernor] in words, with the requirement printed beside the
  /// maximum so a reader sees which of the two set the spacing.
  String get stirrupSpacingLine {
    final String cap = sMax.toStringAsFixed(0);
    final double asked = q > qcu ? sCalc : double.infinity;
    final double compression = compressionStirrupLimitMm;
    final double torsionSpacing = torsion?.steel?.spacingMm ?? double.infinity;
    switch (stirrupGovernor) {
      case 'torsion':
        return 'the torsion spacing ${torsionSpacing.toStringAsFixed(0)} mm governs '
            '(cl 4-2-3-3), inside the $cap mm maximum';
      case 'compression':
        return 'the ${compression.toStringAsFixed(0)} mm limit over the compression '
            'bars governs (p.4-9 item 2), inside the $cap mm maximum';
      case 'minimum':
        return 'minimum shear reinforcement at the maximum spacing, $cap mm '
            '(cl 4-2-2-1-6-و): the concrete alone carries the shear, so the shear '
            'asks for no spacing at all';
      case 'shear':
        return 'the shear asks ${asked.toStringAsFixed(0)} mm and that governs, '
            'inside the $cap mm maximum (cl 4-2-2-1-6-و)';
      default:
        return 'the shear asks ${asked.toStringAsFixed(0)} mm, and the $cap mm '
            'maximum (cl 4-2-2-1-6-و) governs: '
            '${(asked / sMax).toStringAsFixed(1)} times closer than the shear needs';
    }
  }

  /// Why this row has no design, or null when it has one. A review is not a
  /// warning: it says the numbers on the row are not a design and nothing on
  /// it may be used. It exists because the engine used to answer a path it
  /// could not design with zeroes - a beam with torsion whose design came back
  /// empty printed "0 links at the support" as if that were a result.
  final String? review;

  /// The conditions of cl 6-3-1-9 this beam was designed against, each with
  /// its clause and whether it holds. Empty when the beam has no flange.
  final List<FlangeCondition> flangeConditions;

  /// cl 6-3-1-9 (5)/(6): side bars per face on a beam deeper than 600 mm, and
  /// the diameter the clause's own expression gives.
  final int sideBarsPerFace;
  final double sideBarDiaMm;

  /// The two counts the clause gives for the same bars, and the sentence that
  /// prints both: the spacing is a limit on how far apart the bars may sit, the
  /// 8 per cent is a limit on how little steel they may be, and a row that
  /// showed only one of them hid the other. [sideBarLine] is null when the beam
  /// is shallow enough for neither.
  final String? sideBarLine;
  final int sideBarFromSpacing;
  final int sideBarFromArea;
  final double sideBarAreaRequiredMm2;
  final String sideBarGoverns;

  /// cl 6-3-1-9 (2): the top steel across the flange, as a schedule line. It is
  /// not part of the beam's longitudinal steel and carries its own mark.
  final String? flangeSteelLine;

  /// cl 6-8-2-2-2: the critical-region spacing limits, or null when the engine
  /// was not told the beam is seismic or was not given a dimension they need.
  final SeismicStirrupLimits? seismicStirrups;

  /// The sentence that says the unbraced length was a stand-in, or null when it
  /// was held.
  final String? unbracedNote;

  /// The torsion design for this section, when the beam carries torsion. Null
  /// for a beam with none, and then every number above is the shear-only one.
  final TorsionDesign? torsion;

  /// cl 6-3-1-7, when the caller held the unbraced lateral length. Null means
  /// it was not held, and [lateralLine] then says so rather than passing.
  final LateralSlenderness? lateral;

  /// cl 4-2-4-1, when the caller held the support width. Null means it was not
  /// held, and [bearingLine] says so.
  final BearingAtSupport? bearing;

  /// True when the width the bearing check ran on was not entered and the
  /// column's width stood in for it: the row reads REVIEW, never PASS.
  final bool supportWidthAssumed;

  /// The width the check ran on, mm. 0 when there was none.
  final double supportWidthMm;

  /// cl 4-2-1-2-4-د, printed p.4-8: the compression steel the clause's
  /// equations ask for at each face, mm2. Zero on a face whose moment is under
  /// the singly reinforced limit, which is the face the clause does not reach.
  final double asPrimePos, asPrimeNegLeft, asPrimeNegRight;

  /// What each p.4-9 condition did, with its clause and page, one line each.
  /// Empty when no face needed compression steel.
  final String doublyNote;

  /// Whether the clause's conditions hold at the face that carries compression
  /// steel: the strain delivers f_y/γ_s (item 1, unless waived) and the
  /// compression steel sits inside the section. False on a face the clause
  /// refuses, and then [flexureOk] does not lean on it.
  final bool doublyTopOk, doublyBottomOk;

  /// p.4-9 item 2: 15 diameters of the compressed bar, the closest the stirrups
  /// over compression steel may be. 0 when no face carries compression steel.
  final double compressionStirrupLimitMm;

  /// The steel the section can hold and still be built - 4 per cent of the
  /// gross section across both faces - and the steel this design asks for.
  /// [steelFits] is whether the design is buildable at all; past it the answer
  /// is a bigger section, not more steel.
  final double steelLimitMm2, steelProvidedMm2;

  /// Whether the compression steel is what carries a moment over the singly
  /// reinforced limit at each face. A face is OK when its own moment is inside
  /// the limit, or when the clause's compression steel was designed and its
  /// conditions hold.
  bool get insideBalancedLimit =>
      (muTop <= muLimTop || doublyTopOk) &&
      (muBottom <= muLimBottom || doublyBottomOk);

  /// Whether the bars this design asks for fit in the section it designed.
  bool get steelFits =>
      steelLimitMm2 <= 0 || steelProvidedMm2 <= steelLimitMm2 + 1e-9;

  /// A section fails in shear only over q_umax, Eq [4-27]: that is where no
  /// spacing exists to design. Concrete that cannot carry the shear alone is a
  /// beam with stirrups, which is the false failure the verification tab was
  /// printing, waiting here for the first caller to show it on a screen.
  /// Shear is two questions, and they used to be one expression written twice:
  /// whether the section can carry the stress at all (Eq 4-27, q_umax) and
  /// whether the concrete and the stirrups together carry it (q_cu). With both
  /// reading q_umax, nothing asked the second one.
  bool get sectionOk => q <= qUmax;
  bool get shearOk => q <= qcu;

  /// False when a steel area came out infinite: [flexureAs] returns infinity
  /// when the discriminant runs out, which is what a moment past the section
  /// carries does. A spacing derived from it is zero, and a bar every zero
  /// millimetres is an instruction, not a number.
  bool get steelFinite =>
      asPos.isFinite &&
      asNegLeft.isFinite &&
      asNegRight.isFinite &&
      asMinTotalMm2.isFinite;
  bool get lateralOk => lateral?.ok ?? false;
  bool get bearingOk => !supportWidthAssumed && (bearing?.ok ?? false);

  /// What the lateral slenderness check says, in words, including when it was
  /// not evaluated and why.
  String get lateralLine {
    final l = lateral;
    if (l == null) {
      return 'not checked: the unbraced lateral length is not held '
          '(cl 6-3-1-7, p.6-38)';
    }
    final span = l.cantilever ? 'a cantilever' : 'a span';
    final head = l.ok ? 'PASS' : 'FAIL';
    final tail = l.ok
        ? 'laterally restrained within the clause limit'
        : 'over the clause limit, so the compression zone needs a lateral '
              'support the beam does not have';
    return '$head | unbraced ${l.unbracedMm.toStringAsFixed(0)} mm against '
        '${l.limitMm.toStringAsFixed(0)} mm = ${l.term} for $span '
        '(cl 6-3-1-7, p.6-38): $tail';
  }

  /// What the bearing check says, in words, including when it was not
  /// evaluated and why.
  String get bearingLine {
    final b = bearing;
    if (b == null) {
      return 'not checked: ${kBeamSupportWidthMm.labelEn} '
          '(${kBeamSupportWidthMm.unit}) is not entered '
          '(cl 4-2-4-1)';
    }
    // A row standing on an assumed width is a REVIEW even when the comparison
    // inside it holds: the number is the app's, not the engineer's.
    final head = b.ok ? (supportWidthAssumed ? 'REVIEW' : 'PASS') : 'FAIL';
    final area = b.areaFactor > 1.0
        ? 'area factor ${b.areaFactor.toStringAsFixed(2)} from A2/A1'
        : 'no area increase taken: A2 is not held';
    final tail = b.ok
        ? 'the concrete under the support carries it'
        : 'the concrete under the support is over its bearing capacity';
    final assumed = supportWidthAssumed
        ? ', on ${supportWidthMm.toStringAsFixed(0)} mm assumed from the '
              'column: set ${kBeamSupportWidthMm.labelEn} '
              '(${kBeamSupportWidthMm.unit}) to settle it'
        : '';
    return '$head | ${b.reactionKN.toStringAsFixed(1)} kN against '
        '${b.capacityKN.toStringAsFixed(1)} kN = 0.67 x '
        '${b.loadedAreaMm2.toStringAsFixed(0)} mm2 x f_cu/gamma_c '
        '(cl 4-2-4-1), $area: $tail$assumed';
  }
}

/// The sentence a row carries when it holds torsion the engine could not
/// design. One copy, read by the engine, the screen and the report: a second
/// copy would be a second source for the same verdict.
String? torsionReviewLine({
  required double? torsionKnm,
  TorsionDesign? torsion,
}) {
  // Only a REVIEW belongs in the review slot: a beam whose steel does not fit
  // is a bigger fact than a torque nobody entered, and the first version of
  // this change put the torsion note there and pushed it out.
  if (torsionKnm == null || torsionKnm == 0) return null;
  if (torsion?.steel != null) return null;
  return 'REVIEW | torsion: the beam carries '
      '${torsionKnm.toStringAsFixed(1)} kNm and no torsion steel was '
      'designed. No stirrup spacing is designed for this section, and the '
      'shear links on this row are not a design (torsion, cl 4-2-3, p.4-43)';
}

/// What the row says about the torque itself, in the three states.
///
/// Empty when a torque is entered and designed: a designed torsion needs no
/// sentence. `torsionKnm <= 0` used to return null for "not entered" and
/// "stated zero" together, so a beam carrying a cantilever's real torsion read
/// exactly like a beam without any.
String torsionStateLine({required double? torsionKnm}) {
  switch (torsionStateOf(torsionKnm: torsionKnm)) {
    case TorsionState.notEntered:
      // A torque of `NaN` read here as a torque somebody stated, and this
      // function answered it with the empty string: the page said nothing at
      // all about torsion, which is the one outcome a reader cannot see.
      return 'NOT ENTERED | torsion: no torque is entered for this beam, so the '
          'design carries no torsion steel and claims none (cl 4-2-3, p.4-43)';
    case TorsionState.statedZero:
      return 'STATED | torsion: 0.0 kNm, stated for this beam. No torsion steel '
          'is designed, and the zero is his statement, not an absence';
    case TorsionState.stated:
      return '';
  }
}

String? _firstUnmet(List<FlangeCondition> c, {bool skipThinFlange = false}) {
  for (final x in c) {
    if (x.met == true) continue;
    // A flange under half the web is not a condition left unmet: the design
    // has already fallen back to the rectangle, and a rectangle is a design.
    if (skipThinFlange && x.clause.endsWith('(4)')) continue;
    return 'REVIEW | ${x.clause}: ${x.text}';
  }
  return null;
}

/// One of the conditions cl 6-3-1-9 puts on a T or L beam before the flange
/// may be counted on. [met] is true when the condition holds, false when it
/// does not, and null when the engine was not given what it needs to say -
/// which is not the same as holding.
class FlangeCondition {
  const FlangeCondition({
    required this.clause,
    required this.met,
    required this.text,
  });
  final String clause;
  final bool? met;
  final String text;
}

/// cl 6-8-2-2-2, printed pp.6-83 and 6-84 (heading, (أ) and (ب) on ٦-٨٣;
/// (ج) to (هـ) on ٦-٨٤): in a seismic beam the first link sits 50 mm
/// from the face of the support, and the links in the critical region are no
/// further apart than the least of h/4, 8 × the smallest longitudinal bar, 24 ×
/// the link diameter and 200 mm; over the rest of the span, no more than the
/// lesser of h/2 and 200 mm.
///
/// A null here is a number the engine does not have - a dimension it was not
/// given, or a beam whose frame nobody stated. A zero would read as "no links
/// needed", which is the opposite of what the clause asks, and a guessed
/// dimension is a spacing nobody can check.
/// One line of the seismic stirrup table: what the clause asks, the number for
/// this beam, and the clause and page it is printed on. The source is a field,
/// not a comment, because a table without one turns into an opinion.
class SeismicStirrupRow {
  const SeismicStirrupRow({
    required this.requirement,
    required this.value,
    required this.source,
  });

  final String requirement;

  /// The number with its unit, or 'not applicable' with the reason.
  final String value;

  /// The clause and the printed page, e.g. 'cl 6-8-2-2-2 (د), p.6-84'.
  final String source;
}

class SeismicStirrupLimits {
  const SeismicStirrupLimits({
    required this.endMm,
    required this.midMm,
    required this.governing,
    required this.note,
    this.table = const [],
  });

  /// The first link's distance from the face of the support, mm. The clause
  /// prints it as a number, not as a limit: 50 mm.
  static const double firstFromFaceMm = 50;

  final double? endMm;
  final double? midMm;

  /// Which of the four terms set [endMm], by the clause's own names.
  final String? governing;

  /// One row per requirement the clause sets, each with the clause and page it
  /// is printed on. A requirement that does not apply to this grade carries
  /// 'not applicable' rather than a number, so a reader can see the difference
  /// between a rule that is met and a rule that does not exist here.
  final List<SeismicStirrupRow> table;

  /// Why the numbers are absent, or what they are. Never empty.
  final String note;

  bool get computed => endMm != null && midMm != null;
}

SeismicStirrupLimits seismicStirrupLimits({
  required bool? seismic,
  required DuctilityLevel? ductility,
  required double fyMpa,
  required double depthMm,
  required double smallestLongitudinalMm,
  required double stirrupMm,
}) {
  if (seismic == null) {
    return const SeismicStirrupLimits(
      endMm: null,
      midMm: null,
      governing: null,
      note:
          'cl 6-8-2-2-2: the beam is not stated as part of a seismic frame, so '
          'the critical-region spacing is not claimed. Stating it is what '
          'brings the check in.',
    );
  }
  if (!seismic) {
    return const SeismicStirrupLimits(
      endMm: null,
      midMm: null,
      governing: null,
      note:
          'cl 6-8-2-2-2: not a seismic beam, so the critical-region spacing '
          'does not apply. The ordinary shear spacing is the one on the row.',
    );
  }
  if (depthMm <= 0 || smallestLongitudinalMm <= 0 || stirrupMm <= 0) {
    final missing = <String>[
      if (depthMm <= 0) 'h',
      if (smallestLongitudinalMm <= 0) 'smallest longitudinal diameter',
      if (stirrupMm <= 0) 'link diameter',
    ].join(', ');
    return SeismicStirrupLimits(
      endMm: null,
      midMm: null,
      governing: null,
      note:
          'cl 6-8-2-2-2: needs $missing, which the section did not hold. No '
          'spacing is printed rather than a spacing with a guessed term in it.',
    );
  }
  if (ductility == null) {
    return const SeismicStirrupLimits(
      endMm: null,
      midMm: null,
      governing: null,
      note:
          'the beam is stated as seismic, but the frame ductility grade is not '
          'stated: cl 6-8-2-2-2 (limited) caps the critical region at 200 mm '
          'and cl 6-8-2-3-1 (adequate) at 150 mm, and the engine will not pick '
          'one of two clauses for the reader.',
    );
  }
  if (ductility == DuctilityLevel.belowLimited) {
    return const SeismicStirrupLimits(
      endMm: null,
      midMm: null,
      governing: null,
      note:
          'the frame is detailed below limited ductility, so neither beam '
          'clause applies: cl 6-8-2-2-2 is written for limited ductility '
          'frames and cl 6-8-2-3-1 for adequate ones. The ordinary shear '
          'spacing is the one on the row.',
    );
  }

  // The two grades differ in four places, and only one of them is a cap:
  //
  //   limited, cl 6-8-2-2-2 (د), p.6-84: h/4, 8 d_b, 24 d_s, 200 mm
  //   adequate, cl 6-8-2-3-1 (ه), p.6-86: h/4, 8 d_b at f_y 420 or 6 d_b at
  //                                         f_y 500, 24 d_s, 150 mm
  //
  // The f_y split is the one that runs the other way: at f_y 500 the adequate
  // clause allows 6 d_b where the limited clause keeps 8 d_b, so adequate is
  // the wider rule there while it is the tighter one on the cap. A table that
  // says 'adequate is always stricter' is wrong at 500.
  final adequate = ductility == DuctilityLevel.adequate;
  final quarter = depthMm / 4;
  final barTerm = adequate && fyMpa >= 500
      ? 6 * smallestLongitudinalMm
      : 8 * smallestLongitudinalMm;
  final barTermName = adequate && fyMpa >= 500 ? '6 d_b' : '8 d_b';
  final twentyFourLinks = 24 * stirrupMm;
  final cap = adequate ? 150.0 : 200.0;
  final terms = <String, double>{
    'h/4': quarter,
    barTermName: barTerm,
    '24 d_s': twentyFourLinks,
    '${cap.toStringAsFixed(0)} mm': cap,
  };
  var governing = 'h/4';
  var end = quarter;
  for (final e in terms.entries) {
    if (e.value < end) {
      end = e.value;
      governing = e.key;
    }
  }
  final mid = depthMm / 2 < 200.0 ? depthMm / 2 : 200.0;
  final clause = adequate ? '6-8-2-3-1' : '6-8-2-2-2';
  final page = adequate ? '6-86' : '6-84';
  return SeismicStirrupLimits(
    endMm: end,
    midMm: mid,
    governing: governing,
    note:
        'cl $clause, p.$page: first link 50 mm from the face of the support; '
        'critical region <= ${end.toStringAsFixed(0)} mm (set by $governing, '
        'the least of h/4, $barTermName, 24 d_s and ${cap.toStringAsFixed(0)}); '
        'rest of the span <= ${mid.toStringAsFixed(0)} mm (the lesser of h/2 '
        'and 200).',
    table: [
      SeismicStirrupRow(
        requirement: 'first link from the face of the support',
        value: '${SeismicStirrupLimits.firstFromFaceMm.toStringAsFixed(0)} mm',
        source: 'cl $clause ${adequate ? '(ه)' : '(د)'}, p.$page',
      ),
      SeismicStirrupRow(
        requirement: 'critical-region link spacing, the least of',
        value:
            'h/4 = ${quarter.toStringAsFixed(0)}, $barTermName = '
            '${barTerm.toStringAsFixed(0)}, 24 d_s = '
            '${twentyFourLinks.toStringAsFixed(0)}, cap '
            '${cap.toStringAsFixed(0)} -> ${end.toStringAsFixed(0)} mm',
        source: 'cl $clause ${adequate ? '(ه)' : '(د)'}, p.$page',
      ),
      SeismicStirrupRow(
        requirement: 'link spacing over the rest of the span',
        value: 'the lesser of h/2 and 200 -> ${mid.toStringAsFixed(0)} mm',
        source: 'cl $clause ${adequate ? '(و)' : '(ه)'}, p.$page',
      ),
      SeismicStirrupRow(
        requirement: 'concrete shear resistance in the critical region',
        value: adequate
            ? 'neglected: the shear is carried by the links alone'
            : 'counted, as the ordinary shear check does',
        source: adequate
            ? 'cl 6-8-2-3-1 (د), p.6-86'
            : 'cl 6-8-2-2-2 (ج), p.6-84 sets the design shear from the '
                  'probable moments at both hinges; it does not say to '
                  'neglect the concrete, and the engine has no probable '
                  'moments to start from',
      ),
      SeismicStirrupRow(
        requirement: 'beam width and depth',
        value: adequate
            ? 'b >= 300 mm, h >= 250 mm'
            : 'not applicable: the clause sets no minimum section',
        source: adequate
            ? 'cl 6-8-2-3-1 (أ), p.6-86'
            : 'cl 6-8-2-2-2, pp.6-83 and 6-84',
      ),
      SeismicStirrupRow(
        requirement: 'laps',
        value: adequate
            ? 'all laps on a tension basis; links in the lap at the lesser of '
                  'h/4 and 100 mm; no lap inside the beam-column connection or '
                  'the critical regions'
            : 'not applicable: the clause sets no lap rule',
        source: adequate
            ? 'cl 6-8-2-3-1 (ج), p.6-86'
            : 'cl 6-8-2-2-2, pp.6-83 and 6-84',
      ),
      // The line below is the one that keeps getting reapplied to beams. It is
      // a column rule: cl 6-8-2-2-3 (أ), p.6-84 takes s0 from half the smallest
      // section dimension, and no beam clause does. It is printed here, as a
      // row that says it does not apply, so that the next reader sees the
      // difference instead of re-deriving the confusion.
      SeismicStirrupRow(
        requirement: 'half the smallest section dimension',
        value:
            'not applicable: this is a column rule, cl 6-8-2-2-3(a), '
            'p.6-84; it does not apply to beams',
        source: 'cl 6-8-2-2-3 (أ), p.6-84',
      ),
    ],
  );
}

/// cl 4-2-1-2-4-ج, ص.4-10: the percentage floor on the actual concrete
/// section. The clause gives it per steel: 0.25 percent for mild steel, and for
/// deformed steel 0.15 percent at f_cu <= 30 N/mm2, 0.18 percent at f_cu >= 40,
/// and a straight line between the two.
///
/// mildSteel null is the caller not having said which steel this beam is. The
/// clause has no third percentage for an unknown steel, so the mild figure is
/// taken: it is the larger of the two, and the note says it is a stand-in
/// rather than an answer (a beam designed as mild is heavier, never lighter).
double beamMinSteelPercent(double fcu, {bool? mildSteel}) {
  if (mildSteel == null || mildSteel) return 0.25;
  if (fcu <= 30) return 0.15;
  if (fcu >= 40) return 0.18;
  return 0.15 + (fcu - 30) / 10 * (0.18 - 0.15);
}

/// The actual concrete area A_c the percentage floor is taken on. It is the
/// rectangle b x h plus the slab overhang when the flange is held and wider
/// than the web. This is the correction: the engine took b·d, which is the
/// area the steel acts on, not the area the concrete has.
double beamConcreteAreaMm2({
  required double widthMm,
  required double depthMm,
  double flangeWidthMm = 0,
  double flangeThicknessMm = 0,
}) {
  final web = widthMm * depthMm;
  if (flangeWidthMm <= widthMm || flangeThicknessMm <= 0) return web;
  return web + (flangeWidthMm - widthMm) * flangeThicknessMm;
}

/// The minimum steel of cl 4-2-1-2-4-ج, all three parts of it, kept separate
/// so that a test can say which part it is checking:
///
///  1. mu_min = max(0.225 sqrt(f_cu) / f_y, 1.1 / f_y), on b·d. The root is
///     over f_cu alone, not over the ratio.
///  2. where the computed ratio mu = As/(b·d) is below mu_min, the ratio taken
///     is mu + 0.30 percent, and that result does not exceed mu_min itself.
///  3. the percentage floor of [beamMinSteelPercent], on A_c, not on b·d.
///
/// Part 2 is a cap, and it is written as the print writes it. At every f_cu and
/// f_y the app designs for, 0.30 percent is larger than mu_min (mu_min is 0.281
/// percent at f_cu 25 / f_y 400 and 0.225 percent at f_cu 25 / f_y 500), so the
/// cap binds and the ratio floor is mu_min·b·d. The test says so in the open
/// instead of leaving a term nobody can see working.
class BeamMinSteel {
  const BeamMinSteel({
    required this.mm2,
    required this.ratioFloorMm2,
    required this.percentFloorMm2,
    required this.muMin,
    required this.mu,
    required this.percent,
    required this.acMm2,
    required this.governing,
    required this.note,
  });

  final double mm2, ratioFloorMm2, percentFloorMm2, muMin, mu, percent, acMm2;
  final String governing;
  final String note;
}

BeamMinSteel beamAsMinMm2({
  required double widthMm,
  required double effectiveDepthMm,
  required double depthMm,
  required double fcu,
  required double fy,
  required double asFlexMm2,
  double flangeWidthMm = 0,
  double flangeThicknessMm = 0,
  bool? mildSteel,
}) {
  final bd = widthMm * effectiveDepthMm;
  final muMin = maxOf2(0.225 * sqrtOf(fcu) / fy, 1.1 / fy);
  final mu = bd <= 0 ? 0.0 : asFlexMm2 / bd;
  // Part 2, as the print writes it: where the computed ratio is below mu_min
  // the ratio taken is the computed increased by 30 per cent OF ITSELF, and the
  // result does not pass mu_min. It is relative, not an addition of 0.30
  // percentage points: 0.30 points is above mu_min at every f_cu and f_y the
  // app designs for, so the cap would bind on every beam and the floor would be
  // mu_min b d everywhere - more steel than the clause asks on every lightly
  // reinforced beam, in a number that looks like a minimum. Above mu_min the clause's floor is mu_min·b·d and the
  // flexure is already larger, so this floor stays the clause's number and is
  // not restated as the flexural steel.
  final ratio = mu < muMin ? minOf2(1.30 * mu, muMin) : muMin;
  final ratioFloorMm2 = ratio * bd;
  final acMm2 = beamConcreteAreaMm2(
    widthMm: widthMm,
    depthMm: depthMm,
    flangeWidthMm: flangeWidthMm,
    flangeThicknessMm: flangeThicknessMm,
  );
  final percent = beamMinSteelPercent(fcu, mildSteel: mildSteel);
  final percentFloorMm2 = percent / 100 * acMm2;
  final ratioGoverns = ratioFloorMm2 >= percentFloorMm2;
  final mm2 = ratioGoverns ? ratioFloorMm2 : percentFloorMm2;
  final steelWord = mildSteel == null
      ? 'steel not said, so the mild 0.25 percent stands in for it'
      : mildSteel
      ? 'mild steel, 0.25 percent'
      : 'deformed steel, $percent percent at f_cu $fcu';
  return BeamMinSteel(
    mm2: mm2,
    ratioFloorMm2: ratioFloorMm2,
    percentFloorMm2: percentFloorMm2,
    muMin: muMin,
    mu: mu,
    percent: percent,
    acMm2: acMm2,
    governing: ratioGoverns ? 'mu_min b d' : 'percentage of A_c',
    note:
        '\u2066cl\u2069 4-2-1-2-4-ج: ${mm2.toStringAsFixed(0)} \u2066mm2\u2069, \u2066set\u2069 \u2066by\u2069 '
        '${ratioGoverns ? "mu_min b·d" : "the percentage floor"}: '
        'mu_min ${(muMin * 100).toStringAsFixed(3)} percent of b·d '
        '(${ratioFloorMm2.toStringAsFixed(0)} mm2) against $steelWord of A_c '
        '${acMm2.toStringAsFixed(0)} mm2 (${percentFloorMm2.toStringAsFixed(0)} mm2)',
  );
}

BeamResult designBeam({
  required double width,
  required double depth,
  required double fcu,
  required double fy,
  required double cover,
  required double bottomBar,
  required double topBar,
  required double stirrup,
  required double muPos,
  required double muNegLeft,
  required double muNegRight,
  required double qSupport,
  double flangeWidth = 0,

  /// The effective flange width cl 6-3-1-8/6-3-1-9 allows for this line, from
  /// lib/flange_width.dart. Zero means the limit was not computed, and then a
  /// width entered by hand is not used: a flange the engine cannot bound is
  /// not a flange it will design on.
  double flangeLimitMm = 0,

  /// The frame's ductility grade, from the seismic project. Null means it was
  /// not stated, and then a beam stated as seismic gets no critical-region
  /// spacing rather than the limited grade's: cl 6-8-2-2-2 and cl 6-8-2-3-1
  /// ask for different numbers, and the engine does not choose between two
  /// clauses on the reader's behalf.
  DuctilityLevel? ductility,

  /// The flange (slab) thickness over this beam, mm. 0 means it was not held,
  /// and then the conditions of cl 6-3-1-9 that need it are not claimed.
  double flangeThicknessMm = 0,
  /// The torque this beam carries, kNm. **Null is "not entered"** and is not
  /// the same as zero: a zero is the engineer stating there is no torque, and a
  /// null is nobody having said anything. Both used to arrive here as 0.
  double? torsionKnm,
  TorsionType? torsionType,
  double torsionStirrupBar = 0,
  double torsionLongBarMm = 16,
  double hollowWallMm = 0,
  double stirrupLegs = 2,
  double stirrupBar = 8,
  // Required, not defaulted: the stirrup steel's yield strength is a material
  // property of the project's. A 240 here is a grade nobody stated, and it
  // reaches fyds = fys/1.15 and MIN(fys, 420) - so a beam on a 400 grade would
  // have been detailed with stirrups 40 per cent weaker than its steel.
  required double fys,
  double clearSpanM = 0,
  // cl 6-3-1-7: the lateral distance between the points that restrain the
  // compression zone. 0 means the caller did not hold it, and the verdict says
  // so instead of passing. The slab a beam carries is NOT credited here: the
  // caller passes what it can defend.
  double unbracedLengthMm = 0,

  /// True when the caller could not hold the unbraced length and passed the
  /// longest span instead. The check still runs - a longer length is the safe
  /// direction - but the row says it is a stand-in, because a beam braced at
  /// mid-span is designed heavier than it needs to be and the reader is
  /// entitled to know why.
  bool unbracedAssumed = false,
  bool cantilever = false,
  // cl 4-2-4-1: the length of the support the beam bears on, and the force it
  // delivers. 0 for either means not held. resistingAreaMm2 is A2 below the
  // loaded area A1; 0 leaves the area factor at 1.00.
  double supportWidthMm = 0,
  bool supportWidthAssumed = false,
  double bearingReactionKN = 0,
  double resistingAreaMm2 = 0,

  /// cl 6-8-2-2-2: whether this beam is part of a seismic frame. Null is the
  /// caller not having said, and then the critical-region spacing is not
  /// claimed - the clause's limits are not applied to a beam nobody said was
  /// seismic, and not hidden from one that is.
  bool? seismicBeam,

  /// cl 4-2-1-2-4-ج: which steel the beam is, because the percentage floor is
  /// 0.25 percent for mild and 0.15 / 0.18 percent for deformed. Null is the
  /// caller not having said, and then the mild figure stands in and the note
  /// says so.
  bool? mildSteel,

  /// The effective depths the laid-out bars give, when the caller has laid
  /// them out. Null keeps the assumption below, which is what a caller with no
  /// layout has to work with.
  double? dBottomOverride,
  double? dTopOverride,
}) {
  final fcd = 0.67 * fcu / 1.5;
  final fyd = fy / 1.15;
  // Read off the bars when the caller laid them out. The assumption it falls
  // back to is one row at the bottom and two at the top, and neither is what
  // the drawing shows: see beamLayerDepthMm in bar_schedule.dart.
  final dB = dBottomOverride ?? depth - cover - stirrup - bottomBar / 2;
  final dT =
      dTopOverride ??
      depth -
          cover -
          stirrup -
          (topBar > stirrup ? topBar : stirrup) -
          (25 > topBar ? 25 : topBar) / 2;
  // cl 6-3-1-9 (4), printed p.6-39: a flange thinner than half the web does not
  // make the beam a T beam, and a thickness of zero is a flange nobody stated.
  // With a limit the smaller of the two governs; without one the entered width
  // is used as before.
  //
  // It is decided once, here, because two readers use it: the flexure and the
  // minimum steel. The minimum steel's concrete area is the section's, so it
  // has to be the width the design actually uses - read off the entered width
  // it was a flange the design had already refused, and the row printed a
  // minimum steel for a section that was not the one designed.
  final bool flangeThin =
      flangeThicknessMm <= 0 || flangeThicknessMm < width / 2;
  final bool flanged = flangeWidth > 0 && !flangeThin;
  final double bf = !flanged
      ? width
      : flangeLimitMm > 0
      ? minOf2(flangeWidth, flangeLimitMm)
      : flangeWidth;

  // cl 4-2-1-2-4-ج, all three parts of it. asMinFor is the floor for a given
  // flexural requirement, because part 2 of the clause is stated against the
  // computed ratio: the floor is not a constant of the section.
  BeamMinSteel asMinFor(double asFlexMm2) => beamAsMinMm2(
    widthMm: width,
    effectiveDepthMm: dB,
    depthMm: depth,
    fcu: fcu,
    fy: fy,
    asFlexMm2: asFlexMm2,
    flangeWidthMm: bf,
    flangeThicknessMm: flangeThicknessMm,
    mildSteel: mildSteel,
  );
  final q = qSupport * 1000 / (width * dB);
  final sqFc = sqrtOf(fcu / 1.5);
  // Eq 4-29, p.4-19 and Eq 4-30, p.4-21 (also labeled in Fig. 4-9, p.4-20)
  // carry gamma_c; it is the 1.5
  // under the root above. Nothing downstream applies it again: this value is
  // the finished q_cu. The branch is the clause's own: above 0.16 sqrt(fcu/gamma_c)
  // the section is cracked and the resistance drops to 0.12 sqrt(fcu/gamma_c).
  final qcu = q > 0.16 * sqFc ? 0.12 * sqFc : 0.16 * sqFc;
  // Positive steel: AT8. The section is treated as an L/T beam with the
  // effective flange width AQ8 when the neutral axis falls inside the flange,
  // and as a T-section otherwise. bf is an office rule, not a code clause.
  // The entered width is bounded by the clause's limit, and both numbers are
  // named when they disagree. Before this the entered width was used as given,
  // so a flange wider than the clause allows designed the beam on a moment the
  // slab does not deliver.
  final String? flangeReview = flangeWidth <= 0
      ? null
      : flangeThicknessMm <= 0
      ? 'REVIEW | flange: a width of ${flangeWidth.toStringAsFixed(0)} mm was '
            'entered and the flange thickness was not, so the section is '
            'designed as a rectangle of the web width (cl 6-3-1-9 (4), '
            'printed p.6-39: a flange thinner than half the web is not a '
            'T beam, and an unstated thickness is not a stated one)'
      : flangeLimitMm <= 0
      ? 'REVIEW | flange: a width of ${flangeWidth.toStringAsFixed(0)} mm was '
            'entered and the clause limit was not computed for this line, so the '
            'design does not use it (cl 6-3-1-8 / 6-3-1-9)'
      : flangeWidth > flangeLimitMm + 1e-9
      ? 'REVIEW | flange: the width entered is '
            '${flangeWidth.toStringAsFixed(0)} mm against the clause limit of '
            '${flangeLimitMm.toStringAsFixed(0)} mm (cl 6-3-1-8 / 6-3-1-9); the '
            'design uses ${flangeLimitMm.toStringAsFixed(0)} mm'
      : null;

  // cl 6-3-1-9, printed p.6-39: the general conditions a T or L beam has to
  // meet before the flange is counted on. The engine designs the beam on the
  // flange, so a condition it cannot show is a condition the design leans on
  // without saying so. Each is named with its clause and either holds, fails,
  // or is not held - and "not held" is not "holds".
  // cl 6-3-1-9 (4): a flange thinner than half the web does not make the beam
  // a T beam. The design then falls back to the rectangle, which is a design,
  // not a refusal: counting the flange anyway would be the error.
  // A thickness of zero is not a thin flange: it is a flange whose thickness
  // nobody stated, and cl 6-3-1-9 (4) only lets the flange be counted when it
  // is at least half the web. Reading "zero" as "not thin" counted a flange
  // that was never stated and designed the beam on a slab depth that does not
  // exist in the project.

  // cl 6-3-1-9 (2): top bars across the web at 0.30 per cent of the slab
  // section, 200 mm apart or closer. The section is the flange: its width
  // times the slab thickness, not the web's.
  final double flangeSteelRequiredMm2PerM = flangeWidth > 0
      ? 0.003 * 1000 * (flangeThicknessMm > 0 ? flangeThicknessMm : 0)
      : 0;
  double flangeSteelDiaMm = 0;
  if (flangeSteelRequiredMm2PerM > 0) {
    for (final d in const [10.0, 12.0, 16.0]) {
      final perM = 1000 / 200 * (3.141592653589793 * d * d / 4);
      if (perM >= flangeSteelRequiredMm2PerM) {
        flangeSteelDiaMm = d;
        break;
      }
    }
    if (flangeSteelDiaMm == 0) flangeSteelDiaMm = 16;
  }
  final String? flangeSteelLine = flangeSteelDiaMm == 0
      ? null
      : 'T${flangeSteelDiaMm.toStringAsFixed(0)} at 200 mm, transverse to the '
            'web, top of the flange, '
            '${(1000 / 200 * (3.141592653589793 * flangeSteelDiaMm * flangeSteelDiaMm / 4)).toStringAsFixed(0)} mm2/m '
            'against ${flangeSteelRequiredMm2PerM.toStringAsFixed(0)} mm2/m '
            'required (cl 6-3-1-9 (2), 0.30 per cent of the slab section)';

  final List<FlangeCondition> flangeConditions = flangeWidth <= 0
      ? const []
      : [
          FlangeCondition(
            clause: 'cl 6-3-1-9 (2)',
            met: flangeSteelDiaMm > 0,
            text: flangeSteelDiaMm > 0
                ? 'top bars across the web: $flangeSteelLine. One direction: '
                      'the clause asks for the steel at right angles to the web, '
                      'and a full mesh would be a design choice of the office, '
                      'not a requirement of the clause'
                : 'the flange needs top bars at right angles to the web, not '
                      'less than 0.30 per cent of the slab section and not more '
                      'than 200 mm apart. The slab thickness was not given, so '
                      'the steel cannot be sized and the T action is not held',
          ),
          FlangeCondition(
            clause: 'cl 6-3-1-9 (3)',
            met: flangeThicknessMm > 0 ? true : null,
            text: flangeThicknessMm > 0
                ? 'the link is taken into the flange: '
                      '${(flangeThicknessMm - cover).toStringAsFixed(0)} mm '
                      'above the beam soffit'
                : 'the link length is the beam perimeter alone. The clause '
                      'carries the links into the flange, and the flange '
                      'thickness was not given, so the length and the weight are '
                      'short by the flange depth',
          ),
          FlangeCondition(
            clause: 'cl 6-3-1-9 (4)',
            met: flangeThicknessMm <= 0 ? null : flangeThicknessMm >= width / 2,
            text: flangeThicknessMm <= 0
                ? 'the flange thickness was not given, so it is not compared '
                      'with half the web width (${(width / 2).toStringAsFixed(0)} mm)'
                : flangeThin
                ? 'flange ${flangeThicknessMm.toStringAsFixed(0)} mm is under '
                      'half the web ${(width / 2).toStringAsFixed(0)} mm, so this '
                      'is not a T beam: the design is the rectangle'
                : 'flange ${flangeThicknessMm.toStringAsFixed(0)} mm against '
                      'half the web ${(width / 2).toStringAsFixed(0)} mm',
          ),
        ];

  // cl 6-3-1-9 (5) and (6): the side bars are counted below, where the
  // tension steel they are 8 per cent of is known.
  final xRect = dB - sqrtOf(maxOf2(0, dB * dB - 2 * muPos * 1e6 / (fcd * bf)));
  double asPosFlex;
  if (xRect <= depth) {
    asPosFlex = fcd * bf * xRect / fyd;
  } else {
    final web =
        (muPos * 1e6 - fcd * (bf - width) * depth * (dB - depth / 2)) /
        (fcd * width);
    final x = dB - sqrtOf(maxOf2(0, dB * dB - 2 * web));
    asPosFlex = (fcd * (bf - width) * depth + fcd * width * x) / fyd;
  }
  final asMin = asMinFor(asPosFlex);
  final asMinTotalMm2 = asMin.mm2;

  // cl 4-2-1-2-4-د, printed p.4-8: a moment past the singly reinforced limit is
  // carried by compression steel and the extra tension steel, not by a refusal.
  // The clause's equations are written for a rectangle, so a flanged section
  // past its limit keeps the refusal: the flange's own capacity is Eq [4-8], a
  // different clause, and this one is not applied outside its shape.
  //
  // Each face is designed on its own effective depth: the sagging face at dB
  // with its compression steel in the top bars, a hogging face at dT with its
  // compression steel in the bottom bars.
  final double dPrimeSagging = cover + stirrup + topBar / 2;
  final double dPrimeHogging = cover + stirrup + bottomBar / 2;
  DoublyReinforcedResult? doublyAt(
    double muKnm,
    double d,
    double dPrime,
    double compressionBar,
  ) =>
      kDoublyReinforcedSection &&
          !flanged &&
          muKnm > 0 &&
          pastSinglyLimit(muKnm: muKnm, d: d, b: width, fcu: fcu, fy: fy)
      ? designDoublyReinforced(
          width: width,
          d: d,
          dPrime: dPrime,
          fcu: fcu,
          fy: fy,
          muKnm: muKnm,
          compressionBarDiameter: compressionBar,
        )
      : null;
  final doublyPos = doublyAt(muPos, dB, dPrimeSagging, topBar);
  final doublyNegLeft = doublyAt(muNegLeft, dT, dPrimeHogging, bottomBar);
  final doublyNegRight = doublyAt(muNegRight, dT, dPrimeHogging, bottomBar);
  // The steel each face carries: the clause's As where it was designed, and the
  // singly reinforced answer where it was not. The minimum of cl 4-2-1-2-4-ج
  // still floors the sagging face, and the clause's As is above it whenever the
  // compression steel was needed.
  final double asPos = doublyPos != null
      ? maxOf2(doublyPos.as, asMinTotalMm2)
      : (asPosFlex > asMinTotalMm2 ? asPosFlex : asMinTotalMm2);
  // The hogging face gets the same floor, and it did not have one. cl
  // 4-2-1-2-4-ج is a minimum on the longitudinal steel in tension, and the top
  // bars are tension steel: a 300x500 carrying 40 kN.m came back with 269 mm2
  // where the clause's floor is 375. The floor is taken on the face's own
  // effective depth and against the face's own flexural steel, because part 2
  // of the clause is stated against the computed ratio - the top face is not
  // the bottom face with a different number in it.
  final double asNegFlexLeft = flexureAs(muNegLeft, dT, fcd, fyd, b: width);
  final double asNegFlexRight = flexureAs(muNegRight, dT, fcd, fyd, b: width);
  BeamMinSteel asMinForTop(double asFlexMm2) => beamAsMinMm2(
    widthMm: width,
    effectiveDepthMm: dT,
    depthMm: depth,
    fcu: fcu,
    fy: fy,
    asFlexMm2: asFlexMm2,
    flangeWidthMm: width,
    flangeThicknessMm: 0,
    mildSteel: mildSteel,
  );
  final double asMinTopLeft = asMinForTop(asNegFlexLeft).mm2;
  final double asMinTopRight = asMinForTop(asNegFlexRight).mm2;
  final double asNegLeftMm2 = doublyNegLeft != null
      ? maxOf2(doublyNegLeft.as, asMinTopLeft)
      : (asNegFlexLeft > asMinTopLeft ? asNegFlexLeft : asMinTopLeft);
  final double asNegRightMm2 = doublyNegRight != null
      ? maxOf2(doublyNegRight.as, asMinTopRight)
      : (asNegFlexRight > asMinTopRight ? asNegFlexRight : asMinTopRight);

  // cl 6-3-1-9 (5) and (6), printed p.6-39: a beam deeper than 600 mm gets side
  // shrinkage bars on each face, 300 mm apart or closer, of a diameter not less
  // than sqrt(S_b b / f_y) - and their area is not less than 8 per cent of the
  // tension steel. The clause puts two numbers on the same bars, so both are
  // counted here and the larger one is the count. The spacing says how far
  // apart they may sit; the 8 per cent says how little steel they may be.
  // Counting only the spacing, as this did, let a beam pass with side bars
  // under the clause's own area floor, and never showed the floor at all.
  final double sideBarSpacingMm = 300;
  final double sideBarDiaMm = sqrtOf(sideBarSpacingMm * width / fy)
      .ceilToDouble();
  final double sideBarOneMm2 =
      3.141592653589793 * sideBarDiaMm * sideBarDiaMm / 4;
  final bool needsSideBars = depth > 600;
  // The tension steel is the steel of the face the beam is designed for. The
  // clause does not say which face, and the bars sit on both faces of one beam,
  // so the largest of the two faces is the one they are held against.
  final double tensionSteelMm2 =
      maxOf2(asPos, maxOf2(asNegLeftMm2, asNegRightMm2));
  final bool sideBarsComputable =
      tensionSteelMm2.isFinite && tensionSteelMm2 > 0;
  final int sideBarsFromSpacing = needsSideBars
      ? (((depth - 2 * cover) / sideBarSpacingMm).ceil() - 1).clamp(0, 99)
      : 0;
  final double sideBarAreaRequiredMm2 =
      sideBarsComputable ? 0.08 * tensionSteelMm2 : 0;
  final int sideBarsFromArea = needsSideBars && sideBarsComputable
      ? (sideBarAreaRequiredMm2 / sideBarOneMm2).ceil().clamp(0, 99)
      : 0;
  final int sideBarsPerFace = sideBarsFromSpacing > sideBarsFromArea
      ? sideBarsFromSpacing
      : sideBarsFromArea;
  final String sideBarGoverns = !needsSideBars
      ? 'not required'
      : !sideBarsComputable
      ? 'not computed: the tension steel area is not available'
      : sideBarsFromArea > sideBarsFromSpacing
      ? 'the 8 per cent of the tension steel'
      : sideBarsFromSpacing > sideBarsFromArea
      ? 'the 300 mm spacing'
      : 'both give the same count';
  final String? sideBarLine = !needsSideBars
      ? null
      : !sideBarsComputable
      ? 'side bars per face: not computed - the tension steel area this clause '
            'takes 8 per cent of is not available in this design '
            '(cl 6-3-1-9 (5) and (6), printed p.6-39)'
      : 'side bars per face: $sideBarsPerFace of T'
            '${sideBarDiaMm.toStringAsFixed(0)} at '
            '${sideBarSpacingMm.toStringAsFixed(0)} mm or closer - '
            '$sideBarsFromSpacing from the spacing against $sideBarsFromArea '
            'from 8 per cent of the tension steel '
            '(${sideBarAreaRequiredMm2.toStringAsFixed(0)} mm2 of '
            '${tensionSteelMm2.toStringAsFixed(0)} mm2); $sideBarGoverns '
            'governs (cl 6-3-1-9 (5) and (6), printed p.6-39)';
  final List<String> doublyParts = [
    if (doublyPos != null) 'sagging face: ${doublyPos.note}',
    if (doublyNegLeft != null) 'hogging left face: ${doublyNegLeft.note}',
    if (doublyNegRight != null) 'hogging right face: ${doublyNegRight.note}',
  ];
  final String doublyNote = doublyParts.join(' | ');
  // Eq 4-27, p.4-18, and the same cell the sheet uses: Inputs!C185 =
  // MIN(0.7*SQRT(fcu/gam_c),4.4), gam_c = 1.5, which gives 3.130 at fcu 30.
  final qUmax = minOf2(0.70 * sqrtOf(fcu / 1.5), 4.4);
  // The two checks that are not shear: lateral slenderness and bearing. They
  // depend on the section and the support, not on the shear path, so they are
  // computed here and carried on every result, including the refusal below.
  final String? unbracedNote = unbracedAssumed && unbracedLengthMm > 0
      ? 'assumed: the unbraced length was not held, so the longest span '
            '(${unbracedLengthMm.toStringAsFixed(0)} mm) stands in for it. A '
            'beam braced between its ends is designed for a length it does not '
            'have (cl 6-3-1-7)'
      : null;
  final lateral = unbracedLengthMm > 0
      ? lateralSlendernessCheck(
          webWidthMm: width,
          effectiveDepthMm: dB,
          unbracedLengthMm: unbracedLengthMm,
          cantilever: cantilever,
        )
      : null;
  // cl 4-2-4-1: the bearing pressure at a support is checked against
  // 0.67 A1 f_cu / gamma_c with the sqrt(A2/A1) factor. It needs the length
  // the beam actually bears on. Without that length the check cannot run, and
  // a check that cannot run is said out loud, not skipped: before this the row
  // simply had no bearing line and nothing said why.
  final bearing = supportWidthMm > 0
      ? bearingAtSupport(
          reactionKN: bearingReactionKN > 0 ? bearingReactionKN : qSupport,
          fcu: fcu,
          bearingLengthMm: supportWidthMm,
          beamWidthMm: width,
          resistingAreaMm2: resistingAreaMm2,
        )
      : null;
  // An assumed width that comes out over the limit is a FAIL, not a review: the
  // assumption is allowed to stand in for a reading, never to soften a verdict.
  final bool bearingAssumedAndOk = supportWidthAssumed && (bearing?.ok ?? false);
  final String? bearingReview = supportWidthMm <= 0
      ? 'REVIEW | bearing: cl 4-2-4-1 needs the length the beam bears on, and '
            '${kBeamSupportWidthMm.labelEn} '
            '(${kBeamSupportWidthMm.unit}) is not entered and the model has no '
            'column to stand in for it, so the bearing pressure is not checked'
      : bearingAssumedAndOk
      ? 'REVIEW | bearing: the check ran on '
            '${supportWidthMm.toStringAsFixed(0)} mm ASSUMED from the column, '
            'not entered: set ${kBeamSupportWidthMm.labelEn} '
            '(${kBeamSupportWidthMm.unit}). A column narrower than the beam '
            'bears on its narrow face, which is the case cl 4-2-4-1 warns about'
      : null;
  if (q > qUmax) {
    // The section is too small in shear. Everything downstream of this point
    // assumes the concrete can carry what is left of the stress, so none of it
    // is computed: no s, no count, no weight, no PASS.
    return BeamResult(
      dB,
      dT,
      asMinTotalMm2,
      asMinForTop(flexureAs(muNegLeft, dT, fcd, fyd, b: width)).mm2,
      flexureAs(muNegLeft, dT, fcd, fyd, b: width),
      asPosFlex > asMinTotalMm2 ? asPosFlex : asMinTotalMm2,
      flexureAs(muNegLeft, dT, fcd, fyd, b: width),
      flexureAs(muNegRight, dT, fcd, fyd, b: width),
      kKlimFor(fy) * fcd * width * dT * dT / 1e6,
      kKlimFor(fy) * fcd * width * dB * dB / 1e6,
      (muNegLeft > muNegRight ? muNegLeft : muNegRight),
      muPos,
      q,
      qcu,
      'FAIL | qu ${q.toStringAsFixed(2)} > q_umax ${qUmax.toStringAsFixed(2)} N/mm2 '
          '(ratio ${(q / qUmax).toStringAsFixed(2)}, Eq 4-27): the section is too small in shear',
      'no s: stirrups cannot carry a stress over q_umax, so no spacing is given',
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      0,
      qUmax,
      // No tie is cut for a section that cannot be designed: the count is zero
      // and the drawing has nothing to show. The legs are still carried.
      StirrupDetail.of(
        bMm: width,
        hMm: depth,
        coverMm: cover,
        diaMm: stirrupBar,
        barDiaMm: bottomBar,
        spacingMidMm: 0,
        spacingEndMm: 0,
        count: 0,
        innerTieCount: 0,
      ),
      stirrupLegs,
      // No torsion is designed for a section that cannot be: the refusal is the
      // whole result.
      null,
      lateral,
      bearing,
      null,
      const [],
      0,
      0,
      null,
      unbracedNote,
      null,
      supportWidthAssumed,
      supportWidthMm,
    );
  }
  final asv = stirrupLegs * 3.141592653589793 * stirrupBar * stirrupBar / 4;
  final fyds = fys / 1.15;
  // BO8, long-span branch: the denominator is MAX(0.001, 0.4/MIN(fys,420),
  // stir_min/MIN(fys,420)); the third term cannot govern for any stir_min the
  // workbook carries, so it is named here and left out of the arithmetic.
  final den = maxOf2(0.001, 0.4 / (fys < 420 ? fys : 420));
  // The sheet's BO8 is MIN(200, s_max, IF(DH>0,DB/8,9999), n_leg*BN/(T*...)),
  // where s_max is the named range جداول Tables!C32 = 200. The two 200s are
  // the clause limit and the table value, not a copy-paste: named here so they
  // cannot drift apart the way two bare 200s would.
  //
  // The clause limit is cl 4-2-2-1-6 branch و, printed p.4-23 (PDF 103), read
  // on the page at 600 dpi: «يجب ألا تزيد المسافة الأفقية بين الكانات الرأسية
  // على ٢٠٠ مم في اتجاه محور العنصر، وبالنسبة للأسياخ المكسحة يجب ألا تزيد هذه
  // المسافة على قيمة الارتفاع الفعال d.» Until it was read there this was a
  // bare 200 with no clause behind it, which is a number with no source.
  const sMaxClause = 200.0;
  const sMaxTable = 200.0; // جداول Tables!C32, s_max
  final sMax = minOf4(sMaxClause, sMaxTable, asv / (width * den), 9999);
  final sReq = q > qcu ? asv * fyds / ((q - qcu) * width) : 9999.0;
  final shearSpacing = maxOf2(50, sReq < sMax ? sReq : sMax);
  // p.4-9 item 2: the stirrups over compression bars are no further apart than
  // 15 diameters of the compressed bar - the top bar where the sagging face
  // carries compression steel, the bottom bar where a hogging face does. The
  // smallest of the faces that carry it governs, because one spacing serves the
  // whole row.
  final List<double> tieLimits = [
    if (doublyPos != null) kCompressionTieBarFactor * topBar,
    if (doublyNegLeft != null || doublyNegRight != null)
      kCompressionTieBarFactor * bottomBar,
  ].where((v) => v > 0).toList();
  final double compressionStirrupLimitMm = tieLimits.isEmpty
      ? 0
      : tieLimits.reduce((a, b) => a < b ? a : b);
  final double shearSpacingCapped =
      compressionStirrupLimitMm > 0 && shearSpacing > compressionStirrupLimitMm
      ? compressionStirrupLimitMm
      : shearSpacing;
  // Torsion, when the beam has any. The type is the caller's: an unnamed type
  // comes back as a refusal, never as a default.
  final torsion = (torsionKnm ?? 0) > 0 || torsionType != null
      ? designTorsion(
          TorsionInputs(
            widthMm: width,
            depthMm: depth,
            effectiveDepthMm: dB,
            coverMm: cover,
            stirrupMm: stirrup,
            fcu: fcu,
            fy: fy,
            fys: fys,
            torsionKNm: torsionKnm ?? 0,
            shearStressMpa: q,
            shearConcreteMpa: qcu,
            type: torsionType,
            hollowWallThicknessMm: hollowWallMm,
            longBarMm: torsionLongBarMm,
            stirrupBarMm: torsionStirrupBar > 0
                ? torsionStirrupBar
                : stirrupBar,
            // The torsion steel is counted over the span the row was given, so
            // the row carries a count and a weight, not only an area.
            regionLengthM: clearSpanM,
          ),
        )
      : null;
  // The stirrup spacing has to satisfy the shear and the torsion together, so
  // it is the closer of the two, and the number printed is that one.
  final torsionSpacing = torsion?.steel?.spacingMm ?? double.infinity;
  // Torsion with no steel designed is not a spacing of zero: it is a section
  // the engine could not design. The row says so, and nothing on it reads as a
  // result.
  final torsionReview = torsionReviewLine(
    torsionKnm: torsionKnm ?? 0,
    torsion: torsion,
  );
  // A torsion design with no steel is a section this engine could not design,
  // so the spacing is null and not zero: a zero is a number a person reads as
  // "no links needed here", which is the opposite of the truth.
  final double? sSupportRaw = (torsionKnm ?? 0) > 0
      ? (torsion?.steel == null
            ? null
            : maxOf2(
                50,
                shearSpacingCapped < torsionSpacing
                    ? shearSpacingCapped
                    : torsionSpacing,
              ))
      : shearSpacingCapped;
  // The spacing the row prints and the drawing carries is a whole number of
  // millimetres, and it is rounded down: a row that prints 151 for a 150.6 mm
  // requirement is a detail 0.4 mm wider than the one that was checked. Flooring
  // can only bring the links closer, so the capacity the row reports still holds;
  // rounding to nearest can print a spacing the check never covered.
  final double? sSupport =
      sSupportRaw == null ? null : sSupportRaw.floorToDouble();
  final double? asvReq = (sSupport ?? 0) > 0
      ? (q - qcu) * width * sSupport! / fyds
      : (sSupport == null ? null : 0.0);
  // BU8/BV8/CF8: count, link bar length, weight. BT8's shear-driven term needs
  // BQ8, which is not migrated; for the span here BT = MIN(M/2, 2t/1000), which
  // is what the workbook resolves to at this row.
  final bt = clearSpanM > 0 ? minOf2(clearSpanM / 2, 2 * depth / 1000) : 0.0;
  final double? count = sSupport == null
      ? null
      : clearSpanM > 0 && sSupport > 0
      ? (2 * (bt * 1000 / sSupport).ceil() +
                ((clearSpanM - 2 * bt) * 1000 / sMax).ceil() +
                1)
            .toDouble()
      : 0.0;
  // The tie is built once here: the closed tie around the section, hooked at
  // 135 degrees with a 10 dia return, cut length measured on its outside face.
  // BV8 and CF8 are read off it, so the drawing the screen shows and the weight
  // the schedule prints cannot disagree.
  // A torsion the engine could not design leaves no support spacing, and a zero
  // in its place is two different lies: a link every zero millimetres on the
  // row, and no links at all in the weight. The tie is then built on the shear
  // spacing, which is the steel the section does need, and the row carries the
  // torsion REVIEW (line 1466) so the missing steel is named rather than
  // counted. Nothing here reads as a torsion design.
  final double tieSpacingEnd = sSupport ?? sMax;
  final double tieCount = count ??
      (clearSpanM > 0 && tieSpacingEnd > 0
          ? (2 * (bt * 1000 / tieSpacingEnd).ceil() +
                    ((clearSpanM - 2 * bt) * 1000 / sMax).ceil() +
                    1)
                .toDouble()
          : 0.0);
  final tie = StirrupDetail.of(
    bMm: width,
    hMm: depth,
    coverMm: cover,
    diaMm: stirrupBar,
    barDiaMm: bottomBar,
    spacingMidMm: sMax,
    spacingEndMm: tieSpacingEnd,
    count: tieCount.round(),
    innerTieCount: 0,
  );
  final linkBarLength = tie.cutLengthM;
  final stirrupKg = tie.outerKg;
  // The steel the section can hold and still be built: 4 per cent of the gross
  // section across both faces. It is not a strength check - it is whether the
  // bars fit. Past it the clause has no answer this engine can give, and a row
  // that returns 9866 mm2 for a 250 x 300 is not a design with a caveat, it is
  // an impossible section printed as one.
  final double steelLimitMm2 = beamSteelCeilingMm2(
    widthMm: width,
    depthMm: depth,
  );
  final double topFaceMm2 = maxOf2(
    maxOf2(doublyNegLeft?.as ?? 0, doublyNegRight?.as ?? 0),
    doublyPos?.asPrime ?? 0,
  );
  final double bottomFaceMm2 = maxOf2(
    asPos,
    maxOf2(doublyNegLeft?.asPrime ?? 0, doublyNegRight?.asPrime ?? 0),
  );
  final double steelProvidedMm2 = topFaceMm2 + bottomFaceMm2;
  final bool steelFits = steelProvidedMm2 <= steelLimitMm2 + 1e-9;
  final String? steelCeilingReview = steelFits
      ? null
      : 'REVIEW | the section cannot be reinforced: '
            '${steelProvidedMm2.toStringAsFixed(0)} mm2 of steel against '
            '${steelLimitMm2.toStringAsFixed(0)} mm2, the 4 per cent of '
            '${width.toStringAsFixed(0)} x ${depth.toStringAsFixed(0)} mm a '
            'beam can hold. Enlarge the section; more steel is not a design '
            '\u2066(cl 4-2-1-2-4-د, printed p.4-8, with its p.4-9 conditions)\u2069';
  return BeamResult(
    dB,
    dT,
    asMinTotalMm2,
    asMinTopLeft,
    asNegFlexLeft,
    asPos,
    asNegLeftMm2,
    asNegRightMm2,
    kKlimFor(fy) * fcd * width * dT * dT / 1e6,
    kKlimFor(fy) * fcd * width * dB * dB / 1e6,
    (muNegLeft > muNegRight ? muNegLeft : muNegRight),
    muPos,
    q,
    qcu,
    q <= qcu
        ? 'q_u ≤ q_cu (Eq 4-29): the concrete alone carries the shear'
        : 'q_u > q_cu (Eq 4-29): the concrete is cracked, and the stirrups '
              'carry the excess, q_su = q_u − q_cu (Eq 4-33)',
    (torsionKnm ?? 0) > 0
        ? '${torsion!.verdict} | torsion ${torsion.torsionAppliedKNm.toStringAsFixed(2)} kN.m: '
              '${torsion.reason}'
        : 's عند الركيزة | s ⁦at⁩ ⁦support⁩ '
              '${(sSupport ?? 0).toStringAsFixed(0)} mm, '
              'max ${sMax.toStringAsFixed(0)} mm, shear only (DH = 0, no torsion)',
    sSupport,
    sReq,
    sMax,
    asv,
    asvReq,
    count,
    linkBarLength,
    stirrupKg,
    qUmax,
    tie,
    stirrupLegs,
    torsion,
    lateral,
    bearing,
    torsionReview ??
        steelCeilingReview ??
        flangeReview ??
        _firstUnmet(flangeConditions, skipThinFlange: flangeThin) ??
        bearingReview,
    flangeConditions,
    sideBarsPerFace,
    sideBarDiaMm,
    flangeSteelLine,
    unbracedNote,
    seismicStirrupLimits(
      seismic: seismicBeam,
      ductility: ductility,
      fyMpa: fy,
      depthMm: depth,
      smallestLongitudinalMm: bottomBar < topBar ? bottomBar : topBar,
      stirrupMm: stirrupBar,
    ),
    supportWidthAssumed,
    supportWidthMm,
    doublyPos?.asPrime ?? 0,
    doublyNegLeft?.asPrime ?? 0,
    doublyNegRight?.asPrime ?? 0,
    doublyNote,
    (doublyNegLeft?.ok ?? false) || (doublyNegRight?.ok ?? false),
    doublyPos?.ok ?? false,
    compressionStirrupLimitMm,
    steelLimitMm2,
    steelProvidedMm2,
    sideBarLine,
    sideBarsFromSpacing,
    sideBarsFromArea,
    sideBarAreaRequiredMm2,
    sideBarGoverns,
    seismicBeam == true && ductility == DuctilityLevel.adequate,
  );
}
