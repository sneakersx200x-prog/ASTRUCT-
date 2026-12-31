import '../loads/combination_engine.dart';
import '../model/building_model.dart';
import '../column/column_engine.dart';
import '../column/effective_length.dart';
import '../column/columns_config_of.dart';
import '../misc/frame3_for_model.dart';
import '../../input/tools/development_length.dart';
import '../../input/covers/cover_table.dart'
    show CoverColumn, CoverRequirement, coverFromTable;
import '../../input/tools/crack_width.dart' show ExposureSection;
// Isolated footings, reproducing the Footings sheet of build311.
//
// The chain is the workbook's: the column's factored load and moment come in,
// the footing is sized on the allowable soil pressure, then punching, one-way
// shear and flexure give the depth, and the steel is the larger of the bending
// requirement and the minimum. On this model the depth is set by column-bar
// anchorage, not by any of those three, and the steel is the minimum on most
// footings. Both facts are carried in the result so the screen can say them.

import 'dart:math' as math;

import '../../input/tools/k_limits.dart';
import '../../input/tools/bar_spacing.dart';
import 'bearing_engine.dart';
import '../../results/check.dart';
import '../../results/uplift.dart';
import 'footing_seismic.dart';
import '../seismic/seismic_engine.dart';
import '../../results/footing_seismic.dart';

enum FootingType {
  interior(1),
  edge(2),
  corner(3);

  const FootingType(this.code);
  final int code;

  static FootingType of(int code) => switch (code) {
    1 => FootingType.interior,
    2 => FootingType.edge,
    _ => FootingType.corner,
  };

  String get labelAr => switch (this) {
    FootingType.interior => 'داخلي',
    FootingType.edge => 'طرفي',
    FootingType.corner => 'ركني',
  };
}

/// Inputs and constants, all from the workbook's Inputs, Loads and Tables
/// sheets. Defaults are the current state of build311.
/// 6-7-1 item 3, p.6-69: the shrinkage and temperature steel is 0.10 % and not
/// less than 20 % of the main steel, and the engine holds each direction to a
/// quarter of the other, which is stricter.
///
/// It is a clamp on the two computed areas, and it is unreachable through the
/// engine as it stands: measured over eight footings from a 150 mm column to a
/// 10000 mm one, the ratio of the two directions converges on about 3.5 and
/// never reaches 4, because both areas grow with the footing at the same rate
/// for the bar diameters and spacings the engine offers. It stays because it is
/// a code rule and not an optimisation - a larger bar or a different spacing
/// changes that ratio - and it is tested directly on this function rather than
/// through a design that cannot reach it.
(double, double) quarterOfEachOther(double asB, double asL) {
  final main = math.max(asB, asL);
  final floor = main / 4;
  return (math.max(asB, floor), math.max(asL, floor));
}

class FootingsConfig {
  const FootingsConfig({
    // No default, and no number assumed: the allowable bearing pressure is
    // read from the soil report, and an indicative table is not a substitute
    // for it. The 250 kPa every footing here used to be designed on came from
    // such a table. Null until the project enters the value; the screen
    // refuses without it.
    this.qAllow,
    // No default here. The screen opens the field on 18 kN/m3 and marks it as
    // a reference value the engineer must replace from the soil report; that
    // mark is the difference between a number the app declares and a number it
    // invents. A caller that does not state the density gets a refusal that
    // names it, because a pad weighed on a density nobody entered is a pad for
    // another site - and a design that quietly filled one in is how that
    // happened before.
    this.soilDensity,
    // No default. The founding depth sets the overburden the net pressure is
    // taken with and the excavation the quantities are counted on; 1.5 m stood
    // in for it and made both look like this project's numbers.
    this.foundingDepth,
    this.assumedThicknessM = 0.6,
    this.minThicknessMm = 400,
    this.leanThicknessMm = 100,
    this.workingSpaceM = 0.3,
    // The same shape as the soil density: the screen opens the field on 25
    // kN/m3 and marks it, and an engine handed no value refuses rather than
    // weighing the pad on a number the caller never stated.
    this.concreteDensity,
    this.exposureSection,
    this.coverOverrideMm,
    this.correctedCover = false,
    this.columnBarMm = 16,
    this.footingBarMm = 16,
    // 40 phi, cl. 4-2-5-1-ج p 4-51: the code floor for a ribbed bar in
    // compression. Not a tunable: it is the clause.
    this.dowelCompressionFactor = 40,
    this.dowelTensionFactor = 50,
    this.slabK = 0.6,
    this.muMinPlain = 0.25,
    this.muMinDeformed = 0.15,
    this.maxSizeM = 4,
    // No default, and for a reason the audit gave a number to: As ∝ 1/fy, so a
    // C30/400 footing carrying a 500-grade bar got 25 % more steel than its
    // grade asks for, and punching and one-way shear go with sqrt(fcu), so a
    // 40 MPa footing was designed 13 % weaker than it is. The project's grades
    // or no design: the screen sets them from the project's materials and this
    // config refuses while they are absent.
    this.fcu,
    this.fy,
    this.betaInterior = 1.15,
    this.betaEdge = 1.30,
    this.betaCorner = 1.50,
    this.gammaC = 1.5,
    // The sheet computes this: Footings!B9 = MIN(Tables!C101, Loads!C32 /
    // Loads!C35). It used to be the number that division gave on one project,
    // 1.44496908375492, carried as a constant - right until the dead/live split
    // changes and then silently wrong. A screen now sets it from the project's
    // own loads through FootingsProject.setServiceRatio; the value here is only
    // the starting point, and serviceRatioCapped says whether the 1.5 ceiling
    // is what decided it.
    // No default. 1.44496908375492 was the division Loads!C32 / Loads!C35 gave
    // on one project, frozen to fifteen digits and carried as if it were a
    // property of footings. It is the dead/live split of the loads the footing
    // is under, so it is read from this project's loads, and a project that has
    // not got them has no service load to size on.
    this.serviceRatio,
    this.serviceRatioCapped = false,
    this.minThicknessStep = 50,
    this.iterateSizing = true,
    // The three numbers a sliding or overturning check is compared with, and
    // they are the footings' own inputs: a base that carries wind and no
    // earthquake still has to be checked for sliding, and a friction
    // coefficient that can only be stated on the seismic page made that check
    // impossible for exactly that building. Null is not a number: the row says
    // which one it is waiting for.
    //
    // ECP 203-2025 asks for the check (8-8-2-4 p.151) and prints no mu; the
    // acceptance factors are not printed either. They are the engineer's, and
    // the screen marks a reference value as a reference value.
    this.frictionCoefficient,
    this.requiredSlidingFactor,
    this.requiredOverturningFactor,
  });

  /// The allowable bearing pressure, kN/m². Null when the project has not
  /// entered one: there is no default, because the only default available is a
  /// table the register refuses.
  final double? qAllow;

  /// The soil density, kN/m3, from the soil report. Null when it is not
  /// entered: the net pressure and the soil weight both come from it.
  final double? soilDensity;

  /// The founding depth below ground, m. Null until the project enters it from
  /// its own drawings or its engineer's decision: there is no default, because
  /// the overburden and the excavation both scale with it.
  final double? foundingDepth;
  final double assumedThicknessM;
  final double minThicknessMm;
  final double leanThicknessMm;
  final double workingSpaceM;

  /// The reinforced concrete density, kN/m3. Null when it is not entered:
  /// the net pressure and the pad weight both come from it.
  final double? concreteDensity;

  /// The friction coefficient between the base and the soil, the engineer's
  /// number: ECP 203-2025 asks for the sliding check (8-8-2-4 p.151) and
  /// prints no value for mu. It is a footing input, not a seismic one - a
  /// building carrying wind and no earthquake slides like any other.
  final double? frictionCoefficient;

  /// The acceptance factors the check is compared with. The code requires
  /// equilibrium and prints no factor in the pages read, so a factor is the
  /// engineer's, and a check without one is not a pass.
  final double? requiredSlidingFactor;
  final double? requiredOverturningFactor;

  /// The project's exposure section, جدول (٤-١١) p.4-68, read from the one
  /// field every element reads (`cover/crackSection`). The section is 4-11's;
  /// the w_k,max it carries into the crack check is جدول (٤-١٢) p.4-69, and
  /// `ExposureSection.wMaxMm` is that table's four values.
  ///
  /// It used to be an `int exposureClass = 2`: a third axis beside the
  /// chapter-4 section and the chapter-2 class, four values wide like both of
  /// them, so a wrong one of the three passed for the right one. Null is a
  /// project that has not chosen a section, and then no chapter-4 cover is
  /// claimed: the sheet's 50 mm stands and [coverGoverns] says why.
  final ExposureSection? exposureSection;

  /// A cover typed over the table. Null means the table governs, which is the
  /// normal case.
  final double? coverOverrideMm;

  /// Which of the two rules sets the cover and the depth to the steel.
  ///
  /// Off - the default - is his own workbook's rule: a 50 mm cover and 1.5 bar
  /// diameters to the steel. His sheets are the reference every number on this
  /// screen is checked against, so the app reproduces them.
  ///
  /// On is the corrected reading: the cover comes off Table 4-13 (never less
  /// than the largest bar) and the depth to the steel is one bar diameter, not
  /// one and a half. It is the more accurate reading of the code and it comes
  /// out thinner - 33 mm on F1, 681 against his 714 - so it is an option he
  /// turns on, never something the app decides for him.
  final bool correctedCover;

  /// The cover his workbook designs with.
  static const double sheetCoverMm = 50;

  /// The depth from the top of the footing to the steel: his sheet adds one and
  /// a half bar diameters, the corrected rule adds one.
  double get barDepthMm => correctedCover ? footingBarMm : 1.5 * footingBarMm;

  /// Table 4-13, p 4-72 (PDF 152), the **general** column: beams, columns and
  /// footings. The table has a second pair of columns for walls and solid
  /// slabs, which is smaller; a footing does not read that pair.
  /// Weaker concrete takes the larger cover, which is the direction the table
  /// runs: f_cu <= 25 is one step more than f_cu > 25 in every class.
  /// A grade the project has not entered takes the larger cover of each pair:
  /// the table's own direction (weaker concrete, more cover), and the design is
  /// refused before this number is used for anything.
  /// Null when the project holds no exposure section: there is no chapter-4
  /// cell to read, and a number invented for it would be a cover from a table
  /// nobody opened.
  CoverRequirement? get coverFromTableMm {
    final section = exposureSection;
    if (section == null) return null;
    return coverFromTable(
      section: section,
      column: CoverColumn.general,
      fcu: fcu ?? 0,
      largestBarMm: footingBarMm,
    );
  }

  /// The cover the section is designed with: the exposure table's value, and
  /// never less than the largest bar in it (Table 4-13's second sentence).
  ///
  /// The fire table is not read here. A footing is buried: it is not an element
  /// exposed to a fire, and a fire rating would add 15 mm of concrete to every
  /// pad in the building for a condition it never sees. Fire cover belongs to
  /// the beams, columns, slabs and walls, where it already is.
  /// The typed cover and the table are both floors: a pad typed at 30 mm in a
  /// section-3 project is still built at the table's 35, because the cover is
  /// the greater of what the engineer typed and what جدول (٤-١٣) asks. The
  /// sheet's 50 mm stays the value when no section is chosen or the corrected
  /// rule is off.
  double get coverMm {
    final override = coverOverrideMm ?? sheetCoverMm;
    if (!correctedCover) return override;
    final table = coverFromTableMm;
    if (table == null) return override;
    return math.max(override, table.requiredMm);
  }

  /// Which of the three governs, in the words the screen prints.
  String get coverGoverns {
    if (!correctedCover) return 'his sheet\'s cover, 50 mm';
    final table = coverFromTableMm;
    if (table == null) {
      return 'the cover typed, ${(coverOverrideMm ?? sheetCoverMm).toStringAsFixed(0)} mm: '
          'the exposure section is not chosen, so table 4-13 is not read';
    }
    final typed = coverOverrideMm ?? sheetCoverMm;
    if (table.requiredMm <= typed) {
      return 'the cover typed, ${typed.toStringAsFixed(0)} mm, over the table\'s '
          '${table.tableMm.toStringAsFixed(0)} (section ${table.section.number})';
    }
    if (table.barGoverns) {
      return 'the largest bar, ${footingBarMm.toStringAsFixed(0)} mm, over the table\'s '
          '${table.tableMm.toStringAsFixed(0)} (section ${table.section.number})';
    }
    return 'Table 4-13, p 4-72, general column, section ${table.section.number}';
  }

  final double columnBarMm;
  final double footingBarMm;
  final double dowelCompressionFactor;
  final double dowelTensionFactor;

  /// K_lim, from the grade rather than frozen at the fy 400 value. See
  /// k_limits.dart for the chain it comes from.
  double get kLimit => kKlimFor(fy!);
  final double slabK;
  final double muMinPlain;
  final double muMinDeformed;
  final double maxSizeM;

  /// The concrete and steel grades the design runs on. Null when the project
  /// has not entered them: a footing is not designed on the engine's own.
  final double? fcu;
  final double? fy;
  final double betaInterior;
  final double betaEdge;
  final double betaCorner;

  /// The concrete partial factor, the gamma_c of the resistance equations. It
  /// was 1.5 hard-wired into two literals before, so the resistance could not
  /// follow the concrete.
  final double gammaC;

  /// The sheet's factored-over-service ratio, Loads!C6 territory: a ratio of
  /// the project's loads, not a code number, so it is not derived from fcu or
  /// from any factor.
  final double? serviceRatio;

  /// True when `Tables!C101`'s 1.5 is what set [serviceRatio] rather than the
  /// project's loads. A ratio that hit its ceiling is a different statement from
  /// one that came out of a division, and the sheet prints which.
  final bool serviceRatioCapped;
  final double minThicknessStep;

  /// Whether the sizing is iterated on the thickness the design adopts. On by
  /// default, because the net allowable depends on that thickness. Off gives
  /// the sheet's own single pass on the 600 mm assumption, which is what the
  /// before/after table and the card's comparison line need.
  final bool iterateSizing;

  double get fcd => 0.67 * fcu! / 1.5;
  double get fyd => fy! / 1.15;
  double get leanThicknessM => leanThicknessMm / 1000;

  double beta(FootingType t) => switch (t) {
    FootingType.interior => betaInterior,
    FootingType.edge => betaEdge,
    FootingType.corner => betaCorner,
  };

  /// Tables!C84: 40 phi in compression for deformed bars at fy 400.
  double get dowelCompressionMm => dowelCompressionFactor * columnBarMm;

  /// The tension multiple from the same table, used by the sheet's own check.
  double get dowelTensionMm => dowelTensionFactor * columnBarMm;

