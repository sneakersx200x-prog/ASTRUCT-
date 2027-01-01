import 'dart:math' as math;

import 'package:astruct/l10n/l10n.dart';

import '../../input/tools/k_limits.dart';
import '../../input/tools/stirrup_legs.dart';
import '../../input/tools/concrete_modulus.dart';
import 'section_properties.dart';

import '../../input/tools/bar_schedule.dart';
import './beam_engine.dart';
import '../seismic/seismic_engine.dart';
import '../../input/tools/stirrup_detail.dart';
import '../torsion/torsion_engine.dart';
import '../../input/covers/cover_inputs.dart';
import '../../input/covers/cover_table.dart' show CoverGoverns, DesignCover;
import './continuous_beam.dart';
import './beam_crack.dart';
import '../../input/tools/crack_width.dart' show ExposureSection;

// The beam design pass: the section is chosen by the app from the moments the
// continuous solve produces, using his workbook's own flexure and shear
// formulas (lib/beam_engine.dart, transcribed cell by cell from Beams AN8 to
// CF8 and checked against them). Nothing here is a remembered table.
//
// The depth search takes the shallowest section, in 50 mm steps, whose
// Mu,lim (his AZ8) is at least the design moment. That is his own limit
// criterion; no other limit is applied and none is invented.

class BeamDesignInputs {
  const BeamDesignInputs({
    this.widthMm = 250,
    // Required, not defaulted: the section depth, the steel and the lever arm
    // all come off the two grades, so a beam designed on the engine's own
    // 30/400 is a beam for another building that prints a plausible number.
    required this.fcu,
    required this.fy,
    // Required, not defaulted: a cover is a number the project holds, and a
    // default here is a beam designed and drawn 5 or 15 mm shallow while the
    // screen shows the project's own cover.
    required this.coverMm,
    this.bottomBarMm = 16,
    this.topBarMm = 16,
    this.serviceMomentHogging,
    this.stirrupMm = 8,
    this.flangeWidthMm = 0,
    this.flangeLimitMm = 0,
    this.flangeThicknessMm = 0,
    this.supportWidthMm = 0,
    this.nominalMaxAggMm,
    this.supportWidthAssumed = false,
    this.cantileverApproximate = false,
    this.cantileverWidthM = 0,
    this.unbracedLengthMm = 0,
    this.firePeriodHours = CoverInputs.firePeriodHours,
    this.maxDepthMm = 0,
    this.headroomM = 2.1,
    this.columnWidthM = 0.5,
    this.covers = const CoverInputs(),
    this.shearOverrideKN,
    this.momentOverrideKNm,
    this.hoggingOverrideKNm,
    this.saggingOverrideKNm,
    this.torsionKNm,
    this.torsionType,
    this.torsionWallMm = 0,
    this.torsionLongBarMm = 16,
    this.seismicBeam,
    this.ductility,
    this.mildSteel,
    this.exposureSection,
    this.designCover,
    this.serviceMomentKnm,
    this.ecMpa,
  });

  /// The frame's ductility grade, from the seismic module. Null is not stated,
  /// and a beam stated as seismic with no grade gets no critical-region spacing
  /// rather than the limited grade's.
  final DuctilityLevel? ductility;

  final double widthMm, fcu, fy, coverMm, bottomBarMm, topBarMm, stirrupMm;

  /// Which face the service moment acts on: true hogging (the top face), false
  /// sagging (the bottom), null when the caller did not say.
  ///
  /// The crack check needs the steel and the bar diameter of the face the
  /// moment is in. It used the bottom face's for both, and the service moment
  /// is the largest absolute one - which at most supports is the hogging one -
  /// so a beam was checked with the steel of the face the moment was not on.
  /// On the reference building that read 3 bars where the drawing has 4 and
  /// reported a width of 0.222 mm against a limit of 0.200 on a section that
  /// passes at 0.156 with the steel it actually carries.
  final bool? serviceMomentHogging;

  /// cl 4-2-1-2-4-ج: whether this beam's bars are mild steel, because the
  /// percentage floor is 0.25 per cent of A_c for mild and 0.15 to 0.18 per
  /// cent for deformed. It is derived from the grade at the one place the grade
  /// is read (beam_loads.dart, fy <= 240 as development_length.dart already
  /// draws that boundary), so a beam at fy 400 is not held to the mild figure.
  /// Null is a caller that did not say, and then the mild figure stands in.
  final bool? mildSteel;

  /// The flange width the beam is designed with, from his own AQ8 formula in
  /// lib/beam_loads.dart: bw + MIN(alpha L / 2, ...). That is a different cell
  /// from b_e (cl 6-3-1-8, Eqs 6-27), and the two must not be swapped: on his
  /// grid X1 AQ8 gives 650 mm, which is what his row prints.
  final double flangeWidthMm;

  /// The b_e of cl 6-3-1-8 / 6-3-1-9 for this line, from lib/flange_width.dart.
  /// It is not the same quantity as [flangeWidthMm], which is his AQ8 cell: the
  /// design uses the smaller of the two, and a flange the clause does not allow
  /// is refused with both numbers rather than designed on.
  final double flangeLimitMm;

  /// The slab thickness over the beam, which cl 6-3-1-9 needs: the flange has
  /// to be at least half the web wide and the links have to reach into it.
  final double flangeThicknessMm;

  /// cl 4-2-4-1: the length the beam bears on at its support, mm. 0 means it
  /// was not given, and then the bearing check does not run - and says so. It
  /// is not the column width: a 300 x 600 column carrying a beam on its 300
  /// face bears on 300, and taking 500 there makes the capacity larger than the
  /// real one.
  final double supportWidthMm;

  /// The nominal maximum aggregate the project states, mm, or null when it
  /// states none. cl. 7-3-3-1 asks the clear gap between single bars to be the
  /// greater of the bar's diameter and 1.5 times this; a beam laid out on an
  /// aggregate the project never entered is a beam for another building, so
  /// the layout takes null and the schedule row says which limb it applied.
  final double? nominalMaxAggMm;

  /// True when [supportWidthMm] was not entered and the column's own width
  /// stands in for it. The check still runs, and the row says on its line that
  /// the width is assumed and which field would settle it, and it is held in
  /// REVIEW: an assumption may stand in for a reading, but it may never pass as
  /// one.
  final bool supportWidthAssumed;

  /// True when this line carries a cantilever whose load was built on a
  /// tributary width over a panel that spans two ways.
  ///
  /// A cantilever's load is wu x the line's tributary width, which is the right
  /// rule for a one-way slab and the common cantilever. A two-way panel over the
  /// overhang spreads its load along the edge as well as across it, and that
  /// distribution is not the one this engine uses: the row is held in REVIEW and
  /// prints the width it used, rather than passing on a number built the other
  /// way.
  final bool cantileverApproximate;

