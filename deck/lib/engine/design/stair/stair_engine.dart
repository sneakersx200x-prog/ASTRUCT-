// A stair flight, designed the way his own Stairs sheet designs it.
//
// Every number here comes from that sheet's own calculation order, and the
// clause each step cites is the clause the sheet cites. The sheet is explicit
// that this edition has no design clause for stairs: the flight is a one-way
// solid slab under the slab clauses 6-2-1-1-1, 6-2-1-2 and 6-2-1-3. Nothing
// here invents a clause of its own.
import 'dart:math' as math;

import '../beam/beam_crack.dart';
import '../loads/gravity_combination.dart';
import '../../input/tools/crack_width.dart' show ExposureSection;

import '../../input/covers/cover_inputs.dart';
import '../../input/tools/bar_spacing.dart';

/// Which end restraint the flight has. The sheet's switch is 1, 2, 3 and the
/// number chooses the span-to-depth ratio: 30, 35, 40.
/// How the flight is held. A cantilever is not a third kind of continuity: it
/// is held at one end only, so its thickness is set by L/10 and its moment is
/// w L^2 / 2 with the steel over the support, not under midspan (reference
/// p.27: S2 Cantilever, ts = Lc / 10).
enum StairRestraint {
  simplySupported,
  continuousOneEnd,
  continuousBothEnds,
  cantilever,
}

/// Static or moving load. The sheet's switch is 1 or 2, and it sets the
/// absolute minimum thickness: 80 mm static, 120 mm dynamic.
enum StairLoading { static, dynamic }

/// What kind of stair the flight is.
///
/// A waist slab is one plate on the slope with the steps built over it. A
/// saw-tooth stair is not that: the steps are the structure, the soffit runs
/// along the undersides of the steps, and its weight is counted per step, not
/// per metre of slope. The two are different sections with different weights,
/// so they are two types and not one type with a flag.
enum StairType { waistSlab, sawTooth }

/// Whether the waist thickness is the one he typed or the one each flight
/// needs.
///
/// Auto takes the greater of his number and the minimum the flight asks for, per
/// flight: a flight that needs 120 mm does not get 84 because the other one did.
/// Manual keeps his one number everywhere, and the screen then shows what each
/// flight needed, so the difference is visible rather than silent.
enum StairThicknessMode { auto, manual }

/// What the landing sits on. The app cannot know this from the numbers it has,
/// and a check that fails without asking is a check that tells the engineer his
/// work is wrong before he has stated his assumption. So it is a question with
/// three answers, and the check reads the answer.
enum LandingSupport { notStated, beam, wall, slabOnly }

/// The percentage item 1 of 6-2-1-2-3 (printed 6-6) prints for the steel in the
/// main direction: 0.25% for mild steel, 0.15% up to f_cu = 30, 0.18% from
/// f_cu = 40, and the straight line the page names between them.
///
/// It is one function because it had two copies: the saw-tooth schedule carried
/// its own hardcoded 0.0015 and so asked for 0.15% at f_cu = 35, where the page
/// asks for 0.165%. A second copy of a clause is a second answer to it.
double slabMinPct(double fcu, double fy) {
  if (fy <= 240) return 0.0025;
  if (fcu <= 30) return 0.0015;
  if (fcu >= 40) return 0.0018;
  return 0.0015 + (fcu - 30) / 10 * 0.0003;
}

class StairInput {
  const StairInput({
    this.goingMm = 300,
    this.riserMm = 175,
    this.goingsPerFlight = 10,
    this.flightWidthM = 1.2,
    this.thicknessMm = 150,
    this.bearingMm = 200,
    this.centrelineMm = 3500,
    this.restraint = StairRestraint.simplySupported,
    this.loading = StairLoading.static,
    this.finishesKnm2 = 1.5,
    this.liveKnm2 = 3.0,
    // No defaults for the two the audit named. 25 MPa was the lowest grade in
    // the app and it is not this project's; 20 mm was a cover no table asked
    // for, sitting beside a cover module that decides the real one. Both are
    // null until the project gives them, and a stair with either missing is
    // refused instead of designed.
    this.fcu,
    this.fy,
    this.barMm = 12,
    // Required, with no default. 20 mm was a number no table asked for, sitting
    // beside a cover module that decides the real one; every caller now passes
    // the cover it actually builds to, and the module's own value is what the
    // screen, the sheet and the schedule hand it.
    required this.coverMm,
    this.landingBeam = false,
    this.landingSupport = LandingSupport.notStated,
    this.cantileverSupportMm,
    this.supportWidthMm,
    this.dropMm,
    this.type = StairType.waistSlab,
    this.thicknessMode = StairThicknessMode.auto,
    this.exposureSection,
    this.lapLengthMm,
    this.lapCentresMm,
    this.toothNoseMm,
    this.toothRiserMm,
    // The share of the live load that is sustained, for the deflection
    // calculation cl. 4-3-1-3-1 asks for when table 4-10 does not exempt the
    // member. Null until the project states it: a share invented here would be
    // a deflection nobody measured, and the row says which field it is missing.
    this.liveSustainedShare,
  });