  /// A copy with the haunch thickness replaced, and nothing else touched.
  ///
  /// Only the one field: this class is a workbook's constants, and a general
  /// copyWith would invite a caller to change a constant that is a clause.
  FootingsConfig withMinThickness(double mm) => FootingsConfig(
    qAllow: qAllow,
    soilDensity: soilDensity,
    foundingDepth: foundingDepth,
    assumedThicknessM: assumedThicknessM,
    minThicknessMm: mm,
    leanThicknessMm: leanThicknessMm,
    workingSpaceM: workingSpaceM,
    concreteDensity: concreteDensity,
    exposureSection: exposureSection,
    coverOverrideMm: coverOverrideMm,
    correctedCover: correctedCover,
    columnBarMm: columnBarMm,
    footingBarMm: footingBarMm,
    dowelCompressionFactor: dowelCompressionFactor,
    dowelTensionFactor: dowelTensionFactor,
    slabK: slabK,
    muMinPlain: muMinPlain,
    muMinDeformed: muMinDeformed,
  );
}

/// The two densities' declared defaults, kN/m3: typical soil, typical
/// reinforced concrete. Named here so a sheet or a screen can say which number
/// it is printing rather than leaving the reader to guess whose it is.
const double kSoilDensityDefault = 18;
const double kConcreteDensityDefault = 25;

/// One footing: the column it carries, from the columns module.
/// The refusal when the resultant leaves the kern.
///
/// 6-7-2-1, p.6-69, allows a linear pressure distribution over the whole base
/// when the load is eccentric. That distribution has a tension side as soon as
/// 6 ex/B + 6 ey/L passes one, and soil takes no tension: the base lifts off,
/// the contact area shrinks and the real pressure is no longer linear over B
/// and L. The code we hold prints no rule for the lifted case, so this engine
/// computes no pressure for it and says why. A negative minimum pressure would
/// otherwise be printed as a pressure, and read as one.
const String footingOutsideKern =
    'the resultant is outside the kern (6 ex/B + 6 ey/L > 1), so part of the base lifts off the soil. 6-7-2-1, p.6-69, assumes a linear pressure over the whole base, and the 2025 print carries no rule for the lifted case, so no pressure is given here rather than a number the soil cannot take.';

/// The pressure on the reduced area, when the resultant leaves the kern.
///
/// The print we hold has no clause for the lifted case, and a footing designed
/// outside the kern does not stop existing because the paper is silent: the
/// engineer with that pad in front of him will reach for a number, by hand or by
/// leaving the page. A named method is better than both - so the pressure is
/// computed on B' = B - 2e and L' = L - 2e, and the row says in words that this
/// is an analysis method and not a clause of ECP 203-2025. The verdict stays
/// REVIEW for the same reason: a method is not a clause, and a green mark would
/// say it was.
/// The refusal when the resultant leaves the base itself.
///
/// [footingOutsideKern] is the kern - 6 ex/B + 6 ey/L over one - and past it the
/// base lifts off but still carries the load on the contact that is left. When
/// the eccentricity reaches half the dimension, B' = B - 2e is zero: there is no
/// contact left, the pad turns over, and there is nothing to put a pressure or a
/// bar area on. A pad that answers this with a steel area is a pad nobody can
/// build, and the number reads as a design.
const String footingOutsideBase =
    'the resultant is outside the base itself: the eccentricity is {0} of the '
    'footing dimension, past half of it, so no part of the base is in contact '
    'and the footing turns over. No size, no pressure and no steel are given '
    'here: the pad has to be enlarged, or the column moved, and then designed '
    'again.';

const String footingReducedAreaMethod =
    'reduced area: B\' = B - 2e and L\' = L - 2e, the load carried on the contact that is left. This is an analysis method, not a clause of ECP 203-2025 - the print we hold has no rule for the lifted case (6-7-2-1, p.6-69 assumes full contact) - so the row reads REVIEW and not PASS.';

class FootingInput {
  const FootingInput({
    this.name = '',
    required this.code,
    required this.type,
    required this.puKN,
    required this.deadKN,
    required this.columnBMm,
    required this.columnHMm,
    required this.mxKNm,
    required this.myKNm,
    this.dowelCount = 8,
    this.momentsEntered = true,
    this.puMinKN,
    this.seismicAxialKN,
    this.horizontalKN,
    this.lateralCaseName,
    this.overturningMomentKNm,
    this.frictionCoefficient,
    this.requiredSlidingFactor,
    this.requiredOverturningFactor,
  });

  /// The column's name, C1, C2 ... as the column design names it. Carried so a
  /// footing this engine refuses can be named in the table instead of vanishing
  /// from it.
  final String name;

  /// The axial under the seismic combination of 8-5, not the gravity one: a
  /// sliding check done on the gravity axial is a check of a load case the
  /// earthquake is not in.
  final double? seismicAxialKN;

  /// The horizontal load that arrives at this footing, from the base shear by
  /// way of the frames and the columns. Null when a link is not stated, and
  /// then the equilibrium checks are NOT COMPUTED rather than passed.
  ///
  /// WHERE THIS COMES FROM: the lateral cases the caller passes, solved on the
  /// frame, each column's base reaction read off the case that pushes it
  /// hardest (`ColumnLateralAction`, built below from `lateralCases`). Null
  /// when no case is passed, and then the equilibrium checks are NOT COMPUTED
  /// rather than passed.
  ///
  ///  * [overturningMomentKNm] is NOT the reaction moment that comes back with
  ///    it. The column base in this model is pinned, so the reaction moment is
  ///    zero - not because the footing does not overturn, but because a pin
  ///    carries no moment. Taking that zero would print "overturning: safe" on
  ///    a footing that turns over, which is worse than NOT COMPUTED. It is
  ///    computed from the force:
  ///
  ///        M = H x the leg from the base to where the force is applied
  ///              + N x the eccentricity of the axial
  ///
  ///    with the leg and the eccentricity from the model and N the dead at the
  ///    base ([deadKN]). If either the leg or the eccentricity is not in the
  ///    model, the row stays NOT COMPUTED and names which one is missing.
  final double? horizontalKN;

  /// The case the two numbers above came from, by name, so the row can print
  /// where it got them: 'sliding: computed from seismic x'. Null when no case
  /// reached this footing.
  final String? lateralCaseName;

  /// The overturning moment at the footing, from the same lateral analysis.
  final double? overturningMomentKNm;

  /// mu, and the two factors of 8-8-2-4. The clause prints no factor, so these
  /// are the engineer's numbers and they are printed beside the result.
  final double? frictionCoefficient;
  final double? requiredSlidingFactor;
  final double? requiredOverturningFactor;

  final String code;
  final FootingType type;
  final double puKN;

  /// The smallest axial the column puts on this footing, kN, positive
  /// downwards - the 0.90 D side of the combinations, which is where a footing
  /// lifts off if it ever does.
  ///
  /// Null is NOT "no uplift": it is "nobody computed a minimum axial", and the
  /// check says exactly that rather than passing the base as compressed. The
  /// design does not read this field - [puKN] is still the load the pad is
  /// sized on - so a null here changes no number and only changes what the
  /// page admits to.
  final double? puMinKN;

  /// The column's service dead axial at the base, kN, positive downwards.
  ///
  /// Null means not recorded, never zero: a footing whose column carries no
  /// dead has no 0.90 D to stand on, and the equilibrium checks name the
  /// missing input instead of passing on a number nobody recorded.
  ///
  /// Required, so every place that makes a footing says which it is. The
  /// workbook's own rows and the sample sets hold one reaction and no split,
  /// and they pass an explicit null: "not held" is a statement, and a default
  /// is a silence a new call site can inherit by forgetting.
  final double? deadKN;
  final double columnBMm;
  final double columnHMm;

  final double mxKNm;
  final double myKNm;
  final int dowelCount;

  /// Whether the two moments above are numbers somebody has, or the zero a
  /// missing one leaves behind.
  ///
  /// Zero is a moment: a footing designed on zero moment and one designed on a
  /// moment nobody supplied come out at the same size, and only one of them is
  /// a design. A row built from the model says which it is, and the list this
  /// replaces could not say it at all.
  final bool momentsEntered;
}

/// One combination the footing stands under: its own axial, and the two moments
/// that come with it.
///
/// The axial is not a property of the column - it is a property of the
/// combination. Gravity gives the column's factored load; 0.90 D - E_v gives a
/// smaller one, and a footing sized on gravity alone is a footing that has never
/// stood in the combination the earthquake puts it in.
class _FootingActions {
  const _FootingActions(this.name, this.n, this.mx, this.my);
  final String name;
  final double n;
  final double mx;
  final double my;
}

/// One designed footing: the row of the sheet.
/// Eq [6-59], printed p.6-70 (PDF 261): the short-direction steel of a footing
/// is not spread evenly. The central band carries
///
///   A_sm / A_s = 2 / ((A / B') + 1) = 2B' / (A + B')
///
/// of the total short-direction steel, and the remainder is spread over the two
/// outer bands.
///
/// **B' is not the footing's short side.** The clause defines the band's width
/// as the short side of the footing **or** the dimension of the column parallel
/// to the long direction plus the footing's thickness, **whichever is greater**.
/// Taking B' = B is right only while the column is small against the footing;
/// a 600 mm column on a 1.5 m footing with a 700 mm thickness gives a 1300 mm
/// band on a 1750 mm short side, and the share is 2×1300/(3500+1300) = 54%,
/// not 67%. The 67% at A/B = 2 is what the formula gives when the short side
/// governs - a result, not a constant.
///
/// **The direction of the error matters and it is not conservative.** Steel
/// spread evenly puts B/A of the total in a band of width B. The clause asks
/// 2B/(A+B), and 2/(A+B) is above 1/A whenever A > B - so a uniform mesh
/// **under-provides in the central band** and over-provides at the edges. At
/// A/B = 2 the band is 50 per cent of the steel where the clause asks 67, a
/// third short; the ratio grows with A/B. On a square footing the two agree and
/// nothing moves.
({
  double share,
  double bandMm2,
  double uniformBandMm2,
  double ratio,
  bool under,
})
footingBandSteel({
  required double asTotalMm2,
  required double longMm,
  required double bandWidthMm,
}) {
  if (asTotalMm2 <= 0 || longMm <= 0 || bandWidthMm <= 0) {
    return (share: 0, bandMm2: 0, uniformBandMm2: 0, ratio: 1, under: false);
  }
  final long = longMm;
  // A band as wide as the footing is the whole footing: nothing is left to
  // redistribute, and the share is 1 rather than a number above it.
  final band = math.min(bandWidthMm, long);
  final share = 2 * band / (long + band);
  final bandMm2 = asTotalMm2 * share;
  final uniform = asTotalMm2 * band / long;
  return (
    share: share,
    bandMm2: bandMm2,
    uniformBandMm2: uniform,
    ratio: long / band,
    under: uniform < bandMm2,
  );
}

class FootingResult {
  FootingResult({
    required this.barDiaMm,
    required this.code,
    required this.type,
    required this.puKN,
    this.puMinKN,
    this.upliftResistanceKN = 0,
    required this.serviceKN,
    required this.exM,
    required this.eyM,
    required this.netAllowable,
    required this.netAllowableSheet,
    required this.sizeBM,
    required this.sizeLM,
    required this.maxPressure,
    required this.cantileverBM,
    required this.cantileverLM,
    required this.momentB,
    required this.momentL,
    required this.dPunching,
    required this.dShear,
    required this.dFlexure,
    required this.dRequired,
    required this.thicknessMm,
    required this.dActualMm,
    required this.asMinTotalMm2,
    required this.asB,
    required this.asL,
    required this.spacingB,
    required this.spacingL,
    required this.barsB,
    required this.barsL,
    required this.barLengthB,
    required this.barLengthL,
    required this.dowelCount,
    required this.kgMesh,
    required this.kgDowels,
    required this.kgTotal,
    required this.concreteM3,
    required this.leanM3,
    required this.formworkM2,
    required this.excavationM3,
    required this.backfillM3,
    this.punchQaNmm2 = 0,
    this.punchQbNmm2 = 0,
    this.punchQcupNmm2 = 0,
    this.punchGovernedBy = '',
    this.designAxialKN,
    required this.bearing,
    required this.bearingA2Mm2,
    required this.maxGrossPressure,
    required this.minGrossPressure,
    this.reducedContactAreaM2,
    this.pressureMethodNote,
    required this.utilisation,
    required this.pressureFactor,
    this.kernRefusal,
    required this.availableEmbedmentMm,
    required this.dowelCompressionMm,
    required this.dowelTensionMm,
    required this.dowelInTension,
    required this.anchorageRoute,
    required this.thicknessGoverns,
    required this.depthPunchMm,
    required this.depthShearMm,
    required this.depthFlexureMm,
    required this.anchorageMm,
    required this.dowelEmbedAvailableDepthMm,
    required this.steelGovernsB,
    required this.steelGovernsL,
    required this.columnBMm,
    required this.columnHMm,
    this.bandShareB = 0,
    this.bandSteelBMm2 = 0,
    this.bandWidthBMm = 0,
    this.bandWidthLMm = 0,
    this.bandShareL = 0,
    this.bandSteelLMm2 = 0,

    required this.kernMm,
    required this.eccentricityRatio,
    this.equilibrium,
  });

  /// The two equilibrium checks of 8-8-2-4 at this footing, or null when the
  /// footing was designed without a lateral case.
  final FootingEquilibrium? equilibrium;

  /// The combination this row was sized on, named: 'gravity', or
  /// '0.90 D - E_v'. A footing sized on the second is a footing the earthquake
  /// is holding up, and the row has to say so.
  String governingCombination = '';

  /// The axial of that combination, kN. [puKN] is still the column's own load;
  /// this is the number the size came from.
  final double? designAxialKN;

  /// The bearing check of 4-2-4-1, p.4-49, under the column's own footprint:
  /// 0.67 A1 f_cu/gamma_c, times sqrt(A2/A1) capped at 2.
  final Check bearing;

  /// The A2 the bearing check used, mm2: the 1:2 pyramid's base inside the
  /// footing, capped by the footing's own plan area.
  final double bearingA2Mm2;

  final String code;
  final FootingType type;
  final double puKN;

  /// The smallest axial the column puts on this footing, kN, or null when
  /// nobody computed one. Null is "not verified", never "no uplift".
  final double? puMinKN;

  /// What holds the footing down: the pad's own concrete plus the soil on it,
  /// kN. The number an uplift is compared against.
  final double upliftResistanceKN;

  /// Whether the column can pull the pad out of the ground.
  ///
  /// One verdict, made here, read by the footings screen, the member page, the
  /// sheet and the verification tab: four readers of one row, not four rows.
  /// Nothing in the design reads it, so it moves no size.
  Check get uplift => footingUpliftCheck(
    elementId: code,
    puMinKN: puMinKN,
    resistanceKN: upliftResistanceKN,
  );

  final double serviceKN;
  final double exM;
  final double eyM;
  final double netAllowable;

  /// The net allowable the sheet's own single pass uses, on the 600 mm
  /// assumed thickness. Kept so the card can print both.
  final double netAllowableSheet;