  /// The tributary width the cantilever's load was built from, in metres, so a
  /// row can print it. Zero when the line has no cantilever.
  final double cantileverWidthM;

  /// cl 6-3-1-7: the distance between the points that restrain the compression
  /// zone. 0 means it was not held, and the longest span stands in for it with
  /// a sentence on the row saying so.
  final double unbracedLengthMm;

  /// The fire period. He set it at two hours, so two is the app's default now;
  /// null still means unset, and an unset period is not evaluated rather than
  /// assumed.
  final double? firePeriodHours;

  /// The deepest section the storey can take and still leave [headroomM] clear
  /// under it. 0 means no limit is applied.
  final double maxDepthMm;
  final double headroomM;

  /// The column the beam frames into, m. The shear is taken at its face.
  final double columnWidthM;

  /// The covers he typed, so the fire line reads his number and not a sentence
  /// written into this file.
  final CoverInputs covers;

  /// The design shear when it comes from a separate shear-load case, as his
  /// sheet does with the Q-equivalent slab load. Null means take it from
  /// [result].
  ///
  /// Null, not zero: a zero sentinel cannot say "not set" on a quantity whose
  /// real values run through zero, and one of these three does. The hogging is
  /// negative on every member, so `hoggingOverrideKNm > 0` was false for every
  /// value the envelope could hand it, and the redistributed hogging was
  /// silently dropped: the card printed the redistributed design moment and
  /// then sized the top steel on the elastic one, four lines apart. The sign
  /// carried a meaning it was never given. Null is the absence; a number is the
  /// number, sign and all.
  final double? shearOverrideKN;

  /// The moment the section is designed for, when the caller has an envelope
  /// of live-load patterns rather than a single all-spans-loaded solve. Null
  /// means take it from [result].
  final double? momentOverrideKNm;

  /// The hogging the top steel is sized for, from the same envelope. Null means
  /// take it from [result]; the value itself is negative, as hogging is.
  final double? hoggingOverrideKNm;

  /// The sagging the bottom steel is sized for, from the same envelope. Null
  /// means take it from [result].
  ///
  /// This one was missing while the other three existed, and it is the half of
  /// the design that had never seen the envelope at all: the bottom steel was
  /// sized on the all-spans-loaded solve (79.14 on X1) while the envelope's own
  /// worst span case, the outer spans loaded and the middle one light, is 81.97
  /// - the alternate loading that governs the span in a continuous beam. The
  /// redistribution raises it again, to 86.58. A moment that is understated by
  /// the load case is an under-design in the one direction that matters.
  final double? saggingOverrideKNm;

  /// The torsion this beam carries, kN.m, and which kind it is. The section is
  /// chosen with it, not designed first and checked after: a section that cannot
  /// carry the torsion is not a candidate at all.
  /// The torque the line carries, kNm. Null is "not entered", which is not
  /// zero: zero is a stated decision and null is nobody having said.
  final double? torsionKNm;
  final TorsionType? torsionType;

  /// A hollow section's wall thickness, mm. Zero is a solid section.
  final double torsionWallMm;

  /// The diameter of the additional longitudinal torsion bars.
  final double torsionLongBarMm;

  /// cl 6-8-2-2-2: whether this beam is part of a seismic frame. Null is
  /// nobody having said, and it is not false: false is someone having said it
  /// is not seismic, and the row prints the difference. A beam whose frame
  /// nobody stated gets no critical-region spacing claimed for it.
  final bool? seismicBeam;

  /// The exposure section of Table 4-11 (p.4-68). Table 4-11 gives the four
  /// sections in words and no limit; the limit the crack check of cl. 4-3-2
  /// reads, w_k,max, is Table 4-12 (p.4-69). The two tables are one number
  /// apart in this file's history and this comment said the wrong one - the
  /// value was never taken from 4-11, it was taken from 4-12. Null is nobody
  /// having chosen a section, and the check
  /// then refuses rather than checking against the loosest of the four: the
  /// four are 0.30, 0.20, 0.15 and 0.10 mm, and picking one for the reader is
  /// picking his exposure for him.
  final ExposureSection? exposureSection;

  /// The cover the section is measured with, and where it came from: the cover
  /// card's number raised to جدول (٤-١٣) for the project's exposure section, or
  /// the card's number alone when no section is chosen. Null is a caller that
  /// did not say, and then [coverMm] is all there is.
  final DesignCover? designCover;

  /// The service moment the section is asked to carry, in kN.m, for the crack
  /// check. Null is not held, and a zero is the same state: nothing that cracks
  /// the section, so no width to report.
  final double? serviceMomentKnm;

  /// A measured Ec (N/mm2) when the caller has one - a cylinder test, a
  /// special concrete. Null reads the code's Eq [2-1], 4400 sqrt(fcu), through
  /// the one function that carries the citation, and the result says which of
  /// the two it used.
  final double? ecMpa;
}

class BeamDesign {
  BeamDesign({
    this.result,
    this.crackFixDepthMm,
    required this.depthMm,
    required this.asPosMm2,
    required this.asNegMm2,
    required this.asMinMm2,
    required this.asMinTopMm2,
    required this.asNegFlexMm2,
    required this.muLimKNm,
    required this.muLimHogKNm,
    required this.muKNm,
    required this.muHogCarriedKNm,
    this.muCarriedKNm = 0,
    required this.qMPa,
    required this.qcuMPa,
    required this.qUmaxMPa,
    required this.stirrupSpacingMm,
    required this.stirrupMaxSpacingMm,
    required this.dBottomMm,
    required this.dTopMm,
    required this.fireLine,
    required this.assumptions,
    this.governingKey = '',
    this.governingArgs = const [],
    required this.widthMm,
    required this.stirrupLegs,
    required this.stirrupBarMm,
    required this.headroomM,
    required this.saggingKNm,
    required this.hoggingKNm,
    required this.columnWidthM,
    required this.shearKN,
    required this.lateralLine,
    required this.bearingLine,
    this.lateralOk = false,
    this.bearingOk = false,
    this.review,
    this.seismicStirrups,
    this.crack,
    this.stirrupKg = 0,
    this.linkBarLengthM = 0,
  });

  final double depthMm;
  final double asPosMm2, asNegMm2, asMinMm2;

  /// The clause's minimum on the hogging face and the steel the moment alone
  /// needs there. The card prints both when the floor is what governs, so the
  /// reader sees the number that was replaced and why.
  final double asMinTopMm2, asNegFlexMm2;

  /// The beam's crack width, cl. 4-3-2, or the reason it was not computed.
  ///
  /// Null only on a design built outside `designBeamLine`; every design the
  /// engine makes carries one, because a beam with no crack row is a beam whose
  /// widest check nobody ran.
  final BeamCrackResult? crack;