  final double goingMm, riserMm;
  final int goingsPerFlight;
  final double flightWidthM, thicknessMm, bearingMm, centrelineMm;
  final StairRestraint restraint;
  final LandingSupport landingSupport;

  /// The depth of the beam the cantilever's top steel is anchored into, read
  /// from the building model. A cantilever's whole moment arrives at that
  /// support, so its depth is not a number this app may invent: null means the
  /// model does not have it, and the detailing says so instead of guessing.
  final double? cantileverSupportMm;

  /// The width of the beam or wall the landing sits on, in mm, taken from the
  /// project. Null means the project has not said, and the landing's anchorage
  /// check then fails and names it.
  ///
  /// This was `const supportWidth = 350.0` inside the detailer: a number no
  /// table asked for, no model gave and nobody typed. Ld is developed from the
  /// support face, so bearing plus this width is exactly the length the check
  /// judges - and the invented 350 made a 450 mm anchorage look like 550, which
  /// turned the real failure into a pass. A missing width is not 350; it is a
  /// refusal with a name.
  final double? supportWidthMm;

  /// How far the bottom landing sits below the floor level, in mm. Null means
  /// the stair has no drop: the first flight starts at floor level, and the
  /// screen says so in words rather than leaving a zero to be read as one.
  ///
  /// A drop is an architectural dimension of his building, not a number this
  /// module may pick. When it is entered, the bottom bars turn down into it and
  /// their anchorage is vertical, measured from the face of the beam at the
  /// drop - the same rule the landing uses horizontally.
  final double? dropMm;
  final StairLoading loading;
  final double finishesKnm2, liveKnm2;
  final double barMm;
  /// The cover the stair is designed to, mm. **Null is "not known"**, and it is
  /// not a default: it fell back to 20 mm whatever the project's fire and
  /// durability tables asked, and the cover goes into d and the steel. Null is
  /// named in [missing], and the design is refused before any arithmetic.
  final double? coverMm;

  /// The concrete grade the flight is designed to. Null when the project has
  /// not given it, and then there is no design.
  final double? fcu;

  /// The steel grade the flight is designed to. Null when the project has not
  /// given it, and then there is no design - the same rule as the concrete.
  final double? fy;

  /// The support at the landing level, as the detailing reads it.
  ///
  /// One rule, in one place: a project that ticks the beam flag has stated a
  /// support even when it never named the kind. Two readers deciding this
  /// separately is how a check passes while the refusal list says otherwise.
  LandingSupport get landingSupportStated =>
      landingSupport == LandingSupport.notStated && landingBeam
      ? LandingSupport.beam
      : landingSupport;

  /// What this input is missing, named. Empty means it can be designed.
  List<String> get missing => [
    if (coverMm == null) 'the cover to the reinforcement',
    if (fcu == null) 'the concrete grade f_cu',
    if (fy == null) 'the steel grade f_y',
    if (isSawTooth && !toothEntered)
      'the saw-tooth thickness at the nose t1 and at the riser t2',
    // The geometry, not only the materials. A zero going made the slope a
    // vertical line, the clear span zero and the moment zero, and the engine
    // returned a section, a moment and a steel area as if it had designed a
    // flight: a stair with no going is not a stair, and it is refused by name.
    if (!(goingMm > 0)) 'the going',
    if (!(riserMm > 0)) 'the riser',
    if (goingsPerFlight <= 0) 'the number of goings in the flight',
    if (!(thicknessMm > 0)) 'the waist thickness',
    if (!(flightWidthM > 0)) 'the flight width',
    if (!(barMm > 0)) 'the bar diameter',
    if (bearingMm < 0) 'the bearing length',
    // The landing has to land on something. Every stair the reference details
    // carries a beam at the landing level, whether or not the flat slab there
    // takes stair load, and a landing edge carried by nothing is not a design
    // with one failing row - it is a stair that cannot be detailed. Not stated
    // is not a value; it is a missing input, and it is refused by name.
    if (landingSupportStated == LandingSupport.notStated)
      'the support at the landing level, a beam or a wall',
  ];

  /// Whether a beam sits at the landing level under the landing edge. The
  /// reference says one is always there, whether or not it carries stair load;
  /// the default is false so the screen fails until it is confirmed.
  final bool landingBeam;

  /// Waist slab or saw-tooth. The weight rule is what differs.
  final StairType type;

  /// Auto or manual waist thickness.
  final StairThicknessMode thicknessMode;

  /// The exposure section of table 4-11 on p.4-68, which sets the crack-width
  /// limit w_max. It is a different classification from the cover class of
  /// tables 2-1 to 2-3: the cover class decides the cover, this one decides the
  /// crack limit, and the crack module refuses to read one across to the other.
  /// Null means nobody has chosen it, and the crack row then names it rather
  /// than assuming a section.
  final ExposureSection? exposureSection;

