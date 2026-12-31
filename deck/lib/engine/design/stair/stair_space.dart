// The stair as the space allows it, before any steel is designed.
//
// He asked for the stair to be laid out from the space it is built in, not from
// a waist thickness typed first, and for the tread and riser limits to be
// refusals rather than warnings. So this file starts from the opening and the
// floor-to-floor height, chooses the number of risers, the going, the flights
// and the landing, and either returns a stair that fits or names the limit that
// stopped it and by how much.
//
// Every limit below carries its source, because a number printed without one is
// a number he cannot check:
//
//   Building code — the executive regulations of the Egyptian unified building
//   law 119/2008, article 104, as published: the going is not less than 270 mm,
//   the riser not more than 170 mm, not more than 14 risers in a row before a
//   landing at least four goings long, the clear height above any step not less
//   than 2.10 m, and the stair not narrower than 1.10 m where the floor has up
//   to four units and 1.30 m above that.
//
//   Practice — the comfort relation 2R + T, which no Egyptian code clause
//   states. It is the rule stair builders have used for two centuries and it is
//   labelled as practice wherever it is printed, never as a clause.
//
// ECP 203-2025 has no stair clause of its own; the flight is designed as a
// one-way solid slab under 6-2-1-1-1, 6-2-1-2 and 6-2-1-3, which is what
// stair_engine.dart does. Nothing in this file claims otherwise.

import 'dart:math' as math;

import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/l10n/l10n.dart';

/// Where a limit comes from. The screen prints this word beside the number, so
/// a practice rule is never read as a code clause.
enum StairRuleSource {
  /// A clause of a code, cited by article or clause number.
  code,

  /// Accepted detailing or building practice, with no clause behind it.
  practice,

  /// An input held by the project, not an engineering limit.
  projectInput,
}

/// One limit, with the sentence that says where it came from.
class StairRule {
  const StairRule({
    required this.value,
    required this.unit,
    required this.source,
    required this.citation,
  });

  final double value;
  final String unit;
  final StairRuleSource source;
  final String citation;
}

/// The limits this module applies, in one place.
class StairRules {
  const StairRules._();

  /// Named in full, and never mixed with an ECP 203 citation: the engineer has
  /// to see at a glance which code a number came from, and 203 does not set
  /// stair geometry at all.
  static const buildingCode =
      'Executive regulations of the Egyptian unified building law 119/2008, '
      'art. 104 (two matching published copies, not the Official Gazette)';
  static const comfort = 'Practice (2R + T), no code clause';

  /// The opening the arrangement needs, worked out from the flight's own
  /// goings, the landing and the bearing. No clause states an opening length:
  /// this is the geometry of the stair, and it is printed as geometry rather
  /// than cited to art. 104, which says nothing about an opening.
  static const arrangementLength = StairRule(
    value: 0,
    unit: 'm',
    source: StairRuleSource.practice,
    citation:
        'Geometry of the flight: goings x going, plus the landing and the '
        'bearing. No clause states an opening length',
  );

  /// Riser: not more than 170 mm. Art. 104.
  static const riserMax = StairRule(
    value: 170,
    unit: 'mm',
    source: StairRuleSource.code,
    citation: buildingCode,
  );

  /// Going: not less than 270 mm. Art. 104.
  static const treadMin = StairRule(
    value: 270,
    unit: 'mm',
    source: StairRuleSource.code,
    citation: buildingCode,
  );

  /// Not more than 14 risers in a row. Art. 104.
  static const risersPerFlightMax = StairRule(
    value: 14,
    unit: 'risers',
    source: StairRuleSource.code,
    citation: buildingCode,
  );

  /// The landing after those 14: at least four goings. Art. 104.
  static const landingTreadsMin = StairRule(
    value: 4,
    unit: 'goings',
    source: StairRuleSource.code,
    citation: buildingCode,
  );

  /// Clear height above any step: not less than 2.10 m. Art. 104.
  static const headroomMin = StairRule(
    value: 2100,
    unit: 'mm',
    source: StairRuleSource.code,
    citation: buildingCode,
  );

  /// Stair width, up to four units on the floor. Art. 104.
  static const widthMinUpToFourUnits = StairRule(
    value: 1100,
    unit: 'mm',
    source: StairRuleSource.code,
    citation: buildingCode,
  );