  /// The least depth at which this beam's crack width comes inside its limit,
  /// when it does not today. Null when the check passes, is refused, or no
  /// depth inside the search passes - the row then says there is no fix at this
  /// element instead of naming a number nobody computed.
  final double? crackFixDepthMm;

  /// The sagging limit at the bottom face and the hogging limit at the top
  /// face. Both are checked: a beam whose support moment governs is not
  /// accepted on its span moment alone.
  final double muLimKNm, muLimHogKNm, muKNm;

  /// What the printed TOP bars carry at dT, kN.m - the hogging twin of
  /// [muCarriedKNm]. The section is chosen as the least steel that carries the
  /// moment, so it sits near its capacity by construction; this is the number
  /// that says where, and the screen prints the ratio it gives against [muTop].
  final double muHogCarriedKNm;

  /// The moment the steel this design asks for carries, computed where the
  /// section's fcu, fy and width were in scope. Zero on a design that gave no
  /// steel, and a section that gives no steel carries nothing.
  final double muCarriedKNm;

  /// The engine's own result, the one this design was built from.
  ///
  /// The design is the chosen section; the result is what the engine computed
  /// and judged. A check reads its numbers here and not off a copy: the two
  /// carry the same values, and a copy is a second place for them to disagree.
  /// Null on the refused design, which computed nothing.
  final BeamResult? result;
  final double qMPa, qcuMPa;

  /// The stirrups of ONE span, kg, and the cut length of one link, m: the
  /// beam's own tie, carried from [BeamResult] so the quantity can print the
  /// stirrup weight the schedule used to leave outside its total. A second
  /// count of the same links would be a second number for one bar.
  final double stirrupKg;
  final double linkBarLengthM;

  /// Eq 4-27's ceiling on the shear stress, shown beside q on the card whether
  /// or not it governs, so the margin (or its absence) is visible.
  final double qUmaxMPa;
  final double stirrupSpacingMm;

  /// The spacing the minimum shear reinforcement would allow, which is not the
  /// design spacing and must never be shown as if it were.
  final double stirrupMaxSpacingMm;

  /// The effective depth the bottom steel was sized at, and the one the top
  /// steel was sized at. They are not the same number: the top steel sits on
  /// the stirrup with a bar under it, so its lever arm is shorter.
  final double dBottomMm, dTopMm;

  /// What the fire check says, in words, including when it was not evaluated.
  final String fireLine;

  /// Everything the design rests on that is not the code: stated, not implied.
  final List<String> assumptions;

  /// Which condition set the depth - flexure, shear, or the buildable stirrup
  /// spacing - as the dictionary's key and the numbers it takes.
  ///
  /// It was a finished sentence beside this record, and the sentence was the
  /// one the page would have printed: built in one language, in the engine. The
  /// record is what the caller reads now, and `trf` speaks it in the reader's
  /// language at print time.
  /// Which condition set the depth, as the dictionary's key and its slots.
  /// The sheet prints a BeamDesign, so the record lives here too: a reason the
  /// screen can reach and the sheet cannot is a reason half the readers miss.
  final String governingKey;
  final List<String> governingArgs;

  /// The section the engine landed on: width, and the stirrup arrangement it
  /// needed to keep the spacing buildable.
  final double widthMm;
  final double stirrupLegs;
  final double stirrupBarMm;

  /// Clear height under the beam soffit, m.
  final double headroomM;

  /// The moment each steel row is designed for, and the column the shear is
  /// taken at the face of, so no number on the card is unattributed.
  final double saggingKNm, hoggingKNm, columnWidthM;

  /// The design shear the stirrups were sized against, kN.
  final double shearKN;

  /// Why the engine's own row is not a design, carried from [BeamResult.review]
  /// so the screen and the report read the engine's sentence and not a second
  /// copy of it. Null on a row that was designed. A reviewed row still has
  /// numbers on it, and none of them is a result: the stirrup spacing in
  /// particular is the minimum-spacing fallback, never a design.
  final String? review;

  /// cl 6-3-1-7, in words, including when the unbraced length was not held so
  /// the check was not made. Never empty: a check that was not made says so.
  final String lateralLine;

  /// cl 4-2-4-1, in words, on the same terms as [lateralLine].
  final String bearingLine;

  final bool lateralOk, bearingOk;

  /// cl 6-8-2-2-2: the critical-region stirrup limits, or null when the beam's
  /// frame was not stated or a dimension they need was not held. The row prints
  /// [SeismicStirrupLimits.note] either way, so "nobody said" and "not seismic"
  /// and "no links needed" never look alike.
  final SeismicStirrupLimits? seismicStirrups;

  /// The clause's own sentence for this row, never empty.
  String get seismicLine =>
      seismicStirrups?.note ??
      'cl 6-8-2-2-2: no seismic stirrup limits were computed for this row.';

  /// True when the shear is carried, either by the concrete alone or by
  /// stirrups at a spacing that can be built.
  /// Whether the search found a section at all.
  ///
  /// The getter here used to read `stirrupSpacingMm >= 75`, and that comparison
  /// could not fail: the search only accepts a candidate whose spacing clears
  /// the buildable minimum, so every design that exists passes it by
  /// construction, and the one failing case was a design that does not exist
  /// (depth 0). A check that cannot fail is not a check - and it also stood in
  /// front of the answer the engineer actually wants: did the search find a
  /// section, or not.
  ///
  /// The real shear comparison is [BeamResult.q] against [BeamResult.qUmax] in
  /// beam_engine, where the demand and the limit are two different numbers.
  bool get sectionFound => depthMm > 0;

  /// What the shear row says, without a bare FAIL next to a finished section.
  ///
  /// The spacing on the row is the smallest of four numbers, and the row used to
  /// print two of them - the spacing and the maximum - with nothing saying which
  /// of the two set it. [BeamResult.stirrupSpacingLine] names the one that did,
  /// beside the requirement it was chosen over.
  String get shearLine {
    if (qUmaxMPa > 0 && qMPa > qUmaxMPa) {
      return 'q ${qMPa.toStringAsFixed(2)} MPa over q_umax ${qUmaxMPa.toStringAsFixed(2)} MPa '
          '(ratio ${(qMPa / qUmaxMPa).toStringAsFixed(2)}, Eq 4-27): the section is too small in '
          'shear, and no stirrup spacing is given for it';
    }
    final String head =
        'q ${qMPa.toStringAsFixed(2)} MPa against q_cu ${qcuMPa.toStringAsFixed(2)} MPa';
    final String? spacing = result?.stirrupSpacingLine;
    final String body = spacing == null
        ? '$head: this row carries ${stirrupSpacingMm.toStringAsFixed(0)} mm and no '
              'requirement behind it was computed'
        : '$head: $spacing';
    return qUmaxMPa > 0
        ? '$body · q_umax ${qUmaxMPa.toStringAsFixed(2)} MPa (Eq 4-27)'
        : body;
  }