  /// How many sizing passes the iteration took. 1 means the adopted thickness
  /// was the assumption and nothing moved.
  int sizingPasses = 1;
  final double sizeBM;
  final double sizeLM;
  final double maxPressure;
  final double cantileverBM;
  final double cantileverLM;
  final double momentB;
  final double momentL;
  final double dPunching;
  final double dShear;
  final double dFlexure;
  final double dRequired;
  final double thicknessMm;
  final double dActualMm;
  final double asMinTotalMm2;
  final double asB;

  /// Eq [6-59] p.6-70: the share of the short-direction steel that belongs to
  /// the central band, and the steel that share means - in mm2, the whole
  /// direction's total and the whole strip's total, not a per-metre rate. The
  /// per-metre rate and the spacing built on it are [bandSpacingBMm] and
  /// [bandBarsB]. Zero when the band was not computed for this footing.
  final double bandShareB;
  final double bandSteelBMm2;
  final double bandShareL;
  final double bandSteelLMm2;
  final double asL;
  final double spacingB;
  final double spacingL;
  final int barsB;
  final int barsL;

  /// Eq [6-59]'s band as a fixer sets it out: the central strip, of the short
  /// side's width, at its own spacing. The uniform [spacingB]/[spacingL] is
  /// what the rest of the mat gets; these are what the strip gets.
  ///
  /// Kept on the result rather than in the schedule so the schedule, the
  /// drawing and the report cannot print three different spacings for one
  /// strip.
  double get bandSpacingBMm =>
      _bandSpacing(bandSteelBMm2, sizeBM * 1000, spacingB);
  double get bandSpacingLMm =>
      _bandSpacing(bandSteelLMm2, sizeLM * 1000, spacingL);
  // The band's bars are counted over the band's own width, not the whole
  // footing: counting the full width at the band's tighter spacing asked for
  // 18 bars out of the 17 the direction has, and the edge rows fell to zero.
  // The band redistributes the direction's steel; it cannot add to it, so the
  // count is also capped at the direction's own.
  // [bandWidthBMm] is millimetres already - the engine sets it as
  // `max(sizeB * 1000, column + thickness)` - and [_bandCount] takes its width
  // in millimetres. Multiplying by 1000 again made the width a million
  // millimetres, and although [_bandSpacing] divides by the same width so the
  // per-metre steel nearly cancels, the 25 mm floor and the 5 mm grid do not:
  // the count came out one bar short (50 where the band holds 51 on a 2000 mm
  // strip at 10000 mm2), and the edge rows are what is left of the direction.
  int get bandBarsB =>
      math.min(barsB, _bandCount(bandSteelBMm2, bandWidthBMm, spacingB));
  int get bandBarsL =>
      math.min(barsL, _bandCount(bandSteelLMm2, bandWidthLMm, spacingL));

  /// The band's width as cl 6-7-2-2-5 defines it: the short side, or the
  /// column's dimension along the long side plus the footing's thickness,
  /// whichever is greater. Set by the engine, never re-derived here.
  final double bandWidthBMm;
  final double bandWidthLMm;

  /// Whether the band is worth printing as its own row.
  ///
  /// The clause applies at every ratio, but a footing 50 mm out of square gets
  /// a 99% band, and a "band" that takes 15 of the 15 bars leaves a zero-count
  /// edge row - a row that says nothing and cannot be built. The test is the
  /// one the sheet can express: a spacing at least 5 mm tighter than the
  /// uniform one, 5 mm being the step the schedule rounds to. Below that the
  /// two are the same number and the row would be noise.
  ///
  /// And the band must not take the whole direction by count: at 0.99 of the
  /// share the strip's own count came out equal to the direction's total on a
  /// 14-bar footing, so the edge row was left with zero bars - a row with no
  /// number, which the plate refuses and cannot be built. A band that leaves
  /// nothing outside it is not a band; the mesh is uniform and the row above
  /// prints it.
  bool get hasBandB =>
      bandShareB > 0 &&
      bandShareB < 0.999 &&
      bandSpacingBMm <= spacingB - 5 &&
      bandBarsB < barsB;
  bool get hasBandL =>
      bandShareL > 0 &&
      bandShareL < 0.999 &&
      bandSpacingLMm <= spacingL - 5 &&
      bandBarsL < barsL;

  /// What the two edge zones get once the band has taken its share. The clause
  /// moves steel from the edges to the middle; it does not add steel, so the
  /// edges are left with the remainder at a wider spacing than the uniform
  /// mesh. Drawing the edges at the uniform spacing as well put 23 bars on a
  /// footing that needs 19 and made the band an addition rather than a
  /// redistribution.
  int get bandEdgeBarsB => hasBandB ? math.max(0, barsB - bandBarsB) : barsB;
  int get bandEdgeBarsL => hasBandL ? math.max(0, barsL - bandBarsL) : barsL;

  /// The pitch the edge bars sit at, over the two zones together.
  double get bandEdgeSpacingBMm => _edgeSpacing(
    hasBandB,
    bandEdgeBarsB,
    sizeLM * 1000 - bandWidthBMm,
    spacingB,
  );
  double get bandEdgeSpacingLMm => _edgeSpacing(
    hasBandL,
    bandEdgeBarsL,
    sizeBM * 1000 - bandWidthLMm,
    spacingL,
  );

  double _edgeSpacing(bool banded, int bars, double widthMm, double fallback) {
    if (!banded || bars <= 0 || widthMm <= 0) return fallback;
    return widthMm / bars;
  }

  double _bandSpacing(double steelMm2, double widthMm, double fallback) {
    if (steelMm2 <= 0 || widthMm <= 0) return fallback;
    final perM = steelMm2 / (widthMm / 1000);
    final area = math.pi * footingBarMm * footingBarMm / 4;
    if (perM <= 0) return fallback;
    // 5 mm: the footing engine's own grid, named here rather than rounded
    // inline, and floored at 25 mm for the band.
    return math.max(25.0, roundDownToGrid(area * 1000 / perM, BarGrid.practice5,
        what: 'the footing bar spacing'));
  }

  int _bandCount(double steelMm2, double widthMm, double fallback) {
    final spacing = _bandSpacing(steelMm2, widthMm, fallback);
    if (spacing <= 0) return 0;
    return (widthMm / spacing).floor() + 1;
  }

  final double barLengthB;
  final double barLengthL;
  final int dowelCount;
  final double kgMesh;
  final double kgDowels;
  final double kgTotal;
  final double concreteM3;
  final double leanM3;
  final double formworkM2;
  final double excavationM3;
  final double backfillM3;

  /// The punching resistance of 4-2-2-3: both printed equations, the value
  /// that governed after the 1.70 cap, and which of the three it was.
  final double punchQaNmm2;
  final double punchQbNmm2;
  final double punchQcupNmm2;
  final String punchGovernedBy;

  /// Null when the resultant is outside the kern: the distribution these two
  /// are the ends of does not exist there, and a number would be read as one.
  final double? maxGrossPressure;
  final double? minGrossPressure;

  /// The contact the load actually stands on, m2, when the resultant left the
  /// kern and the pressure was computed on the reduced area. Null while the
  /// base is in full contact, where the area is B x L and nothing is reduced.
  final double? reducedContactAreaM2;

  /// The sentence naming the method when the pressure came from the reduced
  /// area. Null in full contact: there is no method to name.
  final String? pressureMethodNote;
  final double? utilisation;

  /// 6 ex/B + 6 ey/L. Above one the base is not wholly in compression, and
  /// [kernRefusal] carries the sentence that says so.
  final double pressureFactor;

  /// The sentence the row is read with when the resultant is outside the kern.
  final String? kernRefusal;

  /// The sentence this row is read with when the two moments behind it were
  /// never entered, or null when they were.
  ///
  /// The size, the bearing pressure and the utilisation all follow from the
  /// eccentricity, which follows from the moments. On zeroes they come out as
  /// a footing sized for a column carrying no moment, and that number reads as
  /// a design. It is not one: the row says so, and [FootingsDesign.worstUtilisation]
  /// does not let it govern.
  String? momentsNotComputed;
  final double availableEmbedmentMm;
  final double dowelCompressionMm;
  final double dowelTensionMm;

  /// Whether the dowel's anchorage was computed in tension. True also when the
  /// state could not be established, because an unknown state takes the longer
  /// route - see [anchorageRoute] for which of the two it was.
  final bool dowelInTension;

  /// Why the dowel's length is what it is, in the clause's own terms. Never
  /// empty: a footing that assumed a state says so here rather than leaving a
  /// number that looks measured.
  final String anchorageRoute;

  /// Which of the four requirements set the thickness.
  final String thicknessGoverns;

  /// The three depths the design demanded, and the dowel anchorage, so a report
  /// can say which requirement set the thickness instead of claiming a depth
  /// check did when the anchorage is what governed.
  final double depthPunchMm, depthShearMm, depthFlexureMm, anchorageMm;

  /// The thickness less the cover and the bar: what a dowel has below the
  /// column face to be anchored in.
  final double dowelEmbedAvailableDepthMm;

  /// True when the bending requirement exceeded the minimum in that direction.
  final bool steelGovernsB;
  final bool steelGovernsL;
  final double columnBMm;
  final double columnHMm;

  /// B/6 of the footing: the eccentricity at which one edge reaches zero
  /// stress. This is a GEOMETRIC KERN LIMIT and not cl. 3/6: the clause that
  /// would make it a code limit has not been read yet (the number register
  /// records it as still unread), and a wrong citation is worse than none
  /// because it looks sourced. The arithmetic is statics: on a rectangle the
  /// kern is B/6 in each direction.
  final double kernMm;

  /// Largest applied eccentricity over the kern. Above 1 there is a tension
  /// face, and that face needs the tension anchorage route.
  final double eccentricityRatio;

  bool get tensionFace => eccentricityRatio > 1.0;

  /// Required embedment for this footing: the compression route unless a face
  /// is in tension, in which case that face needs the tension route.
  double get requiredEmbedmentMm =>
      tensionFace ? dowelTensionMm : dowelCompressionMm;
  bool get anchorageSatisfied => availableEmbedmentMm >= requiredEmbedmentMm;

  /// What the dowel still needs below the column face when the footing is
  /// thinner than its anchorage: the tail a bent dowel has to state, mm.
  /// Zero means the bar is straight and the footing is deep enough.
  ///
  /// Measured against [dowelEmbedAvailableMm] - the thickness less the cover
  /// and the bar - not against the cantilever: a dowel goes DOWN into the
  /// footing, and the cantilever is how far the bottom bars run out.
  double get dowelTailMm => math.max(0, anchorageMm - dowelEmbedAvailableMm);

  /// The depth the footing gives the dowel below the column face, mm.
  double get dowelEmbedAvailableMm => dowelEmbedAvailableDepthMm;

  bool get dowelBent => dowelTailMm > 0;

  /// The bar the design counted its spacing with, mm.
  ///
  /// This was `=> 16`: a number in the result class that the design never
  /// read, while the design itself counted on `FootingsConfig.footingBarMm`.
  /// Two sixteens that agreed by luck are two numbers; the sheet draws the
  /// one the design used, and this field is it.
  final double barDiaMm;

  double get footingBarMm => barDiaMm;

  bool get fullContact =>
      kernRefusal == null && (minGrossPressure ?? 0) >= -1e-6;

  /// The pressure came from the reduced area: a method, not a clause, so the
  /// row is REVIEW whatever the number says.
  bool get bearingNeedsReview => reducedContactAreaM2 != null;

  bool get pressureWithinAllowable =>
      utilisation != null && utilisation! <= 1.0001;

  /// The item ج floor of cl. 4-2-5-1, p 4-51: 40 phi of the bar, or 300 mm,
  /// whichever is greater, for a ribbed bar in compression as well as in
  /// tension. Nothing shortens it - a hook takes no reduction in compression
  /// (Table 4-7, alpha 1.00) and the Eq 4-66 route comes out shorter at the
  /// diameters used here, so the floor governs.
  double get embedmentFloorMm => math.max(40 * footingBarMm, 300);
  bool get embedmentFloorMet => availableEmbedmentMm >= embedmentFloorMm;
  bool get tensionRouteMet => availableEmbedmentMm >= dowelTensionMm;

  String get sizeText =>
      '${sizeBM.toStringAsFixed(2)}×${sizeLM.toStringAsFixed(2)}×'
      '${(thicknessMm / 1000).toStringAsFixed(2)}';
}

/// The whole set, plus the sheet's summary numbers.
/// Whether a footing's dowels anchor in tension.
///
/// Three states, not two. A load outside the kern puts a face in tension, and
/// that face's dowels need the tension length. A load inside the kern does not.
/// A footing with no axial load has no eccentricity to measure - [puKN] of zero
/// makes the moment arms zero, which is not the same as a concentric footing -
/// and an unknown state takes the tension route, because a length that is too
/// long is visible in the detail while a length that is too short is not.
bool dowelAnchorsInTension({
  required double puKN,
  required double eccentricityMm,
  required double halfKernMm,
}) {
  if (puKN == 0) return true;
  return eccentricityMm > halfKernMm;
}

/// A column the footing set could not design, and why.
///
/// A column with no footing in the table reads as a column the building does not
/// have. It is recorded here instead, with the reason, so the table can print a
/// row for it and say what it is waiting for - the same shape as a slab panel
/// that could not be reinforced: a row that says it was not designed, not a
/// missing row.
class FootingSkipped {
  const FootingSkipped({required this.column, required this.reasons});

  /// The column's name, C1, C2 ... as the column design names it.
  final String column;

  /// Why there is no footing under it, one reason per entry.
  ///
  /// A key with the numbers it asks for, not a sentence with the numbers in it:
  /// a filled sentence is a key the dictionary never held, so the row printed
  /// English on an Arabic page. Two reasons are two entries, not one string
  /// joined by '; ' - the join belongs to the page, after the translation.
  final List<FootingReason> reasons;
}

/// One reason: the dictionary key, and the numbers it asks for.
class FootingReason {
  const FootingReason(this.key, [this.args = const <String>[]]);

  final String key;
  final List<String> args;

  /// The key with its numbers filled in, in English: for a drawing, which has
  /// one language. A page prints the key through the dictionary instead.
  String get en {
    var out = key;
    for (var i = 0; i < args.length; i++) {
      out = out.replaceFirst('{$i}', args[i]);
    }
    return out;
  }
}

class FootingsDesign {
  FootingsDesign(
    this.config,
    this.inputs, {
    List<FootingSkipped> skipped = const <FootingSkipped>[],
    this.columnRefusal,
    this.columnRefusalArgs = const <String>[],
  }) : _skipped = List<FootingSkipped>.of(
         _withTheRefusalRow(config, skipped),
       ) {
    // No allowable bearing pressure, no design. Not a design on a zero and not
    // a design on a typical value: the footing's size comes from this number,
    // so without it there is nothing to size.
    if (missing.isNotEmpty) return;
    for (final i in inputs) {
      final FootingResult r = _design(i);
      // The resultant's own eccentricity over the base, from the equilibrium
      // the row already computes: at half the dimension there is no contact
      // left, the pad turns over, and a pad that answers that with a steel
      // area is a design nobody can build. Refused by name, not sized.
      final double? eOverB = r.equilibrium?.eccentricityOverB(r.sizeBM);
      if (eOverB != null && eOverB > 0.5) {
        _skipped.add(
          FootingSkipped(column: i.name, reasons: <FootingReason>[
            FootingReason(footingOutsideBase, <String>[
              eOverB.toStringAsFixed(3),
            ]),
          ]),
        );
        continue;
      }
      results.add(r);
    }
  }