  /// Stair width, more than four units on the floor. Art. 104.
  static const widthMinOverFourUnits = StairRule(
    value: 1300,
    unit: 'mm',
    source: StairRuleSource.code,
    citation: buildingCode,
  );

  /// The comfort band. Practice, not a clause.
  static const comfortMin = StairRule(
    value: 600,
    unit: 'mm',
    source: StairRuleSource.practice,
    citation: comfort,
  );
  static const comfortMax = StairRule(
    value: 640,
    unit: 'mm',
    source: StairRuleSource.practice,
    citation: comfort,
  );

  /// The middle of the band: the going is chosen so 2R + T lands here.
  static const comfortTarget = 630.0;

  /// A going wider than this is a stride, not a step. Practice.
  static const treadMax = StairRule(
    value: 320,
    unit: 'mm',
    source: StairRuleSource.practice,
    citation: 'Practice, upper bound on a going',
  );

  /// A riser shallower than this is a trip, not a step. Practice.
  static const riserMin = StairRule(
    value: 100,
    unit: 'mm',
    source: StairRuleSource.practice,
    citation: 'Practice, lower bound on a riser',
  );

  /// The clear gap between two flights of a dog-leg. Practice.
  static const flightGap = StairRule(
    value: 100,
    unit: 'mm',
    source: StairRuleSource.practice,
    citation: 'Practice, well gap between flights',
  );

  /// A stair cannot be computed until its building's storey height is entered.
  static const storeyHeightRequired = StairRule(
    value: 0,
    unit: 'mm',
    source: StairRuleSource.projectInput,
    citation: 'Project input, required before computing the stair',
  );

  static StairRule widthFor(int unitsPerFloor) =>
      unitsPerFloor <= 4 ? widthMinUpToFourUnits : widthMinOverFourUnits;
}

/// How the stair is arranged in plan.
enum StairLayout {
  /// One flight from floor to floor, straight.
  straight,

  /// Two flights and a half landing: the stair turns back on itself.
  dogLeg,

  /// More than two flights. Not laid out: the app does not model it, and it
  /// says so rather than drawing something it cannot detail.
  unsupported,
}

/// The space the stair has to live in, and the few choices that are his.
class StairSpaceInput {
  const StairSpaceInput({
    this.openingLengthMm = 3600,
    this.openingWidthMm = 2600,
    this.unitsPerFloor = 2,
    this.stairWidthMm = 0,
    this.waistMm = 150,
    this.finishesMm = 30,
    this.landingThicknessMm = 150,
  });

  /// The run available along the flight, wall face to wall face.
  final double openingLengthMm;

  /// The width available across the flights.
  final double openingWidthMm;


  /// Dwelling units on the floor, which is what the width rule is keyed on.
  final int unitsPerFloor;

  /// The width he wants. Zero means: take the code minimum for this floor.
  final double stairWidthMm;

  /// The waist the flight was designed with. Read for the headroom only; the
  /// design owns the thickness.
  final double waistMm;

  /// Finish on the treads and the landing, which eats into the clear height.
  final double finishesMm;

  /// The landing slab's thickness, for the same reason.
  final double landingThicknessMm;

  StairSpaceInput copyWith({
    double? openingLengthMm,
    double? openingWidthMm,
    int? unitsPerFloor,
    double? stairWidthMm,
    double? waistMm,
    double? finishesMm,
    double? landingThicknessMm,
  }) => StairSpaceInput(
    openingLengthMm: openingLengthMm ?? this.openingLengthMm,
    openingWidthMm: openingWidthMm ?? this.openingWidthMm,
    unitsPerFloor: unitsPerFloor ?? this.unitsPerFloor,
    stairWidthMm: stairWidthMm ?? this.stairWidthMm,
    waistMm: waistMm ?? this.waistMm,
    finishesMm: finishesMm ?? this.finishesMm,
    landingThicknessMm: landingThicknessMm ?? this.landingThicknessMm,
  );