  /// Which number set the stirrup spacing, as a key the sheet can choose a
  /// sentence by: 'shear', 'maximum', 'minimum', 'compression' or 'torsion'.
  String get stirrupGovernor => result?.stirrupGovernor ?? 'maximum';

  /// Whether each face's own moment is inside the balanced limit of the
  /// section as detailed. This is the over-reinforcement question. It is not
  /// the question "does this section carry the moment it was designed for":
  /// the name that stood here, `flexureOk`, claimed the second while answering
  /// only the first, so a reader who saw a capacity under its demand beside a
  /// PASS was reading a verdict on a question nobody had asked.
  bool get insideBalancedLimit => muLimKNm >= muKNm;

  /// Whether the steel given to this section carries its design moment. A
  /// section with no steel carries nothing, so it is not called adequate.
  bool get momentCapacityAdequate => momentCapacityAdequateFor(
    carriedKNm: muCarriedKNm,
    demandKNm: muKNm,
  );
  double get asGoverningMm2 => asPosMm2 > asNegMm2 ? asPosMm2 : asNegMm2;
}

/// The least number of stirrup legs a beam of this section is detailed with.
///
/// cl. 4-2-2-1-6-ب, printed p.4-23 (PDF 102), read on the page on 29 December:
/// «في الكمرات التي يساوي أو يزيد عرض جذعها على ٤٠٠ مم والكمرات التي يزيد
/// عرضها على ارتفاعها، يجب وضع كانات ذات أربعة فروع على الأقل بحيث لا تزيد
/// المسافة بين الفروع على ٢٥٠ مم.» Two conditions, joined by "or": a web 400 mm
/// or wider, or a web wider than the beam is deep. Either one is four branches,
/// and 250 mm is the ceiling on the branch spacing.
///
/// **An earlier version of this comment said the 400 was this app's own
/// constant and that the clause said nothing about a width.** That was wrong,
/// and wrong in the dangerous direction: it named a printed rule as an
/// invention, so the second condition was never applied and a 300 x 250 beam -
/// wider than it is deep - kept two legs and read as detailed.
///
/// The clause is 4-2-2-1-6 «متطلبات عامة في اختيار وترتيب التسليح الجذعي», a
/// general requirement on the arrangement of the longitudinal steel. It is not
/// 6-8's, so it governs every beam and not a ductile frame's alone.