  /// A lap length in the flight, and the spacing between the centres of two
  /// laps, in mm. Both null means the stair has no splices - every mark runs
  /// from landing to landing - and the staggering row says NOT APPLICABLE
  /// rather than passing on a lap that does not exist. When both are given the
  /// row judges them against item ب of 4-2-5-4-1 on printed 4-57.
  final double? lapLengthMm, lapCentresMm;

  /// A saw-tooth's own section: the thickness measured perpendicular to the
  /// slope at the nose (t1) and at the riser (t2).
  ///
  /// A saw-tooth is not a waist slab with another weight rule: its soffit falls
  /// to t2 at every riser and returns to t1 at every nose, so the section is
  /// not one thickness at all. The reference designs it on the average of the
  /// two, t_av = (t1 + t2) / 2, and that average is what the section, the
  /// minimum steel and the weight are computed on.
  ///
  /// Both are null until the engineer enters them. A saw-tooth with a zero or a
  /// missing t1 is refused by name, not designed on a number this module picked.
  final double? toothNoseMm, toothRiserMm;
  /// The share of the live load that is sustained (0 to 1), or null when the
  /// project has not stated it.
  final double? liveSustainedShare;


  bool get isSawTooth => type == StairType.sawTooth;

  /// The thickness the section is designed on: the entered waist for a waist
  /// slab, the average of t1 and t2 for a saw-tooth. One number, read by the
  /// engine, the detailer, the drawings and the sheet, so the section that is
  /// drawn is the section that was designed.
  double get designThicknessMm {
    if (!isSawTooth) return thicknessMm;
    final t1 = toothNoseMm ?? 0;
    final t2 = toothRiserMm ?? 0;
    return (t1 + t2) / 2;
  }

  /// Whether the saw-tooth's two thicknesses are both entered and positive.
  bool get toothEntered => (toothNoseMm ?? 0) > 0 && (toothRiserMm ?? 0) > 0;

  StairInput copyWith({
    double? goingMm,
    double? riserMm,
    int? goingsPerFlight,
    double? flightWidthM,
    double? thicknessMm,
    double? bearingMm,
    double? centrelineMm,
    StairRestraint? restraint,
    StairLoading? loading,
    double? finishesKnm2,
    double? liveKnm2,
    double? fcu,
    double? fy,
    double? barMm,
    double? coverMm,
    bool? landingBeam,
    LandingSupport? landingSupport,
    double? cantileverSupportMm,
    double? supportWidthMm,
    bool clearSupportWidth = false,
    double? dropMm,
    bool clearDrop = false,
    StairType? type,
    StairThicknessMode? thicknessMode,
    ExposureSection? exposureSection,
    bool clearExposureSection = false,
    double? lapLengthMm,
    double? lapCentresMm,
    double? toothNoseMm,
    double? toothRiserMm,
    double? liveSustainedShare,
    bool clearLiveSustainedShare = false,
  }) => StairInput(
    goingMm: goingMm ?? this.goingMm,
    riserMm: riserMm ?? this.riserMm,
    goingsPerFlight: goingsPerFlight ?? this.goingsPerFlight,
    flightWidthM: flightWidthM ?? this.flightWidthM,
    thicknessMm: thicknessMm ?? this.thicknessMm,
    bearingMm: bearingMm ?? this.bearingMm,
    centrelineMm: centrelineMm ?? this.centrelineMm,
    restraint: restraint ?? this.restraint,
    loading: loading ?? this.loading,
    finishesKnm2: finishesKnm2 ?? this.finishesKnm2,
    liveKnm2: liveKnm2 ?? this.liveKnm2,
    fcu: fcu ?? this.fcu,
    fy: fy ?? this.fy,
    barMm: barMm ?? this.barMm,
    coverMm: coverMm ?? this.coverMm,
    landingBeam: landingBeam ?? this.landingBeam,
    landingSupport: landingSupport ?? this.landingSupport,
    cantileverSupportMm: cantileverSupportMm ?? this.cantileverSupportMm,
    supportWidthMm: clearSupportWidth
        ? null
        : (supportWidthMm ?? this.supportWidthMm),
    dropMm: clearDrop ? null : (dropMm ?? this.dropMm),
    type: type ?? this.type,
    thicknessMode: thicknessMode ?? this.thicknessMode,
    exposureSection: clearExposureSection
        ? null
        : (exposureSection ?? this.exposureSection),
    lapLengthMm: lapLengthMm ?? this.lapLengthMm,
    lapCentresMm: lapCentresMm ?? this.lapCentresMm,
    toothNoseMm: toothNoseMm ?? this.toothNoseMm,
    toothRiserMm: toothRiserMm ?? this.toothRiserMm,
    liveSustainedShare: clearLiveSustainedShare
        ? null
        : (liveSustainedShare ?? this.liveSustainedShare),
  );