  Map<String, dynamic> toJson() => {
    'openingLengthMm': openingLengthMm,
    'openingWidthMm': openingWidthMm,
    'unitsPerFloor': unitsPerFloor,
    'stairWidthMm': stairWidthMm,
    'waistMm': waistMm,
    'finishesMm': finishesMm,
    'landingThicknessMm': landingThicknessMm,
  };

  static StairSpaceInput fromJson(Map<String, dynamic> j) => StairSpaceInput(
    openingLengthMm: (j['openingLengthMm'] as num?)?.toDouble() ?? 3600,
    openingWidthMm: (j['openingWidthMm'] as num?)?.toDouble() ?? 2600,
    unitsPerFloor: (j['unitsPerFloor'] as num?)?.toInt() ?? 2,
    stairWidthMm: (j['stairWidthMm'] as num?)?.toDouble() ?? 0,
    waistMm: (j['waistMm'] as num?)?.toDouble() ?? 150,
    finishesMm: (j['finishesMm'] as num?)?.toDouble() ?? 30,
    landingThicknessMm: (j['landingThicknessMm'] as num?)?.toDouble() ?? 150,
  );
}

/// One limit that refused, with the numbers that refused it.
class StairRefusal {
  const StairRefusal({
    required this.rule,
    required this.given,
    required this.required,
    required this.message,
  });

  /// The rule that stopped it, so the screen can print its source too.
  final StairRule rule;
  final double given, required;

  /// What is wrong, with both numbers in it.
  final String message;
}

/// The stair the space allows, or the reason there is none.
class StairSpaceResult {
  const StairSpaceResult({
    required this.layout,
    required this.fits,
    required this.totalRisers,
    required this.risersPerFlight,
    required this.riserMm,
    required this.treadMm,
    required this.comfortMm,
    required this.slopeDeg,
    required this.flightRunMm,
    required this.midLandingMm,
    required this.landingThicknessMm,
    required this.openingLengthMm,
    required this.openingWidthMm,
    required this.flightGapMm,
    required this.requiredLengthMm,
    required this.requiredWidthMm,
    required this.widthMm,
    required this.widthRule,
    required this.headroomMm,
    required this.riseMm,
    required this.storeyHeightMm,
    required this.refusals,
    required this.verdict,
  });

  final StairLayout layout;
  final bool fits;
  final int totalRisers;

  /// Risers in each flight, bottom flight first.
  final List<int> risersPerFlight;

  final double riserMm, treadMm, comfortMm, slopeDeg;

  /// The thickness the landing was drawn with, carried from the input.
  ///
  /// The input has had it all along and the result did not, so the drawing read
  /// the waist instead: an engineer who set the landing to 200 mm got a sheet
  /// drawn at 150 and nothing said so. An input that does not reach the result
  /// is an input the app ignores.
  final double landingThicknessMm;

  /// The opening the stair was checked against, carried from the input.
  ///
  /// The result already says what the stair needs (`requiredLengthMm`,
  /// `requiredWidthMm`); without what the building gives, a report cannot write
  /// the sentence an engineer acts on - "the opening you have is 4000, the stair
  /// needs 4200" - and the reader is left with a number and nothing to compare
  /// it to.
  final double openingLengthMm, openingWidthMm;

  /// The gap the solver actually used between two flights of a dog-leg.
  ///
  /// The rule table holds it and the drawing read the table: a rule the project
  /// overrides would have been drawn at the table's number, and a sheet and a
  /// report would have disagreed about the same stair. The result carries what
  /// was used, so there is one writer.
  final double flightGapMm;
  final double flightRunMm, midLandingMm;

  /// What the arrangement needs of the opening, and what the opening gives.
  final double requiredLengthMm, requiredWidthMm;
  final double widthMm;
  final StairRule widthRule;

  /// The clear height over the flight, and the total rise.
  final double headroomMm, riseMm;

  /// The building's entered floor-to-floor height, separate from a stair drop.
  final double? storeyHeightMm;

  final List<StairRefusal> refusals;

  /// One computed sentence: what the stair is, or what is missing.
  final String verdict;

  int get flights => risersPerFlight.length;

  /// The goings in one flight: one fewer than its risers, because the last
  /// riser lands on the landing itself.
  int get goingsPerFlight =>
      risersPerFlight.isEmpty ? 0 : risersPerFlight.first - 1;