  /// The rows the caller handed in, and - when the config is short a number and
  /// nothing has said so yet - one row that names it.
  ///
  /// A design with no results and no row reads as a building with no footings.
  /// The reason was in [refusal] all along, and the table, the bill and the
  /// page that read [skipped] never saw it: on this file's own 3 x 2 bay, a
  /// config without the two densities gave 12 inputs, 0 results and 0 rows, and
  /// the plan drew nothing. The row is added only when the caller gave none, so
  /// a set already refused for its columns is not refused twice.
  static List<FootingSkipped> _withTheRefusalRow(
    FootingsConfig config,
    List<FootingSkipped> skipped,
  ) {
    if (skipped.isNotEmpty) return skipped;
    final String? why = refusalOf(config, null);
    if (why == null) return skipped;
    return <FootingSkipped>[
      FootingSkipped(column: 'all', reasons: <FootingReason>[
        for (final String k in refusalKeysOf(config, null)) FootingReason(k),
      ]),
    ];
  }

  /// What the project has not given the design, named one at a time.
  ///
  /// Every one of these was a literal in this engine until the audit: 250 kPa
  /// from a preliminary table, 30 and 400 from one project's grades, and
  /// 1.44496908375492 from one project's dead/live division. A footing sized on
  /// any of them is a footing for another building, and the numbers come out
  /// plausible - which is why nothing caught it.
  List<String> get missing => missingOf(config);

  /// [missing], read off a config that is not a design yet: the constructor
  /// needs it before the object it is building exists.
  static List<String> missingOf(FootingsConfig config) => [
    if (config.qAllow == null)
      'the allowable bearing pressure from the soil report',
    if (config.foundingDepth == null) 'the founding depth below ground',
    if (config.fcu == null) 'the concrete grade f_cu',
    if (config.fy == null) 'the steel grade f_y',
    if (config.serviceRatio == null)
      'the dead-to-live split the service load is taken with',
    if (config.soilDensity == null) 'the soil density',
    if (config.concreteDensity == null) 'the concrete density',
  ];

  /// Why the columns under these footings have no design, when the reason is
  /// the columns and not the soil.
  ///
  /// The soil's gaps are [missing] and are read off the config. This one is not
  /// in the config: it is the ends the columns stand on, and without them the
  /// column design inside this engine has no rows - so the footing set came
  /// back empty and said nothing, which is how a bill lost its footings without
  /// anyone noticing. A set that is empty for this reason says so here.
  final String? columnRefusal;

  /// Why the lateral cases could not be wired to the columns, as a key and its
  /// slots, or null when they were.
  ///
  /// It was a local in [footingsForModel], computed in four places and dropped
  /// with the stack frame: no screen and no sheet ever printed it. The page then
  /// said the horizontal load was still not computed over a load the engineer
  /// had already entered, and he went back to enter it again and waited for a
  /// row that was never coming. A refusal the engine reached and nobody reads
  /// is a refusal that did not happen.
  String? lateralRefusalKey;
  List<String> lateralRefusalArgs = const <String>[];

  /// The slots the column refusal's key names, in the order it names them.
  ///
  /// A key is a sentence with holes in it, and a page that prints the key
  /// without the values prints the holes: `the column design is refused: {0}`
  /// reached a reader, in a box, on a screen. The values travel with the key
  /// so a printer cannot hold one without the other.
  final List<String> columnRefusalArgs;

  /// [refusal]'s slots, flat and in order. Only the column refusal carries any:
  /// every other key in [refusalKeysOf] is a whole sentence with no hole, so a
  /// page that prints the joined string through [refusalArgs] fills the one
  /// hole and leaves the rest as they were.
  List<String> get refusalArgs => columnRefusal == null
      ? const <String>[]
      : columnRefusalArgs;

  /// Why there is no design, or null when there is one.
  String? get refusal => refusalOf(config, columnRefusal);

  /// Why there is no footing, in one sentence, whenever there is none.
  ///
  /// The set has four ways to come back empty and each one kept its reason in
  /// its own place: [missing] for the soil and the grades, [skipped] for the
  /// columns that were refused by name, [columnRefusal] for a column design
  /// that produced no column at all, and [refusal] for all of them joined. A
  /// caller that read one of them - and every caller read one - saw 12 columns,
  /// 0 footings and nothing to print. An empty design that names nothing is the
  /// worst shape: every reader after it circles a cause nobody wrote down.
  ///
  /// Null when there are footings. Never null when there are none.
  String? get whyEmpty => _said(whyEmptyReasons);

  /// [whyEmpty] as dictionary keys and their slots, one entry per reason.
  ///
  /// A page prints in its own language, and a sentence the engine filled in is
  /// not a key: `tr` on it finds nothing and the page shows English in a red
  /// card on an Arabic screen, which is the defect the column page's own
  /// comment records. So the reasons travel as key plus args, and [whyEmpty] is
  /// these reasons with the slots filled - one source, so the two cannot drift.
  ///
  /// Empty when there are footings.
  List<({String key, List<String> args})> get whyEmptyReasons {
    if (results.isNotEmpty) return const <({String key, List<String> args})>[];
    if (missing.isNotEmpty) {
      return <({String key, List<String> args})>[
        for (final String m in missing)
          (key: 'no footing is sized: $m', args: const <String>[]),
      ];
    }
    if (skipped.isNotEmpty) {
      final FootingSkipped first = skipped.first;
      final String who = first.column == 'all' ? 'the design' : first.column;
      final int rest = skipped.length - 1;
      return <({String key, List<String> args})>[
        (key: 'no footing is sized for {0}', args: <String>[who]),
        for (final FootingReason r in first.reasons)
          (key: r.key, args: r.args),
        if (rest > 0)
          (
            key: 'and {0} more column(s) were refused the same way',
            args: <String>['$rest'],
          ),
      ];
    }
    if (refusal != null) {
      return <({String key, List<String> args})>[
        (key: 'no footing is sized: {0}', args: <String>[refusal!]),
      ];
    }
    if (inputs.isEmpty) {
      return const <({String key, List<String> args})>[
        (
          key: 'no footing is sized: the column design produced no column to '
              'size one under',
          args: <String>[],
        ),
      ];
    }
    return const <({String key, List<String> args})>[
      (key: 'no footing is sized, and no exit named why', args: <String>[]),
    ];
  }

  /// [whyEmptyReasons] as the keys alone, in order, for a page that translates
  /// one and counts the rest - the shape [refusalKeys] already has.
  List<String> get whyEmptyKeys =>
      <String>[for (final ({String key, List<String> args}) r in whyEmptyReasons) r.key];

  /// The slots of [whyEmptyKeys], in the same order.
  List<String> get whyEmptyArgs =>
      <String>[for (final ({String key, List<String> args}) r in whyEmptyReasons) ...r.args];

  static String? _said(List<({String key, List<String> args})> reasons) {
    if (reasons.isEmpty) return null;
    return <String>[
      for (final ({String key, List<String> args}) r in reasons)
        _fill(r.key, r.args),
    ].join('; ');
  }

  static String _fill(String key, List<String> args) {
    var out = key;
    for (var i = 0; i < args.length; i++) {
      out = out.replaceAll('{$i}', args[i]);
    }
    return out;
  }

  /// [refusal]'s keys, one each, in the order it joins them.
  ///
  /// A join of two keys is not a dictionary entry, so a page that prints
  /// [refusal] prints the engine's English however good its dictionary is. The
  /// keys travel separately for that reason: a page translates one of them and
  /// counts the rest.
  List<String> get refusalKeys => refusalKeysOf(config, columnRefusal);

  /// [refusal] with its slots filled, for a caller that has no dictionary:
  /// a page translates the key with trf, a schedule row or a picture's caption
  /// cannot, and a key with `{0}` in it printed there is a hole a reader sees.
  String? get refusalSaid {
    final String? key = refusal;
    if (key == null) return null;
    var said = key;
    final List<String> args = refusalArgs;
    for (var i = 0; i < args.length; i++) {
      said = said.replaceAll('{$i}', args[i]);
    }
    return said;
  }

  /// [refusal] for a config and a column refusal that are not a design yet.
  static String? refusalOf(FootingsConfig config, String? columnRefusal) =>
      refusalKeysOf(config, columnRefusal).isEmpty
      ? null
      : refusalKeysOf(config, columnRefusal).join('; ');

  /// The same reasons, one key each.
  static List<String> refusalKeysOf(
      FootingsConfig config, String? columnRefusal) {
    final reasons = <String>[
      if (columnRefusal != null) columnRefusal,
      if (config.qAllow == null)
        'the allowable bearing pressure is not entered: it is read from the '
            'soil report, and no indicative table is filled in for it',
      if (config.foundingDepth == null)
        'the founding depth is not entered: it is the overburden the net '
            'pressure is taken with, and the excavation the quantities are '
            'counted on',
      if (config.fcu == null) 'the concrete grade f_cu is not entered',
      if (config.fy == null) 'the steel grade f_y is not entered',
      if (config.serviceRatio == null)
        'the dead-to-live split is not entered: it comes from the loads, and '
            'this project has not got them',
      if (config.soilDensity == null)
        'the soil density is not entered: it is the weight standing on the '
            'pad and the overburden the net pressure is taken with, and no '
            'typical value is filled in for it',
      if (config.concreteDensity == null)
        'the concrete density is not entered: the pad weight the two '
            'equilibrium checks resist with comes from it',
      // A number the project holds that is not a number is not a design input.
      // `double.tryParse` answers NaN for the word and Infinity for a value too
      // large to hold, and `config.qAllow == null` is false for both: the pad
      // went on to round a NaN into its band spacing and threw
      // `Unsupported operation: Infinity or NaN toInt` inside the design. The
      // refusal names the field, the way an empty one above does.
      for (final MapEntry<String, num?> e in <String, num?>{
        'the allowable bearing pressure': config.qAllow,
        'the founding depth': config.foundingDepth,
        'the concrete grade f_cu': config.fcu,
        'the steel grade f_y': config.fy,
        'the dead-to-live split': config.serviceRatio,
        'the soil density': config.soilDensity,
        'the concrete density': config.concreteDensity,
        'the assumed thickness': config.assumedThicknessM,
        'the least thickness': config.minThicknessMm,
        'the working space': config.workingSpaceM,
        'the footing bar': config.footingBarMm,
        'the largest pad': config.maxSizeM,
      }.entries)
        if (e.value != null && !e.value!.isFinite)
          '${e.key} is not a number: the field holds a value that cannot be '
              'read, and a pad sized on it is a pad for another building',
    ];
    return reasons;
  }

  final FootingsConfig config;

  /// The columns this set has no footing for, each with its reason. A set with a
  /// column here is not a complete set, and it says so rather than leaving the
  /// column out of the table.
  final List<FootingSkipped> _skipped;

  /// The columns this set has no footing for, each with its reason.
  List<FootingSkipped> get skipped => _skipped;
  final List<FootingInput> inputs;
  final List<FootingResult> results = [];

  double get totalSteelKg => results.fold(0.0, (s, r) => s + r.kgTotal);
  double get totalConcreteM3 => results.fold(0.0, (s, r) => s + r.concreteM3);
  double get totalExcavationM3 =>
      results.fold(0.0, (s, r) => s + r.excavationM3);
  double get maxThicknessMm =>
      results.isEmpty ? 0 : results.map((r) => r.thicknessMm).reduce(math.max);

  /// The highest utilisation of the rows that have one. A row whose moments
  /// were never entered has no utilisation to compare - it carries the sentence
  /// instead - so it cannot govern the family.
  double get worstUtilisation {
    final computed = [
      for (final r in results)
        if (r.momentsNotComputed == null && r.utilisation != null)
          r.utilisation!,
    ];
    return computed.isEmpty ? 0 : computed.reduce(math.max);
  }

  /// The rows that are not a design, by code, with the reason they are not.
  List<(String, String)> get notComputed => [
    for (final r in results)
      if (r.momentsNotComputed != null) (r.code, r.momentsNotComputed!),
  ];

  /// The design, iterated until the thickness it adopts stops moving.
  ///
  /// The net allowable pressure is the allowable less the weight of the
  /// backfill and of the footing itself, so it depends on the footing's own
  /// thickness: size the footing on a 600 mm assumption, adopt 750, and the
  /// allowable that sized it was too high. The sheet takes the 600 mm value once
  /// and never goes back, which under-sizes any footing that comes out thicker
  /// than the assumption. Here the sizing is repeated on the thickness the last
  /// pass adopted until two passes agree, and [FootingResult.netAllowableSheet]
  /// keeps the sheet's own single-pass number beside it for the comparison.
  FootingResult _design(FootingInput f) {
    // Every combination this footing stands under, each sized on its own axial,
    // and the worst of them is the footing. Gravity and 0.90 D - E_v carry the
    // same base moment today because the lateral moments are not in the model
    // yet; with one moment a smaller axial is a smaller pressure, so the
    // seismic combination moves the kern and the uplift rather than the
    // pressure - and the row says which of the two it was sized on, so when the
    // lateral moments arrive the answer is already on the sheet.
    FootingResult? worst;
    String worstName = '';
    for (final _FootingActions a in _combinationsOf(f)) {
      final FootingResult r = _designOne(f, a);
      if (worst == null || _worseThan(r, worst)) {
        worst = r;
        worstName = a.name;
      }
    }
    worst!.governingCombination = worstName;
    return worst;
  }

  /// The combinations this footing is checked in.
  ///
  /// A combination whose axial is not positive is not a footing under load: it
  /// is uplift, which the equilibrium rows report in their own sentence, and it
  /// is not a size.
  List<_FootingActions> _combinationsOf(FootingInput f) => <_FootingActions>[
    _FootingActions('gravity', f.puKN, f.mxKNm, f.myKNm),
    if (f.seismicAxialKN != null && f.seismicAxialKN! > 0)
      _FootingActions('0.90 D - E_v', f.seismicAxialKN!, f.mxKNm, f.myKNm),
  ];