BeamDesign designBeamLine(ContinuousBeamResult result, BeamDesignInputs inp) {
  final mu = inp.momentOverrideKNm ?? result.designMoment;
  // The design shear is what arrives from one side at the face of the column,
  // not the support reaction, which is both spans pushing in together.
  final q = inp.shearOverrideKN ?? result.designShearAtFace(inp.columnWidthM);
  final asNeg = inp.hoggingOverrideKNm?.abs() ?? result.maxHogging.abs();
  // The span moment the bottom steel is sized for: the envelope's, when the
  // caller has one, and the plain solve's when it does not.
  final sagging = inp.saggingOverrideKNm ?? result.maxSagging;
  // The top steel is sized for the hogging the card prints, which occurs at
  // the interior supports. The first and last entries of supportMoments are
  // the end supports, and those are pinned, so they carry no hogging at all:
  // sizing the top steel from them is how this card came to print a design
  // moment of 98.9 and size 315 mm2 against it.
  final asNegLeft = asNeg;
  final asNegRight = asNeg;

  /// mf_fy of his Beams sheet, cell Loads!C18, printed there as 0.9714286.
  /// Named here so the number in the formula has a source beside it: it is a
  /// value from his workbook, not a factor this file chose, and it is the same
  /// 34/35 to fifteen places.
  const double mfFy = 0.971428571428571;

  // His depth rule, read out of his Beams sheet cell by cell (Z and AA columns):
  // the depth is the larger of the deflection depth and the moment depth, each
  // rounded up to 50 mm, and the engine may not choose a shallower section.
  //
  // Deflection depth: U = L(mm) / (ratio x mf_fy) with the span/depth ratio from
  // his Tables C60/C61/C62 (12 simply supported, 14 one end continuous, 16 both
  // ends) and mf_fy 0.9714286 from Loads C18; never below tb_min 400 (Inputs
  // C65); rounded up to 50.
  // Moment depth: d = sqrt(M / (bm_kstr x K_lim x fcd x b)) with bm_kstr 0.8
  // (Tables C21) and K_lim 0.223232 (Loads C17), then t = d + cover 25 (Inputs
  // C33) + stirrup 8 (C43) + the larger top/extra bar 16 (C41/C42) + half of
  // max(25, extra) for the bar below; rounded up to 50.
  double hisDepthMm() {
    final spanM = result.spans.isEmpty
        ? 0.0
        : result.spans.map((e) => e.lengthM).reduce((a, b) => a > b ? a : b);
    if (spanM <= 0) return 0;
    final spanCount = result.spans.length;
    var deflection = 0.0;
    for (var i = 0; i < spanCount; i++) {
      final d = i + 1;
      final ratio = spanCount == 1
          ? 12.0
          : d == 1
          ? 14.0
          : d == spanCount
          ? 16.0
          : 14.0;
      final u = spanM * 1000 / (ratio * mfFy);
      if (u > deflection) deflection = u;
    }
    final v = deflection < 400 ? 400.0 : (deflection / 50).ceil() * 50.0;
    // No grade, no depth. The moment depth comes off fcd, and with fcu absent
    // the division below hands back `Infinity` and throws on the next `ceil`.
    // Returning the deflection depth instead would be a number this function
    // cannot stand behind - it is not a design depth, and a caller that printed
    // it would print a beam nobody sized. Zero is this file's "no design": the
    // caller tests `hisDepth > 0` before it uses it, and the design gate refuses
    // the line by name before it is asked at all.
    if (inp.fcu <= 0 || inp.fy <= 0) return 0;
    const bmKstr = 0.8;
    // K_lim from the grade, not frozen at the fy 400 value.
    final kLim = kKlimFor(inp.fy);
    final fcd = 0.67 * inp.fcu / 1.5;
    final m = mu > asNeg ? mu : asNeg;
    final dReq = math.sqrt(m * 1000000 / (bmKstr * kLim * fcd * 250.0));
    final tMoment =
        dReq +
        inp.coverMm +
        inp.stirrupMm +
        (inp.topBarMm > inp.stirrupMm ? inp.topBarMm : inp.stirrupMm) +
        ((25.0 > inp.stirrupMm ? 25.0 : inp.stirrupMm) / 2);
    final z = (tMoment / 50).ceil() * 50.0;
    return v > z ? v : z;
  }

  final hisDepth = hisDepthMm();

  // The length over which the torsion steel is counted: the longest span on the
  // line, because that is where a torsion moment has the most length to run.
  final torsionRegionM = result.spans.isEmpty
      ? 0.0
      : result.spans.map((s) => s.lengthM).reduce(math.max);
  // The two checks the engine makes beyond flexure and shear, and the inputs
  // each needs. The unbraced lateral length is taken as the longest span: the
  // slab does restrain the top flange, but crediting it is a claim about
  // continuous restraint that nothing here measures, so the check runs on the
  // span and a beam over the limit is flagged rather than passed.
  final longestSpanM = result.spans.isEmpty
      ? 0.0
      : result.spans.map((e) => e.lengthM).reduce(math.max);
  final unbracedHeld = inp.unbracedLengthMm > 0;
  final unbracedMm = unbracedHeld ? inp.unbracedLengthMm : longestSpanM * 1000;
  // Bearing is the reaction at the support, which is every span pushing in
  // together. That is not the one-sided shear at the face the stirrups are
  // sized for, and the two must not be swapped.
  final bearingKN = result.designShear;

  // A stirrup spacing below this is not a design, it is a section that is too
  // small. 75 mm is engineering judgement, not a code value, and the screen
  // says so.
  const minBuildableSpacingMm = 75.0;

  // The section is not fixed: the depth, the width and the stirrup arrangement
  // are all the engine's to choose, in that order of preference, because a
  // 250 wide beam cannot always carry a heavy shear by getting deeper. His
  // sheet's 250 x 700 is a starting section, not a law.
  // 0.30 of a 1400 mm depth is 420, so a list that stops at 400 makes every
  // beam deeper than 1333 mm unsatisfiable once the clause's floor is on: the
  // search would have no candidate at all and refuse a beam that has a section.
  const widths = <double>[250, 300, 350, 400, 450, 500, 600];
  const legOptions = kStirrupLegOptions;
  const barOptions = <double>[8.0, 10.0, 12.0];

  BeamResult? best;
  var bestDepth = 0.0, bestWidth = 0.0;
  var bestLegs = 2.0;
  var bestBar = 8.0;
  var governingKey = '';
  var governingArgs = <String>[];
  /// Records which condition set the depth. The key and its slots only: the
  /// sentence is the page's to build, in the reader's language.
  void gov(String key, List<String> args) {
    governingKey = key;
    governingArgs = args;
  }

  var flexureOnly = 0.0;

  (bool, BeamResult, double, double, double, double) tryAt(
    double depth,
    double w, {
    required bool cap,
  }) {
    if (cap && inp.maxDepthMm > 0 && depth > inp.maxDepthMm) {
      return (false, _dummy, 0, 0, 0, 0);
    }
    // cl 6-8-2-3-1 (أ), printed p.6-86 (PDF 279), read on the page: «لا يقل
    // عرض الكمرة عن ٠٫٣٠ من عمقها وبحد أدنى ٢٥٠ مم» - b >= 0.30 h and not less
    // than 250 mm. The ratio is of the depth, not 300 mm, and the clause sets
    // no minimum depth: a row that said "b >= 300, h >= 250" had turned the
    // ratio into a number and moved the floor to the wrong dimension.
    //
    // A 250 x 860 section is 0.291 and the clause refuses it, so the width is
    // not free to stay at the start value once the depth grows.
    // The clause is cl 6-8-2-3-1, «كمرات الإطارات ذات المطاولية الكافية» - a
    // beam of a ductile frame, not every beam. Applied to a building that has
    // no ductile frame it would widen every web in the project on a rule that
    // does not govern it, which is the same defect as printing a column rule on
    // a beam.
    final widthFloorApplies =
        inp.seismicBeam == true && inp.ductility == DuctilityLevel.adequate;
    if (widthFloorApplies && (w < 250.0 || w < 0.30 * depth)) {
      return (false, _dummy, 0, 0, 0, 0);
    }
    // cl 4-2-2-1-6-b: a web 400 mm or wider is detailed with four branches,
    // not two, so the search does not offer a two-leg stirrup at that width.
    // The rule is one home, shared with the panelled-beam engine.
    final legsFrom = stirrupLegsForWidth(w, depthMm: depth);
    for (final legs in legOptions.where((l) => l >= legsFrom)) {
      for (final bar in barOptions) {
        BeamResult run({double? dB, double? dT}) => designBeam(
          width: w,
          depth: depth,
          fcu: inp.fcu,
          fys: inp.fy,
          fy: inp.fy,
          cover: inp.coverMm,
          bottomBar: inp.bottomBarMm,
          topBar: inp.topBarMm,
          // The stirrup diameter the section is measured with is the one it is
          // detailed with. Before this, the depth used the input bar (8) while
          // the design detailed a 10, and the sheet printed both.
          stirrup: bar,
          muPos: sagging,
          muNegLeft: asNegLeft.abs(),
          muNegRight: asNegRight.abs(),
          qSupport: q,
          seismicBeam: inp.seismicBeam,
          ductility: inp.ductility,
          mildSteel: inp.mildSteel,
          flangeWidth: inp.flangeWidthMm,
          flangeLimitMm: inp.flangeLimitMm,
          flangeThicknessMm: inp.flangeThicknessMm,
          stirrupLegs: legs,
          stirrupBar: bar,
          torsionKnm: inp.torsionKNm,
          torsionType: inp.torsionType,
          torsionStirrupBar: bar,
          torsionLongBarMm: inp.torsionLongBarMm,
          hollowWallMm: inp.torsionWallMm,
          clearSpanM: torsionRegionM,
          unbracedLengthMm: unbracedMm,
          unbracedAssumed: !unbracedHeld,
          supportWidthMm: inp.supportWidthMm,
          supportWidthAssumed: inp.supportWidthAssumed,
          bearingReactionKN: bearingKN,
          dBottomOverride: dB,
          dTopOverride: dT,
        );
        var r = run();
        // The bars a design asks for may need two rows, and a two-row layer sits
        // lower than the one-row assumption the engine carries. Lay them out, and
        // design again at the depth they give - until the depth the design reports
        // is the depth its own bars produce, which is the only way one page can
        // carry one number. Three passes at most: the areas move a few per cent
        // and a loop that never settles would be a design that never settles.
        for (var pass = 0; pass < 3; pass++) {
          // A design in REVIEW can carry an area that is not a number (a torque
          // with no type yet), and a layout of NaN is not a layout: skip the pass
          // and let the REVIEW stand on its own number.
          final topNeed =
              (r.asNegLeft > r.asNegRight ? r.asNegLeft : r.asNegRight) >
                  r.asMinTotalMm2
              ? (r.asNegLeft > r.asNegRight ? r.asNegLeft : r.asNegRight)
              : r.asMinTotalMm2;
          if (!r.asPos.isFinite || !topNeed.isFinite) break;
          // A bar diameter of zero is a section nobody has stated yet: there is
          // no row to lay out and no depth to read off it.
          if (inp.bottomBarMm <= 0 || inp.topBarMm <= 0) break;
          final bottomLayout = beamBarLayout(
            requiredMm2: r.asPos,
            widthMm: w,
            coverMm: inp.coverMm,
            stirrupMm: bar,
            nominalMaxAggMm: inp.nominalMaxAggMm,
            sheetMm: [inp.bottomBarMm],
          );
          final topLayout = beamBarLayout(
            requiredMm2: topNeed,
            widthMm: w,
            coverMm: inp.coverMm,
            stirrupMm: bar,
            nominalMaxAggMm: inp.nominalMaxAggMm,
            sheetMm: [inp.topBarMm],
          );
          final double? dB = beamLayerDepthMm(
            depthMm: depth,
            coverMm: inp.coverMm,
            layout: bottomLayout,
          );
          final double? dT = beamLayerDepthMm(
            depthMm: depth,
            coverMm: inp.coverMm,
            layout: topLayout,
          );
          // The bars the design needs do not lay out in this web at any
          // diameter: there is no row, so there is no depth, and this section
          // is not a candidate. Designing it on `depth - cover` would put a
          // number on the sheet that no bar on the drawing sits at.
          if (dB == null || dT == null) {
            return (false, _dummy, 0, 0, 0, 0);
          }
          if ((dB - r.dBottom).abs() < 0.5 && (dT - r.dTop).abs() < 0.5) break;
          r = run(dB: dB, dT: dT);
        }

        // A row with no designed spacing has nothing to check against the
        // buildable minimum: it is skipped here, not given the maximum.
        final spacing = (r.sSupport ?? 0) > 0 ? r.sSupport! : r.sMax;
        // When the concrete alone cannot carry the shear, the stirrups are
        // doing structural work, and two T8 legs at 200 mm sit within one per
        // cent of the requirement at this size of beam. A margin that thin is
        // not a margin, so a section that needs stirrups is detailed with at
        // least T10. It is a detailing rule of this app, not a code clause.
        if (r.q > r.qcu && bar < 10) continue;
        // A section that cannot carry the torsion is not a candidate.
        if ((inp.torsionKNm ?? 0) > 0 &&
            (r.torsion == null ||
                r.torsion!.refused ||
                r.torsion!.steel == null)) {
          continue;
        }
        // Two moments, two faces. The sagging moment is carried on the bottom
        // steel, so it is read against the limit at dB; the hogging moment is
        // carried on the top steel, so it is read against the limit at dT. Only
        // the sagging one used to be compared, and it was compared at the wrong
        // face - so a section could be accepted for a hogging moment nobody
        // checked, on a beam where the support moment governs.
        final saggingOk = r.muLimBottom >= mu;
        final hoggingOk = r.muLimTop >= asNeg;
        // The maximum steel a section may carry, as a share of its gross
        // section. The minimum was enforced by construction - the areas are
        // chosen as max(required, minimum) - and the maximum was enforced
        // nowhere at all: a section small enough to need more steel than the
        // code allows was accepted, and the only thing standing between it and
        // a printed design was the flexure limit.
        final steelRatio =
            (r.asPos + (r.asNegLeft > r.asNegRight ? r.asNegLeft : r.asNegRight)) /
                (w * depth);
        final steelOk = r.steelFinite && steelRatio <= 0.04;
        if (saggingOk && hoggingOk && steelOk && spacing >= minBuildableSpacingMm) {
          return (true, r, depth, w, legs, bar);
        }
      }
    }
    return (false, _dummy, 0, 0, 0, 0);
  }

  // The lightest section that works: smallest concrete area b x d, and the
  // shallower of two equal areas. A beam does not get deeper when widening the
  // web will do, and it does not get wider when a little depth will do.
  var bestArea = double.infinity;
  for (var depth = 300.0; depth <= 1400.0; depth += 50) {
    // His rule sets a floor on the depth: a shallower section is not one he
    // would design, whatever it might carry.
    if (hisDepth > 0 && depth < hisDepth) continue;
    if (flexureOnly == 0) {
      final probe = designBeam(
        width: 250,
        depth: depth,
        fcu: inp.fcu,
        fys: inp.fy,
        fy: inp.fy,
        cover: inp.coverMm,
        bottomBar: inp.bottomBarMm,
        topBar: inp.topBarMm,
        stirrup: inp.stirrupMm,
        seismicBeam: inp.seismicBeam,
        ductility: inp.ductility,
        muPos: sagging,
        muNegLeft: asNegLeft.abs(),
        muNegRight: asNegRight.abs(),
        qSupport: q,
        mildSteel: inp.mildSteel,
        flangeWidth: inp.flangeWidthMm,
        flangeLimitMm: inp.flangeLimitMm,
        flangeThicknessMm: inp.flangeThicknessMm,
      );
      if (probe.muLimBottom >= mu && probe.muLimTop >= asNeg) {
        flexureOnly = depth;
      }
    }
    if (inp.maxDepthMm > 0 && depth > inp.maxDepthMm) continue;
    for (final w in widths) {
      final area = w * depth;
      if (area >= bestArea) continue;
      final (ok, r, d2, w2, legs, bar) = tryAt(depth, w, cap: true);
      if (ok) {
        best = r;
        bestDepth = d2;
        bestWidth = w2;
        bestLegs = legs;
        bestBar = bar;
        bestArea = area;
      }
    }
  }

  // Nothing fits under the headroom: step past it rather than leaving the beam
  // unsized, and let the card say the section eats the storey.
  var overran = false;
  if (best == null) {
    for (var depth = 300.0; depth <= 1400.0; depth += 50) {
      for (final w in widths) {
        final (ok, r, d2, w2, legs, bar) = tryAt(depth, w, cap: false);
        if (ok) {
          best = r;
          bestDepth = d2;
          bestWidth = w2;
          bestLegs = legs;
          bestBar = bar;
          overran = true;
          break;
        }
      }
      if (best != null) break;
    }
  }

  if (best == null) {
    return BeamDesign(
      governingKey: 'no section was sized, so nothing governed the depth',
      depthMm: 0,
      asPosMm2: 0,
      asNegMm2: 0,
      asMinMm2: 0,
      asMinTopMm2: 0,
      asNegFlexMm2: 0,
      muLimKNm: 0,
      muLimHogKNm: 0,
      muKNm: mu,
      muHogCarriedKNm: 0,
      qMPa: 0,
      qcuMPa: 0,
      qUmaxMPa: 0,
      stirrupSpacingMm: 0,
      stirrupMaxSpacingMm: 0,
      stirrupKg: 0,
      linkBarLengthM: 0,
      dBottomMm: 0,
      dTopMm: 0,
      fireLine: _fireLine(inp.firePeriodHours, covers: inp.covers,
          design: inp.designCover, designMm: inp.coverMm),
      widthMm: 0,
      stirrupLegs: 0,
      stirrupBarMm: 0,
      headroomM: 0,
      saggingKNm: sagging,
      hoggingKNm: asNeg,
      columnWidthM: inp.columnWidthM,
      shearKN: q,
      lateralLine:
          'not checked: no section was sized, so there is no section to '
          'check for lateral slenderness (cl 6-3-1-7, p.6-38)',
      bearingLine:
          'not checked: no section was sized, so there is no loaded area to '
          'check for bearing (cl 4-2-4-1)',
      assumptions: const [
        'No section up to 1400 mm deep and 600 mm wide carries this moment and this shear with a '
            'buildable stirrup spacing. The section is not sized, and nothing is shown as if it were.',
      ],
    );
  }

  final chosen = best;
  final spacing = (chosen.sSupport ?? 0) > 0 ? chosen.sSupport! : chosen.sMax;
  final headroom = inp.maxDepthMm > 0
      ? inp.headroomM + (inp.maxDepthMm - bestDepth) / 1000
      : inp.headroomM;
  if (overran) {
    gov(
      'no section fits the {0} m headroom: the shallowest section that works still leaves {1} m, and the card says so',
      [inp.headroomM.toStringAsFixed(1), headroom.toStringAsFixed(2)],
    );
  } else if (flexureOnly > 0 && flexureOnly < bestDepth) {
    gov(
      'shear and the buildable stirrup spacing: flexure alone would have allowed {0} mm',
      [flexureOnly.toStringAsFixed(0)],
    );
  } else if (bestWidth > 250) {
    gov(
      'shear: the web was widened from 250 mm to {0} mm rather than making the beam deeper',
      [bestWidth.toStringAsFixed(0)],
    );
  } else if (bestLegs > 2 || bestBar > inp.stirrupMm) {
    gov(
      'shear: carried by {0} legs of T{1} at {2} mm, so the depth did not have to grow for it',
      [
        bestLegs.toStringAsFixed(0),
        bestBar.toStringAsFixed(0),
        spacing.toStringAsFixed(0),
      ],
    );
  } else {
    gov(
      chosen.q <= chosen.qcu
          ? 'flexure; the concrete alone carries the shear'
          : 'flexure, with stirrups carrying the excess shear',
      const [],
    );
  }

  // The bars the section actually has: the area the flexure chose, over one
  // bar's area. A count read off the drawing would be the same number, and this
  // one cannot drift from the area the design printed.
  // The same count the drawing and the report print, from the same function:
  // this read `max(1, round(area / one))` while the bar call read
  // `max(2, ceil(area / one))`, so a beam could be checked with two bars and
  // drawn with three.
  final bool crackOnTop = inp.serviceMomentHogging ?? false;
  final double crackBarDia = crackOnTop ? inp.topBarMm : inp.bottomBarMm;
  final int crackBarCount =
      barCountFor(crackOnTop ? chosen.asNegRight : chosen.asPos, crackBarDia);
  final BeamCrackResult crackResult = beamCrack(
    bMm: bestWidth,
    hMm: bestDepth,
    coverMm: inp.coverMm,
    barDiaMm: crackBarDia,
    barCount: crackBarCount,
    serviceMomentFace: crackOnTop ? 'top (hogging)' : 'bottom (sagging)',
    fcu: inp.fcu,
    fy: inp.fy,
    serviceMomentKnm: inp.serviceMomentKnm,
    section: inp.exposureSection,
    ecMpa: inp.ecMpa,
  );
  // The depth search above picks the section on flexure and shear; the crack
  // comes after it. So a beam can pass both and still print a width over جدول
  // (٤-١٢), with nothing on the page saying what would suffice. This is that
  // number, computed by re-running the same check on a deeper section.
  final double? crackFixDepth = crackResult.width == null ||
          crackResult.width!.passes
      ? null
      : crackRequiredDepthMm(
          bMm: bestWidth,
          startDepthMm: bestDepth,
          coverMm: inp.coverMm,
          barDiaMm: crackBarDia,
          barCount: crackBarCount,
          fcu: inp.fcu,
          fy: inp.fy,
          serviceMomentKnm: inp.serviceMomentKnm,
          section: inp.exposureSection,
        );
  return BeamDesign(
    result: chosen,
    governingKey: governingKey,
    governingArgs: governingArgs,
    crack: crackResult,
    crackFixDepthMm: crackFixDepth,
    review: chosen.review ??
        (inp.cantileverApproximate
            ? trf('beams.cantilever_two_way', [
                inp.cantileverWidthM.toStringAsFixed(2),
              ])
            : null),
    depthMm: bestDepth,
    asPosMm2: chosen.asPos,
    // The area, not the moment. This line once passed the moment through as
    // the area, which is why the card printed a hogging requirement of 99 mm2
    // beside a design moment of 98.9.
    asNegMm2: chosen.asNegLeft > chosen.asNegRight
        ? chosen.asNegLeft
        : chosen.asNegRight,
    asMinMm2: chosen.asMinTotalMm2,
    asMinTopMm2: chosen.asMinTopMm2,
    asNegFlexMm2: chosen.asNegFlexMm2,
    // The moment is sagging: it is carried on the bottom steel, so the limit it
    // is read against is the one at dB. `muLimTop` here made flexureOk true for
    // a section whose bottom face was short.
    // The bars the section will have, not the area the flexure solved for:
    // the count rounds up to whole bars, and the check is on what is built.
    muCarriedKNm: momentCarriedKNm(
      asMm2: printedBarAreaMm2(chosen.asPos, inp.bottomBarMm),
      dMm: chosen.dBottom,
      bMm: inp.flangeWidthMm > bestWidth ? inp.flangeWidthMm : bestWidth,
      fcu: inp.fcu,
      fy: inp.fy,
    ),
    // The hogging face is the web, not the flange: the flange is in tension
    // over a support, so the width that carries it is the web's. Using the
    // flange width here (as the sagging face legitimately does) read 93.3 kNm
    // where the section carries 87.3, and printed 0.911 for a 0.973.
    muHogCarriedKNm: momentCarriedKNm(
      asMm2: printedBarAreaMm2(chosen.asNegRight, inp.topBarMm),
      dMm: chosen.dTop,
      bMm: bestWidth,
      fcu: inp.fcu,
      fy: inp.fy,
    ),
    muLimKNm: chosen.muLimBottom,
    muLimHogKNm: chosen.muLimTop,
    muKNm: mu,
    qMPa: chosen.q,
    qUmaxMPa: chosen.qUmax,
    qcuMPa: chosen.qcu,
    stirrupSpacingMm: spacing,
    stirrupMaxSpacingMm: chosen.sMax,
    stirrupKg: chosen.stirrupKg,
    linkBarLengthM: chosen.linkBarLength,
    dBottomMm: chosen.dBottom,
    dTopMm: chosen.dTop,
    fireLine: _fireLine(inp.firePeriodHours, covers: inp.covers,
          design: inp.designCover, designMm: inp.coverMm),
    widthMm: bestWidth,
    stirrupLegs: bestLegs,
    stirrupBarMm: bestBar,
    headroomM: headroom,
    saggingKNm: sagging,
    hoggingKNm: asNeg,
    columnWidthM: inp.columnWidthM,
    shearKN: q,
    lateralLine: chosen.lateralLine,
    bearingLine: chosen.bearingLine,
    lateralOk: chosen.lateralOk,
    bearingOk: chosen.bearingOk,
    seismicStirrups: chosen.seismicStirrups,
    assumptions: [
      'The section is the engine\'s: depth, width and stirrup arrangement are chosen here, starting '
          'from his 250 mm width.',
      'Flexure and shear are his workbook\'s formulas (Beams AN8 to CF8), checked against his cells.',
      'A stirrup spacing below 75 mm is treated as a section that is too small. That floor is '
          'engineering judgement, not a code value.',
      'The after-finishes deflection row is stated with Eqs 4-78 and 4-79 and quantity Eq 4-80, and '
          'left open: his sheet marks it not yet checked, so no deflection number is claimed. '
          'The print gives two clauses the same number on this page, so the row cites the equations. '
          'Torsion is not in this design yet and is not claimed.',
      'الترابط مش محسوب، ونقطة القطع مش محسوبة، والوصلة مش محسوبة: المحرك مبيطلعش ⁦Ld⁩ ولا ⁦lap⁩ ولا '
          'طول تقطيع، والشاشة مش بتعرض أي رقم فيهم بدل ما تسيب خانة فاضية تتقري كإنها نجحت.',
    ],
  );
}