  /// The clear span of a flight, from landing face to landing face.
  double get flightSpanMm => goingsPerFlight * treadMm;

  /// Every riser the stair has, added up from the flights themselves.
  ///
  /// This is the number the plan caption, the elevation labels, the sheet
  /// headline and the schedule print. Each of them used to read a field of its
  /// own, which is how a caption can print a count the flights beside it do not
  /// add up to. One field, read everywhere, is the only version of this that
  /// cannot disagree with itself.
  int get risersTotal => risersPerFlight.isEmpty
      ? totalRisers
      : risersPerFlight.fold(0, (a, b) => a + b);

  /// The goings each flight carries: one fewer than its risers, because the
  /// last riser lands on the landing itself.
  List<int> get goingsPerFlightList => [
    for (final r in risersPerFlight) math.max(1, r - 1),
  ];

  /// The rise those risers make, risers × riser. It has to equal the floor to
  /// floor the stair was given, and a test says so.
  double get riseFromRisers => risersTotal * riserMm;
}

class StairSpaceSolver {
  const StairSpaceSolver._();

  /// The stair the space allows.
  ///
  /// The order is fixed and it matters: the riser comes from the height, the
  /// going from the riser through the comfort relation, the flights from the
  /// fourteen-riser limit, and the fit from the opening. Nothing here is chosen
  /// by taste, and every choice prints the rule that made it.
  /// [additionalRiseMm] is the height below floor level the stair starts from -
  /// the drop at the bottom landing. The risers are chosen from the floor to
  /// floor plus it, because that is the level the stair has to reach; the
  /// headroom is not, because it is measured inside one storey. A stair that
  /// ignores the drop lands one drop short of the floor above.
  static StairSpaceResult solve(
    StairSpaceInput i, {
    required Project project,
    double additionalRiseMm = 0,
  }) {
    final refusals = <StairRefusal>[];

    // 1. The width the floor's own code row requires.
    final widthRule = StairRules.widthFor(i.unitsPerFloor);
    final width = i.stairWidthMm > 0 ? i.stairWidthMm : widthRule.value;
    // The storey height belongs to the building project, not this stair's
    // saved space. `has` distinguishes an entered value from an app default.
    final projectHeight = project.value<num>('model', 'storeyHeightM');
    // A project may state the heights as one per storey and no single value:
    // the model reads the first entry as its storey height, and the stair read
    // only the scalar - so a building that states 3.1 m five times was told its
    // storey height was not entered, and the drawing on the page said the space
    // refused a stair nobody had measured. One number, read the way the model
    // reads it.
    final List<double> listedHeights =
        project.numbers('model', 'storeyHeights', const <double>[]);
    final double? projectHeightMm = projectHeight != null
        ? projectHeight.toDouble() * 1000
        : (listedHeights.isEmpty ? null : listedHeights.first * 1000);
    final double? enteredHeight = projectHeightMm;
    if (enteredHeight == null ||
        !enteredHeight.isFinite ||
        enteredHeight <= 0) {
      // A height that is entered as zero, as a negative, or as something that
      // is not a number is not the same state as a height that was never
      // entered, and the refusal said "not entered" for all four. A reader with
      // a zero on the page was sent to type a number that was already there.
      final refusal = StairRefusal(
        rule: StairRules.storeyHeightRequired,
        given: enteredHeight ?? 0,
        required: 0,
        message: enteredHeight == null
            ? tr('The storey height is not entered in the building model.')
            : trf(
                'The storey height is entered as {0} m: it has to be a number '
                'above zero for the stair to be laid out',
                <String>[
                  (enteredHeight / 1000).toStringAsFixed(3),
                ],
              ),
      );
      return StairSpaceResult(
        landingThicknessMm: i.landingThicknessMm,
        openingLengthMm: i.openingLengthMm,
        openingWidthMm: i.openingWidthMm,
        flightGapMm: StairRules.flightGap.value,
        layout: StairLayout.unsupported,
        fits: false,
        totalRisers: 0,
        risersPerFlight: const [],
        riserMm: 0,
        treadMm: 0,
        comfortMm: 0,
        slopeDeg: 0,
        flightRunMm: 0,
        midLandingMm: 0,
        requiredLengthMm: 0,
        requiredWidthMm: width,
        widthMm: width,
        widthRule: widthRule,
        headroomMm: 0,
        riseMm: 0,
        storeyHeightMm: null,
        refusals: [refusal],
        verdict: tr('Not computed: the storey height is not entered.'),
      );
    }
    if (width < widthRule.value) {
      refusals.add(
        StairRefusal(
          rule: widthRule,
          given: width,
          required: widthRule.value,
          message: trf(
            'Stair width {0} is under the {1} the building code asks at '
            '{2} units on the floor.',
            [_mm(width), _mm(widthRule.value), '${i.unitsPerFloor}'],
          ),
        ),
      );
    }

    // 2. The riser, from the height: the fewest risers that keep every one of
    //    them at or under the maximum, and then the going that puts the
    //    comfort relation in its band.
    final height = enteredHeight + additionalRiseMm;
    var totalRisers = math.max(1, (height / StairRules.riserMax.value).ceil());
    double riser = height / totalRisers;
    double tread = _goingFor(riser);
    double comfort = 2 * riser + tread;

    // A height that cannot be cut into compliant steps at any count in the
    // useful range: say so instead of printing a stair.
    var tried = 0;
    while (!_riserAndGoingOk(riser, tread, comfort) && tried < 40) {
      totalRisers += 1;
      riser = height / totalRisers;
      tread = _goingFor(riser);
      comfort = 2 * riser + tread;
      tried++;
    }

    if (!_riserAndGoingOk(riser, tread, comfort)) {
      // Nothing in the range works: report the nearest attempt, not a stair.
      final r =
          height / math.max(1, (height / StairRules.riserMax.value).ceil());
      final t = _goingFor(r);
      refusals.add(
        StairRefusal(
          rule: StairRules.comfortMin,
          given: 2 * r + t,
          required: StairRules.comfortMin.value,
          message: trf(
            'No riser and going in the band fits a {0} rise: the closest is '
            '{1} riser with a {2} going.',
            [_mm(height), _mm(r), _mm(t)],
          ),
        ),
      );
      return _result(
        landingThicknessMm: i.landingThicknessMm,
        openingLengthMm: i.openingLengthMm,
        openingWidthMm: i.openingWidthMm,
        flightGapMm: StairRules.flightGap.value,
        layout: StairLayout.unsupported,
        fits: false,
        totalRisers: totalRisers,
        risersPerFlight: const [],
        riserMm: r,
        treadMm: t,
        comfortMm: 2 * r + t,
        flightRunMm: 0,
        midLandingMm: 0,
        requiredLengthMm: 0,
        requiredWidthMm: width,
        widthMm: width,
        widthRule: widthRule,
        headroomMm: 0,
        riseMm: height,
        storeyHeightMm: enteredHeight,
        input: i,
        refusals: refusals,
      );
    }

    // 3. The flights, from the fourteen-riser limit. More than two flights is a
    //    stair this module does not lay out: it says so rather than drawing a
    //    three-flight stair with a two-flight rule.
    final flightCount = math.max(
      1,
      (totalRisers / StairRules.risersPerFlightMax.value).ceil(),
    );
    if (flightCount > 3) {
      refusals.add(
        StairRefusal(
          rule: StairRules.risersPerFlightMax,
          given: totalRisers.toDouble(),
          required: 2 * StairRules.risersPerFlightMax.value,
          message: trf(
            'A {0} rise needs {1} risers, which is more than three flights '
            'of {2} can carry.',
            [
              _mm(height),
              '$totalRisers',
              '${StairRules.risersPerFlightMax.value.round()}',
            ],
          ),
        ),
      );
      return _result(
        landingThicknessMm: i.landingThicknessMm,
        openingLengthMm: i.openingLengthMm,
        openingWidthMm: i.openingWidthMm,
        flightGapMm: StairRules.flightGap.value,
        layout: StairLayout.unsupported,
        fits: false,
        totalRisers: totalRisers,
        risersPerFlight: const [],
        riserMm: riser,
        treadMm: tread,
        comfortMm: comfort,
        flightRunMm: 0,
        midLandingMm: 0,
        requiredLengthMm: 0,
        requiredWidthMm: width,
        widthMm: width,
        widthRule: widthRule,
        headroomMm: 0,
        riseMm: height,
        storeyHeightMm: enteredHeight,
        input: i,
        refusals: refusals,
      );
    }
    // A straight flight has no landing, so the fourteen-riser rule reaches the
    // whole of it. It was laid out anyway - a 3.20 m storey came out as one
    // flight of nineteen risers - and the check then failed the stair the
    // solver had just built, which is the app generating a non-compliant stair
    // and complaining about it. Above the limit the straight arrangement is not
    // offered at all; the dog-leg carries a landing and is.
    final bool straightAllowed =
        totalRisers <= StairRules.risersPerFlightMax.value;
    final straightFlights = straightAllowed ? <int>[totalRisers] : const <int>[];
    final dogLegFlights = _split(totalRisers, flightCount);

    // 4. The arrangement each flight count needs, and whether the opening has
    //    the room for it.
    final straight = _arrange(
      StairLayout.straight,
      totalRisers,
      straightFlights,
      tread,
      width,
    );
    final dogLeg = _arrange(
      StairLayout.dogLeg,
      totalRisers,
      dogLegFlights,
      tread,
      width,
    );

    final fitsStraight =
        straightAllowed &&
        straight.$1 <= i.openingLengthMm + _tol &&
        straight.$2 <= i.openingWidthMm + _tol;
    final fitsDogLeg =
        dogLeg.$1 <= i.openingLengthMm + _tol &&
        dogLeg.$2 <= i.openingWidthMm + _tol;

    // When neither fits, the one reported is the one that comes closest: a
    // refusal that quotes the longer arrangement overstates what is missing.
    final straightExcess = math.max(
      straight.$1 - i.openingLengthMm,
      straight.$2 - i.openingWidthMm,
    );
    final dogLegExcess = math.max(
      dogLeg.$1 - i.openingLengthMm,
      dogLeg.$2 - i.openingWidthMm,
    );
    final layout = fitsStraight
        ? StairLayout.straight
        : (fitsDogLeg ? StairLayout.dogLeg : StairLayout.unsupported);
    final arrangement = switch (layout) {
      StairLayout.straight => straight,
      StairLayout.dogLeg => dogLeg,
      StairLayout.unsupported =>
        dogLegExcess <= straightExcess ? dogLeg : straight,
    };
    final perFlight = layout == StairLayout.dogLeg
        ? dogLegFlights
        : (layout == StairLayout.straight ? straightFlights : const <int>[]);
    final fits = layout != StairLayout.unsupported;

    // 5. Headroom under the flight above: the storey height less the thickness
    //    of what is overhead at the same place. A stacked stair has the flight
    //    above it, so the waist is what hangs over it, measured on the slope.
    final slopeRad = math.atan2(riser, tread);
    final overhead = (i.waistMm / math.cos(slopeRad)) + i.finishesMm;
    // One storey, not the storey plus the drop: the flight above hangs over
    // this one inside the storey it belongs to.
    final headroom = enteredHeight - overhead;

    if (headroom < StairRules.headroomMin.value - _tol) {
      refusals.add(
        StairRefusal(
          rule: StairRules.headroomMin,
          given: headroom,
          required: StairRules.headroomMin.value,
          message: trf(
            'Clear height over the flight is {0}, under the {1} the building '
            'code asks.',
            [_mm(headroom), _mm(StairRules.headroomMin.value)],
          ),
        ),
      );
    }

    if (!fits) {
      // Name the arrangement that comes closest and what it is short by. The
      // straight flight is the one to report when it is the shorter of the two
      // in the direction that failed.
      final lengthShort = math.min(
        straight.$1 - i.openingLengthMm,
        dogLeg.$1 - i.openingLengthMm,
      );
      final widthShort = math.min(
        straight.$2 - i.openingWidthMm,
        dogLeg.$2 - i.openingWidthMm,
      );
      final byLength = lengthShort >= widthShort;
      refusals.add(
        StairRefusal(
          rule: byLength
              ? StairRules.arrangementLength
              : StairRules.widthMinUpToFourUnits,
          given: byLength ? i.openingLengthMm : i.openingWidthMm,
          required: byLength
              ? math.min(straight.$1, dogLeg.$1)
              : math.min(straight.$2, dogLeg.$2),
          message: byLength
              ? trf(
                  'The opening gives {0} of run and the closest compliant '
                  'stair needs {1}, {2} short.',
                  [
                    _m(i.openingLengthMm),
                    _m(math.min(straight.$1, dogLeg.$1)),
                    _m(lengthShort),
                  ],
                )
              : trf(
                  'The opening gives {0} of width and the closest compliant '
                  'stair needs {1}, {2} short.',
                  [
                    _m(i.openingWidthMm),
                    _m(math.min(straight.$2, dogLeg.$2)),
                    _m(widthShort),
                  ],
                ),
        ),
      );
    }

    return _result(
      landingThicknessMm: i.landingThicknessMm,
      openingLengthMm: i.openingLengthMm,
      openingWidthMm: i.openingWidthMm,
      flightGapMm: StairRules.flightGap.value,
      layout: layout,
      fits: fits,
      totalRisers: totalRisers,
      risersPerFlight: perFlight,
      riserMm: riser,
      treadMm: tread,
      comfortMm: comfort,
      flightRunMm: arrangement.$3,
      midLandingMm: arrangement.$4,
      requiredLengthMm: arrangement.$1,
      requiredWidthMm: arrangement.$2,
      widthMm: width,
      widthRule: widthRule,
      headroomMm: headroom,
      riseMm: height,
      storeyHeightMm: enteredHeight,
      input: i,
      refusals: refusals,
    );
  }