  /// Whether [a] is the worse footing: outside the kern first, then the larger
  /// footing, then the higher utilisation.
  ///
  /// The size and not the utilisation: each combination is sized to the same
  /// allowable, so the one that needs the bigger pad is the one that governs,
  /// and a smaller pad rounded up to the next 50 mm can read as the higher
  /// utilisation while standing on less concrete. The utilisation is the
  /// tiebreak for two combinations that land on the same size.
  bool _worseThan(FootingResult a, FootingResult b) {
    final bool aKern = a.kernRefusal != null;
    final bool bKern = b.kernRefusal != null;
    if (aKern != bKern) return aKern;
    final double aArea = a.sizeBM * a.sizeLM;
    final double bArea = b.sizeBM * b.sizeLM;
    if ((aArea - bArea).abs() > 1e-9) return aArea > bArea;
    return (a.utilisation ?? 0) > (b.utilisation ?? 0);
  }

  FootingResult _designOne(FootingInput f, _FootingActions a) {
    if (!config.iterateSizing) {
      final r = _designAt(f, config.assumedThicknessM, a);
      if (!f.momentsEntered) {
        r.momentsNotComputed =
            'not computed: the moments are not entered, so the eccentricity '
            'this footing is sized on does not exist';
      }
      return r;
    }
    var thicknessM = config.assumedThicknessM;
    var result = _designAt(f, thicknessM, a);
    var passes = 1;
    while (passes < 8) {
      final adopted = result.thicknessMm / 1000;
      if ((adopted - thicknessM).abs() < 0.0005) break;
      thicknessM = adopted;
      result = _designAt(f, thicknessM, a);
      passes++;
    }
    result.sizingPasses = passes;
    if (!f.momentsEntered) {
      result.momentsNotComputed =
          'not computed: the moments are not entered, so the eccentricity this '
          'footing is sized on does not exist';
    }
    return result;
  }

  FootingResult _designAt(
    FootingInput f,
    double thicknessM,
    _FootingActions a,
  ) {
    final c = config;
    final bM = f.columnBMm / 1000;
    final hM = f.columnHMm / 1000;

    // Service load is the factored load over one global ratio, as the sheet
    // does it, not a sum of service actions.
    final service = a.n / c.serviceRatio!;
    final ex = a.n == 0 ? 0.0 : a.mx / a.n;
    final ey = a.n == 0 ? 0.0 : a.my / a.n;

    final netAllowable =
        c.qAllow! -
        c.soilDensity! * c.foundingDepth! -
        (c.concreteDensity! - c.soilDensity!) * thicknessM;

    final netAllowableSheet =
        c.qAllow! -
        c.soilDensity! * c.foundingDepth! -
        (c.concreteDensity! - c.soilDensity!) * c.assumedThicknessM;

    final ratio = hM == 0 ? 1.0 : hM / bM;
    // A footing is never smaller than the column standing on it, and with no
    // load that floor is the whole size: dividing by a zero area is how this
    // engine used to answer a footing with no load, with a NaN that travelled
    // as far as the bar count.
    final area = math.max(service / math.max(1, netAllowable), bM * hM);
    final preliminaryB = math.sqrt(area / ratio);
    final eccentricityFactor = preliminaryB <= 0
        ? 1.0
        : 1 +
              6 * ex.abs() / preliminaryB +
              6 * ey.abs() / (preliminaryB * ratio);
    final sizeB = _ceilTo(math.sqrt(area * eccentricityFactor / ratio), 0.05);
    final sizeL = _ceilTo(sizeB * ratio, 0.05);

    final maxPressure =
        a.n /
        (sizeB * sizeL) *
        (1 + 6 * ex.abs() / sizeB + 6 * ey.abs() / sizeL);
    // Bearing under the column, 4-2-4-1 p.4-49: the load arrives through the
    // column's own footprint, and the concrete under that footprint has a design
    // bearing resistance. A1 is the footprint; A2 is the base of the 1:2 pyramid
    // inside the footing, taken from the footing's real plan dimensions and
    // never larger than them. A 2.00 m pad under a 450 mm column gives
    // sqrt(A2/A1) = 4.44, which the clause caps at 2 - so the cap is checked,
    // not assumed, and a small pad reports the spread it really has.
    final double bearingA1Mm2 = f.columnBMm * f.columnHMm;
    final double bearingA2Mm2 = bearingA2FromSpread(
      widthMm: f.columnBMm,
      lengthMm: f.columnHMm,
      depthMm: thicknessM * 1000,
      resistingSurfaceMm2: sizeB * sizeL * 1000000,
    );
    final Check bearing = bearingCheck(
      fcuNPerMm2: c.fcu!,
      gammaC: c.gammaC,
      a1Mm2: bearingA1Mm2,
      demandN: a.n * 1000,
      a2Mm2: bearingA2Mm2,
    );

    final cantB = (sizeB - bM) / 2;
    final cantL = (sizeL - hM) / 2;
    final momentB = maxPressure * cantB * cantB / 2;
    final momentL = maxPressure * cantL * cantL / 2;

    // Punching resistance, 4-2-2-3, both equations as printed on p.4-28, with
    // the clause's own column-position factor:
    //   4-46-a  qcup = 0.8 lambda_s (alpha d / b0 + 0.2) sqrt(fcu / gamma_c)
    //   4-46-b  qcup = 0.316 lambda_s (0.5 + a/b) sqrt(fcu / gamma_c)
    //   4-46-c  qcup <= 1.70 N/mm2
    // The page prints both equations and never says which governs, so both are
    // computed and the smaller is taken, and the result names which one it was.
    //
    // What was here before: 4-46-b with the fcu and gamma_c term frozen into a
    // literal (so a C25 footing was given a C30 resistance), an extra cap of 1.0
    // on (0.5 + a/b) that the page does not have and that is unsafe above a 3:1
    // column, and a division by beta 1.15/1.30/1.50, which is the flat slab's
    // 6-2-5-7-3 factor and does not belong in a chapter-4 check.
    final alpha = switch (f.type) {
      FootingType.interior => 4.0,
      FootingType.edge => 3.0,
      FootingType.corner => 2.0,
    };
    final aOverB =
        math.min(f.columnBMm, f.columnHMm) / math.max(f.columnBMm, f.columnHMm);
    final root = math.sqrt(c.fcu! / c.gammaC);

    // Punching depth: the size-effect factor is iterated three times, as the
    // sheet does, because qcup depends on d through lambda_s and through
    // alpha*d/b0.
    var dPunch = 0.0;
    var qa = 0.0, qb = 0.0, qcupPunch = 0.0;
    var governedBy = '4-46-a';
    for (var i = 0; i < 3; i++) {
      final lambdaS = math.min(
        1,
        math.pow(1000 / math.max(dPunch, 0.001), 0.25),
      );
      final b0 = 2 * (f.columnBMm + f.columnHMm) + 4 * dPunch;
      qa = 0.8 * lambdaS * (alpha * dPunch / math.max(b0, 1) + 0.2) * root;
      // 4-46-c's first half: the printed inequality qcup <= 0.316 lambda_s
      // sqrt(fcu/gamma_c) is the code's own ceiling on this bracket, and divided
      // through it says [0.5 + a/b] <= 1.0. The cap was dropped as a defect and
      // restored: it is the code.
      qb = 0.316 * lambdaS * math.min(1, 0.5 + aOverB) * root;
      // 4-46-c's second half: the absolute ceiling of 1.70 N/mm2, applied to
      // whichever of 4-46-a and 4-46-b wins.
      const qcupCap = 1.70;
      qcupPunch = math.min(math.min(qa, qb), qcupCap);
      governedBy = qcupPunch == qcupCap
          ? '4-46-c'
          : (qa <= qb ? '4-46-a' : '4-46-b');
      dPunch = _punchDepth(
        maxPressure / 1000,
        qcupPunch,
        f.columnBMm,
        f.columnHMm,
        sizeB * sizeL * 1000000,
      );
    }
    final dShear =
        maxPressure *
        math.max(cantB, cantL) /
        (0.16 * math.sqrt(c.fcu! / c.gammaC) + maxPressure / 1000);
    final dFlexure = math.sqrt(
      math.max(momentB, momentL) * 1000000 / (c.kLimit * c.fcd * 1000),
    );
    final dRequired = [dPunch, dShear, dFlexure].reduce(math.max);

    // The dowel's anchorage, in the state its bar is actually in.
    //
    // cl 4-2-5-1, Eq [4-66] on printed p.4-50, computes the length from the
    // bar's state: beta is 0.75 for a deformed bar in tension and 0.45 in
    // compression (Table 4-8, printed p.4-53). At fy 420 and fcu 30 that is
    // 51 phi against 30.6 phi - a difference of 20 phi, 320 mm on a 16 mm bar.
    //
    // This used to read "cl 4-2-5-1". The clause prints its parts as letters,
    // not numbers - the footnote under table 4-9 on p.4-53 says "مع مراعاة ما جاء
    // بالبند (4-2-5-1-c)" - so 4-2-5-1 is not a number the print contains, and
    // the citation is 4-2-5-1 with the item named in words where it matters.
    //
    // The 40 phi of table 4-9's compression column (p.4-53) sits above the
    // compression number at every normal grade - 40 at fcu 20 to 45 for fy 400
    // and 420 - which is why that column prints a flat 40: it IS the floor of
    // cl 4-2-5-1-ج (p.4-51), not a bond calculation. So the compression answer
    // for a deformed bar at fy 420 is 40 phi, and the floor is the value.
    //
    // The state comes from the footing, not from an assumption: a footing whose
    // load falls outside the kern has a tension face, and its dowels are in
    // tension. Two things are not known here and both take the tension route:
    // an eccentricity that cannot be computed because there is no axial load to
    // divide by (puKN == 0 makes ex and ey zero, which is not the same as a
    // concentric footing), and a ratio that lands exactly on the kern. A length
    // that is too long is visible in the detail; a length that is too short is
    // not, and it fails in the direction nobody inspects.
    final eccentricityKnown = f.puKN != 0;
    final dowelInTension = dowelAnchorsInTension(
      puKN: f.puKN,
      eccentricityMm: math.max(ex.abs(), ey.abs()),
      halfKernMm: math.min(sizeB, sizeL) / 6,
    );
    final anchorageRoute = !eccentricityKnown
        ? 'tension, assumed: there is no axial load to measure an eccentricity '
              'from, so the footing has no known compression face (cl 4-2-5-1, '
              'Eq 4-66, p.4-50; beta 0.75 in tension, Table 4-8, p.4-53)'
        : dowelInTension
        ? 'tension: the load falls outside the kern, so the dowel is in '
              'tension (cl 4-2-5-1, Eq 4-66, p.4-50; beta 0.75, Table 4-8, '
              'p.4-53)'
        : 'compression: the load falls inside the kern, so the dowel is in '
              'compression and the 40 phi floor of cl 4-2-5-1-ج, p.4-51, '
              'governs';
    final anchorage = math.max(
      c.dowelCompressionMm,
      developmentLengthMm(
        phiMm: c.columnBarMm,
        fy: c.fy!,
        fcu: c.fcu!,
        surface: BarSurface.deformed,
        tension: dowelInTension,
      ),
    );

    // The thickness is NOT sized by an anchorage length. cl 6-7-1, printed
    // p.6-69, says a reinforced footing is at least 300 mm, not less than the
    // smaller column dimension, and enough for punching and shear - and it
    // says nothing about anchoring a dowel. The 40 phi of cl 4-2-5-1-ج, p.4-51
    // is a floor on the BAR's anchorage, not on the concrete, and it used to
    // be a term in this list: it put the sample footings at 714 mm, where the
    // clause gives 400.
    //
    // The dowel's 40 phi does not disappear - it becomes a detailing output.
    // [FootingResult.dowelEmbedRequiredMm] is what the bar needs below the
    // column face, [FootingResult.dowelEmbedAvailableMm] is what the footing
    // gives it, and [FootingResult.dowelTailMm] is the tail the detail has to
    // state when the footing is thinner. A thicker footing is not the answer to
    // a bar that needs a bend.
    final thickness = [
      300.0,
      math.min(f.columnBMm, f.columnHMm),
      c.minThicknessMm,
      _ceilTo(dRequired + c.coverMm + c.barDepthMm, c.minThicknessStep),
    ].reduce(math.max);
    final dActual = thickness - c.coverMm - c.barDepthMm;

    // cl. 6-7-1 item 2, p.6-69: the clause divides on the STEEL TYPE and on f_cu, and
    // it does not divide on f_y. Mild steel: 0.25% of the gross concrete area.
    // High-strength (ribbed) steel: 0.15% at f_cu <= 30 rising to 0.18% at
    // f_cu >= 40, linear between. Plus 5 bars of 12 mm per metre, 565 mm2.
    //
    // This screen has no steel-type input, so f_y <= 280 stands in for mild
    // steel. That is the app's assumption, not the clause's wording, and it is
    // named here rather than left silent.
    //
    // A term `max(0.0025 * 240 / f_y, 0.0015)` used to sit first in this list.
    // It is in no clause: 0.0025 * 240 is the mild-steel percentage times the
    // mild-steel yield, and dividing it by f_y reproduces 0.25% only at f_y 240
    // and 0.15% at f_y 400, i.e. it hid the f_cu ramp behind a formula that
    // looked like a clause. It never governed outside 280 < f_y < 400, where it
    // asked up to a third more steel than the clause (0.200% against 0.150% at
    // f_y 300, f_cu 25). Removed; the clause term below is the whole of it.
    final asMinTotalMm2 = [
      // 0.6/f_y of the gross concrete section: cl. 6-2-1-2-3 item 1, printed
      // p.6-6 (PDF 197): «يجب ألا تقل نسبة التسليح في الاتجاه الرئيسي عن
      // 0.6/f_y من مساحة القطاع الخرساني الفعلي (A_c)». The clause puts the
      // ratio on A_c, the whole section, so the area here is b·h and not b·d.
      //
      // On b·d this term never governed, and that is what hid it: the
      // percentage floor below is taken on the full thickness, and the t/d
      // factor (1.36 on a 140 mm footing) carried it above 0.6/f_y at every
      // grade. On b·h it governs where the clause says it does: at f_y 350 and
      // f_cu 30 it asks 0.171% against the 0.150% floor, 14% more steel; at
      // f_y 400 it ties the floor exactly; at f_y 420 the floor is larger and
      // nothing moves. This app's project f_y is 400, so no design in the
      // sheet changes, and a project at 350 gets the floor the clause prints.
      //
      // The slab engines read the same clause the same way: minimumSlabSteel
      // PerMeterMm2 in k_limits.dart and flat_slab.dart both take the ratio on
      // the gross section. This was the one place in the app that did not.
      c.slabK * 1000 * thickness / c.fy!,
      (c.fy! <= 280
              ? c.muMinPlain
              : c.muMinDeformed +
                    0.003 * math.min(10, math.max(0, c.fcu! - 30))) /
          100 *
          1000 *
          thickness,
      5 * math.pi * 12 * 12 / 4,
    ].reduce(math.max);

    double flexuralSteel(double moment) {
      if (moment <= 0) return 0;
      final disc = dActual * dActual - 2 * moment * 1000000 / (c.fcd * 1000);
      return c.fcd * 1000 * (dActual - math.sqrt(math.max(0, disc))) / c.fyd;
    }

    final asB = math.max(flexuralSteel(momentB), asMinTotalMm2);
    final asL = math.max(flexuralSteel(momentL), asMinTotalMm2);
    // Eq [6-59] p.6-70 bands the SHORT direction's steel, and only that one:
    // the central band is a strip of the short side's width, and the bars in
    // it are the ones running parallel to the short side. Banding both
    // directions put a "band" of width 3500 on a 3500-long footing - the whole
    // footing, drawn as a densified column down its middle, which is not what
    // the clause says and not what a fixer would build.
    final bandIsB = sizeB <= sizeL;
    const noBand = (
      share: 0.0,
      bandMm2: 0.0,
      uniformBandMm2: 0.0,
      ratio: 1.0,
      under: false,
    );
    // asB and asL are mm2 PER METRE - the spacing comes from them directly.
    // [footingBandSteel] takes the total steel in the direction, so the
    // per-metre figure is multiplied by the length of the side the bars are
    // distributed along first. Passing the per-metre figure was a real error:
    // it made the band's steel a share of one metre instead of a share of the
    // whole direction, and the strip came out at 490 mm spacing against a
    // uniform 185 - a band looser than the mesh it was supposed to densify.
    // The band's width, cl 6-7-2-2-5: the short side, or the column dimension
    // parallel to the long direction plus the footing's thickness, whichever is
    // greater. The column's dimension along the long side is h when the footing
    // is sized 1:h/b, which is the engine's own ratio.
    final bandWidthB = math.max(sizeB * 1000, f.columnHMm + thickness);
    final bandWidthL = math.max(sizeL * 1000, f.columnBMm + thickness);
    final bandB = bandIsB
        ? footingBandSteel(
            asTotalMm2: asB * sizeL,
            longMm: sizeL * 1000,
            bandWidthMm: bandWidthB,
          )
        : noBand;
    final bandL = bandIsB
        ? noBand
        : footingBandSteel(
            asTotalMm2: asL * sizeB,
            longMm: sizeB * 1000,
            bandWidthMm: bandWidthL,
          );
    final barArea = math.pi * c.footingBarMm * c.footingBarMm / 4;
    // The 200 mm cap is PRACTICE. 6-2-1-3-4-أ, printed p.6-9, does print it -
    // «لا تزيد أكبر مسافة بين أسياخ التسليح الرئيسي في مناطق العزوم على ٢٠٠ مم»
    // - but that clause is the two-way slab's, and section 6-7 prints no spacing
    // cap for a footing. So the number is not invented and it is not this
    // element's: a footing sheet that cites 6-2-1-3-4-أ is borrowing a slab's
    // clause. It stays because it is good practice and stricter than the code,
    // and it is labelled here as what it is: PRACTICE - the clause exists, and
    // it does not cover this element.
    //
    // 6-7-1 «اعتبارات عامة» p.6-69 DOES have numbered items 1 to 5 - the comment
    // here used to say it had none, which was wrong and was the reason the rule
    // below went unapplied. Item 3 is the shrinkage and temperature steel:
    // 0.10% and not less than 20 % of the main steel. Item 2 is the five bars
    // of 12 mm per metre, which asMinTotalMm2 already carries.
    //
    // So the secondary direction is held to a quarter of the main one below,
    // instead of being given the same minimum and left there.
    final (asBFinal, asLFinal) = quarterOfEachOther(asB, asL);
    final spacingB = _floorTo(math.min(200, barArea * 1000 / asBFinal), 5);
    final spacingL = _floorTo(math.min(200, barArea * 1000 / asLFinal), 5);
    final barsB = ((sizeL * 1000 - 2 * c.coverMm) / spacingB).floor() + 1;
    final barsL = ((sizeB * 1000 - 2 * c.coverMm) / spacingL).floor() + 1;
    final barLengthB =
        sizeB - 2 * c.coverMm / 1000 + 2 * 12 * c.footingBarMm / 1000;
    final barLengthL =
        sizeL - 2 * c.coverMm / 1000 + 2 * 12 * c.footingBarMm / 1000;

    final kgMesh =
        (barsB * barLengthB + barsL * barLengthL) *
        c.footingBarMm *
        c.footingBarMm /
        162.2;
    final kgDowels =
        f.dowelCount *
        ((thickness - c.coverMm - 2 * c.footingBarMm) / 1000 +
            12 * c.columnBarMm / 1000) *
        c.columnBarMm *
        c.columnBarMm /
        162.2;

    final concrete = sizeB * sizeL * thickness / 1000;
    final lean = (sizeB + 0.2) * (sizeL + 0.2) * c.leanThicknessM;
    final formwork = 2 * (sizeB + sizeL) * thickness / 1000;
    final excavation =
        (sizeB + 2 * c.workingSpaceM) *
        (sizeL + 2 * c.workingSpaceM) *
        c.foundingDepth!;
    final backfill = math.max(
      0.0,
      excavation -
          concrete -
          lean -
          bM *
              hM *
              math.max(
                0,
                c.foundingDepth! - thickness / 1000 - c.leanThicknessM,
              ),
    );

    final selfWeight =
        c.concreteDensity! * thickness / 1000 +
        c.soilDensity! * (c.foundingDepth! - thickness / 1000);
    // The same two weights, in kN rather than per m2, for the two equilibrium
    // checks: a pad and the soil on it hold the footing down, and a check that
    // leaves them out says the footing is lighter than it is - not
    // conservative, short. The soil depth is the founding depth less the pad and
    // the lean, the same depth the pressure above already uses.
    final double padWeightKN =
        c.concreteDensity! * (thickness / 1000) * sizeB * sizeL;
    final double soilDepthM = math.max(
      0,
      c.foundingDepth! - thickness / 1000 - c.leanThicknessM,
    );
    final double soilWeightKN =
        c.soilDensity! * soilDepthM * sizeB * sizeL;
    final pressureFactor = 6 * ex.abs() / sizeB + 6 * ey.abs() / sizeL;
    // 6 ex/B + 6 ey/L > 1 is the kern passed: the whole-base compression the
    // clause assumes has ended, and neither end of the line is a pressure.
    final outsideKern = pressureFactor > 1 + 1e-9;
    final minGross =
        service / (sizeB * sizeL) * (1 - pressureFactor) + selfWeight;
    final maxGross =
        service / (sizeB * sizeL) * (1 + pressureFactor) + selfWeight;

    // Outside the kern the whole-base line is no longer a pressure, and the
    // print we hold gives no rule for the lifted case. The load stands on the
    // contact that is left: B' = B - 2e, L' = L - 2e. When the eccentricity
    // reaches half the dimension there is no contact left at all, and that is
    // a refusal rather than a number.
    final double contactB = sizeB - 2 * ex.abs();
    final double contactL = sizeL - 2 * ey.abs();
    final bool reducedContact = outsideKern && contactB > 0 && contactL > 0;
    final double? reducedArea = reducedContact ? contactB * contactL : null;
    final double? reducedPressure = reducedArea == null
        ? null
        : service / reducedArea + selfWeight;

    return FootingResult(
      barDiaMm: c.footingBarMm,
      equilibrium: footingEquilibrium(
        // The axial the two equilibrium checks are compared with. The seismic
        // run's own combination when there is one (0.90 D + S, eq (3-9) p.3-4);
        // and when the building carries wind and no earthquake there is no
        // such run, so the stabilising gravity load is the one the clause names
        // for the same purpose: 0.90 D. A sliding check that could not be made
        // on a wind-only building was a check that only existed for buildings
        // with a seismic page.
        axialKN: f.seismicAxialKN ??
            (f.deadKN == null ? null : 0.9 * f.deadKN!),
        padWeightKN: padWeightKN,
        soilWeightKN: soilWeightKN,
        horizontalKN: f.horizontalKN,
        lateralCaseName: f.lateralCaseName,
        overturningMomentKNm: f.overturningMomentKNm,
        footingBM: sizeB,
        frictionCoefficient: f.frictionCoefficient,
        requiredSlidingFactor: f.requiredSlidingFactor,
        requiredOverturningFactor: f.requiredOverturningFactor,
      ),
      code: f.code,
      type: f.type,
      puKN: f.puKN,
      puMinKN: f.puMinKN,
      upliftResistanceKN: padWeightKN + soilWeightKN,
      serviceKN: service,
      exM: ex,
      eyM: ey,
      netAllowable: netAllowable,
      netAllowableSheet: netAllowableSheet,
      sizeBM: sizeB,
      sizeLM: sizeL,
      maxPressure: maxPressure,
      cantileverBM: cantB,
      cantileverLM: cantL,
      momentB: momentB,
      momentL: momentL,
      dPunching: dPunch,
      dShear: dShear,
      dFlexure: dFlexure,
      dRequired: dRequired,
      thicknessMm: thickness,
      dActualMm: dActual,
      asMinTotalMm2: asMinTotalMm2,
      // train's quarter-of-each-other rule runs on the base areas, and the
      // banded steel is a separate quantity printed beside them, so the two
      // meet here: the final areas as train computes them, the band fields as
      // this commit adds them.
      asB: asBFinal,
      asL: asLFinal,
      bandShareB: bandB.share,
      bandSteelBMm2: bandB.bandMm2,
      bandWidthBMm: bandWidthB,
      bandWidthLMm: bandWidthL,
      bandShareL: bandL.share,
      bandSteelLMm2: bandL.bandMm2,
      spacingB: spacingB,
      spacingL: spacingL,
      barsB: barsB,
      barsL: barsL,
      barLengthB: barLengthB,
      barLengthL: barLengthL,
      dowelCount: f.dowelCount,
      kgMesh: kgMesh,
      kgDowels: kgDowels,
      kgTotal: kgMesh + kgDowels,
      concreteM3: concrete,
      leanM3: lean,
      formworkM2: formwork,
      excavationM3: excavation,
      backfillM3: backfill,
      punchQaNmm2: qa,
      punchQbNmm2: qb,
      punchQcupNmm2: qcupPunch,
      punchGovernedBy: governedBy,
      designAxialKN: a.n,
      bearing: bearing,
      bearingA2Mm2: bearingA2Mm2,
      maxGrossPressure: outsideKern ? reducedPressure : maxGross,
      minGrossPressure: outsideKern ? null : minGross,
      utilisation: outsideKern
          ? (reducedPressure == null ? null : reducedPressure / c.qAllow!)
          : maxGross / c.qAllow!,
      reducedContactAreaM2: reducedArea,
      pressureMethodNote: reducedContact
          ? footingReducedAreaMethod
          : (outsideKern ? footingOutsideKern : null),
      pressureFactor: pressureFactor,
      kernRefusal: outsideKern
          ? (reducedContact ? footingReducedAreaMethod : footingOutsideKern)
          : null,
      availableEmbedmentMm: math.min(cantB, cantL) * 1000 - c.coverMm,
      dowelCompressionMm: c.dowelCompressionMm,
      dowelTensionMm: c.dowelTensionMm,
      dowelInTension: dowelInTension,
      anchorageRoute: anchorageRoute,
      depthPunchMm: dPunch,
      depthShearMm: dShear,
      depthFlexureMm: dFlexure,
      // The dowel's own length, kept on the result as a DETAIL: what the bar
      // needs below the column face. It is not a thickness candidate - cl
      // 6-7-1 sets the thickness and says nothing about anchorage.
      anchorageMm: anchorage,
      dowelEmbedAvailableDepthMm: thickness - c.coverMm - c.barDepthMm,
      thicknessGoverns: _thicknessGoverns(
        dPunch,
        dShear,
        dFlexure,
        thickness,
        f,
        c,
      ),
      steelGovernsB: asB > asMinTotalMm2 + 1e-9,
      steelGovernsL: asL > asMinTotalMm2 + 1e-9,
      columnBMm: f.columnBMm,
      columnHMm: f.columnHMm,
      kernMm: math.min(sizeB, sizeL) * 1000 / 6,
      eccentricityRatio:
          (math.max(ex.abs(), ey.abs()) / (math.min(sizeB, sizeL) / 6)),
    );
  }