  Map<String, dynamic> toJson() => {
    'goingMm': goingMm,
    'riserMm': riserMm,
    'goingsPerFlight': goingsPerFlight,
    'flightWidthM': flightWidthM,
    'thicknessMm': thicknessMm,
    'bearingMm': bearingMm,
    'centrelineMm': centrelineMm,
    'restraint': restraint.name,
    'loading': loading.name,
    'finishesKnm2': finishesKnm2,
    'liveKnm2': liveKnm2,
    'fcu': fcu,
    'fy': fy,
    'barMm': barMm,
    'coverMm': coverMm,
    'landingBeam': landingBeam,
    'landingSupport': landingSupport.name,
    'cantileverSupportMm': cantileverSupportMm,
    'supportWidthMm': supportWidthMm,
    'dropMm': dropMm,
    'type': type.name,
    'thicknessMode': thicknessMode.name,
    'exposureSection': exposureSection?.name,
    'lapLengthMm': lapLengthMm,
    'lapCentresMm': lapCentresMm,
    'toothNoseMm': toothNoseMm,
    'toothRiserMm': toothRiserMm,
    'liveSustainedShare': liveSustainedShare,
  };

  static StairInput fromJson(Map<String, dynamic> j) => StairInput(
    goingMm: (j['goingMm'] as num?)?.toDouble() ?? 300,
    riserMm: (j['riserMm'] as num?)?.toDouble() ?? 175,
    goingsPerFlight: (j['goingsPerFlight'] as num?)?.toInt() ?? 10,
    flightWidthM: (j['flightWidthM'] as num?)?.toDouble() ?? 1.2,
    thicknessMm: (j['thicknessMm'] as num?)?.toDouble() ?? 150,
    bearingMm: (j['bearingMm'] as num?)?.toDouble() ?? 200,
    centrelineMm: (j['centrelineMm'] as num?)?.toDouble() ?? 3500,
    restraint: StairRestraint.values.firstWhere(
      (e) => e.name == j['restraint'],
      orElse: () => StairRestraint.simplySupported,
    ),
    loading: StairLoading.values.firstWhere(
      (e) => e.name == j['loading'],
      orElse: () => StairLoading.static,
    ),
    finishesKnm2: (j['finishesKnm2'] as num?)?.toDouble() ?? 1.5,
    liveKnm2: (j['liveKnm2'] as num?)?.toDouble() ?? 3.0,
    // No fallback: a project saved without a grade comes back without one, and
    // the stair is refused until the grade is there. `?? 25` was a design on a
    // grade nobody entered, restored silently on every load.
    fcu: (j['fcu'] as num?)?.toDouble(),
    fy: (j['fy'] as num?)?.toDouble(),
    barMm: (j['barMm'] as num?)?.toDouble() ?? 12,
    // No fallback: a project saved without a cover comes back without one, and
    // the stair is refused by name until the project's cover reaches it.
    coverMm: (j['coverMm'] as num?)?.toDouble(),
    landingBeam: j['landingBeam'] == true,
    landingSupport: LandingSupport.values.firstWhere(
      (v) => v.name == j['landingSupport'],
      orElse: () => LandingSupport.notStated,
    ),
    cantileverSupportMm: (j['cantileverSupportMm'] as num?)?.toDouble(),
    // No fallback to 350 or to any other number: a project saved before this
    // field existed comes back without a width, and the anchorage check says so
    // instead of passing on a support nobody measured.
    supportWidthMm: (j['supportWidthMm'] as num?)?.toDouble(),
    // No fallback: a project saved before this field existed comes back with no
    // drop, which is the same as no drop - and the screen says "no drop" in
    // words instead of printing a zero.
    dropMm: (j['dropMm'] as num?)?.toDouble(),
    type: StairType.values.firstWhere(
      (e) => e.name == j['type'],
      orElse: () => StairType.waistSlab,
    ),
    exposureSection: ExposureSection.values
        .where((e) => e.name == j['exposureSection'])
        .firstOrNull,
    lapLengthMm: (j['lapLengthMm'] as num?)?.toDouble(),
    lapCentresMm: (j['lapCentresMm'] as num?)?.toDouble(),
    thicknessMode: StairThicknessMode.values.firstWhere(
      (e) => e.name == j['thicknessMode'],
      orElse: () => StairThicknessMode.auto,
    ),
    // No fallback: a saw-tooth saved before these existed comes back without
    // them and is refused by name until the engineer enters its two
    // thicknesses, rather than designed on a zero.
    toothNoseMm: (j['toothNoseMm'] as num?)?.toDouble(),
    toothRiserMm: (j['toothRiserMm'] as num?)?.toDouble(),
    // No fallback: a project saved before this field existed comes back with no
    // share, and the deflection row says so instead of calculating on one.
    liveSustainedShare: (j['liveSustainedShare'] as num?)?.toDouble(),
  );
}