final _dummy = BeamResult(
  0, // dBottom
  0, // dTop
  0, // asMin
  0, // asMinTop
  0, // asNegFlex
  0, // asPos
  0, // asNegLeft
  0, // asNegRight
  0, // muLimTop
  0, // muLimBottom
  0, // muTop
  0, // muBottom
  0, // q
  0, // qcu
  '', // qBoundary
  '', // asBoundary
  0, // sSupport
  0, // sCalc
  0, // sMax
  0, // asv
  0, // asvReq
  0, // count
  0, // linkBarLength
  0, // stirrupKg
  0, // qUmax
  StirrupDetail.of(
    bMm: 0,
    hMm: 0,
    coverMm: 0,
    diaMm: 8,
    barDiaMm: 16,
    spacingMidMm: 0,
    spacingEndMm: 0,
    count: 0,
    innerTieCount: 0,
  ),
  2, // legs
);

/// The fire line, read from the cover he typed rather than from a sentence
/// written into this file.
///
/// The period is two hours, which he set, so the beam's own cover field is the
/// one that decides: plain cover, plaster as equivalent cover, or short of the
/// requirement with the number printed beside his.
String _fireLine(
  double? hours, {
  CoverInputs covers = const CoverInputs(),
  DesignCover? design,
  double designMm = 0,
}) {
  final f = covers.beam;
  if (hours == null) {
    return 'not evaluated: no fire period set, and none assumed';
  }
  final widthNote = covers.beamWidthOk
      ? ''
      : '. The table also asks for a width of at least '
            '${covers.beamMinimumWidthMm.toStringAsFixed(0)} mm '
            '${covers.beamContinuous ? 'continuous' : 'simply supported'}, and this line is '
            '${covers.beamWidthMm.toStringAsFixed(0)} mm';
  if (hours == CoverInputs.firePeriodHours) {
    // The cover the beam is built at is one number that satisfies the fire
    // clause and جدول (٤-١٣) together, so the line states all three numbers and
    // which one set it. It used to compare the typed 25 against the fire 30 and
    // print a failure the design had already answered.
    if (design != null && designMm > 0) {
      final fire = design.fireMm;
      final table = design.table;
      final parts = <String>[
        'Cover ${designMm.toStringAsFixed(0)} mm',
        if (fire > 0)
          '${fire.toStringAsFixed(0)} mm from the fire clause (${f.table})',
        if (table != null)
          '${table.tableMm.toStringAsFixed(0)} mm from table 4-13 (section '
              '${table.section.number})',
        if (design.durabilityMm > 0)
          '${design.durabilityMm.toStringAsFixed(0)} mm from the durability '
              'tables (2-21 to 2-23)',
        '${design.typedMm.toStringAsFixed(0)} mm typed',
      ];
      final governs = switch (design.governs) {
        CoverGoverns.fire => 'the fire clause governs',
        CoverGoverns.table => 'table 4-13 governs',
        CoverGoverns.bar => 'the largest bar governs',
        CoverGoverns.durability => 'the durability tables (2-21 to 2-23) '
            'govern',
        CoverGoverns.typed => 'the typed cover governs',
      };
      final fireState = fire <= 0
          ? 'no fire cover is taken: the fire period is not entered '
                '(cover/fireHours), and a period nobody entered is not a '
                'requirement'
          : (designMm + 1e-9 >= fire
                ? 'the fire requirement is met'
                : 'SHORT of the fire requirement');
      return '${parts.join('; ')}; $governs - $fireState$widthNote';
    }
    return '${covers.verdictLine(f)}$widthNote';
  }
  return '${hours.toStringAsFixed(0)} h: REVIEW, not a pass. Only the two-hour row is transcribed, so no '
      'cover can be checked against the ${hours.toStringAsFixed(0)} hour row';
}

/// The moment a steel area carries at an effective depth: Mu = fcd b x
/// (d - x/2), with x = As fyd / (fcd b) capped at d. The same relation the
/// flexure curve draws, public so the rule is tested where it is written and
/// nothing has to copy the formula.
double momentCarriedKNm({
  required double asMm2,
  required double dMm,
  required double bMm,
  required double fcu,
  required double fy,
}) {
  if (asMm2 <= 0 || dMm <= 0 || bMm <= 0 || fcu <= 0 || fy <= 0) return 0;
  final fcd = 0.67 * fcu / 1.5;
  final fyd = fy / 1.15;
  final x = asMm2 * fyd / (fcd * bMm) > dMm
      ? dMm
      : asMm2 * fyd / (fcd * bMm);
  return fcd * bMm * x * (dMm - x / 2) / 1e6;
}

/// Whether a carried moment is enough for the demand. Separate from
/// [momentCarriedKNm] because the two questions - what the section carries,
/// and whether that is enough - are answered by different numbers.
bool momentCapacityAdequateFor({
  required double carriedKNm,
  required double demandKNm,
}) => carriedKNm > 0 && carriedKNm + 1e-9 >= demandKNm;