  static const _tol = 0.5;

  /// The going that puts 2R + T at the middle of its band, held inside the
  /// going's own limits.
  static double _goingFor(double riserMm) {
    final t = StairRules.comfortTarget - 2 * riserMm;
    return t.clamp(StairRules.treadMin.value, StairRules.treadMax.value);
  }

  /// Whether one riser and one going are inside every limit at once.
  ///
  /// Public because it is the rule, and a rule is worth testing at its own
  /// boundary rather than through a height that happens to land on it: 170 mm
  /// passes, 171 refuses, and the same for the going and for 2R + T.
  static bool acceptsRiserAndGoing(double riserMm, double treadMm) =>
      _riserAndGoingOk(riserMm, treadMm, 2 * riserMm + treadMm);

  static bool _riserAndGoingOk(double r, double t, double comfort) =>
      r <= StairRules.riserMax.value + _tol &&
      r >= StairRules.riserMin.value - _tol &&
      t >= StairRules.treadMin.value - _tol &&
      t <= StairRules.treadMax.value + _tol &&
      comfort >= StairRules.comfortMin.value - _tol &&
      comfort <= StairRules.comfortMax.value + _tol;

  /// Risers split as evenly as they go, the extra ones on the lower flights so
  /// the stair does not end on a short flight at the top.
  static List<int> _split(int total, int flights) {
    if (flights <= 1) return [total];
    final base = total ~/ flights;
    final extra = total % flights;
    return [for (var f = 0; f < flights; f++) base + (f < extra ? 1 : 0)];
  }