/// Which branch of 6-2-1-1-1 (printed p.6-3) gave the effective span.
///
/// The clause takes the **greater** of (clear span + slab thickness) and
/// (1.05 × clear span), capped at the centre-to-centre distance — the opposite
/// direction from the beam's 6-3-1-2 (printed p.6-34), which takes the least of
/// its measures. Two clauses, two directions, and a shared helper returning
/// «1.05 × clear» would be wrong for one of them.
enum StairSpanBranch { lcPlusT, oneOhFiveLc, cap }

class StairResult {
  const StairResult({
    required this.thetaDeg,
    required this.inclinedFactor,
    required this.clearSpanM,
    required this.branchLcPlusT,
    required this.branchOneOhFiveLc,
    required this.capM,
    required this.spanM,
    required this.branch,
    required this.restraint,
    required this.minThicknessFromSpanMm,
    required this.minThicknessAbsoluteMm,
    required this.minThicknessMm,
    required this.thicknessMm,
    required this.designThicknessMm,
    required this.selfWeightPerStepKnm,
    required this.selfWeightKnm2,
    required this.deadKnm2,
    required this.factoredKnm2,
    required this.coefficientRouteAllowed,
    this.crack,
    required this.momentKnmPerM,
    required this.momentDesignKnmPerM,
    required this.effectiveDepthMm,
    required this.asRequired,
    required this.momentOverLimit,
    required this.momentCapacityKnmPerM,
    required this.asMinPerMetreMm2,
    required this.asProvided,
    required this.spacingCalcMm,
    required this.spacingMm,
    required this.topMesh,
    required this.distribution,
    required this.distributionGoverns,
    required this.goingM,
    required this.loadPerStepStripKnm,
    required this.momentPerStepKnm,
    required this.asPerStepMm2,
    required this.barsPerStep,
    required this.bottomAtSupports,
  });

  final double thetaDeg, inclinedFactor;
  final double clearSpanM, branchLcPlusT, branchOneOhFiveLc, capM, spanM;
  final StairSpanBranch branch;

  /// What the flight is held by. The minimum thickness is taken by it, and the
  /// clause that gives it is named from it, so the screen and the sheet print
  /// one string instead of each keeping its own copy of the mapping.
  final StairRestraint restraint;
  final double minThicknessFromSpanMm, minThicknessAbsoluteMm, minThicknessMm;

  /// The clause, or the practice, behind the minimum: printed by the screen and
  /// by the sheet.
  String get minThicknessBasis => switch (restraint) {
    StairRestraint.cantilever =>
      'Lc / 10, reference p.27: practice, not a code clause',
    StairRestraint.continuousBothEnds =>
      'span / 40, 6-2-1-2-1 on printed 6-9 — thicker than [6-6ب], deliberate, not a slip',
    StairRestraint.continuousOneEnd =>
      'span / 35, 6-2-1-2-1 on printed 6-9 — thicker than [6-6ج] \u2066(a/45)\u2069, deliberate, not a slip',
    StairRestraint.simplySupported =>
      'span / 30 for a simply supported slab, 6-2-1-2-1 on printed 6-9 — thicker than [6-6أ] \u2066(a/35)\u2069, deliberate, not a slip; the /30 itself cites no clause',
  };

  /// The waist thickness that was entered, which the check compares against.
  final double thicknessMm;

  /// The thickness the section was designed on. It is [thicknessMm] for a waist
  /// slab and t_av = (t1 + t2) / 2 for a saw-tooth, whose section is not one
  /// thickness. Every number that depends on the depth is computed from this
  /// one, so the depth the drawing shows is the depth the design used.
  final double designThicknessMm;

  /// The saw-tooth's own self weight for one step, per metre of flight width:
  /// the average thickness times the slope length of the step times the density.
  /// Zero for a waist slab, whose weight is per square metre of slope instead.
  final double selfWeightPerStepKnm;
  final double selfWeightKnm2, deadKnm2, factoredKnm2;
  final bool coefficientRouteAllowed;
  final double momentKnmPerM, momentDesignKnmPerM, effectiveDepthMm;

  /// The waist's crack width on a one-metre strip, at the project's section.
  /// Null when the stair holds no load to make a service moment from.
  final BeamCrackResult? crack;
  final double asRequired, asMinPerMetreMm2, asProvided;

  /// True when the design moment is past what the section can carry: the steel
  /// area has no real solution there, and the section must be deepened.
  final bool momentOverLimit;

  /// The largest design moment the section carries, kN.m per metre.
  final double momentCapacityKnmPerM;
  final double spacingCalcMm, spacingMm;
  final double topMesh, distribution, bottomAtSupports;

  /// Which term of the distribution-steel formula governs, in words: the row
  /// prints it, because a floor that is not named is a floor nobody knows was
  /// applied.
  final String distributionGoverns;

  /// The step-strip case: one going wide, one metre along the slope, steel and
  /// bars per step as the reference details it (pp.18-19).
  final double goingM, loadPerStepStripKnm, momentPerStepKnm, asPerStepMm2;
  final int barsPerStep;