  static String _thicknessGoverns(
    double punch,
    double shear,
    double flex,
    double thickness,
    FootingInput f,
    FootingsConfig c,
  ) {
    // Anchorage is not a candidate: cl 6-7-1 (p.6-69) sizes the footing on
    // 300 mm, the column section, punching and shear, and cl 4-2-5-1-ج sizes
    // the BAR. A footing made thicker to satisfy a bar's anchorage is the rule
    // of one clause applied to the subject of another.
    final terms = <String, double>{
      'punching': punch,
      'shear': shear,
      'flexure': flex,
      'minimum': math.max(
        300,
        math.max(c.minThicknessMm, math.min(f.columnBMm, f.columnHMm)),
      ),
    };
    final win = terms.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return win.key;
  }
}

double _ceilTo(double v, double step) => (v / step).ceilToDouble() * step;
double _floorTo(double v, double step) => (v / step).floorToDouble() * step;

/// The punching depth from one iteration of the sheet's equation:
/// q (Area - (b+d)(h+d)) = q_cup (2(b+h) + 4d) d, solved for d.
double _punchDepth(
  double pressure,
  double qCup,
  double b,
  double h,
  double area,
) {
  final perimeter = b + h;
  final columnArea = b * h;
  final a = pressure + 4 * qCup;
  final bb = perimeter * (pressure + 2 * qCup);
  final cc = pressure * (area - columnArea);
  final disc = bb * bb + 4 * a * cc;
  if (disc <= 0 || a == 0) return 0;
  return (-bb + math.sqrt(disc)) / (2 * a);
}

/// A sample project: twelve footings with his build334 numbers.
///
/// This is not a design of anybody's file. It exists for the engine's own
/// parity tests and for a screen that has nothing else to show, and it is named
/// a sample so that nothing can mistake it for the user's footings - which is
/// exactly what happened while it was called the workbook's state.
/// The reference case's own config, named so nothing can mistake it for a
/// default: 250 kPa and 30/400 are what his workbook's project carried, and the
/// ratio is the division its loads gave. A project reads its own; this is the
/// parity sample's, and it says so.
/// The ratio the sample's own loads give: `Loads!C32 / Loads!C35` for his
/// workbook's reference inputs, 12.853 / 8.895. Written as the division and not
/// as the twelve digits it produced, so the next reader can check it against the
/// loads instead of trusting a number that looks like a value someone chose.
/// `test/engine/footing_sample_ratio_test.dart` holds it against the loads
/// engine's own computation, so the two cannot drift apart.
const double sampleServiceRatio = 12.853 / 8.895;

const FootingsConfig sampleFootingsConfig = FootingsConfig(
  qAllow: 250,
  // The sheet's own founding depth, named here as the sample's: the parity
  // numbers (F1 at 714) are computed at it, and it is not a default the app
  // falls back to.
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: sampleServiceRatio,
  // The sample fixtures state their own densities: the
  // engine has no default for them.
  soilDensity: 18,
  concreteDensity: 25,
);