  /// The run and width one arrangement needs, plus the flight run and the
  /// half-landing it was built with.
  ///
  /// Returns (requiredLength, requiredWidth, flightRun, midLanding).
  static (double, double, double, double) _arrange(
    StairLayout layout,
    int totalRisers,
    List<int> perFlight,
    double treadMm,
    double widthMm,
  ) {
    if (layout == StairLayout.straight) {
      // One flight, floor landing to floor landing: every going is inside the
      // flight, and the last riser steps onto the upper floor.
      final goings = totalRisers - 1;
      final run = goings * treadMm;
      return (run, widthMm, run, 0);
    }

    // Two flights side by side with a half landing between them, or three
    // flights where the third sits over the first: in plan both are the same
    // footprint, and that is why the third flight costs no more room. The
    // landing is at least four goings (art. 104) and never narrower than the
    // flight.
    final longest = perFlight.reduce(math.max);
    final run = (longest - 1) * treadMm;
    final landing = math.max(
      StairRules.landingTreadsMin.value * treadMm,
      widthMm,
    );
    final length = run + landing;
    final width = 2 * widthMm + StairRules.flightGap.value;
    return (length, width, run, landing);
  }

  static StairSpaceResult _result({
    required double landingThicknessMm,
    required double openingLengthMm,
    required double openingWidthMm,
    required double flightGapMm,
    required StairLayout layout,
    required bool fits,
    required int totalRisers,
    required List<int> risersPerFlight,
    required double riserMm,
    required double treadMm,
    required double comfortMm,
    required double flightRunMm,
    required double midLandingMm,
    required double requiredLengthMm,
    required double requiredWidthMm,
    required double widthMm,
    required StairRule widthRule,
    required double headroomMm,
    required double riseMm,
    required double storeyHeightMm,
    required StairSpaceInput input,
    required List<StairRefusal> refusals,
  }) {
    final slope = math.atan2(riserMm, treadMm) * 180 / math.pi;
    return StairSpaceResult(
      layout: layout,
      fits: fits && refusals.isEmpty,
      totalRisers: totalRisers,
      risersPerFlight: risersPerFlight,
      riserMm: riserMm,
      treadMm: treadMm,
      comfortMm: comfortMm,
      slopeDeg: slope,
      flightRunMm: flightRunMm,
      midLandingMm: midLandingMm,
      landingThicknessMm: landingThicknessMm,
      openingLengthMm: openingLengthMm,
      openingWidthMm: openingWidthMm,
      flightGapMm: flightGapMm,
      requiredLengthMm: requiredLengthMm,
      requiredWidthMm: requiredWidthMm,
      widthMm: widthMm,
      widthRule: widthRule,
      headroomMm: headroomMm,
      riseMm: riseMm,
      storeyHeightMm: storeyHeightMm,
      refusals: refusals,
      verdict: _verdict(
        layout: layout,
        fits: fits && refusals.isEmpty,
        totalRisers: totalRisers,
        risersPerFlight: risersPerFlight,
        riserMm: riserMm,
        treadMm: treadMm,
        comfortMm: comfortMm,
        midLandingMm: midLandingMm,
        requiredLengthMm: requiredLengthMm,
        requiredWidthMm: requiredWidthMm,
        input: input,
        refusals: refusals,
      ),
    );
  }