  /// The waist's thickness against the minimum. It used to read
  /// `minThicknessMm <= 0 || true`, which is true for every stair ever
  /// computed: a check that reported "passes" without comparing anything, and
  /// a pass is a promise the engineer reads as one.
  ///
  /// A stair whose minimum was not computed does not pass either: an unanswered
  /// check is not a satisfied one.
  /// Whether the check could be made at all. A minimum that was not computed
  /// is not a minimum of zero: read as one, it fails every stair with
  /// 't = 150 < 0 mm required', which is a verdict about a number nobody
  /// worked out. An unanswered check is not a satisfied one, and it is not a
  /// failed one either - it is PARTIAL, and it says what is missing.
  bool get thicknessComputed => minThicknessMm > 0;

  bool get thicknessPasses =>
      thicknessComputed && designThicknessMm >= minThicknessMm;

  /// The verdict as a word: PASS, FAIL, or PARTIAL when the minimum was never
  /// computed. The screen's chip and the sheet's row both read this, so the two
  /// cannot say different things about one waist.
  String get thicknessState {
    if (!thicknessComputed) return 'PARTIAL';
    return thicknessPasses ? 'PASS' : 'FAIL';
  }

  /// The verdict line, in the shape the slab engine prints: PASS or FAIL, the
  /// waist against the one it needs, then which of the two minima governs. The
  /// clause behind the span/depth value is on the row above it on the screen,
  /// where the restraint is known; this line does not repeat a citation the
  /// engine cannot check.
  String get thicknessVerdict {
    final t = designThicknessMm.toStringAsFixed(0);
    if (!thicknessComputed) {
      return 'PARTIAL  t = $t mm, the minimum not computed';
    }
    final req = minThicknessMm.toStringAsFixed(0);
    final head = thicknessPasses
        ? 'PASS  t = $t ≥ $req mm'
        : 'FAIL  t = $t < $req mm required';
    final basis = minThicknessFromSpanMm >= minThicknessAbsoluteMm
        ? 'the span/depth minimum'
        : 'the absolute minimum';
    return '$head  ($basis)';
  }
}

class StairEngine {
  const StairEngine._();