FootingsDesign sampleFootings([FootingsConfig config = sampleFootingsConfig]) =>
    FootingsDesign(config, [
      FootingInput(
        code: 'F1',
        type: FootingType.of(3),
        puKN: 1041.055854985,
        deadKN: null,
        columnBMm: 450.0,
        columnHMm: 450.0,
        mxKNm: 31.254114583,
        myKNm: 50.164336458,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F2',
        type: FootingType.of(2),
        puKN: 1879.864863386,
        deadKN: null,
        columnBMm: 450.0,
        columnHMm: 450.0,
        mxKNm: 42.296959426,
        myKNm: 42.296959426,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F3',
        type: FootingType.of(3),
        puKN: 1041.055854985,
        deadKN: null,
        columnBMm: 450.0,
        columnHMm: 450.0,
        mxKNm: 31.254114583,
        myKNm: 50.164336458,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F4',
        type: FootingType.of(2),
        puKN: 1648.087902612,
        deadKN: null,
        columnBMm: 450.0,
        columnHMm: 450.0,
        mxKNm: 37.081977809,
        myKNm: 61.074947917,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F5',
        type: FootingType.of(1),
        puKN: 2633.752911597,
        deadKN: null,
        columnBMm: 500.0,
        columnHMm: 500.0,
        mxKNm: 65.843822790,
        myKNm: 65.843822790,
        dowelCount: 10,
      ),
      FootingInput(
        code: 'F6',
        type: FootingType.of(2),
        puKN: 1648.087902612,
        deadKN: null,
        columnBMm: 450.0,
        columnHMm: 450.0,
        mxKNm: 37.081977809,
        myKNm: 61.074947917,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F7',
        type: FootingType.of(2),
        puKN: 1648.087902612,
        deadKN: null,
        columnBMm: 450.0,
        columnHMm: 450.0,
        mxKNm: 37.081977809,
        myKNm: 61.074947917,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F8',
        type: FootingType.of(1),
        puKN: 2633.752911597,
        deadKN: null,
        columnBMm: 500.0,
        columnHMm: 500.0,
        mxKNm: 65.843822790,
        myKNm: 65.843822790,
        dowelCount: 10,
      ),
      FootingInput(
        code: 'F9',
        type: FootingType.of(2),
        puKN: 1648.087902612,
        deadKN: null,
        columnBMm: 450.0,
        columnHMm: 450.0,
        mxKNm: 37.081977809,
        myKNm: 61.074947917,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F10',
        type: FootingType.of(3),
        puKN: 1041.055854985,
        deadKN: null,
        columnBMm: 450.0,
        columnHMm: 450.0,
        mxKNm: 31.254114583,
        myKNm: 50.164336458,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F11',
        type: FootingType.of(2),
        puKN: 1879.864863386,
        deadKN: null,
        columnBMm: 450.0,
        columnHMm: 450.0,
        mxKNm: 42.296959426,
        myKNm: 42.296959426,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F12',
        type: FootingType.of(3),
        puKN: 1041.055854985,
        deadKN: null,
        columnBMm: 450.0,
        columnHMm: 450.0,
        mxKNm: 31.254114583,
        myKNm: 50.164336458,
        dowelCount: 8,
      ),
    ]);

/// The non-square footing the sample sets are missing.
///
/// Every footing in [sampleFootings] and [hisFootings] is square, because every
/// column in them is square and the footing's size ratio is the column's
/// h/b. So Eq [6-59], the banded short-direction steel, was never exercised by
/// the app's own data: a 33% shortfall in the middle strip survived in the code
/// with nothing in the project to show it. This set is the case that shows it,
/// and it stays in the fixtures so the next person cannot miss it.
///
/// 300 x 600 column, 1200 kN: the footing comes out 1.75 x 3.50, the strip
/// carries 2B/(A+B) = 67% of the B steel at its own spacing.
/// The two banded footings this file's fixture is built on.
///
/// The config used to be `const FootingsConfig(qAllow: 200)`, which carries no
/// grades, no founding depth and no dead-to-live split. The engine refuses a
/// design without them, and it has said so since those inputs were made
/// required - so the fixture returned a design with no results at all, and
/// every test that read a banded footing out of it threw `Bad state: No
/// element`. The config below is the sample's own, with the same bearing
/// pressure the fixture was built at, so the numbers the fixture was designed
/// to exercise are the numbers it still produces.
const FootingsConfig bandFootingsConfig = FootingsConfig(
  qAllow: 200,
  foundingDepth: 1.5,
  fcu: 30,
  fy: 400,
  serviceRatio: sampleServiceRatio,
  // The sample fixtures state their own densities: the
  // engine has no default for them.
  soilDensity: 18,
  concreteDensity: 25,
);

FootingsDesign bandFootings([
  FootingsConfig config = bandFootingsConfig,
]) => FootingsDesign(config, [
  // FB1: the band when the SHORT SIDE governs its width. 2500 kN on a 300 x
  // 600 column at 200 kPa gives 2.45 x 4.90 x 650, with flexure in charge of
  // the steel - which is what makes the band bite: at the minimum steel the
  // 200 mm cap governs the uniform spacing and the clause's share of it comes
  // out looser than the cap, so there is no band to print. The first version of
  // this fixture was 1200 kN, and it stopped banding the moment the thickness
  // became the clause's instead of the anchorage's.
  FootingInput(
    code: 'FB1',
    type: FootingType.interior,
    puKN: 2500,
    deadKN: null,
    columnBMm: 300,
    columnHMm: 600,
    mxKNm: 125,
    myKNm: 50,
  ),
  // FB2 is the other side of the band's width rule: a 900 x 1800 column with a
  // footing thick enough that the column's dimension plus the thickness is
  // wider than the footing's short side. There the band is not B, the share is
  // not 67%, and a code that printed 2B/(A+B) as a constant would be wrong on
  // the drawing.
  FootingInput(
    code: 'FB2',
    type: FootingType.interior,
    puKN: 2000,
    deadKN: null,
    columnBMm: 900,
    columnHMm: 1800,
    mxKNm: 60,
    myKNm: 20,
  ),
]);

/// His twelve footings, exactly as his Footings sheet carries them (rows 11 to
/// 34 of build b432: columns E, F, G, H, I and AP).
///
/// These are the reference case, not the model's footings. The axial the app
/// hands a column today is not his axial, so a footing sized from the model
/// comes out at about half his area, and a sheet of those would be worse than no
/// sheet. This set is what the engine reproduces his summary from: 79.56 m2,
/// 56.806 m3 reinforced, 9.228 m3 plain, 1.749 t, 180.9 m3 excavation,
/// 112.873 m3 backfill, 87.394 m2 formwork, 0.442 of the plan.
FootingsDesign hisFootings([FootingsConfig config = sampleFootingsConfig]) =>
    FootingsDesign(config, [
      FootingInput(
        code: 'F1',
        type: FootingType.of(3),
        puKN: 949.7414,
        deadKN: null,
        columnBMm: 500.0,
        columnHMm: 500.0,
        mxKNm: 54.2347,
        myKNm: 80.3542,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F2',
        type: FootingType.of(2),
        puKN: 1997.8182,
        deadKN: null,
        columnBMm: 450.0,
        columnHMm: 450.0,
        mxKNm: 63.1329,
        myKNm: 44.9509,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F3',
        type: FootingType.of(3),
        puKN: 949.7414,
        deadKN: null,
        columnBMm: 500.0,
        columnHMm: 500.0,
        mxKNm: 53.8278,
        myKNm: 80.3542,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F4',
        type: FootingType.of(2),
        puKN: 1632.8653,
        deadKN: null,
        columnBMm: 500.0,
        columnHMm: 500.0,
        mxKNm: 40.8216,
        myKNm: 100.683,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F5',
        type: FootingType.of(1),
        puKN: 2872.9026,
        deadKN: null,
        columnBMm: 500.0,
        columnHMm: 500.0,
        mxKNm: 71.8226,
        myKNm: 71.8226,
        dowelCount: 12,
      ),
      FootingInput(
        code: 'F6',
        type: FootingType.of(2),
        puKN: 1632.8653,
        deadKN: null,
        columnBMm: 500.0,
        columnHMm: 500.0,
        mxKNm: 40.8216,
        myKNm: 100.683,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F7',
        type: FootingType.of(2),
        puKN: 1632.8653,
        deadKN: null,
        columnBMm: 500.0,
        columnHMm: 500.0,
        mxKNm: 40.8216,
        myKNm: 100.496,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F8',
        type: FootingType.of(1),
        puKN: 2865.0276,
        deadKN: null,
        columnBMm: 500.0,
        columnHMm: 500.0,
        mxKNm: 71.6257,
        myKNm: 71.6257,
        dowelCount: 12,
      ),
      FootingInput(
        code: 'F9',
        type: FootingType.of(2),
        puKN: 1632.8653,
        deadKN: null,
        columnBMm: 500.0,
        columnHMm: 500.0,
        mxKNm: 40.8216,
        myKNm: 100.496,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F10',
        type: FootingType.of(3),
        puKN: 949.7414,
        deadKN: null,
        columnBMm: 500.0,
        columnHMm: 500.0,
        mxKNm: 54.2347,
        myKNm: 80.3274,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F11',
        type: FootingType.of(2),
        puKN: 1988.8932,
        deadKN: null,
        columnBMm: 450.0,
        columnHMm: 450.0,
        mxKNm: 64.0633,
        myKNm: 44.7501,
        dowelCount: 8,
      ),
      FootingInput(
        code: 'F12',
        type: FootingType.of(3),
        puKN: 949.7414,
        deadKN: null,
        columnBMm: 500.0,
        columnHMm: 500.0,
        mxKNm: 53.8278,
        myKNm: 80.3274,
        dowelCount: 8,
      ),
    ]);

class _PendingFooting {
  const _PendingFooting(this.loc, this.group, this.deadKN);
  final ColumnLocation loc;
  final ColumnGroupResult group;
  final double? deadKN;
}

/// The sentence for two counts that disagree about how tall the building is,
/// or null when they agree or when one of them was never recorded.
///
/// One sentence, built once: the engine refuses on it and the footing page
/// prints it, so the page cannot describe a refusal in other words than the
/// engine's. Both numbers are in it - "the seismic input is for 3 storeys and
/// the model has 5" - because "the storey counts disagree" leaves the reader
/// to go and find which two numbers those are.
String? footingStoreyMismatch(int? seismicStoreys, int? modelFloors) {
  if (seismicStoreys == null || modelFloors == null) return null;
  if (seismicStoreys == modelFloors) return null;
  return 'the seismic input is for $seismicStoreys '
      '${seismicStoreys == 1 ? 'storey' : 'storeys'} and the model has '
      '$modelFloors';
}

/// The column's dead at the base, kN, positive downwards.

/// The footings of a building, from the model's own columns.
///
/// Each footing takes its column's numbers at the base: the ground-floor group's
/// axial (the accumulated load down to the base, not one storey's reaction), its
/// two moments, its section and its bar count, because the dowels continue the
/// column's bars. The groups run from the ground up, so the ground group is the
/// first one, not the last.
/// How many times the model's footings have been designed in this process.
///
/// A counter for tests, not for the app: a page that designs in its build method
/// runs the whole chain on every rebuild, and the only honest way to say so is
/// to count. Nothing reads it outside a test.
int footingDesignRuns = 0;