  /// One sentence: the stair, or what is missing. Not a list of options.
  static String _verdict({
    required StairLayout layout,
    required bool fits,
    required int totalRisers,
    required List<int> risersPerFlight,
    required double riserMm,
    required double treadMm,
    required double comfortMm,
    required double midLandingMm,
    required double requiredLengthMm,
    required double requiredWidthMm,
    required StairSpaceInput input,
    required List<StairRefusal> refusals,
  }) {
    final stair = trf('{0} risers of {1} with a {2} going, 2R + T = {3}', [
      _totalRisers(totalRisers),
      _mm(riserMm),
      _mm(treadMm),
      _mm(comfortMm),
    ]);
    if (fits) {
      final shape = switch (layout) {
        StairLayout.straight => tr('one straight flight'),
        StairLayout.dogLeg =>
          risersPerFlight.length == 3
              ? trf('three flights of {0} with a {1} landing', [
                  risersPerFlight.join(', '),
                  _m(midLandingMm),
                ])
              : trf('two flights of {0} and {1} with a {2} half landing', [
                  '${risersPerFlight.first}',
                  '${risersPerFlight.last}',
                  _m(midLandingMm),
                ]),
        StairLayout.unsupported => tr('an arrangement this app does not model'),
      };
      return trf('Fits: {0}, {1}, inside {2} × {3} of the {4} × {5} opening.', [
        stair,
        shape,
        _m(requiredLengthMm),
        _m(requiredWidthMm),
        _m(input.openingLengthMm),
        _m(input.openingWidthMm),
      ]);
    }
    final first = refusals.isEmpty ? null : refusals.first;
    if (first == null) {
      return trf('Does not fit: {0} needs more room than the opening gives.', [
        stair,
      ]);
    }
    return trf('Does not fit: {0}. {1}', [stair, first.message]);
  }

  static String _totalRisers(int n) => '$n';

  static String _mm(double v) => '${v.round()} mm';
  static String _m(double mm) => '${(mm / 1000).toStringAsFixed(2)} m';
}