  static StairResult run(StairInput i) {
    final theta = math.atan(i.riserMm / i.goingMm);
    final factor = 1 / math.cos(theta);

    final clearSpan = i.goingsPerFlight * i.goingMm / 1000;
    // The thickness the section is designed on: the waist for a waist slab, the
    // average of t1 and t2 for a saw-tooth. One local, used by every line below
    // that depends on the depth, so no line can read a different thickness than
    // the one the drawing prints.
    final t = i.designThicknessMm;
    final b1 = clearSpan + t / 1000;
    final b2 = 1.05 * clearSpan;
    final cap = clearSpan + i.bearingMm / 1000;
    // A cantilever is held at one end: there is no second bearing to add and
    // nothing to divide by 1.05. Its length is the clear span it projects.
    final span = i.restraint == StairRestraint.cantilever
        ? clearSpan
        : math.min(cap, math.max(b1, b2));
    // The two branches are equal in decimal whenever the waist is a tenth of
    // the clear span, and his sheet reports the first of them in that case:
    // Excel shows 3.15 for both, while 1.05 * 3 is 3.1500000000000004 in binary
    // floating point. A raw comparison would name the wrong branch, and the
    // branch is printed on the screen, so it is compared with the tolerance the
    // sheet's own arithmetic implies.
    // Comparing raw doubles would pick the second on a 4e-16 difference, so the
    // comparison carries the tolerance the sheet's own arithmetic implies.
    const eq = 1e-9;
    final branch = (span - cap).abs() < eq
        ? StairSpanBranch.cap
        : (b1 >= b2 - eq
              ? StairSpanBranch.lcPlusT
              : StairSpanBranch.oneOhFiveLc);

    // 6-2-1-2-2 on printed 6-4 (PDF 195), under '6-2-1-2 one-way solid slabs':
    // the thickness of a slab shall in no case be less than L/30 for a simply
    // supported slab, L/35 continuous one side, L/40 continuous both sides, and
    // not less than 80 mm for static loads or 120 mm for dynamic ones.
    //
    // The ratios are the app's own and always were; the CITATION was wrong. The
    // row said 6-2-1-3-2, which is the TWO-WAY slab section on printed 6-7 and
    // whose own minimum is a/35, a/40, a/45 (Eq [6-6a] to [6-6c]) - a different
    // clause for a different slab. A flight is a one-way slab, so its rule is
    // 6-2-1-2-2. Reading the two-way ratios across would have made every waist
    // thinner than the one-way clause allows: at a 3.15 m span, 90 mm instead of
    // 105. The cantilever is in neither clause and stays the reference's Lc/10
    // (p.27, practice).
    final ratio = switch (i.restraint) {
      StairRestraint.simplySupported => 30.0,
      StairRestraint.continuousOneEnd => 35.0,
      StairRestraint.continuousBothEnds => 40.0,
      StairRestraint.cantilever => 10.0,
    };
    final tFromSpan = span * 1000 / ratio;
    final tAbs = i.loading == StairLoading.static ? 80.0 : 120.0;
    final tMin = math.max(tFromSpan, tAbs);

    // The waist slab weighs its inclined thickness plus half a rise of concrete
    // over it. The saw-tooth has no fill: its weight is the average thickness
    // along the slope, per step, which per square metre of plan is
    // t_av * S / T where S is the slope length of one step.
    final stepLengthMm = math.sqrt(
      i.goingMm * i.goingMm + i.riserMm * i.riserMm,
    );
    final selfWeight = switch (i.type) {
      StairType.waistSlab => 24 * (t / 1000 * factor + i.riserMm / 2000),
      StairType.sawTooth => 24 * (t / 1000) * stepLengthMm / i.goingMm,
    };
    final dead = selfWeight + i.finishesKnm2;
    // The governing gravity combination of Table 3-1, not (3-1) written by
    // hand: on a flight of stairs the dead is the heavier of the two, so (3-2)
    // 1.50 (D + L) governs, and this line used to design every flight on the
    // smaller equation.
    final GravityCombination gravity = governingGravityCombination(
      deadKnm2: dead,
      liveKnm2: i.liveKnm2,
    );
    final wu = gravity.knm2;
    final coeffAllowed = i.liveKnm2 <= dead && i.goingsPerFlight > 0;

    // The moment of a horizontal strip of the flight: w L^2 / 8 on the plan
    // span. The section of the flight is cut normal to the slope, so the moment
    // that section carries is M cos(theta) - the component normal to the cut.
    // Accepted stair practice designs the inclined strip on that value; ECP
    // 203 has no stair clause of its own, so this is the practice, not the code.
    // A cantilever carries its moment at the support: w L^2 / 2, not w L^2 / 8.
    final m = i.restraint == StairRestraint.cantilever
        ? wu * span * span / 2
        : wu * span * span / 8;
    // The same expression on the unfactored loads: the moment the flight
    // carries in service, which is what Eq [4-83] asks for. It used to be
    // `m * (serviceLoad / wu)` - a design moment multiplied by a ratio - and
    // that is the class of arithmetic that reads right and is wrong: it is
    // equal to this only while the moment stays linear in w, and it makes the
    // service moment depend on the design combination that happened to govern.
    // The two are the same number here, and this one is the one that stays
    // right when a second term enters the expression.
    final double wService = dead + i.liveKnm2;
    final double mService = i.restraint == StairRestraint.cantilever
        ? wService * span * span / 2
        : wService * span * span / 8;
    final mDesign = m * math.cos(theta);
    // The design is refused by [missing] before this line runs, so the cover is
    // here: a stair with no cover has no effective depth and is not designed.
    final d = t - i.coverMm! - i.barMm / 2;
    final fcd = i.fcu! / 1.5;
    final fyd = i.fy! / 1.15;
    // The discriminant of the quadratic that solves for the steel area. When it
    // goes negative the moment is past what the section can carry at all, and
    // `max(0, ...)` used to clamp it to zero and hand back the steel of the
    // balanced section as if the design had worked: a stair that cannot carry
    // its moment came out looking designed. It is now a state of its own, and
    // the sheet refuses it by name.
    final disc = d * d - 2 * mDesign * 1000000 / (fcd * 1000);
    final overLimit = disc < 0;
    final momentCapacityKnmPerM = fcd * 1000 * d * d / 2 / 1000000;
    final asCalc = fcd * 1000 * (d - math.sqrt(math.max(0, disc))) / fyd;

    final asMinPerMetreMm2 = math.max(
      0.6 / i.fy! * 1000 * t,
      slabMinPct(i.fcu!, i.fy!) * 1000 * t,
    );
    final as = math.max(asCalc, asMinPerMetreMm2);

    // The spacing is rounded DOWN to the 25 mm the bender works in, not up. A
    // spacing rounded up is less steel than the section needs, and the row then
    // compared the required area against itself and passed: 665.28 mm2/m asked
    // for, 170 mm computed, 175 adopted, and 646.27 mm2/m actually placed. The
    // bar area below is the area that spacing places, so every row that reads it
    // - the steel check, the deflection, the schedule - reads steel that exists.
    final spacingCalc = 1000 * (math.pi * i.barMm * i.barMm / 4) / as;
    // 25 mm: the stair engine's main steel, on the schedule's grid.
    final spacing = math.min(200.0, roundDownToGrid(spacingCalc, BarGrid.setout25,
        what: 'the stair bar spacing'));
    final asPlaced = spacing <= 0
        ? 0.0
        : 1000 * (math.pi * i.barMm * i.barMm / 4) / spacing;
    final topMesh = t > 160 ? math.max(0.2 * as, 5 * math.pi * 8 * 8 / 4) : 0.0;
    // Distribution steel: the clause's floor is a COUNT, not an area. Item 7 of
    // 6-2-1-3 on printed 6-6 (PDF 198) says not fewer than five bars per metre;
    // this used to take four times the main bar's area, which is a different
    // quantity - at phi 12 that is 452 mm2/m, about nine phi 8 bars a metre, and
    // it happened to clear the clause without ever expressing it. The count is
    // what the clause asks for, so it is what the formula now says, with the
    // min-steel percentage of 6-2-1-2-3 kept beside it: five phi 8 bars is
    // 251 mm2/m and a 200 mm slab needs 300, and the slab's own minimum governs
    // there.
    final distCountFloor = 5 * math.pi * 8 * 8 / 4;
    final distPractice = 4 * math.pi * i.barMm * i.barMm / 4;
    // Item 7 of 6-2-1-2-3 on printed 6-7 (PDF 198) is the clause that governs
    // this steel, and it prints two terms: the area of the distribution bars
    // perpendicular to the main steel is not less than a fifth of the main
    // steel's area, and the fewest distribution bars that may be used is four a
    // metre. The fifth is the clause, not practice - it was labelled practice
    // here and is not. The five-bar floor is the module's own and is one bar
    // stricter than the page; it stays, and it says so, because a floor that is
    // not named is a floor nobody knows was applied.
    final distTerms = <(String, double)>[
      ('0.2 As, item 7 of 6-2-1-2-3 on printed 6-7', 0.2 * as),
      ('the module floor of five bars a metre (item 7 prints four)',
          distCountFloor),
      ('the slab minimum of 6-2-1-2-3 item 1', asMinPerMetreMm2),
      ('4 x the main bar area (module practice)', distPractice),
    ];
    final dist = distTerms.map((t) => t.$2).reduce(math.max);
    // Which of the four terms governs, in the words the sheet prints. A floor
    // that is not named is a floor nobody knows was applied.
    final distGoverns = distTerms.firstWhere((t) => t.$2 == dist).$1;

    // The reference designs a step strip one metre wide and one going (S) long
    // along the slope, loaded over S, with the steel given per step and bars
    // counted per step (ref. pp.18-19). S is the going; the 1.0 m in the
    // reference's O.W. is the width of the strip, so a going and a width are
    // never multiplied together. The per-step number is the per-metre number
    // times S, and the bar count is what a bender counts for one step.
    final goingM = i.goingMm / 1000;
    final loadPerStepStripKnm = wu * goingM;
    final momentPerStepKnm = mDesign * goingM;
    final asPerStepMm2 = as * goingM;
    final barAreaMm2 = math.pi * i.barMm * i.barMm / 4;
    final barsPerStep = math.max(1, (asPerStepMm2 / barAreaMm2).ceil());

    return StairResult(
      thetaDeg: theta * 180 / math.pi,
      inclinedFactor: factor,
      clearSpanM: clearSpan,
      branchLcPlusT: b1,
      branchOneOhFiveLc: b2,
      capM: cap,
      spanM: span,
      branch: branch,
      restraint: i.restraint,
      minThicknessFromSpanMm: tFromSpan,
      minThicknessAbsoluteMm: tAbs,
      minThicknessMm: tMin,
      thicknessMm: i.thicknessMm,
      designThicknessMm: t,
      selfWeightPerStepKnm: i.isSawTooth
          ? 24 * (t / 1000) * stepLengthMm / 1000
          : 0,
      selfWeightKnm2: selfWeight,
      deadKnm2: dead,
      factoredKnm2: wu,
      coefficientRouteAllowed: coeffAllowed,
      momentKnmPerM: m,
      momentDesignKnmPerM: mDesign,
      // The waist is a slab: the crack rule is the beam's on a one-metre
      // strip, on the service moment - built from the unfactored dead and live
      // above, not from the design moment and a ratio.
      crack: () {
        if (wService <= 0 || i.coverMm == null) return null;
        return beamCrack(
          bMm: 1000,
          hMm: t,
          coverMm: i.coverMm!,
          barDiaMm: i.barMm,
          barCount: (asPlaced / (3.141592653589793 * i.barMm * i.barMm / 4))
              .round()
              .clamp(1, 100),
          fcu: i.fcu,
          fy: i.fy,
          serviceMomentKnm: mService,
          section: i.exposureSection,
        );
      }(),
      effectiveDepthMm: d,
      asRequired: asCalc,
      momentOverLimit: overLimit,
      momentCapacityKnmPerM: momentCapacityKnmPerM,
      asMinPerMetreMm2: asMinPerMetreMm2,
      asProvided: asPlaced,
      spacingCalcMm: spacingCalc,
      spacingMm: spacing,
      topMesh: topMesh,
      distribution: dist,
      distributionGoverns: distGoverns,
      goingM: goingM,
      loadPerStepStripKnm: loadPerStepStripKnm,
      momentPerStepKnm: momentPerStepKnm,
      asPerStepMm2: asPerStepMm2,
      barsPerStep: barsPerStep,
      bottomAtSupports: as / 3,
    );
  }
}