FootingsDesign footingsForModel(
  BuildingModel model, {
  // Required, with no default. A default here compiled a new caller that had
  // entered nothing and gave it a refusal at run time; the compiler says it
  // instead, before the user sees a page that cannot design.
  required FootingsConfig config,
  // The lateral cases the column design inside this takes. Required for the
  // same reason as on the column engine: a footing set designed on a column
  // that was not is a footing for a building nobody analysed.
  required List<LateralCase> lateralCases,
  // The beams' grades, for the frame the lateral cases are solved on. A beam
  // with no grade has no design, and a frame with no beam design carries no
  // load: its reactions do not add back to the push, and the distribution is
  // refused before it reaches a footing. Defaulted to the footings' own grades,
  // because they are the same project.
  double? fcuForBeams,
  double? fyForBeams,
  // The constraint the columns under these footings are designed with: the
  // ends (cl 6-4-5-1, p.6-45), the grades, the storeys, the deepest beam, the
  // cover and the lateral cases. Required, with no default and no fallback
  // inside this file.
  //
  // It used to be optional, and this file assembled a config of its own from
  // the grades and the ends when a caller passed none. That fallback is how one
  // footing came out of two paths on two different columns: the screens built a
  // config from the grades alone while the reading built one with the lateral
  // cases and the bar the design settled on, and neither could see the other.
  // The ends used to be two parameters beside the config for the same reason,
  // and they are gone with it: a second channel for the constraint is the same
  // defect as a silent default.
  //
  // A caller with no project says so in the config rather than by omitting it:
  // `columnsConfigOf` returns a config whose `missing` names what is absent,
  // and the set is refused below with that sentence. Refused and printed, not
  // designed on a default.
  required ColumnsConfig columnsConfig,
  // The seismic numbers the footings take: Ev and the building use, from the
  // project's own run (see results/footing_seismic.dart). Asked, never
  // defaulted: without it the footing's seismic axial is null and the
  // equilibrium rows name the input that is missing.
  FootingSeismic? seismic,
  // The column design this set stands on, when the caller already has it.
  //
  // Designing the columns here is the whole building again - the same model,
  // the same cases, eight passes of the same frame solve - and a reading paid
  // for it twice: once for the column page and once for this. A caller that
  // holds the settled design hands it over; one that does not still gets a
  // design, so no caller is forced to build one it has no use for.
  ColumnsDesign? columnsDesign,
}) {
  footingDesignRuns++;
  // One building, not two. Ev comes from the storey table on the seismic page
  // and the footings come from this model's columns; when the table describes
  // three storeys and the model has five, the share of Ev is a number for a
  // building nobody is standing in, and every row prints it as if it were. The
  // two counts are compared here, in the engine that designs, and the whole set
  // is refused with both of them named.
  final String? storeyMismatch = footingStoreyMismatch(
    seismic?.storeyCount,
    model.floors,
  );
  if (storeyMismatch != null) {
    return FootingsDesign(
      config,
      const <FootingInput>[],
      skipped: <FootingSkipped>[
        FootingSkipped(
            column: 'all', reasons: <FootingReason>[FootingReason(storeyMismatch)]),
      ],
    );
  }
  // The footings stand on the columns, and the columns are designed on the
  // project's grades. This used to call modelColumnDesign with its default
  // config, which now refuses - a column with no grade has no design - and the
  // footing set came back empty without saying why. The grades come from the
  // footings' own config, which is the same project.
  // A column with no stated ends has no base numbers for a footing to take,
  // and the design below comes back with rows for nothing. Said here, once, in
  // the set's own words: the empty set used to blame the column design.
  // The config the columns inside this are designed with: the caller's, whole,
  // and never assembled here. This file used to build one of its own when a
  // caller passed none - and an earlier version built it by hand and had
  // forgotten four fields - nFloors, hGroundM, hTypicalM and beamMaxDepthMm - so
  // the column design returned no rows, every footing was skipped with "the
  // column has no design rows: its design was refused or never ran", and the
  // bill of quantities came out 0.0 on a building that has twelve footings.
  // Same fixture, an explicit config: 0 results -> 12. The parameter is
  // required now, so there is no path here that assembles a second one.
  final ColumnsConfig columnConfig = columnsConfig;
  final bool endsMissing = columnConfig.topEndCase == null ||
      columnConfig.bottomEndCase == null;
  if (model.columns.isNotEmpty &&
      (endsMissing || columnConfig.missing.isNotEmpty)) {
    // Both gaps in one sentence, because a caller can have either or both and
    // the set has to name what it is waiting for.
    final String why = <String>[
      if (endsMissing)
        'the columns have no stated ends: the end condition at each end, cl 6-4-5-1, is not entered, and a column with no stated ends has no base numbers for a footing to take',
      if (columnConfig.missing.isNotEmpty)
        'the column design is refused: ${columnConfig.missing.join(', ')}',
    ].join('; ');
    return FootingsDesign(
      config,
      const <FootingInput>[],
      skipped: <FootingSkipped>[
        FootingSkipped(column: 'all', reasons: <FootingReason>[
          if (endsMissing)
            const FootingReason(
                'the columns have no stated ends: the end condition at each end, cl 6-4-5-1, is not entered, and a column with no stated ends has no base numbers for a footing to take'),
          if (columnConfig.missing.isNotEmpty)
            FootingReason('the column design is refused: {0}',
                <String>[columnConfig.missing.join(', ')]),
        ]),
      ],
      // One key, not the joined sentence: a caller that prints this string
      // through the dictionary needs a key to look up. The second reason is
      // already an entry of the row above.
      columnRefusal: endsMissing
          ? const FootingReason(
                  'the columns have no stated ends: the end condition at each end, cl 6-4-5-1, is not entered, and a column with no stated ends has no base numbers for a footing to take')
              .key
          : (columnConfig.missing.isNotEmpty
              ? 'the column design is refused: {0}'
              : null),
      columnRefusalArgs: endsMissing || columnConfig.missing.isEmpty
          ? const <String>[]
          : <String>[columnConfig.missing.join(', ')],
    );
  }
  // The settled design, not one pass: a footing takes its load from the column
  // standing on it, and a column sized on a frame that was never re-solved is
  // not the column that will stand there. On the reference building this moves
  // 10 of 12 footings.
  final design = columnsDesign ??
      modelColumnDesignSettled(
    model,
    lateralCases,
    columnConfig,
  );
  final inputs = <FootingInput>[];
  final pending = <_PendingFooting>[];
  final skipped = <FootingSkipped>[];
  // The slots of the column refusal's key, carried to the design with the key,
  // and the key itself when the column design is the one that refused.
  List<String> refusalArgsOut = const <String>[];
  String? columnRefusalOut;
  // The column design refused as a whole - no grades, or no analysis behind the
  // columns - leaves no location to walk, and a set that is empty for that
  // reason used to look like a building with no columns. It is recorded once,
  // with the column design's own words.
  if (design.locations.isEmpty) {
    // The reason, taken from the field the column design decided on. It used to
    // be the grades or a generic sentence, so a design with no bracing answer -
    // lambdaLimit null, no group designed - and a column the frame analysis
    // never reached both printed "produced no columns" and named nothing a
    // reader could go and answer. The design holds both sentences already.
    final bool unstatedBracing =
        design.config.missing.isEmpty && design.slendernessCapUnstated;
    final bool unanalysed =
        design.config.missing.isEmpty && design.unanalysed.isNotEmpty;
    skipped.add(FootingSkipped(column: 'all', reasons: <FootingReason>[
      if (design.config.missing.isNotEmpty)
        FootingReason('the column design is refused: {0}',
            <String>[design.config.missing.join(', ')]),
      if (unstatedBracing)
        FootingReason(design.slendernessCapRefusal, design.slendernessCapArgs),
      if (unanalysed)
        FootingReason('the frame analysis did not reach them: {0}',
            <String>[design.unanalysed.join(', ')]),
      if (design.config.missing.isEmpty && !unstatedBracing && !unanalysed)
        const FootingReason(
            'the column design produced no columns for this model'),
    ]));
    // The same key and slots the skip above carries, on the design itself: a
    // page prints this one through the dictionary, and the 3D page - which has
    // no dictionary under a picture - prints it filled. One field, two readers,
    // the same sentence.
    if (design.config.missing.isNotEmpty) {
      columnRefusalOut = 'the column design is refused: {0}';
      refusalArgsOut = <String>[design.config.missing.join(', ')];
    } else if (unstatedBracing) {
      columnRefusalOut = design.slendernessCapRefusal;
      refusalArgsOut = design.slendernessCapArgs;
    } else if (unanalysed) {
      columnRefusalOut = 'the frame analysis did not reach them: {0}';
      refusalArgsOut = <String>[design.unanalysed.join(', ')];
    } else {
      columnRefusalOut = 'the column design produced no columns for this model';
      refusalArgsOut = const <String>[];
    }
  }
  for (var k = 0; k < design.locations.length; k++) {
    final loc = design.locations[k];
    final name = 'C${loc.id}';
    if (loc.fromFloor > 1) {
      // A column that starts above the ground stands on the floor below it, not
      // on the soil. It is recorded rather than sized: a footing under a column
      // that is not there is a pad the site does not have.
      skipped.add(
        FootingSkipped(column: name, reasons: <FootingReason>[
          FootingReason(
              'the column starts at floor {0}: it is carried by the floor below it, so it has no footing',
              <String>['${loc.fromFloor}']),
        ]),
      );
      continue;
    }
    if (!loc.active) {
      skipped.add(
        FootingSkipped(column: name, reasons: const <FootingReason>[
          FootingReason('the column is not active in the column design'),
        ]),
      );
      continue;
    }
    final rows = k < design.byLocation.length
        ? design.byLocation[k]
        : const <ColumnGroupResult>[];
    if (rows.isEmpty) {
      // Why there are no rows, from the field the column design decided on.
      // The brace state is the one this engine can name: an unstated direction
      // is not unbraced, and the column is not designed until it is said - so
      // the footing says which direction is unanswered instead of "refused or
      // never ran", which named nothing and cost a reader an hour every time.
      final bool xUnknown = columnConfig.braceX == BraceState.unknown;
      final bool yUnknown = columnConfig.braceY == BraceState.unknown;
      skipped.add(
        FootingSkipped(column: name, reasons: <FootingReason>[
          if (xUnknown && yUnknown)
            const FootingReason(kBraceNoteUnstatedBoth, <String>['X', 'Y'])
          else if (xUnknown || yUnknown)
            FootingReason(kBraceNoteUnstatedOne, <String>[xUnknown ? 'X' : 'Y'])
          else if (design.slendernessCapUnstated)
            FootingReason(
                design.slendernessCapRefusal, design.slendernessCapArgs)
          else if (design.unanalysed.contains(name))
            FootingReason('the frame analysis did not reach them: {0}',
                <String>[name])
          else
            const FootingReason(
                'the column has no design rows: its design was refused or never ran'),
        ]),
      );
      continue;
    }
    final ground = rows.first;
    // A footing sized on a load the sizing loop had not settled on is sized on a
    // number that is short by its own last increment of self weight. It is not a
    // footing to build, and it is not left out either: it is recorded.
    if (!ground.settled) {
      skipped.add(
        FootingSkipped(column: name, reasons: <FootingReason>[
          FootingReason(
              "the column's sizing loop did not settle in {0} passes, so the load it carries is short",
              <String>['${ground.settlePasses}']),
        ]),
      );
      continue;
    }
    pending.add(
      _PendingFooting(loc, ground, loc.baseDeadKN),
    );
  }

  // D_total is the dead this set actually carries, so the vertical action's
  // shares add back to Ev by construction and not by hope.
  final deadTotal = pending.fold<double>(
    0.0,
    (a, r) => a + (r.deadKN ?? 0.0),
  );

  // The join between a footing and its column's lateral actions.
  //
  // ColumnLocation.id is assigned as `k + 1` over the model's columns
  // (column_engine.dart:2343), so the inverse is `model.columns[loc.id - 1]`,
  // and the lateral actions are keyed by that column's own id. That is the same
  // code that assigned the number, not a second convention - and it is checked
  // here rather than assumed: every location must point at a column, no two at
  // the same one, and the counts must agree. Anything else refuses by name
  // rather than pair a footing with another column's force, which is a design
  // for a different building and would not look wrong on the page.
  final Map<int, ColumnLateralAction> lateralByLoc =
      <int, ColumnLateralAction>{};
  final Map<int, String> lateralCaseByLoc = <int, String>{};
  // The local the wiring block sets and tests; the result carries the key and
  // its slots, because the sentence has to print in the reader's language.
  String? lateralRefusal;
  String? lateralRefusalKey;
  List<String> lateralRefusalArgs = const <String>[];
  final double? gradeForFrame = config.fcu;
  if (lateralCases.isNotEmpty && gradeForFrame != null) {
    if (design.locations.length != model.columns.length) {
      lateralRefusalKey =
          'The lateral check was not performed: the column design and the '
          'model disagree on the number of columns ({0} and {1}).';
      lateralRefusalArgs = <String>[
        '${design.locations.length}',
        '${model.columns.length}',
      ];
      lateralRefusal = 'set';
    } else {
      final Set<int> seen = <int>{};
      for (final ColumnLocation loc in design.locations) {
        final int k = loc.id - 1;
        if (k < 0 || k >= model.columns.length || !seen.add(k)) {
          lateralRefusalKey =
              'The lateral check was not performed for column {0}: it is not '
              'one of the model columns.';
          lateralRefusalArgs = <String>['${loc.id}'];
          lateralRefusal = 'set';
          break;
        }
      }
    }
    if (lateralRefusal == null) {
      final Map<int, double> bestShear = <int, double>{};
      for (final LateralCase c in lateralCases) {
        final StoreywiseLateral a = storeywiseLateralActions(
          model,
          c,
          fcuMpa: gradeForFrame,
          fcuForBeams: fcuForBeams ?? gradeForFrame,
          fyForBeams: fyForBeams ?? config.fy ?? gradeForFrame,
        );
        if (!a.addsUp) {
          lateralRefusalKey =
              'the lateral case {0} does not close: {1}';
          lateralRefusalArgs = <String>[
            c.name,
            a.reason ?? 'its sums do not return the case',
          ];
          lateralRefusal = 'set';
          break;
        }
        for (final ColumnLateralAction x in a.columns) {
          final int k = model.columns.indexWhere(
            (ColumnNode n) => n.id == x.columnId,
          );
          if (k < 0) continue;
          final int locId = k + 1;
          final double? prev = bestShear[locId];
          if (prev == null || x.shearKN.abs() > prev) {
            bestShear[locId] = x.shearKN.abs();
            lateralByLoc[locId] = x;
            lateralCaseByLoc[locId] = c.name;
          }
        }
      }
    }
  }

  for (final r in pending) {
    final double? dead = r.deadKN;
    final double? evKN = seismic?.evKN;
    double? axial;
    if (dead != null && evKN != null) {
      final share = deadTotal > 0 ? evKN * dead / deadTotal : 0.0;
      // 0.90 D + S, eq (3-9) p.3-4, through the one combination the app
      // already carries. The vertical action is carried down the columns in
      // proportion to the dead each one brings, so S here is -Ev x dead/D_total
      // and a corner column does not get the same number as an interior one.
      axial = SeismicElements.combination(
        deadKN: dead,
        liveKN: 0,
        seismicKN: -share,
        use: seismic?.use,
      )?.stabilisingCombination;
    }
    inputs.add(
      FootingInput(
        code: 'C${r.loc.id}-G1',
        type: FootingType.of(r.loc.type.code),
        puKN: r.group.puKN,
        // The other end of the same load, from the same engine: the stabilising
        // combination 0.90 D + S where a seismic case reaches this column, and
        // 0.90 D where none does. This is where a pad lifts off, and until now
        // nothing asked.
        //
        // Null when the column's dead is not recorded - "not verified", never a
        // zero. The design does not read it: [puKN] is still what the pad is
        // sized on, so no steel moves.
        puMinKN: axial ?? (dead == null ? null : upliftDeadFactor * dead),
        deadKN: dead,
        seismicAxialKN: axial,
        // The horizontal force and the overturning moment at this footing, from
        // the case that puts the most horizontal force on its own column. Both
        // are null when no case reached this column, and then the sliding and
        // overturning rows stay NOT COMPUTED with the reason - never zero.
        horizontalKN: lateralByLoc[r.loc.id]?.shearKN,
        overturningMomentKNm: lateralByLoc[r.loc.id]?.overturningKNm,
        lateralCaseName: lateralCaseByLoc[r.loc.id],
        // The footings' own inputs first, the seismic page's as the fallback a
        // project saved before they moved still reads. A pad checked against a
        // coefficient the engine found in another module is the arrangement
        // that made a wind-only building unable to check sliding at all.
        frictionCoefficient:
            config.frictionCoefficient ?? seismic?.frictionCoefficient,
        requiredSlidingFactor:
            config.requiredSlidingFactor ?? seismic?.requiredSlidingFactor,
        requiredOverturningFactor: config.requiredOverturningFactor ??
            seismic?.requiredOverturningFactor,
        columnBMm: r.group.bMm,
        columnHMm: r.group.hMm,
        // The moment at the base, not the column's envelope. The footing stands
        // under the bottom group and takes that group's own moment: the
        // envelope over every storey is a moment the ground never sees, and
        // sizing on it grew every pad on a multi-storey building - C1 came out
        // 2.25 m on an envelope of 61.3/95.3 kN m where its base moment is
        // 28.7/45.1 and its pad is 2.00 m. `footingsFromColumns` states the
        // rule; this is the same rule, so the page and the columns agree.
        mxKNm: r.group.mxByStoreyKNm.isNotEmpty
            ? r.group.mxByStoreyKNm.first
            : r.group.mxKNm,
        myKNm: r.group.myByStoreyKNm.isNotEmpty
            ? r.group.myByStoreyKNm.first
            : r.group.myKNm,
        dowelCount: r.group.barCount,
      ),
    );
  }
  return FootingsDesign(config, inputs,
          skipped: skipped,
          columnRefusal: columnRefusalOut,
          columnRefusalArgs: refusalArgsOut)
    ..lateralRefusalKey = lateralRefusalKey
    ..lateralRefusalArgs = lateralRefusalArgs;
}

/// One of the five conditions of cl 6-4-2, from the project's own answer, with
/// the old single tick as the fallback for a project saved before the split.
bool _braceCondition(dynamic p, String key) =>
    p?.maybeBool('model', key) ?? (p?.maybeBool('model', 'braceConditions') ?? false);
