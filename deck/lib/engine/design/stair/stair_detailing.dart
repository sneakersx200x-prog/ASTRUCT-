// The steel a stair flight is actually built with, and the checks that say it
// can be built.
//
// He asked for the cranks: «حديد السلم فيه مقصات و ليه طريقه تسليح». A stair's
// main bars are not a straight bar cut to the inclined length. They lie in the
// bottom landing, bend up the slope at the kink, run the flight, and bend flat
// again into the top landing: two cranks per bar, and the bar's cut length is
// the three legs plus the two bends.
//
// Two rules govern the cranks and neither is a stair clause, because the 2025
// print has none:
//
//   Anchorage — a tension bar develops its force over Ld, Eq [4-66] on printed
//   4-50 with the minimum of item ج on 4-51, which development_length.dart
//   already computes for the beams, the slabs and the footings. The stair uses
//   the same function, not a copy of it.
//
//   Bend — the bar is bent, not kinked: the internal bend diameter is 4φ and
//   the bend must fit inside the waist with the cover kept. That is detailing
//   practice; the app prints it as practice.
//
// The hogging steel over a support is at the TOP of the slab, because the
// moment over a support is negative. The workbook's own row, which reads a
// third of the midspan steel "over the supports", is a continuation rule for
// the bottom bars and is kept here under its own name; the steel that resists
// the support moment is a separate mark, at the top, and the two are never
// added into one number.

import 'dart:math' as math;

import '../beam/beam_engine.dart';
import '../../input/tools/concrete_modulus.dart';
import '../../input/tools/crack_width.dart';
import '../../input/tools/development_length.dart';
import './stair_deflection.dart';
import './stair_engine.dart';
import './stair_shear.dart';
import './stair_space.dart';
import 'package:astruct/l10n/l10n.dart';
import '../../input/tools/bar_spacing.dart';

/// One bar mark: what is cut, how many, and where it sits.
class StairBarMark {
  const StairBarMark({
    required this.mark,
    required this.role,
    required this.diameterMm,
    required this.spacingMm,
    required this.count,
    required this.cutLengthMm,
    required this.shape,
    required this.position,
    required this.areaPerMetre,
    required this.source,
    this.lengthBreakdown,
  });

  final String mark;

  /// What the bar does, in the words a bar schedule uses.
  final String role;

  final double diameterMm, spacingMm;
  final int count;
  final double cutLengthMm;

  /// `crank`, `straight` or `distribution`.
  final String shape;

  /// `bottom` or `top`: which face of the slab the bar sits against.
  final String position;

  /// mm² per metre of width, from the diameter and the spacing.
  final double areaPerMetre;

  /// The rule that put this bar here.
  final String source;

  /// How the cut length adds up, for the marks whose shape has more than one
  /// leg: `639 + 2722 + 639 + 2 x 6.3`. A single number in the schedule is a
  /// number to trust; the legs beside it are a number to check.
  final String? lengthBreakdown;

  double get massKg =>
      count * cutLengthMm / 1000 * diameterMm * diameterMm / 162.2;
}

/// One flight, designed: the geometry the space gave it, and the slab design
/// that geometry asks for.
class StairFlight {
  const StairFlight({
    required this.index,
    required this.risers,
    required this.spanMm,
    required this.design,
    required this.isWorst,
    required this.thicknessMm,
    this.thicknessRaisedFromMm,
  });

  /// 1 is the bottom flight.
  final int index;
  final int risers;
  final double spanMm;
  final StairResult design;

  /// The waist this flight is designed with: his number, or the minimum this
  /// flight needs when the mode is auto.
  final double thicknessMm;

  /// The number he entered, when auto mode replaced it with the minimum.
  /// Null when the thickness is his own - and a raise is never silent: the
  /// screen prints both numbers and says the minimum made the choice.
  final double? thicknessRaisedFromMm;

  /// True for the flight the steel is designed on: the longer of the two, or
  /// the only one.
  final bool isWorst;

  /// What the flight puts on the beam at each end: half its factored load over
  /// its span, per metre of beam. The load path is flight, then beam, then
  /// landing; this is the number that crosses from the flight to the beam.
  double get reactionKnm => design.factoredKnm2 * spanMm / 1000 / 2;

  /// The thickness this flight needs. A flight with a longer span needs more,
  /// and a dog-leg's two flights are often not the same.
  double get minimumThicknessMm => design.minThicknessMm;
}

/// The tag every number on the stair screen carries.
///
/// Two values, no third: a number either rests on a clause that was read at its
/// printed page, or it is arithmetic whose clause was not read. "Practice" is
/// not a third tag - it is an ARITHMETIC ONLY number whose source says
/// `practice`, so a reader can always tell which of the two he is looking at.
enum StairTag {
  codeVerified('CODE-VERIFIED'),
  arithmeticOnly('ARITHMETIC ONLY');

  const StairTag(this.label);
  final String label;
}

/// A check with a verdict and the numbers behind it.
class StairCheck {
  const StairCheck({
    required this.name,
    required this.passes,
    required this.detail,
    required this.source,
    this.unverified = false,
    this.tag = StairTag.arithmeticOnly,
    this.value = '',
    this.limit = '',
    this.atMost = false,
    this.qualitative = false,
    this.notApplicable = false,
  });

  final String name;

  /// The two numbers the check compared, formatted by the rule that made it.
  /// The verification tab prints them in its two cells, so a verdict is always
  /// a comparison a reader can reproduce. Empty where the comparison is not
  /// between two numbers - then [qualitative] is set and both cells hold the
  /// things compared in words instead of one of them being blank.
  final String value, limit;

  /// True where the comparison is a ceiling: the value must not exceed the
  /// limit. A spacing, a cover, a projection.
  final bool atMost;

  /// True where the two cells hold words rather than a single number under one
  /// rule - a band, or a condition on a stated input.
  final bool qualitative;

  /// True where the check does not apply to this stair at all, so the tab says
  /// so instead of a pass nobody compared anything for.
  final bool notApplicable;

  /// CODE-VERIFIED only when the rule behind the number was read at its printed
  /// page; everything else is ARITHMETIC ONLY. The default is the weaker tag on
  /// purpose: a check added without thinking about it must not claim the code.
  final StairTag tag;
  final bool passes;

  /// True when the number behind the check rests on something the app has not
  /// read. The check then reads REVIEW whatever the arithmetic says: a value
  /// from an unconfirmed clause is not a pass.
  final bool unverified;

  /// What was compared, both numbers in it.
  final String detail;

  /// The rule, with its clause or its word "practice".
  final String source;
}

/// The crank geometry of one main bar, in millimetres.
class StairCrank {
  const StairCrank({
    required this.angleDeg,
    required this.bendRadiusMm,
    required this.bendProjectionMm,
    required this.depthNeededMm,
    required this.depthAvailableMm,
  });

  /// The slope the bar turns through.
  final double angleDeg;

  /// The internal radius of the bend: half the 4φ bend diameter.
  final double bendRadiusMm;

  /// How far the bend runs along the bar from the kink: r tan(θ/2).
  final double bendProjectionMm;

  /// Cover plus the bar plus the two radii: what the waist has to be for the
  /// crank to fit inside the concrete.
  final double depthNeededMm;

  /// The waist, measured perpendicular to the slope.
  final double depthAvailableMm;

  bool get fits => depthAvailableMm + 1e-9 >= depthNeededMm;
}

/// The beam at the landing level, designed by the app's beam engine.
///
/// The load path the reference describes is flight, then beam, then landing: the
/// flight frames into a beam at the floor level, and the beam carries it to the
/// walls. The beam is not a guess here: its span is the stair width, its load is
/// the heaviest flight reaction plus its own weight, and its steel comes from the
/// same designBeam the beams screen uses.
class StairLandingBeam {
  const StairLandingBeam({
    required this.spanMm,
    required this.widthMm,
    required this.depthMm,
    required this.loadKnm,
    required this.momentKnm,
    required this.shearKn,
    required this.asMm2,
    required this.stirrupSpacingMm,
    required this.passes,
  });

  final double spanMm, widthMm, depthMm;
  final double loadKnm, momentKnm, shearKn;
  final double asMm2, stirrupSpacingMm;
  final bool passes;

  String get section =>
      '${widthMm.round()} x ${depthMm.round()} mm, span '
      '${(spanMm / 1000).toStringAsFixed(2)} m';
}

/// Everything the detailing screen and the drawings read.
class StairDetail {
  const StairDetail({
    required this.space,
    required this.restraint,
    required this.flights,
    required this.marks,
    required this.checks,
    required this.crank,
    required this.ldMm,
    required this.ldHookedMm,
    required this.bearingMm,
    required this.supportMm,
    required this.supportWidthMm,
    required this.hookAngleDeg,
    required this.availableMm,
    required this.totalMassKg,
    required this.landingMm,
    required this.notes,
    required this.waistMm,
    required this.designThicknessMm,
    this.type = StairType.waistSlab,
    this.toothNoseMm,
    this.toothRiserMm,
    required this.coverMm,
    required this.barDiaMm,
    required this.clearanceMm,
    required this.landingBeamDesign,
    this.refusal,
  });

  final StairSpaceResult space;

  /// How the flight is held. The drawings read it: a cantilever's steel is at
  /// the top face and its support is one end, and a section drawn as if it were
  /// a simply supported slab is a section for a different stair.
  final StairRestraint restraint;

  final List<StairFlight> flights;
  final List<StairBarMark> marks;
  final List<StairCheck> checks;
  final StairCrank crank;
  final double ldMm;

  /// The anchorage the landing's bottom bars actually get, and the numbers the
  /// check judges it by.
  ///
  /// These are fields, not a calculation the drawing repeats: a check that
  /// works a number out in one place and a section that works it out in another
  /// is two numbers on the same bar. The shop drawing's `DETAIL A` prints these
  /// values, so it prints the number the check passed on.
  final double ldHookedMm;
  final double bearingMm;

  /// The beam depth a cantilever's top bars are anchored into, when the model
  /// gives it. Zero when it does not.
  final double supportMm;

  /// The width of the support the landing sits on, from the project. Null when
  /// the project has not said, and then the anchorage check fails rather than
  /// judging a support nobody measured.
  final double? supportWidthMm;
  final double hookAngleDeg;

  /// Bearing plus the support: what the bar has to develop its force in.
  final double availableMm;

  final double totalMassKg;

  /// The landing length the bars are anchored into.
  final double landingMm;

  /// The waist the flight was designed with, and the cover and bar it was
  /// detailed with: the drawings read these rather than guessing them back out
  /// of an effective depth.
  final double waistMm, coverMm, barDiaMm;

  /// What kind of section the flight is: a waist slab, or a saw-tooth whose
  /// soffit falls to t2 at every riser. The drawings read it: a saw-tooth's
  /// soffit is stepped, and a section drawn as one straight plate is a section
  /// for a different stair.
  final StairType type;

  /// The saw-tooth's two thicknesses, and the average the section was designed
  /// on. Null for a waist slab.
  final double? toothNoseMm, toothRiserMm;

  /// The thickness the section was designed on: the waist, or t_av.
  final double designThicknessMm;

  /// The least clear height between a flight and the flight stacked over it,
  /// from the soffit above to the nosing line below. The building code asks
  /// 2.10 m, and for a three-flight stair this is the number that decides
  /// whether the third flight can sit over the first at all.
  final double clearanceMm;

  /// The beam the landing edge sits on, designed from the flights' own
  /// reactions.
  final StairLandingBeam? landingBeamDesign;

  /// The sentences the screen prints under the table, each with its source.
  final List<String> notes;

  /// Why there is no detail, when the space refused the stair.
  ///
  /// A stair that does not fit has no flights, so there is nothing to detail and
  /// nothing to index. It used to be detailed anyway and threw on the first
  /// flight; now the refusal travels as this sentence, which names the limit
  /// that refused it, and every list below is empty rather than absent.
  final String? refusal;

  /// Whether the stair was refused, so the caller can print the refusal instead
  /// of a schedule that is not there.
  bool get refused => refusal != null;

  /// A stair the space refused, carried as a detail that says so.
  factory StairDetail.refused({
    required StairSpaceResult space,
    required StairRestraint restraint,
    String? why,
  }) => StairDetail(
    space: space,
    restraint: restraint,
    flights: const [],
    marks: const [],
    checks: const [],
    crank: const StairCrank(
      angleDeg: 0,
      bendRadiusMm: 0,
      bendProjectionMm: 0,
      depthNeededMm: 0,
      depthAvailableMm: 0,
    ),
    ldMm: 0,
    ldHookedMm: 0,
    bearingMm: 0,
    supportMm: 0,
    supportWidthMm: null,
    hookAngleDeg: 0,
    availableMm: 0,
    totalMassKg: 0,
    landingMm: 0,
    notes: const [],
    waistMm: 0,
    designThicknessMm: 0,
    coverMm: 0,
    barDiaMm: 0,
    clearanceMm: 0,
    landingBeamDesign: null,
    refusal:
        why ??
        trf('This stair is not detailed: it does not fit the space available. {0}', [
          space.verdict,
        ]),
  );

  bool get passes => checks.every((c) => c.passes);

  /// The heaviest reaction any flight puts on the landing beam, per metre of
  /// beam. The beam at the landing level is designed for this, not for a guess.
  double get beamLoadKnm =>
      flights.isEmpty ? 0 : flights.map((f) => f.reactionKnm).reduce(math.max);
}

/// Thrown when a stair the engine can design has no detailing written for it.
class StairDetailUnsupported implements Exception {
  const StairDetailUnsupported(this.message);
  final String message;
  @override
  String toString() => message;
}

class StairDetailer {
  const StairDetailer._();

  /// Designs each flight of the stair the space gave, then details the steel of
  /// the worst one.
  static StairDetail detail({
    required StairSpaceInput spaceInput,
    required StairInput base,
    required StairSpaceResult space,
  }) {
    // A stair the space refused has no flights: detailing it means indexing an
    // empty list, which threw a RangeError at whoever called. A refusal is not a
    // crash, it is an answer, and it carries the limit that refused it.
    if (!space.fits) {
      return StairDetail.refused(space: space, restraint: base.restraint);
    }
    // A grade or a cover the project does not hold is a refusal, not a default:
    // the flight's steel area is As ∝ 1/fy over a concrete of fcu, so a stair
    // designed on 25 MPa and a 20 mm cover that nobody entered is a stair for
    // another building, and it prints a number that looks certain.
    if (base.missing.isNotEmpty) {
      return StairDetail.refused(
        space: space,
        restraint: base.restraint,
        why: trf(
          'This stair is not detailed: {0} is not entered. Every one of those '
          'is the project\'s to state, so the stair waits for them rather than '
          'designing on a number this app picked.',
          // The names come from the engines that hold them, in English: a
          // slot is not translated after the fact, so each name goes through
          // the dictionary before it is joined, and the join is the reader's.
          [base.missing.map(tr).join(tr(' and '))],
        ),
      );
    }
    // A saw-tooth is not a different section. In Egyptian practice it is the
    // inclined stair slab itself: a straight soffit parallel to the nosing line,
    // with the steps cast on top of it. What differs is the weight - counted per
    // step, with no fill, which the engine already does - and the drawing, which
    // draws the steps over the soffit exactly as this one does. So it is
    // detailed with the same marks as the waist slab, and the marks are not
    // duplicated for it.
    //
    // The one thing still refused is the cantilever landing detail, which is a
    // different question and has no clause in what we hold.
    // A cantilever flight carries its steel over the support, not under
    // midspan, so it is detailed on its own path: top bars over the support,
    // top distribution, a nominal bottom mesh, and the top bar turned down at
    // the free end. The design is the same engine (ts = Lc/10, M = w Lc^2 / 2).
    // A number the project holds that is not a number is refused, not designed
    // on. The engine would round it to a spacing and throw `Unsupported
    // operation: Infinity or NaN toInt` out of `roundDownToGrid`, inside the
    // design: the screen, the sheet and the DXF all die together, and the
    // message names nothing. The stair stops here and the sentence names the
    // field, the way a field nobody entered already stops it.
    final List<String> notNumbers = _notFiniteInputs(base);
    if (notNumbers.isNotEmpty) {
      return StairDetail.refused(
        space: space,
        restraint: base.restraint,
        why: _notNumbers(notNumbers),
      );
    }
    try {
      if (base.restraint == StairRestraint.cantilever) {
        return _cantilever(spaceInput: spaceInput, base: base, space: space);
      }
    // The bars are counted across the stair the space gave, not across the
    // default 1.20 m: a schedule that counts bars on a width the drawing does
    // not show is a schedule the site cannot order from.
      return _detail(
        spaceInput: spaceInput,
        base: base.copyWith(flightWidthM: space.widthMm / 1000),
        space: space,
      );
    } on NotANumber catch (e) {
      // The net under the list: a number computed inside the design that is not
      // a number stops here with its own sentence rather than a crash.
      return StairDetail.refused(
        space: space,
        restraint: base.restraint,
        why: _notNumbers(<String>[e.what]),
      );
    }
  }

  /// The sentence a stair that is not detailed says, with the fields that
  /// stopped it in it. One key, so the field a project does not hold and the
  /// field it holds as a word read the same to the engineer: both are a number
  /// the stair does not have.
  static String _notNumbers(List<String> names) => trf(
        'This stair is not detailed: {0} is not entered. Every one of those '
        'is the project\'s to state, so the stair waits for them rather than '
        'designing on a number this app picked.',
        [names.map(tr).join(tr(' and '))],
      );

  /// The numbers this stair is designed on, named as the refusal prints them.
  static List<String> _notFiniteInputs(StairInput b) {
    final List<String> bad = <String>[];
    void check(String name, num? v) {
      if (v != null && !v.isFinite) bad.add(name);
    }

    check('the cover', b.coverMm);
    check('the bar diameter', b.barMm);
    check('the concrete grade', b.fcu);
    check('the steel grade', b.fy);
    check('the going', b.goingMm);
    check('the riser', b.riserMm);
    check('the flight width', b.flightWidthM);
    check('the thickness', b.thicknessMm);
    check('the bearing', b.bearingMm);
    check('the centreline', b.centrelineMm);
    check('the finishes load', b.finishesKnm2);
    check('the live load', b.liveKnm2);
    check('the cantilever support', b.cantileverSupportMm);
    check('the support width', b.supportWidthMm);
    check('the drop', b.dropMm);
    check('the lap length', b.lapLengthMm);
    check('the lap centres', b.lapCentresMm);
    return bad;
  }

  /// The steel a cantilever flight is built with.
  ///
  /// A cantilever has no sagging zone: the moment is at the support and it is
  /// negative, so every main bar is at the TOP face and every one of them is
  /// anchored into the beam the flight hangs from. There is no clause for a
  /// stair of any kind in ECP 2025; the section is designed under the slab
  /// clause the app uses for the flight (6-2-1-2-1 to 6-2-1-2-3) with the
  /// cantilever's own moment, and the detailing is practice, printed as
  /// practice.
  static StairDetail _cantilever({
    required StairSpaceInput spaceInput,
    required StairInput base,
    required StairSpaceResult space,
  }) {
    final flights = _designFlights(spaceInput, base, space);
    final worst = flights.reduce((a, b) => a.spanMm >= b.spanMm ? a : b);
    final d = worst.design;
    final theta = math.atan2(space.riserMm, space.treadMm);
    final width = space.widthMm;

    final ld = developmentLengthMm(
      phiMm: base.barMm,
      fy: base.fy!,
      fcu: base.fcu!,
      surface: BarSurface.deformed,
      end: BarEnd.straight,
      position: BarPosition.other,
    );
    // The top bar ends in a 90 degree bend into the beam: a hooked bar develops
    // in 0.75 Ld, table 4-7, the same factor the landing bars use.
    final ldHooked = developmentLengthMm(
      phiMm: base.barMm,
      fy: base.fy!,
      fcu: base.fcu!,
      surface: BarSurface.deformed,
      end: BarEnd.hookU,
      position: BarPosition.other,
    );
    final bendRadius = bendDiameterFor(phiMm: base.barMm, fy: base.fy!) / 2;
    final inclined = space.flightRunMm / math.cos(theta);
    // The free end: the top bar turns down 90 degrees into the edge, which is
    // engineering practice with no clause behind it.
    final waist = worst.thicknessMm;
    // The projection itself, read off the flight the space gave: the drawing,
    // the rule and the row all use this one number.
    final cantileverSpan = worst.spanMm;
    final freeEndDrop = waist - base.coverMm!;
    final supportMm = base.cantileverSupportMm;
    final available = supportMm ?? 0.0;

    var asMain = _areaFor(base.barMm, d.spacingMm);
    // The bars stand at 0, s, 2s ... k s with k = floor(width/s): the last bar
    // is at k s and the gap from it to the edge is width - k s < s, so the
    // spacing limit holds over the whole width. ceil + 1 added a bar in a place
    // that did not need one, and it was the only ceil count in the app: the
    // slab schedule, the bar schedule, the walls and the footings all floor.
    final mainCount = (width / d.spacingMm).floor() + 1;
    final marks = <StairBarMark>[];
    marks.add(
      StairBarMark(
        mark: 'C1',
        role: 'main top over the support, turned down at the free end',
        diameterMm: base.barMm,
        spacingMm: d.spacingMm,
        count: mainCount,
        cutLengthMm: inclined + ldHooked + freeEndDrop,
        shape: 'one crank',
        position: 'top',
        areaPerMetre: asMain,
        source:
            'As from the cantilever moment w L^2/2 on the slab clauses, '
            '6-2-1-2-1 to 6-2-1-2-3; anchorage into the beam Ld with a 90 deg '
            'bend, 0.75 Ld, Eq 4-66 (4-50) and table 4-7; the down-turn at the '
            'free end is engineering practice — no clause',
        lengthBreakdown:
            '${inclined.round()} + ${ldHooked.round()} + '
            '${freeEndDrop.round()}',
      ),
    );
    var asDist = d.distribution;
    var distDia = 8.0;
    var spacingDist = _spacingFor(distDia, asDist, capMm: 200);
    marks.add(
      StairBarMark(
        mark: 'C2',
        role: 'top distribution, across the flight',
        diameterMm: distDia,
        spacingMm: spacingDist,
        count: (inclined / spacingDist).ceil() + 1,
        cutLengthMm: width,
        shape: 'distribution',
        position: 'top',
        areaPerMetre: _areaFor(distDia, spacingDist),
        source:
            'distribution steel: ${d.distributionGoverns} governs at '
            '${(1000 / spacingDist).toStringAsFixed(1)} phi '
            '${distDia.toStringAsFixed(0)} bars a metre; the terms are 0.2 As '
            '(item 7 of 6-2-1-2-3, printed 6-7), the module floor of five bars '
            'a metre (the page prints four), the slab minimum of 6-2-1-2-3 '
            'item 1 and 4 x the main bar area (practice)',
      ),
    );
    marks.add(
      StairBarMark(
        mark: 'C3',
        role: 'nominal bottom mesh, no sagging moment in a cantilever',
        diameterMm: distDia,
        spacingMm: 200,
        // The same rule as the main bars above: bars at 0, 200, 400 ... with the
        // last one inside the width and the gap to the edge under 200. A fixed
        // 200 here, so the two counts differ only where the width is not a
        // multiple of 200 - a 1150 mm flight gets 6 rather than 7.
        count: (width / 200).floor() + 1,
        cutLengthMm: inclined,
        shape: 'straight',
        position: 'bottom',
        areaPerMetre: _areaFor(distDia, 200),
        source:
            'minimum steel, 6-2-1-3 item 6: the section needs it even where '
            'the moment does not',
      ),
    );
    final nosingLength =
        space.treadMm + space.riserMm - 2 * base.coverMm! + 2 * 50;
    marks.add(
      StairBarMark(
        mark: 'N1',
        role: 'nosing bar, one per step, practice — no clause',
        diameterMm: 8,
        spacingMm: space.treadMm,
        count: space.goingsPerFlightList.fold<int>(0, (a, b) => a + b),
        cutLengthMm: nosingLength,
        shape: 'nosing',
        position: 'nosing',
        areaPerMetre: 0,
        source: tr(
          'practice — no clause: a bar at the nosing to hold the arris',
        ),
      ),
    );

    final checks = <StairCheck>[
      StairCheck(
        name: tpl('Main steel at the top against required', 'الحديد الرئيسي في الوش العلوي مقابل المطلوب', const []),
        passes: asMain + 1e-6 >= d.asRequired,
        value: '${asMain.toStringAsFixed(0)} mm²/m',
        limit: '${d.asRequired.toStringAsFixed(0)} mm²/m',
        detail:
            '${asMain.toStringAsFixed(0)} mm2/m provided, '
            '${d.asRequired.toStringAsFixed(0)} mm2/m required for w L^2/2',
        source: tr('6-2-1-2-1 to 6-2-1-2-3, on the cantilever moment'),
      ),
      StairCheck(
        name: tpl('Main bar spacing', 'تباعد الحديد الرئيسي', const []),
        passes: d.spacingMm <= 200 + 1e-6,
        value: '${d.spacingMm.toStringAsFixed(0)} mm',
        limit: '200 mm',
        atMost: true,
        detail: tpl(
          '{0} mm c/c against {1} mm',
          '{0} مم تباعد، والحد {1} مم',
          [
            isArabic
                ? '\u2066${d.spacingMm.toStringAsFixed(0)}\u2069'
                : d.spacingMm.toStringAsFixed(0),
            isArabic ? '\u2066200\u2069' : '200',
          ],
        ),
        source:
            '6-2-1-2-3 item 4 on printed 6-7 (PDF 198): the greatest spacing of '
            'the main bars in the moment regions is 200 mm',
        tag: StairTag.codeVerified,
      ),
      StairCheck(
        name: tpl('Top bars anchored into the beam', 'تثبيت الأسياخ العلوية في الكمرة', const []),
        passes: supportMm != null && available + 1e-6 >= ldHooked,
        unverified: supportMm == null,
        value: supportMm == null ? '' : '${available.toStringAsFixed(0)} mm',
        limit: '${ldHooked.toStringAsFixed(0)} mm',
        detail: supportMm == null
            ? 'the depth of the beam the flight hangs from is not known, so the '
                  'anchorage cannot be checked. What is the depth of that beam? '
                  '${ldHooked.toStringAsFixed(0)} mm of anchorage is needed with '
                  'the 90 deg bend'
            : '${available.toStringAsFixed(0)} mm of beam available against '
                  '${ldHooked.toStringAsFixed(0)} mm needed with a 90 deg bend '
                  '(${ld.toStringAsFixed(0)} straight)',
        source: tr('Eq 4-66 (4-50); the bend factor 0.75 is table 4-7'),
      ),
      StairCheck(
        name: tpl('Down-turn at the free end fits the waist', 'النزلة عند الطرف الحر جوه السماكة', const []),
        passes: base.coverMm! + base.barMm + 2 * bendRadius <= waist,
        value:
            '${(base.coverMm! + base.barMm + 2 * bendRadius).toStringAsFixed(0)} mm',
        limit: '${waist.toStringAsFixed(0)} mm',
        atMost: true,
        detail:
            '${(base.coverMm! + base.barMm + 2 * bendRadius).toStringAsFixed(0)}'
            ' mm needed for cover, bar and the 90 deg bend, '
            '${waist.toStringAsFixed(0)} mm waist',
        source:
            'printed 4-52: D = 6 phi for a high-grade bar up to 25 mm, '
            '4 phi at a 240 grade, 8 phi from 25 mm',
        tag: StairTag.codeVerified,
      ),
      // The same practice rule read backwards: Lc / 10 for the waist is the
      // same statement as Lc = 10 t for how far a waist can reach. Printing
      // only the first half says what thickness this stair needs and never what
      // projection a thickness allows, which is the question asked when the
      // waist is chosen first. A cantilever over this length is outside the
      // rule and the row says so with both numbers.
      StairCheck(
        name: tpl('Longest projection this waist allows', 'أطول بروز تسمح بيه السماكة دي', const []),
        passes: cantileverSpan + 1e-6 <= 10 * waist,
        value: '${(cantileverSpan / 1000).toStringAsFixed(2)} m',
        limit: '${(10 * waist / 1000).toStringAsFixed(2)} m',
        atMost: true,
        detail:
            'Lc ${(cantileverSpan / 1000).toStringAsFixed(2)} m against '
            '${(10 * waist / 1000).toStringAsFixed(2)} m = 10 × '
            '${waist.toStringAsFixed(0)} mm. '
            '${cantileverSpan + 1e-6 <= 10 * waist ? 'inside the rule' : 'over it'}'
            '${cantileverSpan + 1e-6 <= 10 * waist ? '' : ': a '
                      '${(cantileverSpan / 1000).toStringAsFixed(2)} m projection '
                      'needs a ${(cantileverSpan / 10).toStringAsFixed(0)} mm waist'}',
        source: tr(
          'reference p.27, S2 Cantilever: practice, not a code clause',
        ),
      ),
      StairCheck(
        name: tpl('Waist from the cantilever span', 'السماكة من بحر الكابولي', const []),
        passes: waist + 1e-6 >= d.minThicknessMm,
        value: '${waist.toStringAsFixed(0)} mm',
        limit: '${d.minThicknessMm.toStringAsFixed(0)} mm',
        detail:
            '${waist.toStringAsFixed(0)} mm against '
            '${d.minThicknessMm.toStringAsFixed(0)} mm = Lc / 10',
        source: tr(
          'reference p.27, S2 Cantilever: practice, not a code clause',
        ),
      ),
    ];

    return StairDetail(
      space: space,
      restraint: base.restraint,
      flights: flights,
      marks: marks,
      checks: checks,
      supportWidthMm: null,
      crank: StairCrank(
        angleDeg: space.slopeDeg,
        bendRadiusMm: bendRadius,
        bendProjectionMm: bendRadius * math.tan(math.pi / 4),
        depthNeededMm: base.coverMm! + base.barMm + 2 * bendRadius,
        depthAvailableMm: waist,
      ),
      ldMm: ld,
      ldHookedMm: ldHooked,
      bearingMm: 0,
      supportMm: supportMm ?? 0,
      hookAngleDeg: 90,
      availableMm: available,
      totalMassKg: marks.fold<double>(0, (a, m) => a + m.massKg),
      landingMm: 0,
      waistMm: worst.thicknessMm,
      designThicknessMm: base.designThicknessMm,
      coverMm: base.coverMm!,
      barDiaMm: base.barMm,
      clearanceMm: stackedClearance(flights, base, space),
      landingBeamDesign: null,
      notes: [
        'A cantilever flight is designed on w L^2/2 at its support and '
            'Lc/10 for its waist (reference p.27: practice, not a clause), and '
            'detailed by practice: the section is the slab clause, the '
            'anchorage is Eq 4-66, and the down-turn at the free end has no '
            'clause behind it.',
        'Every main bar is at the TOP face and anchored into the beam the '
            'flight hangs from: '
            '${ldHooked.toStringAsFixed(0)} mm with a 90 deg bend against '
            '${supportMm == null ? 'an unknown beam depth' : '${available.toStringAsFixed(0)} mm of beam'}.',
        // The code's own list of seismic-resisting elements, read at printed
        // 6-78 (PDF 269), 6-8-1-1: a beam, a column, a frame, a shear wall. A
        // stair is none of them, and nothing in 6-8 gives a stair a design
        // force. Saying nothing would read as "checked"; this says what is not
        // checked and what the code's silence means for the detailing.
        'SEISMIC: the stair is not checked for seismic action. ECP 6-8-1-1 on '
            'printed 6-78 defines the seismic-resisting elements as beams, '
            'columns, frames and shear walls, and a stair is none of them; no '
            'clause in 6-8 gives a stair a design force. This model details the '
            'flight as a slab spanning between landings, with no tie into the '
            'lateral system. If the stair has to act as part of that system, or '
            'has to be separated from it by a movement joint, neither is '
            'designed here.',
        'WARNING: The reference notes allow riser 180 mm and going 260 mm '
            '(p. 3), and a flight width of 1200 mm (p. 4). Both are outside '
            'BC 119/2008, so a stair built to those notes alone is not '
            'compliant. The checks above stop it.',
      ],
    );
  }

  static StairDetail _detail({
    required StairSpaceInput spaceInput,
    required StairInput base,
    required StairSpaceResult space,
  }) {
    final flights = _designFlights(spaceInput, base, space);
    final worst = flights.reduce((a, b) => a.spanMm >= b.spanMm ? a : b);
    final d = worst.design;
    // A saw-tooth is not a waist slab with another weight rule: its soffit falls
    // to t2 at every riser, so its section is t_av and its main steel is counted
    // per step. Everything the two have in common - the geometry limits, the
    // landing, the beam at the landing level, the anchorage, the drop - is
    // computed once below and read by both.
    final saw = base.isSawTooth;
    final designT = base.designThicknessMm;

    // Ld for the main bar in tension, from the app's one development-length
    // module: deformed bar, straight end, no 300 mm of concrete under it. The
    // safety factors behind it are read now: gamma_c 1.50 and gamma_s 1.15,
    // ECP p.3-5, Eq 3-15-a/b. Eq 3-16 raises gamma_s under near-axial
    // compression, which a stair flight never is: every bar here is in tension.
    final ld = developmentLengthMm(
      phiMm: base.barMm,
      fy: base.fy!,
      fcu: base.fcu!,
      surface: BarSurface.deformed,
      end: BarEnd.straight,
      position: BarPosition.other,
    );

    // The bar is bent to 4φ internally, which is detailing practice for a bar
    // up to 16 mm.
    final bendRadius = bendDiameterFor(phiMm: base.barMm, fy: base.fy!) / 2;
    final theta = math.atan2(space.riserMm, space.treadMm);
    final bendProjection = bendRadius * math.tan(theta / 2);
    final depthNeeded = base.coverMm! + base.barMm + 2 * bendRadius;
    final crank = StairCrank(
      angleDeg: space.slopeDeg,
      bendRadiusMm: bendRadius,
      bendProjectionMm: bendProjection,
      depthNeededMm: depthNeeded,
      depthAvailableMm: designT,
    );

    // The landing the bars run into: at least four goings by art. 104, and the
    // half landing of a dog-leg when there is one.
    final landing = space.layout == StairLayout.dogLeg
        ? space.midLandingMm
        : math.max(
            StairRules.landingTreadsMin.value * space.treadMm,
            space.widthMm,
          );

    final marks = <StairBarMark>[];
    final checks = <StairCheck>[];
    final clearance = stackedClearance(flights, base, space);
    // The landing beam: the stair width is its span, the heaviest flight
    // reaction its load, and the beam engine designs it the same way it designs
    // a floor beam.
    StairLandingBeam? landingBeamDesign;
    if (base.landingBeam) {
      final span = space.widthMm / 1000;
      // The beam's width and cover are the project's. A width typed in this
      // module is a beam the project does not have, and a beam designed on
      // another width is steel for another member. The own weight used to be
      // `const own = 0.25 * 0.40 * 24` - a 250 x 400 section weighing itself
      // while the beam was designed at the computed depth, so the load and the
      // section were two different beams.
      final beamWidth = base.supportWidthMm;
      if (beamWidth == null) {
        // No stated width, no beam to size: the check refuses by name rather
        // than this module choosing a section.
        checks.add(
          StairCheck(
            name: 'Landing beam, designed',
            passes: false,
            detail:
                'the landing beam cannot be sized: the project has not stated '
                'the width of the beam the landing sits on. It is read from the '
                'model, and this module does not assume one.',
            source:
                'the beam the landing sits on is the project\'s, read from the '
                'model; no width, cover or bar is assumed here',
          ),
        );
      } else {
        final depth = math.max(300.0, (span * 1000 / 10 / 50).ceil() * 50.0);
        final own = (beamWidth / 1000) * (depth / 1000) * 24;
        final wu =
            flights.map((f) => f.reactionKnm).reduce(math.max) + 1.4 * own;
        final mu = wu * span * span / 8;
        final q = wu * span / 2;
        // The rest of the section, named rather than left bare: the depth is
        // the greater of 300 mm and the span over ten (PRACTICE, not a clause),
        // and 16 mm top and bottom bars with an 8 mm stirrup are the standard
        // detailing for a landing beam (PRACTICE). The guide's landing-beam
        // step carries the same three lines, so a reader meets them in both
        // places with the same standing.
        final r = designBeam(
          width: beamWidth,
          depth: depth,
          fcu: base.fcu!,
          fys: base.fy!,
          fy: base.fy!,
          cover: base.coverMm!,
          bottomBar: 16,
          topBar: 16,
          stirrup: 8,
          muPos: mu,
          muNegLeft: 0,
          muNegRight: 0,
          qSupport: q,
          clearSpanM: span,
        );
        landingBeamDesign = StairLandingBeam(
          spanMm: space.widthMm,
          widthMm: beamWidth,
          depthMm: depth,
          loadKnm: wu,
          momentKnm: mu,
          shearKn: q,
          asMm2: r.asPos,
          stirrupSpacingMm: r.sSupport ?? 0,
          passes: r.sectionOk && r.insideBalancedLimit,
        );
      }
    }

    // A dog-leg has two flights and a half landing; a straight flight is one
    // flight and no intermediate landing.
    final flightCount = math.max(1, space.flights);
    // One half landing between each pair of flights.
    final landings = space.layout == StairLayout.dogLeg
        ? math.max(0, space.flights - 1)
        : 0;

    // ---- S1: the main bottom bars, cranked ---------------------------------
    // The area the bar and the spacing actually give, not the area the design
    // asked for: a schedule that prints the required number as the provided one
    // is how a flight gets drawn with less steel than it was designed with.
    var asMain = _areaFor(base.barMm, d.spacingMm);
    var spacingMain = d.spacingMm;
    final flightWidth = base.flightWidthM * 1000;
    // Bars at no more than the design spacing across the whole width: a
    // floor() here leaves the last gap wider than the spacing the design asked
    // for, which is under-provided steel that still passes every check.
    final mainCount = (flightWidth / spacingMain).ceil() + 1;
    final inclined = space.flightRunMm / math.cos(theta);
    final legBottom = math.min(ld, landing);
    // The top leg is HORIZONTAL, in the landing. A bar that carried on up the
    // slope past the soffit kink would leave the concrete: at 29.3 degrees and
    // Ld = 639 mm it rises 313 mm, and the landing is 150 thick, so it is out
    // through the top face after 253 mm. The kink it must not bend at is the
    // one at the top FACE, which is concave; the soffit kink is convex from
    // inside the concrete and the bar turns there, pushing its thrust into the
    // concrete.
    final legTop = math.min(ld, landing);
    // One bend, at the bottom kink, and that is all: the bottom kink is convex
    // and its bend closes towards the cover, so the thrust the bend develops
    // pushes into the concrete. The top kink is concave - the flight meets the
    // upper landing - and a bend there throws the thrust outward, away from the
    // corner, which straightens the bar and spalls the cover off. The bars run
    // straight through a concave kink, each side passing the corner by Ld.
    // Where the bar really turns, and why it is not the face.
    //
    // The bar is held at cover + phi/2 from BOTH soffits: the landing's, which
    // is horizontal, and the flight's, which is parallel to the slope. Those two
    // centre-lines meet (t - (c + phi/2)) (1/cos - 1) / tan inside the flight's
    // own soffit kink, and that kink sits t (1/cos - 1) / tan inside the face.
    // On this stair the bar turns 32.5 mm inside the face and the concrete kink
    // is 39.3 mm inside it, so the bar turns 6.8 mm BEFORE the kink with the
    // cover kept on both faces. Turning it at the face - which is what a leg
    // measured from the support face assumes - leaves 7.7 mm of cover, 1.7 mm
    // clear on a 12 mm bar, so the legs run to the turns.
    final turnInset =
        (d.thicknessMm - (base.coverMm! + base.barMm / 2)) *
        (1 / math.cos(theta) - 1) /
        math.tan(theta);
    final legBottomToTurn = legBottom + turnInset;
    final legTopToTurn = legTop + turnInset;
    final inclinedBetweenTurns = inclined - 2 * turnInset / math.cos(theta);
    // Two turns, so two deductions: the bar turns at the bottom soffit kink and
    // again at the top one, and is never bent at the concave top-face kink. The
    // gross allowance is the two tangents the cut no longer runs; the arc is
    // what it runs instead.
    final bendAllowance = 2 * (2 * bendProjection - bendRadius * theta);
    // The printed line is what a man checks, so the line is what the cut is:
    // every term is printed to 0.1 mm and the cut length is the sum of the
    // printed terms, not a second computation that happens to be nearby. The
    // old line read '630 + 2722 + 630 + 2 x 9.4 = 4001.1' and those terms add
    // to 4000.8 - a total wearing the parts' name, on the one line built to be
    // added up.
    final printedLegs = <double>[
      for (final v in [legBottomToTurn, inclinedBetweenTurns, legTopToTurn])
        double.parse(v.toStringAsFixed(1)),
    ];
    final printedBend = double.parse(bendAllowance.toStringAsFixed(2));
    final s1Length =
        printedLegs[0] + printedLegs[1] + printedLegs[2] - printedBend;
    marks.add(
      StairBarMark(
        mark: 'S1',
        role:
            'main bottom, cranked up at the bottom kink, horizontal in the '
            'top landing',
        diameterMm: base.barMm,
        spacingMm: spacingMain,
        count: mainCount * flightCount,
        cutLengthMm: s1Length,
        shape: 'two cranks',
        position: 'bottom',
        areaPerMetre: asMain,
        source:
            'As from the one-way slab design, 6-2-1-2-1 to 6-2-1-2-3; '
            'anchorage Ld measured HORIZONTALLY from the support face in the '
            'landing, Eq 4-66 (4-50); the bar turns at the soffit kink and is '
            'never bent at the concave top-face kink, detailing practice',
        lengthBreakdown:
            '${printedLegs[0].toStringAsFixed(1)} + '
            '${printedLegs[1].toStringAsFixed(1)} + '
            '${printedLegs[2].toStringAsFixed(1)} '
            '- bend ${printedBend.toStringAsFixed(2)} = '
            '${s1Length.toStringAsFixed(1)}',
      ),
    );

    // ---- S2: hogging over each support, at the top -------------------------
    // The flight is restrained by the landing at each end, so the moment there
    // is negative and the steel is at the top face.
    //
    // The quantity is engineering judgement, not a clause. No clause gives a
    // support moment for a stair flight. A flight built into its landings is
    // partially restrained: the elastic support moment runs from zero, for a
    // true pin, to two thirds of the sagging moment, for full fixity. Steel is
    // very nearly proportional to moment at these ratios, so a third of the
    // sagging steel is what partial restraint at the low end of that range asks
    // for. It is also the quantity the workbook carries at the support, which
    // keeps the drawing in step with the sheet he checks it against. It is
    // printed as engineering judgement, and it is at the top face because that
    // is where the moment is.
    var asTop = math.max(asMain / 3, d.asMinPerMetreMm2);
    var spacingTop = _spacingFor(base.barMm, asTop, capMm: 200);
    final topCount = (flightWidth / spacingTop).ceil() + 1;
    // L/4 into the flight and L/4 into the landing, from the support face.
    final topLength = space.flightRunMm / 4 + landing / 4 + 2 * bendProjection;
    marks.add(
      StairBarMark(
        mark: 'S2',
        role: 'top over the support, both ends',
        diameterMm: base.barMm,
        spacingMm: spacingTop,
        count: topCount * 2 * flightCount,
        cutLengthMm: topLength,
        shape: 'straight',
        position: 'top',
        areaPerMetre: _areaFor(base.barMm, spacingTop),
        source:
            'As/3 at the top face: engineering judgement for partial restraint '
            '(0 to 2/3 of the sagging moment), not a clause; L/4 each side, '
            'practice',
      ),
    );

    // ---- S3: distribution bars --------------------------------------------
    var asDist = d.distribution;
    var distDia = 8.0;
    var spacingDist = _spacingFor(distDia, asDist, capMm: 200);
    final distCount = (space.flightRunMm / spacingDist).ceil() + 1;
    marks.add(
      StairBarMark(
        mark: 'S3',
        role: 'distribution, across the flight',
        diameterMm: distDia,
        spacingMm: spacingDist,
        count: distCount * flightCount,
        cutLengthMm: flightWidth,
        shape: 'distribution',
        position: 'bottom',
        areaPerMetre: _areaFor(distDia, spacingDist),
        source:
            'distribution steel: ${d.distributionGoverns} governs at '
            '${(1000 / spacingDist).toStringAsFixed(1)} phi '
            '${distDia.toStringAsFixed(0)} bars a metre; the terms are 0.2 As '
            '(item 7 of 6-2-1-2-3, printed 6-7), the module floor of five bars '
            'a metre (the page prints four), the slab minimum of 6-2-1-2-3 '
            'item 1 and 4 x the main bar area (practice)',
      ),
    );

    // ---- S4: the landing's own bars ---------------------------------------
    // The landing spans across the stair between the walls, so it is designed
    // as a one-way slab on its own span with the same load. No stair clause
    // covers it; the slab clauses do, and that is what is used.
    final landingSpan = space.widthMm;
    final landingDesign = StairEngine.run(
      base.copyWith(
        goingsPerFlight: math.max(1, (landingSpan / space.treadMm).round()),
        centrelineMm: landingSpan + base.bearingMm,
        thicknessMm: math.max(base.thicknessMm, 120),
      ),
    );
    final spacingLanding = _spacingFor(
      base.barMm,
      landingDesign.asProvided,
      capMm: 200,
    );
    final landingBars = (landing / spacingLanding).ceil() + 1;
    // The two directions are two marks, because they are two cut lengths: the
    // bars running across the flights stop at the landing's edge, and the ones
    // running along the flight pass the concave kink by L_d, which is what ties
    // the corner. They were one row plus a separate S1A, and S1A counted the
    // landing's bottom steel a second time - and, on the upper flight, the floor
    // landing's bottom steel that the slab family already counts. The floor
    // landing's bottom steel is the floor slab's: it is counted in the slabs,
    // not here.
    marks.add(
      StairBarMark(
        mark: 'S4',
        role: 'landing bottom, across the flights',
        diameterMm: base.barMm,
        spacingMm: spacingLanding,
        count: landingBars * landings,
        cutLengthMm: landing + 2 * base.bearingMm,
        shape: 'straight',
        position: 'bottom',
        areaPerMetre: _areaFor(base.barMm, spacingLanding),
        source: tr(
          'one-way slab design on the landing span, 6-2-1-2-1 to 6-2-1-2-3',
        ),
      ),
    );
    marks.add(
      StairBarMark(
        mark: 'S4A',
        role: 'landing bottom, along the flight, L_d past the kink',
        diameterMm: base.barMm,
        spacingMm: spacingLanding,
        count: landingBars * landings,
        cutLengthMm: landing + 2 * base.bearingMm + ld,
        shape: 'straight',
        position: 'bottom',
        areaPerMetre: _areaFor(base.barMm, spacingLanding),
        source: tr(
          'the landing side of the concave kink: L_d into the flight, Eq 4-66 (4-50), detailing practice',
        ),
      ),
    );

    // A saw-tooth's steel, in the five marks the reference details it with
    // (pp.184, 187). It replaces the waist slab's set rather than being added
    // to it: two bars per step are not the waist slab's spacing, and a schedule
    // that carries both sets is a schedule a bender cuts twice.
    var sawChecks = <StairCheck>[];
    if (saw) {
      final steel = _sawToothSteel(
        base: base,
        space: space,
        design: d,
        ldMm: ld,
        bendProjectionMm: bendProjection,
        landingMm: landing,
        landingDesign: landingDesign,
        flightCount: flightCount,
      );
      marks
        ..clear()
        ..addAll(steel.marks);
      asMain = steel.asMain;
      spacingMain = steel.spacingMain;
      asTop = steel.asTop;
      spacingTop = steel.spacingTop;
      asDist = steel.asDist;
      distDia = steel.distDia;
      spacingDist = steel.spacingDist;
      sawChecks = steel.checks;
    }

    // ---- The checks --------------------------------------------------------
    // ---- S5: the landing's own top steel over the flight edge --------------
    // The landing spans across the stair, so its edge where the flight frames
    // into it is a support, and the moment there is negative too: without top
    // steel along that edge the flight's end moment cracks the landing's top
    // face. Same judgement as S2, on the landing's own steel.
    final asLandingTop = math.max(
      landingDesign.asProvided / 3,
      landingDesign.asMinPerMetreMm2,
    );
    final spacingLandingTop = _spacingFor(base.barMm, asLandingTop, capMm: 200);
    final landingTopBars = (landing / spacingLandingTop).ceil() + 1;
    marks.add(
      StairBarMark(
        mark: saw ? 'T6' : 'S5',
        role: 'landing top over the flight edge',
        diameterMm: base.barMm,
        spacingMm: spacingLandingTop,
        count: landingTopBars * landings,
        cutLengthMm: landing / 4 + 2 * bendProjection,
        shape: 'straight',
        position: 'top',
        areaPerMetre: _areaFor(base.barMm, spacingLandingTop),
        source:
            'As/3 at the top over the flight edge: engineering judgement for '
            'partial restraint, not a clause',
      ),
    );

    // A saw-tooth has no nosing bar: its nosing is the concrete tooth itself,
    // and the reference adds no secondary longitudinal steel to it (p.184). The
    // landing's top steel over the flight edge is still needed, so it is
    // carried in the saw-tooth's own schedule as T6.
    // ---- N1: the nosing bar, practice and nothing else ---------------------
    // A waist-slab stair's riser is concrete carried on the waist; no clause
    // asks for steel in it. What practice does is a small bar at each nosing to
    // hold the arris against chipping, and it is marked here as practice in its
    // own row, with its own words, because a sheet that reads like a code
    // requirement when it is not one is a sheet that misleads.
    final nosingDia = 8.0;
    final nosingLength =
        space.treadMm + space.riserMm - 2 * base.coverMm! + 2 * 50;
    if (!saw)
      marks.add(
        StairBarMark(
          mark: 'N1',
          role: 'nosing bar, one per step, practice — no clause',
          diameterMm: nosingDia,
          spacingMm: space.treadMm,
          count: space.goingsPerFlightList.fold<int>(0, (a, b) => a + b),
          cutLengthMm: nosingLength,
          shape: 'nosing',
          position: 'nosing',
          areaPerMetre: 0,
          source: tr(
            'practice — no clause: a bar at the nosing to hold the arris',
          ),
        ),
      );

    // The geometry limits, one check per rule, each printing the rule's own
    // source. Grouped into one line, three limits from two different places
    // read as one clause from one place, and that is how a practice number ends
    // up looking like a regulation.
    void limit(
      String name,
      StairRule rule,
      double value,
      bool passes,
      String comparison, {
      /// What the row prints instead of "value unit". The riser count is the
      /// one row whose number is not one number: a flight split of ten and
      /// nine is not "19 risers", and printing the total is what made a
      /// compliant dog-leg read as a nineteen-riser flight.
      String? valueText,
    }) {
      // What the citation is, said on the row: the stair's limits are the
      // Egyptian Building Code's, not ECP 203's, and no copy of that code is
      // held in this project - so the number is recorded from a reading that
      // has not been checked against the page. A row that printed the article
      // and nothing else would read as a clause this app had verified.
      final secondary = rule.source == StairRuleSource.code
          ? ' (a secondary copy: this is the Egyptian Building Code, not '
                'ECP 203, and no copy of that code is held here, so the limit is '
                'recorded from a reading that has not been checked against the '
                'page)'
          : '';
      String iso(String v) => isArabic ? '\u2066$v\u2069' : v;
      // The unit in the screen's language: a count of risers reads «قائمة», and
      // «risers» inside an Arabic sentence is the same leak as a whole English
      // sentence, one word smaller.
      final unitAr = rule.unit == 'risers' ? 'قائمة' : rule.unit;
      final v =
          valueText ?? '${value.toStringAsFixed(0)} ${isArabic ? unitAr : rule.unit}';
      final lim =
          '${rule.value.round()} ${isArabic ? unitAr : rule.unit}';
      checks.add(
        StairCheck(
          name: name,
          passes: passes,
          value: v,
          limit: lim,
          atMost: comparison == 'not more than',
          // The comparison in the screen's own words: the row is a number and
          // the bound it was compared with, and "not more than" is a sentence
          // the engineer reads, not a symbol.
          detail: tpl(
            '{0} {1} {2}',
            '{0} {1} {2}',
            [
              iso(v),
              isArabic
                  ? (comparison == 'not more than' ? 'مش أكتر من' : 'مش أقل من')
                  : comparison,
              iso(lim),
            ],
          ),
          // The badge stays ARITHMETIC ONLY on a building-regulation limit, and
          // the reference is named on the row as an external one.
          //
          // ECP 203-2025 has no stair clause, so a limit read out of the
          // building law is a limit this app compares against - not a clause of
          // the code the design is checked to. Calling that row CODE-VERIFIED
          // told the reader the paper said it, and the paper did not. The
          // citation stays visible because it is where the number came from;
          // the sentence says what it is and what it is not.
          // Short on purpose. The plate prints this in a margin column, and a
          // sentence long enough to explain the whole basis is a sentence that
          // runs into the next column there. The plate says the one thing a
          // reader must not get wrong; the screen and the notes say the rest.
          source: rule.source == StairRuleSource.code
              // The sentence has to carry both halves, because the row is both
              // things at once: the citation is where the limit came from, and
              // the number the row sets against it is this app's own sum - the
              // riser is the storey height divided by the count, not a value
              // read out of any clause. A reader who is told only that the
              // source is not approved still does not know which of the two
              // numbers he is looking at.
              ? trf(
                  // One literal, not three: the dictionary is keyed by the
                  // sentence, and a key the reader splits into fragments is a
                  // key the guard cannot find and the translator never sees.
                  "{0}{1}. Not the approved basis: ECP 203-2025 has no stair "
                  "clause. The value set against it is this app's arithmetic, "
                  "not a number read from a clause.",
                  <String>[tr(rule.citation), tr(secondary)],
                )
              : '${tr(rule.citation)}$secondary',
        ),
      );
    }

    limit(
      tpl('Riser, maximum', 'القائمة، الأقصى', const []),
      StairRules.riserMax,
      space.riserMm,
      space.riserMm <= StairRules.riserMax.value + 0.5,
      'not more than',
    );
    limit(
      tpl('Going, minimum', 'النائمة، الأدنى', const []),
      StairRules.treadMin,
      space.treadMm,
      space.treadMm >= StairRules.treadMin.value - 0.5,
      'not less than',
    );
    checks.add(
      StairCheck(
        name: tpl('Comfort relation 2R + T', 'علاقة الراحة ⁦2R⁩ + T', const []),
        passes:
            space.comfortMm >= StairRules.comfortMin.value - 0.5 &&
            space.comfortMm <= StairRules.comfortMax.value + 0.5,
        // A band, not one limit: both cells hold the comparison in words so a
        // reader sees the two bounds the value has to sit between.
        value: '${space.comfortMm.toStringAsFixed(0)} mm',
        limit:
            '${StairRules.comfortMin.value.round()}-'
            '${StairRules.comfortMax.value.round()} mm',
        qualitative: true,
        detail: tpl(
          '{0} mm inside {1} to {2} mm',
          '{0} ⁦mm⁩ جوه من {1} لـ{2} ⁦mm⁩',
          [
            isArabic ? '\u2066${space.comfortMm.toStringAsFixed(0)}\u2069' : '${space.comfortMm.toStringAsFixed(0)}',
            isArabic ? '\u2066${StairRules.comfortMin.value.round()}\u2069' : '${StairRules.comfortMin.value.round()}',
            isArabic ? '\u2066${StairRules.comfortMax.value.round()}\u2069' : '${StairRules.comfortMax.value.round()}',
          ],
        ),
        source: StairRules.comfortMin.citation,
      ),
    );
    final List<int> split = space.risersPerFlight;
    final String splitText = split.isEmpty
        ? '${space.totalRisers} ${isArabic ? 'قائمة' : 'risers'}'
        : (split.length == 1
              ? '${split.first} ${isArabic ? 'قائمة' : 'risers'}'
              : '${split.length} ${isArabic ? 'صعود' : 'flights'} x '
                    '${split.join(isArabic ? ' و' : ' and ')}');
    limit(
      tpl('Risers in one flight', 'عدد القوائم في الصف', const []),
      StairRules.risersPerFlightMax,
      split.isEmpty
          ? space.totalRisers.toDouble()
          : split.reduce(math.max).toDouble(),
      split.isEmpty ||
          split.every(
            (r) => r <= StairRules.risersPerFlightMax.value + 0.5,
          ),
      'not more than',
      valueText: splitText,
    );
    // The two practice bounds, printed as practice in their own rows: a riser
    // so shallow it is a trip edge, a going so wide it is a stride.
    limit(
      tpl('Riser, minimum', 'القائمة، الأدنى', const []),
      StairRules.riserMin,
      space.riserMm,
      space.riserMm >= StairRules.riserMin.value - 0.5,
      'not less than',
    );
    limit(
      tpl('Going, maximum', 'النائمة، الأقصى', const []),
      StairRules.treadMax,
      space.treadMm,
      space.treadMm <= StairRules.treadMax.value + 0.5,
      'not more than',
    );

    // ---- Lap splices -------------------------------------------------------
    // Item ب of 4-2-5-4-1 on printed 4-57 (PDF 137) with fig (4-28-c): tension [[tag:page-from-register:4-57]]
    // laps are staggered, centres at least 1.3 lap lengths apart. It is not the
    // same rule as item ج on 4-58 (the lap length is 1.3 Ld under its two
    // conditions), and the two are printed as separate rows so neither can be
    // read as covering the other.
    checks.add(_lapStaggerRow(base: base));

    // ---- Crack width -------------------------------------------------------
    // cl. 4-3-2 (printed 4-66 to 4-70): w_k = beta s_rm eps_sm, with s_rm from [[tag:page-from-register:4-66]]
    // Eq [4-84] and eps_sm from Eq [4-85]. Two inputs the module refuses to
    // invent: the exposure section of table 4-11 (p.4-68), which sets w_max, and
    // Ec, which is Eq [2-1] on p.2-23 - the code's own number, wired here
    // through concrete_modulus.dart instead of being asked of the user.
    checks.add(_crackWidthRow(base: base, design: d));

    // ---- Deflection --------------------------------------------------------
    // The exemption is table 4-10 on printed 4-65 (PDF 145), read on the [[tag:page-from-register:4-65]]
    // total depth - 25 / 28 / 31 for a simply supported, one-side and two-side
    // continuous solid slab, 10 for a cantilever - divided by Eq [4-81] [[tag:page-from-register:4-62]]
    // (0.40 + f_y/700) when the steel is not 420. The table's caption names the
    // total depth, and item 1 of the minimum-thickness clause on printed 6-4
    // waives the calculation on the thickness against this table. It is not the span/30
    // thickness minimum of 6-2-1-2-2: that is a structural minimum for the
    // waist and says nothing about deflection, so the old row called the wrong
    // clause the exemption. The two disagree on a real stair - a 3.15 m flight
    // at t = 150 is 25.2 against the table's 25 and exempt by the thickness
    // rule - and the row now prints the ratio it is judged on.
    checks.add(_deflectionRow(base: base, d: d));

    // ---- Shear in the flight ----------------------------------------------
    // The clause the code has for a slab's shear (4-2-2-1-3 on printed 4-19) [[tag:page-from-register:4-19]]
    // and the section it is taken at (4-2-2-1-1 on printed 4-17) are read; what [[tag:page-from-register:4-17]]
    // the code does not have is a clause for an inclined member. The assumptions that fills
    // are printed on the row with the numbers, not kept in the module, so a
    // reader can object to the one he disagrees with. The verdict is one of
    // three: PASS, FAIL with the waist that would pass, or NOT CALCULATED with
    // the input that is missing.
    final shear = stairShearCheck(
      wuKnm2: d.factoredKnm2,
      spanM: d.spanM,
      slopeDeg: math.atan(base.riserMm / base.goingMm) * 180 / math.pi,
      designThicknessMm: d.designThicknessMm,
      coverMm: base.coverMm!,
      barMm: base.barMm,
      fcu: base.fcu,
      cantilever: base.restraint == StairRestraint.cantilever,
    );
    checks.add(
      StairCheck(
        name: tpl('Shear in the flight', 'القص في الرحلة', const []),
        passes: shear.passes,
        detail: shear.reason.isEmpty
            ? '${shear.verdict}. ${stairShearAssumptionsText()}'
            : '${shear.verdict}. ${shear.reason}',
        source:
            '4-2-2-1-3 on printed 4-19 (PDF 99): a section is designed for '
            'shear on its concrete alone while q_u does not exceed '
            'q_cu = 0.16 sqrt(f_cu/gamma_c), Eq [4-29]. 4-2-2-1-1 on printed '
            '4-17 (PDF 97): the critical section is d/2 from the face of the '
            'support. No clause covers an inclined member: the four assumptions '
            'in the line are this app\'s, not the code\'s',
        tag: StairTag.codeVerified,
      ),
    ); // [[tag:page-from-register:4-19]] [[tag:page-from-register:4-17]]
    checks.addAll(sawChecks);
    // The rise the risers make against the rise the building asks for. Inside
    // the space solver the two are equal by construction, so this row passes
    // silently on an ordinary stair - and that is what makes it worth having:
    // the moment something is added that the solver does not know about, the
    // row says the stair lands at the wrong level instead of the drawing
    // printing a number nobody added up.
    //
    // The drop is exactly that. It is on the stair, not on the space, so the
    // risers are chosen from the floor-to-floor alone and the flight lands one
    // drop short.
    final dropMm = base.dropMm ?? 0;
    final riseRequiredMm = space.storeyHeightMm! + dropMm;
    final riseMm = space.riseFromRisers;
    final riseShortMm = riseRequiredMm - riseMm;
    checks.add(
      StairCheck(
        name: tpl('Rise from the risers', 'ارتفاع القلبات', const []),
        passes: riseShortMm.abs() <= 1,
        detail: () {
          String iso(String v) => isArabic ? '\u2066$v\u2069' : v;
          final risers = '${space.risersTotal}';
          final each = '${space.riserMm.toStringAsFixed(1)} mm';
          final rise = '${riseMm.toStringAsFixed(0)} mm';
          final floor = '${space.storeyHeightMm!.toStringAsFixed(0)} mm';
          final drop = dropMm == 0
              ? ''
              : (isArabic
                    ? ' زائد هبوط ${iso('${dropMm.toStringAsFixed(0)} mm')}'
                    : ' plus a ${dropMm.toStringAsFixed(0)} mm drop');
          if (riseShortMm.abs() <= 1) {
            return tpl(
              'PASS  {0} risers of {1} rise {2}, against a floor to floor of '
                  '{3}{4}',
              'عدى — {0} قائمة بارتفاع {1} تساوي {2}، مقابل أرضي لسقف {3}{4}',
              [iso(risers), iso(each), iso(rise), iso(floor), drop],
            );
          }
          final short = riseShortMm.abs().toStringAsFixed(0);
          return tpl(
            'FAIL  {0} risers of {1} rise {2}, against a floor to floor of '
                '{3}{4}: the stair lands {5} {6} the level. The risers are '
                'chosen from the floor to floor alone, and anything that adds to '
                'the rise has to be in that height.',
            'فشل — {0} قائمة بارتفاع {1} تساوي {2}، مقابل أرضي لسقف {3}{4}: '
                'السلم بيوصل {5} {6} المستوى. القلبات بتتختار من الأرضي للسقف '
                'لوحده، وأي حاجة بتزيد الارتفاع لازم تبقى في الارتفاع ده.',
            [
              iso(risers),
              iso(each),
              iso(rise),
              iso(floor),
              drop,
              iso('$short mm'),
              isArabic
                  ? (riseShortMm > 0 ? 'قبل' : 'بعد')
                  : (riseShortMm > 0 ? 'short' : 'past'),
            ],
          );
        }(),
        source: 'Art. 104 of the executive regulations of the Egyptian building law '
            '119/2008 (two matching published copies, not the Official Gazette): the '
            'riser and the number of risers come from the storey height; the '
            'sum is the level the stair must land on',
        // ARITHMETIC ONLY, like the other art. 104 rows: the 119/2008 text held
        // here came from two web sources and the article number is unconfirmed,
        // and the geometry rows refuse the CODE badge for that reason. This row
        // wore CODE for the same citation - a claim the app cannot back. What it
        // computes is a sum, and the requirement it is judged against is the
        // unconfirmed article.
        tag: StairTag.arithmeticOnly,
      ),
    );
    // The moment against what the section can carry at all. Below this the steel
    // area has no real solution, and a design that silently returned the
    // balanced section's steel would read as a designed stair.
    checks.add(
      StairCheck(
        name: tpl(
          'Section capacity in bending',
          'قدرة القطاع على العزم',
          const [],
        ),
        passes: !d.momentOverLimit,
        detail: tpl(
          d.momentOverLimit
              ? 'OVER LIMIT  M = {0} against the section\'s own limit of {1} '
                    'at {2}. The steel area has no real solution here: deepen '
                    'the waist until the limit is above the moment, and the row '
                    'calculates.'
              : 'PASS  M = {0} within the section\'s limit of {1} at {2}',
          d.momentOverLimit
              ? 'فوق الحد — العزم {0} مقابل حد القطاع نفسه {1} عند {2}. مساحة '
                    'الحديد هنا ملهاش حل حقيقي: زود سماكة القطاع لحد ما الحد '
                    'يبقى فوق العزم، والصف يحسب.'
              : 'عدى — العزم {0} جوه حد القطاع {1} عند {2}',
          [
            isArabic
                ? '\u2066${d.momentDesignKnmPerM.toStringAsFixed(1)} kN.m/m\u2069'
                : '${d.momentDesignKnmPerM.toStringAsFixed(1)} kN.m/m',
            isArabic
                ? '\u2066${d.momentCapacityKnmPerM.toStringAsFixed(1)} kN.m/m\u2069'
                : '${d.momentCapacityKnmPerM.toStringAsFixed(1)} kN.m/m',
            isArabic
                ? '\u2066d = ${d.effectiveDepthMm.toStringAsFixed(0)} mm\u2069'
                : 'd = ${d.effectiveDepthMm.toStringAsFixed(0)} mm',
          ],
        ),
        source: 'cl. 4-2-1-2-1, Eq [4-1] on printed 4-4 (PDF 84): '
            'M_u = (A_s f_y / gamma_s)(d - a/2), with the compression block '
            '0.67 f_cu / gamma_c of depth a = 0.8 c. The limit is this module\'s '
            'arithmetic on Eq [4-1] at a = d: d^2 >= 2 M / (f_cd b) is the most '
            'the section can reach, not a limit the code prints, and past it no '
            'area of steel makes the moment.',
        tag: StairTag.codeVerified,
      ),
    );
    if (!saw) {
      checks.add(
        StairCheck(
          name: tpl('Main steel provided against required', 'الحديد الرئيسي الموجود مقابل المطلوب', const []),
          passes: asMain + 1e-6 >= d.asRequired,
          value: '${asMain.toStringAsFixed(0)} mm²/m',
          limit: '${d.asRequired.toStringAsFixed(0)} mm²/m',
          detail: tpl(
            '{0} mm2/m provided, {1} mm2/m required',
            '{0} مم²/م موجود، و{1} مم²/م مطلوب',
            [
              isArabic ? '\u2066${asMain.toStringAsFixed(0)}\u2069' : '${asMain.toStringAsFixed(0)}',
              isArabic ? '\u2066${d.asRequired.toStringAsFixed(0)}\u2069' : '${d.asRequired.toStringAsFixed(0)}',
            ],
          ),
          // The one-way family, and the minimum inside it. The area above the
          // minimum is the flexural design, solved from Eq [4-1] of cl. 4-2-1-2-1
          // on printed 4-4 (PDF 84), which is read and recorded: A_s follows
          // from M = (A_s f_y / gamma_s)(d - a/2) with a = f_y A_s / (0.67 f_cu b).
          source:
              '6-2-1-2-3 item 1 on printed 6-6 and 6-7 (PDF 197, 198) for the '
              'minimum; the area above it is Eq [4-1] of 4-2-1-2-1 on printed '
              '4-4 (PDF 84), solved for A_s',
          tag: StairTag.codeVerified,
        ),
      );
      // Item 5 of 6-2-1-2-3 prints the rule the bar schedule already follows:
      // the bottom bars extended to the supports carry at least a third of the
      // positive steel at midspan. The bars that reach the supports are the
      // main bars themselves - S1 runs into the landing - so the row compares
      // the area the schedule places against the third, instead of inventing a
      // second group nobody builds.
      checks.add(
        StairCheck(
          name: tpl(
            'Bottom steel at the supports',
            'الحديد السفلي عند الركائز',
            const [],
          ),
          passes: asMain + 1e-6 >= d.bottomAtSupports,
          value: '${asMain.toStringAsFixed(0)} mm²/m',
          limit: '${d.bottomAtSupports.toStringAsFixed(0)} mm²/m',
          detail: tpl(
            '{0} mm2/m of bottom steel reaches the supports against {1} mm2/m '
                'required: a third of the {2} mm2/m positive steel at midspan',
            '{0} مم²/م حديد سفلي واصل للركائز مقابل {1} مم²/م مطلوب: ثلث '
                'الحديد الموجب {2} مم²/م في منتصف البحر',
            [
              isArabic
                  ? '\u2066${asMain.toStringAsFixed(0)}\u2069'
                  : '${asMain.toStringAsFixed(0)}',
              isArabic
                  ? '\u2066${d.bottomAtSupports.toStringAsFixed(0)}\u2069'
                  : '${d.bottomAtSupports.toStringAsFixed(0)}',
              isArabic
                  ? '\u2066${d.asRequired.toStringAsFixed(0)}\u2069'
                  : '${d.asRequired.toStringAsFixed(0)}',
            ],
          ),
          source:
              '6-2-1-2-3 item 5 on printed 6-7 (PDF 198): the area of the '
              'bottom bars extended to the supports is not less than a third '
              'of the positive steel used at midspan',
          tag: StairTag.codeVerified,
        ),
      );
      checks.add(
        StairCheck(
          name: tpl('Main bar spacing', 'تباعد الحديد الرئيسي', const []),
          passes: spacingMain <= 200 + 1e-6,
          value: '${spacingMain.toStringAsFixed(0)} mm',
          limit: '200 mm',
          atMost: true,
          detail: tpl(
            '{0} mm c/c against {1} mm',
            '{0} مم تباعد، والحد {1} مم',
            [
              isArabic
                  ? '\u2066${spacingMain.toStringAsFixed(0)}\u2069'
                  : '${spacingMain.toStringAsFixed(0)}',
              isArabic ? '\u2066200\u2069' : '200',
            ],
          ),
          source:
              '6-2-1-2-3 item 4 on printed 6-7 (PDF 198): the greatest spacing '
              'of the main bars in the moment regions is 200 mm',
          tag: StairTag.codeVerified,
        ),
      );
      checks.add(
        StairCheck(
          name: tpl(
            'Hogging steel provided against required',
            'حديد الوش العلوي الموجود مقابل المطلوب',
            const [],
          ),
          passes: _areaFor(base.barMm, spacingTop) + 1e-6 >= asTop,
          value: '${_areaFor(base.barMm, spacingTop).toStringAsFixed(0)} mm²/m',
          limit: '${asTop.toStringAsFixed(0)} mm²/m',
          detail: tpl(
            '{0} mm2/m provided, {1} mm2/m required at the top',
            '{0} مم²/م موجود، و{1} مم²/م مطلوب في الوش العلوي',
            [
              isArabic
                  ? '\u2066${_areaFor(base.barMm, spacingTop).toStringAsFixed(0)}\u2069'
                  : '${_areaFor(base.barMm, spacingTop).toStringAsFixed(0)}',
              isArabic
                  ? '\u2066${asTop.toStringAsFixed(0)}\u2069'
                  : '${asTop.toStringAsFixed(0)}',
            ],
          ),
          // A third of the main steel for the top face is this app's choice.
          // Item 5 of 6-2-1-2-3 prints a third for the BOTTOM bars extended to
          // the supports, and borrowing it for the top face would be a citation
          // that says something the page does not.
          source:
              'this app: the top steel over the support is taken as a third of '
              'the main steel. Item 5 of 6-2-1-2-3 on printed 6-7 (PDF 198) sets '
              'a third for the bottom bars at the supports, not for the top '
              'face',
        ),
      );
      checks.add(
        StairCheck(
          name: tpl('Distribution steel', 'حديد التوزيع', const []),
          passes: _areaFor(distDia, spacingDist) + 1e-6 >= asDist,
          value: '${_areaFor(distDia, spacingDist).toStringAsFixed(0)} mm²/m',
          limit: '${asDist.toStringAsFixed(0)} mm²/m',
          detail: tpl(
            '{0} mm2/m provided, {1} mm2/m required',
            '{0} مم²/م موجود، و{1} مم²/م مطلوب',
            [
              isArabic ? '\u2066${_areaFor(distDia, spacingDist).toStringAsFixed(0)}\u2069' : '${_areaFor(distDia, spacingDist).toStringAsFixed(0)}',
              isArabic ? '\u2066${asDist.toStringAsFixed(0)}\u2069' : '${asDist.toStringAsFixed(0)}',
            ],
          ),
          source:
              '6-2-1-2-3 item 7 on printed 6-7 (PDF 198): not less than a fifth '
              'of the main steel, and not fewer than four bars a metre - this '
              'app floors the count at five and says so',
          tag: StairTag.codeVerified,
        ),
      );
    }

    checks.add(
      StairCheck(
        name: tpl(
          'Clear height between stacked flights',
          'الارتفاع الصافي بين القلبات',
          const [],
        ),
        passes: clearance + 1e-6 >= StairRules.headroomMin.value,
        value: '${clearance.toStringAsFixed(0)} mm',
        limit: '${StairRules.headroomMin.value.round()} mm',
        detail: tpl(
          '{0} of clear height against the {1} the building code asks',
          '{0} ارتفاع صافي مقابل {1} اللي كود المباني بيطلبها',
          [
            isArabic
                ? '\u2066${clearance.toStringAsFixed(0)} mm\u2069'
                : '${clearance.toStringAsFixed(0)} mm',
            isArabic
                ? '\u2066${StairRules.headroomMin.value.round()} mm\u2069'
                : '${StairRules.headroomMin.value.round()} mm',
          ],
        ),
        // The limit is the building law's 2100 mm and the value is this app's
        // measurement of the gap, and neither of them is an ECP 203 clause: the
        // badge stays ARITHMETIC ONLY and the row says which code the limit is
        // from and that it is not the approved basis.
        source:
            '${StairRules.buildingCode}: '
            '${StairRules.headroomMin.value.round()} mm clear. Not the approved '
            'basis: ECP 203-2025 has no stair clause.',
      ),
    );
    checks.add(
      StairCheck(
        name: tpl(
          'Landing top steel over the flight edge',
          'حديد الوش العلوي للبسطة فوق وش الرحلة',
          const [],
        ),
        passes: _areaFor(base.barMm, spacingLandingTop) + 1e-6 >= asLandingTop,
        value:
            '${_areaFor(base.barMm, spacingLandingTop).toStringAsFixed(0)} mm²/m',
        limit: '${asLandingTop.toStringAsFixed(0)} mm²/m',
        detail: tpl(
          '{0} mm2/m provided, {1} mm2/m required at the top of the landing '
              'edge',
          '{0} مم²/م موجود، و{1} مم²/م مطلوب في وش البسطة العلوي',
          [
            isArabic
                ? '\u2066${_areaFor(base.barMm, spacingLandingTop).toStringAsFixed(0)}\u2069'
                : '${_areaFor(base.barMm, spacingLandingTop).toStringAsFixed(0)}',
            isArabic
                ? '\u2066${asLandingTop.toStringAsFixed(0)}\u2069'
                : '${asLandingTop.toStringAsFixed(0)}',
          ],
        ),
        source:
            'engineering judgement: the landing edge is a support, so the '
            'moment there is negative',
      ),
    );
    // The landing's bars reach the beam or the wall that carries it: Ld is
    // developed from the support face, so the bearing plus the support's own
    // width is the length the check judges, and a bar that cannot develop there
    // needs a hook or a wider support.
    //
    // That width is the project's, never this module's. It used to be
    // `const supportWidth = 350.0` right here: a number no table asked for and
    // no model gave. At bearing 200 it made the available anchorage 550 mm
    // instead of the 450 a 250 mm beam gives, which is the whole difference
    // between the pass this printed and the failure that is really there. An
    // unstated width now fails the check and says which number is missing.
    const hookAngleDeg = 90.0;
    final ldHooked = developmentLengthMm(
      phiMm: base.barMm,
      fy: base.fy!,
      fcu: base.fcu!,
      surface: BarSurface.deformed,
      end: BarEnd.hookU,
      position: BarPosition.other,
    );
    // Which of the three rules sets that number, printed beside it. The one
    // that governs moves with the grade - at fcu 30 and 35 the floor of item ج
    // on 4-51 governs, at 25 table 4-9 does - so a total printed alone is a
    // number a reader cannot check against his own page.
    final hookParts = ldBreakdownMm(
      phiMm: base.barMm,
      fy: base.fy!,
      fcu: base.fcu!,
      end: BarEnd.hookU,
    );
    // Each of the three rules with its own number, and the inputs they were
    // taken at, so the line can be reproduced on the page: phi, f_y and f_cu.
    // Table 4-9 has no column above f_y 500 (printed 4-53 sends that steel to
    // Eq 4-66), and then the line says so instead of printing a zero.
    //
    // Every one of these is a pair now. The line names the item of 4-51 that
    // the floor comes from, and that item is written ج on the page: an Arabic
    // letter inside an English sentence is the leak the row guard refuses, so
    // the English half says item c and the Arabic half says بند ج.
    final tablePart = hookParts.table == null
        ? tpl(
            'table 4-9 has no column at f_y {0} (the page sends it to '
                'Eq 4-66)',
            'جدول 4-9 مفيهوش عمود عند f_y {0} (الصفحة بتحوله لمعادلة 4-66)',
            [
              isArabic
                  ? '\u2066${base.fy!.toStringAsFixed(0)}\u2069'
                  : base.fy!.toStringAsFixed(0),
            ],
          )
        : tpl(
            'table 4-9 {0} mm',
            'جدول 4-9 فيه {0} ⁦mm⁩',
            [
              isArabic
                  ? '\u2066${hookParts.table!.toStringAsFixed(0)}\u2069'
                  : '${hookParts.table!.toStringAsFixed(0)}',
            ],
          );
    final hookRule = tpl(
      'L_d is the greater of three rules, and {0} governs: 40 phi = {1} mm '
          '(item c on 4-51), Eq 4-66 {2} mm, {3}, at phi {4} mm, f_y {5} and '
          'fcu {6}',
      'طول التثبيت ⁦L_d⁩ هو أكبر تلات قواعد، و{0} هي اللي بتحكم: 40 ⁦phi⁩ = {1} ⁦mm⁩ '
          '(بند ج في 4-51)، ومعادلة 4-66 {2} ⁦mm⁩، و{3}، عند ⁦phi⁩ {4} ⁦mm⁩ و ⁦f_y⁩ {5} '
          'و fcu {6}',
      [
        isArabic ? hookParts.governsAr : hookParts.governs,
        isArabic
            ? '\u2066${(40 * base.barMm).toStringAsFixed(0)}\u2069'
            : '${(40 * base.barMm).toStringAsFixed(0)}',
        isArabic
            ? '\u2066${hookParts.equation.toStringAsFixed(0)}\u2069'
            : '${hookParts.equation.toStringAsFixed(0)}',
        tablePart,
        isArabic
            ? '\u2066${base.barMm.toStringAsFixed(0)}\u2069'
            : base.barMm.toStringAsFixed(0),
        isArabic
            ? '\u2066${base.fy!.toStringAsFixed(0)}\u2069'
            : base.fy!.toStringAsFixed(0),
        isArabic
            ? '\u2066${base.fcu!.toStringAsFixed(0)}\u2069'
            : base.fcu!.toStringAsFixed(0),
      ],
    );
    final supportWidth = base.supportWidthMm;
    final availableIntoSupport = supportWidth == null
        ? null
        : base.bearingMm + supportWidth;
    // The inputs the length was taken at, on the line that prints it: a reader
    // with the page in hand has to be able to reproduce 780 mm, and phi, f_y and
    // f_cu are what it takes. Symbols and numbers only, so both halves of the
    // sentence can carry it without an English word inside the Arabic one.
    final ldInputs = tpl(
      'phi {0} mm, f_y {1}, fcu {2}',
      'phi {0} mm، f_y {1}، fcu {2}',
      [
        isArabic
            ? '\u2066${base.barMm.toStringAsFixed(0)}\u2069'
            : base.barMm.toStringAsFixed(0),
        isArabic
            ? '\u2066${base.fy!.toStringAsFixed(0)}\u2069'
            : base.fy!.toStringAsFixed(0),
        isArabic
            ? '\u2066${base.fcu!.toStringAsFixed(0)}\u2069'
            : base.fcu!.toStringAsFixed(0),
      ],
    );
    final fix = supportWidth == null
        ? null
        : _smallestFix(
            bearing: base.bearingMm,
            support: supportWidth,
            ldMm: ld,
            ldHookedMm: ldHooked,
          );
    String iso(String v) => isArabic ? '\u2066$v\u2069' : v;
    final deg = hookAngleDeg.toStringAsFixed(0);
    checks.add(
      StairCheck(
        name: tpl(
          'Landing bars anchored into their support',
          'تثبيت حديد البسطة في ركيزتها',
          const [],
        ),
        // The rule this row measures against was read at its printed page on
        // 29 December: Eq [4-66] for L_d on ص.٤-٥٠ (footer «٥٠-٤») and the
        // minimum in item ج on ص.٤-٥١ (footer «٤-٥١»), both at 800 dpi or more.
        // A row that measures against a clause read at its page is CODE-VERIFIED;
        // arithmetic only is for a number whose rule nobody opened.
        tag: StairTag.codeVerified,
        passes:
            availableIntoSupport != null &&
            availableIntoSupport + 1e-6 >= ldHooked,
        // No support width is no comparison: the row says so as NOT COMPUTED
        // rather than as a failure the reader would go and "fix" in the stair.
        unverified: availableIntoSupport == null,
        value: availableIntoSupport == null
            ? ''
            : '${availableIntoSupport.toStringAsFixed(0)} mm',
        limit: '${ldHooked.toStringAsFixed(0)} mm',
        detail: availableIntoSupport == null
            ? tpl(
                'the width of the support the landing sits on is not stated. '
                    'Ld runs from the support face: {0} straight, {1} with a '
                    '{2} deg hook, measured from the bearing ({3}) into the beam '
                    'or wall, at {4}. Enter that width in the project and the '
                    'check judges it.',
                'عرض الركيزة اللي البسطة قاعدة عليها مش مذكور. طول التثبيت ⁦Ld⁩ '
                    'بيتقاس من وش الركيزة: {0} مستقيم، و{1} بكسرة {2}°، من '
                    'التحمل ({3}) جوه الكمرة أو الحيطة، عند {4}. اكتب العرض ده '
                    'في المشروع والصف يحكم.',
                [
                  iso('${ld.toStringAsFixed(0)} mm'),
                  iso('${ldHooked.toStringAsFixed(0)} mm'),
                  iso(deg),
                  iso('${base.bearingMm.toStringAsFixed(0)} mm'),
                  ldInputs,
                ],
              )
            : availableIntoSupport + 1e-6 >= ldHooked
            ? tpl(
                '{0} available (bearing {1} plus the support {2}), {3} needed '
                    'with a {4} deg hook ({5} straight), {6}',
                '{0} متاحة ({1} تحمل زائد {2} عرض الركيزة)، والمطلوب {3} '
                    'بكسرة {4}° ({5} مستقيم)، {6}',
                [
                  iso('${availableIntoSupport.toStringAsFixed(0)} mm'),
                  iso('${base.bearingMm.toStringAsFixed(0)} mm'),
                  iso('${supportWidth!.toStringAsFixed(0)} mm'),
                  iso('${ldHooked.toStringAsFixed(0)} mm'),
                  iso(deg),
                  iso('${ld.toStringAsFixed(0)} mm'),
                  ldInputs,
                ],
              )
            : tpl(
                '{0} available against {1} with a {2} deg hook ({3} straight): '
                    'short by {4}, {5}. The least that passes: {6} {7}',
                '{0} متاحة مقابل {1} بكسرة {2}° ({3} مستقيم): ناقص {4}، {5}. '
                    'وأقل حاجة تعدي: {6} {7}',
                [
                  iso('${availableIntoSupport.toStringAsFixed(0)} mm'),
                  iso('${ldHooked.toStringAsFixed(0)} mm'),
                  iso(deg),
                  iso('${ld.toStringAsFixed(0)} mm'),
                  iso('${(ldHooked - availableIntoSupport).toStringAsFixed(0)} mm'),
                  ldInputs,
                  isArabic ? fix!.ar : fix!.en,
                  hookRule,
                ],
              ),
        source:
            'Eq 4-66 (4-50): Ld is developed from the support face. '
            'gamma_s 1.15 · gamma_c 1.50 - ECP p.3-5, Eq 3-15',
      ),
    );
    if (landingBeamDesign != null) {
      checks.add(
        StairCheck(
          name: tpl('Landing beam carries the flights', 'كمرة البسطة شايلة القلبات', const []),
          passes: landingBeamDesign.passes,
          value:
              '\u2066M\u2069 ${landingBeamDesign.momentKnm.toStringAsFixed(1)} \u2066kN\u2069·\u2066m\u2069، '
              'V ${landingBeamDesign.shearKn.toStringAsFixed(1)} kN',
          limit: landingBeamDesign.section,
          qualitative: true,
          detail: landingBeamDesign.passes
              ? '${landingBeamDesign.section}, moment '
                    '${landingBeamDesign.momentKnm.toStringAsFixed(1)} kN.m and '
                    'shear ${landingBeamDesign.shearKn.toStringAsFixed(1)} kN '
                    'inside the section'
              : 'the section cannot carry what the flights put on it: moment '
                    '${landingBeamDesign.momentKnm.toStringAsFixed(1)} kN.m, '
                    'shear ${landingBeamDesign.shearKn.toStringAsFixed(1)} kN at '
                    '${landingBeamDesign.section}. Deepen the beam or shorten the '
                    'stair width it spans',
          // A page, not a function: `designBeam` is the name of the code
          // that runs, and an engineer reading a clause source is being told
          // where in the code the rule is, not which function in this app
          // calls it.
          source: tr('the beam design, ECP 203 ch.4'),
        ),
      );
    }
    // The landing's support is a question, not a fact the app can derive, and
    // it is asked earlier than this: an unstated support is in [StairInput
    // .missing], so the stair is refused by name before any mark is made. What
    // is left here is judging the answer a project gave.
    final support = base.landingSupportStated;
    // The beam at the landing level is not optional and it is not this app's
    // judgement: the reference lists it first among the four things a stair's
    // beam system carries, and says why - it must carry the stair's load even
    // where the flat slab beside it needs no beam of its own (reference pp.200,
    // 202). So an unstated support is a failure with a name, not an amber
    // "cannot tell": a stair landing on the slab alone is a stair whose edge is
    // carried by nothing.
    checks.add(
      StairCheck(
        name: tpl(
          'Beam at the landing level',
          'الكمرة عند منسوب البسطة',
          const [],
        ),
        passes:
            support == LandingSupport.beam || support == LandingSupport.wall,
        // A condition on a stated input, not a number: both cells hold the
        // thing stated and the thing the reference asks for.
        value: switch (support) {
          LandingSupport.notStated => 'مفيش ركيزة معلنة',
          LandingSupport.beam => 'كمرة',
          LandingSupport.wall => 'حيطة',
          LandingSupport.slabOnly => 'البلاطة لوحدها',
        },
        limit: 'كمرة أو حيطة',
        qualitative: true,
        detail: switch (support) {
          LandingSupport.notStated => tpl(
            'no support at the landing level is stated. It has to be a beam or '
                'a wall, even where the flat slab at that level carries no '
                'stair load. Say which one it is.',
            'مفيش ركيزة معلنة عند منسوب البسطة. لازم تبقى كمرة أو حيطة، حتى لو '
                'البلاطة المسطحة عند المنسوب ده مش شايلة حمل السلم. قول هي إيه.',
            const [],
          ),
          LandingSupport.beam => tpl(
            'a beam at the landing level: the landing edge is carried, and the '
                'flat slab at that level gets its beam even where it carries no '
                'stair load',
            'كمرة عند منسوب البسطة: وش البسطة متحمل، والبلاطة المسطحة عند '
                'المنسوب ده بتاخد كمرتها حتى لو مش شايلة حمل السلم',
            const [],
          ),
          LandingSupport.wall => tpl(
            'a wall at the landing level: the landing edge is carried on the '
                'wall, and no beam is needed there',
            'حيطة عند منسوب البسطة: وش البسطة متحمل على الحيطة، ومفيش كمرة '
                'مطلوبة هناك',
            const [],
          ),
          LandingSupport.slabOnly => tpl(
            'the slab alone: a landing slab cannot carry a flight, and the '
                'reference requires the beam at floor level even where the slab '
                'beside it carries nothing from the stair',
            'البلاطة لوحدها: بلاطة البسطة مش قادرة تشيل رحلة، والمرجع بيطلب كمرة '
                'عند منسوب الأرضية حتى لو البلاطة اللي جنبها مش شايلة حاجة من '
                'السلم',
            const [],
          ),
        },
        source:
            'Reference pp.200, 202: a beam at floor level carries the stair even '
            'where the flat slab beside it needs none. Practice - ECP 2025 has '
            'no stair chapter',
      ),
    );
    checks.add(
      StairCheck(
        name: tpl('Anchorage into the landing', 'التثبيت في البسطة', const []),
        passes: landing + 1e-6 >= ld,
        value: '${landing.toStringAsFixed(0)} mm',
        limit: '${ld.toStringAsFixed(0)} mm',
        detail: tpl(
          '{0} of landing available, {1} of Ld needed',
          'البسطة فيها {0} متاحة، والمطلوب {1} تثبيت \u2066(Ld)\u2069',
          [
            isArabic
                ? '\u2066${landing.toStringAsFixed(0)} mm\u2069'
                : '${landing.toStringAsFixed(0)} mm',
            isArabic
                ? '\u2066${ld.toStringAsFixed(0)} mm\u2069'
                : '${ld.toStringAsFixed(0)} mm',
          ],
        ),
        source:
            'Eq 4-66 (4-50), minimum item c (4-51). gamma_s 1.15 · gamma_c 1.50 '
            '- ECP p.3-5, Eq 3-15',
        tag: StairTag.codeVerified,
      ),
    );
    checks.add(
      StairCheck(
        name: tpl('Crank fits inside the waist', 'الكرانك جوه السماكة', const []),
        passes: crank.fits,
        value: '${depthNeeded.toStringAsFixed(0)} mm',
        limit: '${designT.toStringAsFixed(0)} mm',
        atMost: true,
        detail: tpl(
          '{0} needed with cover, bar and bend, {1} {2}',
          'محتاجين {0} بالغطاء والحديد والكسرة، و{2} {1}',
          [
            isArabic
                ? '\u2066${depthNeeded.toStringAsFixed(0)} mm\u2069'
                : '${depthNeeded.toStringAsFixed(0)} mm',
            isArabic
                ? '\u2066${designT.toStringAsFixed(0)} mm\u2069'
                : '${designT.toStringAsFixed(0)} mm',
            isArabic
                ? (saw ? 'سماكة القطاع' : 'السماكة')
                : (saw ? 'section' : 'waist'),
          ],
        ),
        source:
            'printed 4-52: D = 6 phi for a high-grade bar up to 25 mm, '
            '4 phi at a 240 grade, 8 phi from 25 mm',
        tag: StairTag.codeVerified,
      ),
    );

    // Item 8 of the one-way slab clause: the smallest main bar is 6 mm for a
    // straight bar and 8 mm for a bent one. A flight's main bar is bent at the
    // crank - that is what the crank row above measures - so the floor here is
    // 8 mm, and nothing refused a 6 mm cranked bar before this row.
    checks.add(
      StairCheck(
        name: tpl(
          'Main bar diameter against the minimum',
          'قطر الحديد الرئيسي مقابل الحد الأدنى',
          const [],
        ),
        passes: base.barMm + 1e-6 >= 8.0,
        value: '${base.barMm.toStringAsFixed(0)} mm',
        limit: '8 mm',
        detail: tpl(
          'the main bar is {0}, and a bent bar is not smaller than {1}: the '
              "flight's bar is bent at the crank",
          'الحديد الرئيسي {0}، والحديد المكسح مش أصغر من {1}: سيخ الرحلة '
              'متكسر عند الكرانك',
          [iso('${base.barMm.toStringAsFixed(0)} mm'), iso('8 mm')],
        ),
        source:
            '6-2-1-2-3 item 8 on printed 6-7 (PDF 198): the smallest main bar is '
            '6 mm straight and 8 mm bent',
        tag: StairTag.codeVerified,
      ),
    );

    // The drop: the bottom landing sits below the floor level and the main bars
    // turn down into it, so their anchorage there is VERTICAL and measured from
    // the face of the beam at the drop - the same rule the landing uses
    // horizontally.
    //
    // No drop entered is not a zero to divide by: it is the ordinary stair, and
    // the row says so in words so nobody reads a silent zero as a measurement.
    final drop = base.dropMm;
    if (drop == null || drop <= 0) {
      checks.add(
        StairCheck(
          name: tpl(
            'Drop at the bottom landing',
            'الهبوط عند البسطة السفلية',
            const [],
          ),
          passes: true,
          // Nothing to compare: the stair starts at floor level. Not a pass -
          // no comparison was made - so the tab says NOT APPLICABLE.
          notApplicable: true,
          detail: tpl(
            'no drop is entered: the first flight starts at floor level. If it '
                'starts below, enter the depth and this row checks the vertical '
                'anchorage into it.',
            'مفيش هبوط مذكور: أول رحلة بتبدأ عند منسوب الأرضية. لو بتبدأ تحته، '
                'اكتب العمق والصف ده يفحص التثبيت الرأسي فيه.',
            const [],
          ),
          source: 'the project: the drop is an architectural dimension',
        ),
      );
    } else {
      // The bar turns down 90 degrees, so it develops in 0.75 Ld (table 4-7 on
      // printed 4-52), and the floor of item ج (40 phi or 300, printed 4-51)
      // still applies.
      final verticalMm = drop - base.coverMm!;
      final fits = verticalMm + 1e-6 >= ldHooked;
      // The least change that passes, in the same model the check judges: the
      // drop that just covers the hooked length, and the largest standard bar
      // that develops in what is there.
      final dropNeeded = ldHooked + base.coverMm!;
      final barFits = base.barMm * verticalMm / ldHooked;
      final smallerBar = [
        20.0,
        16.0,
        12.0,
        10.0,
        8.0,
      ].where((d) => d < base.barMm && d <= barFits).fold<double>(0, math.max);
      checks.add(
        StairCheck(
          name: tpl('Anchorage in the drop', 'التثبيت في الهبوط', const []),
          passes: fits,
          value: '${verticalMm.toStringAsFixed(0)} mm',
          limit: '${ldHooked.toStringAsFixed(0)} mm',
          detail: fits
              ? tpl(
                  '{0} of vertical anchorage in the {1} drop (less the cover), '
                      '{2} needed with a 90 deg bend ({3} straight)',
                  '{0} تثبيت رأسي في هبوط {1} (بعد الغطاء)، والمطلوب {2} بكسرة '
                      '90° ({3} مستقيم)',
                  [
                    iso('${verticalMm.toStringAsFixed(0)} mm'),
                    iso('${drop.toStringAsFixed(0)} mm'),
                    iso('${ldHooked.toStringAsFixed(0)} mm'),
                    iso('${ld.toStringAsFixed(0)} mm'),
                  ],
                )
              : tpl(
                  '{0} of vertical anchorage in the {1} drop against {2} with a '
                      '90 deg bend ({3} straight): short by {4}. What passes: a '
                      'drop of {5}, or a smaller bar ({6} would develop in what '
                      'is there) - and a smaller bar re-runs the steel design, '
                      'it is not a free pass.',
                  '{0} تثبيت رأسي في هبوط {1} مقابل {2} بكسرة 90° ({3} مستقيم): '
                      'ناقص {4}. واللي بيعدي: هبوط {5}، أو قطر أصغر ({6} بيتحقق '
                      'في اللي موجود) — والقطر الأصغر بيعيد حساب الحديد، مش '
                      'حل ببلاش.',
                  [
                    iso('${verticalMm.toStringAsFixed(0)} mm'),
                    iso('${drop.toStringAsFixed(0)} mm'),
                    iso('${ldHooked.toStringAsFixed(0)} mm'),
                    iso('${ld.toStringAsFixed(0)} mm'),
                    iso('${(ldHooked - verticalMm).toStringAsFixed(0)} mm'),
                    iso('${dropNeeded.toStringAsFixed(0)} mm'),
                    smallerBar > 0
                        ? iso('${smallerBar.toStringAsFixed(0)} mm')
                        : tpl('no standard size', 'مفيش قطر قياسي', const []),
                  ],
                ),
          source:
              'Eq 4-66 (4-50) with the 90 deg factor of table 4-7 (4-52), '
              'measured from the face of the beam at the drop; the minimum of '
              'item c (4-51) still applies',
          tag: StairTag.codeVerified,
        ),
      );
    }

    final total = marks.fold<double>(0, (s, m) => s + m.massKg);

    return StairDetail(
      space: space,
      restraint: base.restraint,
      flights: flights,
      marks: marks,
      checks: checks,
      crank: crank,
      ldMm: ld,
      ldHookedMm: ldHooked,
      bearingMm: base.bearingMm,
      supportMm: 0,
      supportWidthMm: supportWidth,
      hookAngleDeg: hookAngleDeg,
      availableMm: availableIntoSupport ?? 0,
      totalMassKg: total,
      landingMm: landing,
      waistMm: designT,
      designThicknessMm: base.designThicknessMm,
      type: base.type,
      toothNoseMm: base.toothNoseMm,
      toothRiserMm: base.toothRiserMm,
      coverMm: base.coverMm!,
      barDiaMm: base.barMm,
      clearanceMm: clearance,
      landingBeamDesign: landingBeamDesign,
      notes: [
        'The 2025 print has no stair clause. The flight is designed as a '
            'one-way solid slab under 6-2-1-1-1, 6-2-1-2 and 6-2-1-3, and the '
            'drawing says so where a reader will look for a clause.',
        'The main bar is cranked at the bottom kink: '
            '${space.slopeDeg.toStringAsFixed(1)} degrees, a 4 phi bend, with '
            'Ld = ${ld.toStringAsFixed(0)} mm into the bottom landing. At the '
            'top the bar turns at the SOFFIT kink and runs horizontal in the '
            'landing, with Ld = ${ld.toStringAsFixed(0)} mm measured '
            'HORIZONTALLY from the support face: carried on up the slope it '
            'would rise ${(ld * math.sin(theta)).round()} mm against a '
            '${base.thicknessMm.round()} mm landing and leave the concrete. '
            'The kink it is never bent at is the one at the top face, which is '
            'concave: a bend there throws its thrust away from the corner and '
            'spalls the cover, so S1A, the landing bar, crosses it straight. '
            'The cranks are practice, the anchorage is Eq 4-66.',
        'The landing bottom bars are anchored into their support with a '
            '${hookAngleDeg.toStringAsFixed(0)} deg hook: '
            '${ldHooked.toStringAsFixed(0)} mm of anchorage needed against '
            '${availableIntoSupport == null ? 'a support width the project has not stated' : '${availableIntoSupport.toStringAsFixed(0)} mm available (bearing ${base.bearingMm.toStringAsFixed(0)} plus a ${supportWidth!.toStringAsFixed(0)} mm support)'}. '
            'Without the hook the same bar needs ${ld.toStringAsFixed(0)} mm. '
            'Ld is developed from the support face, Eq 4-66 (4-50); the hook '
            'factor 0.75 is table 4-7.',
        // The code's own list of seismic-resisting elements, read at printed
        // 6-78 (PDF 269), 6-8-1-1: a beam, a column, a frame, a shear wall. A
        // stair is none of them, and nothing in 6-8 gives a stair a design
        // force. Saying nothing would read as "checked"; this says what is not
        // checked and what the code's silence means for the detailing.
        'SEISMIC: the stair is not checked for seismic action. ECP 6-8-1-1 on '
            'printed 6-78 defines the seismic-resisting elements as beams, '
            'columns, frames and shear walls, and a stair is none of them; no '
            'clause in 6-8 gives a stair a design force. This model details the '
            'flight as a slab spanning between landings, with no tie into the '
            'lateral system. If the stair has to act as part of that system, or '
            'has to be separated from it by a movement joint, neither is '
            'designed here.',
        'WARNING: The reference notes allow riser 180 mm and going 260 mm '
            '(p. 3), and a flight width of 1200 mm (p. 4). Both are outside '
            'BC 119/2008, so a stair built to those notes alone is not '
            'compliant. The checks above stop it. A 1200 mm flight passes up '
            'to four units on the floor and fails above that, where the code '
            'asks more than 1200.',
        'The steel over each support is at the top face, because the moment '
            'there is negative: S2. The workbook row that reads a third of the '
            'midspan steel over the support is the bottom bars continuing past '
            'the support, and S1 already carries them over both supports and '
            'anchors them Ld into each landing, so that row is satisfied by S1 '
            'and is not a second mark.',
      ],
    );
  }

  /// The least clear height between two flights that share a column.
  ///
  /// Flights alternate columns, so flight 1 and flight 3 are stacked. The
  /// soffit of the upper one, one waist below its own nosing line, against the
  /// nosing line of the lower one: that difference is what a head passes
  /// through, and the building code asks 2.10 m. With two flights nothing is
  /// stacked and the number is the storey's own headroom.
  static double stackedClearance(
    List<StairFlight> flights,
    StairInput base,
    StairSpaceResult space,
  ) {
    if (flights.length < 3) return space.headroomMm;
    final lower = flights[0];
    final upper = flights[2];
    final drop =
        base.thicknessMm / math.cos(upper.design.thetaDeg * math.pi / 180);
    final riser = space.riserMm;
    // Flight 3 starts one storey above flight 1, which is the whole rise.
    final startOfThird = space.riseMm - upper.risers * riser;
    var least = double.infinity;
    const steps = 40;
    for (var k = 0; k <= steps; k++) {
      final x = math.min(lower.spanMm, upper.spanMm) * k / steps;
      final lowerTop = x / lower.spanMm * (lower.risers * riser);
      final upperBottom =
          startOfThird + x / upper.spanMm * (upper.risers * riser);
      least = math.min(least, upperBottom - drop - lowerTop);
    }
    return least;
  }

  /// The steel a saw-tooth flight is built with, in its own five marks.
  ///
  /// The saw-tooth is not a waist slab with another weight rule. Its soffit
  /// falls to t2 at every riser, so its section is t_av = (t1 + t2) / 2, its
  /// main steel is counted per step rather than per metre, and every riser gets
  /// a pair of hangers holding the tooth. ECP 203-2025 has no stair clause at
  /// all: the areas come from the slab clauses the app designs the flight with,
  /// the counts and the 5 phi 8/m distribution come from the reference (pp.184,
  /// 187), and each row below says which of the two it is.
  static ({
    List<StairBarMark> marks,
    double asMain,
    double spacingMain,
    double asTop,
    double spacingTop,
    double asDist,
    double distDia,
    double spacingDist,
    List<StairCheck> checks,
  })
  _sawToothSteel({
    required StairInput base,
    required StairSpaceResult space,
    required StairResult design,
    required double ldMm,
    required double bendProjectionMm,
    required double landingMm,
    required StairResult landingDesign,
    required int flightCount,
  }) {
    final marks = <StairBarMark>[];
    final checks = <StairCheck>[];
    final designT = base.designThicknessMm;
    final goingM = space.treadMm / 1000;
    final barArea = math.pi * base.barMm * base.barMm / 4;
    final flightWidth = base.flightWidthM * 1000;
    final theta = math.atan2(space.riserMm, space.treadMm);
    final inclined = space.flightRunMm / math.cos(theta);
    final leg = math.min(ldMm, landingMm);

    // ---- T1: the main bars, two per step ---------------------------------
    // The reference counts two bars for every step, spread over the going, so
    // the spacing is half a going. The area that gives is compared against the
    // per-step area the engine computed for the same moment - one strip of one
    // going wide - so the count and the design judge the same strip.
    final asMain = 2 * barArea / goingM;
    final spacingMain = space.treadMm / 2;
    final mainCount = (flightWidth / spacingMain).ceil() + 1;
    // The same rule as S1, on the same bar shape: the legs run to the turns
    // the bar actually makes, not to the support face, and both bend
    // allowances come off the sum. A leg measured from the face puts the
    // inclined run above the landing soffit, which is a bar nobody can build.
    //
    // The bend radius is recovered from the projection the caller computed
    // from it, so the two cannot drift apart, and the printed line is the
    // evidence: every term is printed and the cut is the sum of the printed
    // terms, not a second computation that happens to be nearby.
    final bendRadius = bendProjectionMm / math.tan(theta / 2);
    final turnInset =
        (designT - (base.coverMm! + base.barMm / 2)) *
        (1 / math.cos(theta) - 1) /
        math.tan(theta);
    final legToTurn = leg + turnInset;
    final inclinedBetweenTurns = inclined - 2 * turnInset / math.cos(theta);
    final bendAllowance = 2 * (2 * bendProjectionMm - bendRadius * theta);
    final t1PrintedLegs = <double>[
      for (final v in [legToTurn, inclinedBetweenTurns, legToTurn])
        double.parse(v.toStringAsFixed(1)),
    ];
    final t1PrintedBend = double.parse(bendAllowance.toStringAsFixed(2));
    final t1Length =
        t1PrintedLegs[0] + t1PrintedLegs[1] + t1PrintedLegs[2] - t1PrintedBend;
    marks.add(
      StairBarMark(
        mark: 'T1',
        role: 'main bars, two per step, along the slope, into both landings',
        diameterMm: base.barMm,
        spacingMm: spacingMain,
        count: mainCount * flightCount,
        cutLengthMm: t1Length,
        shape: 'two cranks',
        position: 'bottom',
        areaPerMetre: asMain,
        source:
            'two bars per step, reference p.184; the area is the per-step '
            'moment of 6-2-1-2-1 to 6-2-1-2-3; Ld Eq 4-66 (4-50)',
        lengthBreakdown:
            '${t1PrintedLegs[0].toStringAsFixed(1)} + '
            '${t1PrintedLegs[1].toStringAsFixed(1)} + '
            '${t1PrintedLegs[2].toStringAsFixed(1)} '
            '- bend ${t1PrintedBend.toStringAsFixed(2)} = '
            '${t1Length.toStringAsFixed(1)}',
      ),
    );

    // ---- T2: top steel over each support ---------------------------------
    final asTop = math.max(asMain / 3, design.asMinPerMetreMm2);
    final spacingTop = _spacingFor(base.barMm, asTop, capMm: 200);
    final topCount = (flightWidth / spacingTop).ceil() + 1;
    final topLength =
        space.flightRunMm / 4 + landingMm / 4 + 2 * bendProjectionMm;
    marks.add(
      StairBarMark(
        mark: 'T2',
        role: 'top over the support, both ends',
        diameterMm: base.barMm,
        spacingMm: spacingTop,
        count: topCount * 2 * flightCount,
        cutLengthMm: topLength,
        shape: 'straight',
        position: 'top',
        areaPerMetre: _areaFor(base.barMm, spacingTop),
        source:
            'As/3 at the top face: engineering judgement for partial restraint, '
            'not a clause; L/4 each side, practice',
      ),
    );

    // ---- T3: distribution, across the flight ------------------------------
    // 5 phi 8 a metre is the reference's rule and it is a practice number: the
    // code's minimum for the section is the percentage item 1 of 6-2-1-2-3
    // prints at this f_cu and f_y, on t_av, and it passes five bars once t_av is
    // over 168 mm at f_cu = 30. Both are printed and the greater is used. The
    // percentage comes from slabMinPct, not from a copy of it here: the copy
    // this line used to hold said 0.0015 at every grade.
    final fivePhiEight = 5 * math.pi * 8 * 8 / 4;
    // The grade and the steel grade are the project's, and the refusal at the
    // top of this function returns before this line when either is missing. It
    // used to read `?? 25` and `?? 400` here, and that is the worst kind of
    // fallback: C25 and 400 MPa look like the project's own choice and print
    // with the same certainty as a number somebody entered. A fallback that
    // cannot run is still read by the next person as one that can, so it is a
    // named refusal instead.
    final fcuGrade = base.fcu;
    final fyGrade = base.fy;
    if (fcuGrade == null || fyGrade == null) {
      throw StateError(
        'the distribution steel reached the code minimum with no grade: '
        'missing ${base.missing.join(', ')}. The refusal at the top of this '
        'function should have returned before this line.',
      );
    }
    final minPct = slabMinPct(fcuGrade, fyGrade);
    final codeMin = minPct * 1000 * designT;
    final asDist = math.max(fivePhiEight, codeMin);
    // 8 mm distribution bars: the guide's distribution step (STAIR-13) names
    // them and cites items 4 and 7 of 6-2-1-3, so this is a named number and
    // not one this module chose. The area above it is the greater of five such
    // bars per metre and the code minimum.
    const distDia = 8.0;
    final spacingDist = _spacingFor(distDia, asDist, capMm: 200);
    final distCount = (space.flightRunMm / spacingDist).ceil() + 1;
    marks.add(
      StairBarMark(
        mark: 'T3',
        role: 'distribution, across the flight',
        diameterMm: distDia,
        spacingMm: spacingDist,
        count: distCount * flightCount,
        cutLengthMm: flightWidth,
        shape: 'distribution',
        position: 'bottom',
        areaPerMetre: _areaFor(distDia, spacingDist),
        source:
            '5 phi 8 per metre, reference p.184 (practice); the greater of it '
            'and ${(minPct * 100).toStringAsFixed(3)}% b t_av, item 1 of '
            '6-2-1-2-3',
      ),
    );

    // ---- T4: the hangers, two at every riser ------------------------------
    // The tooth hangs from the bar over it: without a hanger the riser face is
    // held by nothing but the concrete's own bond.
    // 10 mm hangers, two per step: named in the guide's saw-tooth step
    // (STAIR-17), which prints 'two bars per step, hangers 2 x 10 mm,
    // distribution 5 x 8 mm per metre' from the reference's own section.
    const hangerDia = 10.0;
    final hangerArea = 2 * math.pi * hangerDia * hangerDia / 4;
    final hangerLength = designT - 2 * base.coverMm!;
    marks.add(
      StairBarMark(
        mark: 'T4',
        role: 'hanger at each riser, two per step',
        diameterMm: hangerDia,
        spacingMm: space.treadMm,
        count: 2 * space.risersTotal,
        cutLengthMm: hangerLength,
        shape: 'hanger',
        position: 'bottom',
        areaPerMetre: hangerArea / goingM,
        source: tr('2 phi 10 per step, reference p.187 (practice)'),
      ),
    );

    // ---- T5: the landing's own bars ---------------------------------------
    final spacingLanding = _spacingFor(
      base.barMm,
      landingDesign.asProvided,
      capMm: 200,
    );
    final landingBars = (landingMm / spacingLanding).ceil() + 1;
    marks.add(
      StairBarMark(
        mark: 'T5',
        role: 'landing bottom, both ways',
        diameterMm: base.barMm,
        spacingMm: spacingLanding,
        count: landingBars * 2 * flightCount,
        cutLengthMm: landingMm + 2 * base.bearingMm,
        shape: 'straight',
        position: 'bottom',
        areaPerMetre: _areaFor(base.barMm, spacingLanding),
        source: tr(
          'one-way slab design on the landing span, 6-2-1-2-1 to 6-2-1-2-3',
        ),
      ),
    );

    // ---- the checks that only a saw-tooth has -----------------------------
    checks.add(
      StairCheck(
        name: tpl('Main steel per step', 'الحديد الرئيسي لكل درجة', const []),
        passes: 2 * barArea + 1e-6 >= design.asPerStepMm2,
        detail:
            '2 x ${base.barMm.round()} = ${(2 * barArea).toStringAsFixed(0)} '
            'mm2 for one step, ${design.asPerStepMm2.toStringAsFixed(0)} mm2 '
            'required for a step '
            '${space.treadMm.round()} mm wide',
        source:
            'two bars per step, reference p.184; the per-step moment is the '
            'engine\'s, 6-2-1-2-1 to 6-2-1-2-3',
      ),
    );
    checks.add(
      StairCheck(
        name: tpl('Distribution steel, saw-tooth', 'حديد التوزيع في السلم المسنن', const []),
        passes: _areaFor(distDia, spacingDist) + 1e-6 >= asDist,
        detail:
            '${_areaFor(distDia, spacingDist).toStringAsFixed(0)} mm2/m '
            'provided against the greater of '
            '${fivePhiEight.toStringAsFixed(0)} mm2/m (5 phi 8/m, reference '
            'p.184) and ${codeMin.toStringAsFixed(0)} mm2/m '
            '(${(minPct * 100).toStringAsFixed(3)}% b t_av at t_av '
            '${designT.toStringAsFixed(0)} mm)',
        source:
            '${(minPct * 100).toStringAsFixed(3)}% b t_av, item 1 of 6-2-1-2-3; '
            '5 phi 8/m is the reference\'s practice',
        tag: StairTag.codeVerified,
      ),
    );
    checks.add(
      StairCheck(
        name: tpl('Hangers at the risers', 'المعلقات عند القوائم', const []),
        passes: hangerArea + 1e-6 >= 0.10 * design.asPerStepMm2,
        detail:
            '2 phi ${hangerDia.round()} = ${hangerArea.toStringAsFixed(0)} '
            'mm2 against ${(0.10 * design.asPerStepMm2).toStringAsFixed(0)} mm2 '
            '(a tenth of the step\'s main steel)',
        source: tr('2 phi 10 per step, reference p.187 (practice)'),
      ),
    );
    final hangerBend = bendDiameterFor(phiMm: hangerDia, fy: base.fy!);
    final hangerDepth = base.coverMm! + hangerDia + hangerBend;
    checks.add(
      StairCheck(
        name: tpl('Hanger bend fits inside the tooth', 'ثنية المعلق جوه السن', const []),
        passes: hangerDepth + 1e-6 <= designT,
        detail:
            '${hangerDepth.toStringAsFixed(0)} mm needed with cover, bar and a '
            '${hangerBend.toStringAsFixed(0)} mm bend, t_av '
            '${designT.toStringAsFixed(0)} mm',
        source: 'printed 4-52: D = 6 phi for a high-grade bar up to 25 mm',
      ),
    );
    checks.add(
      StairCheck(
        name: tpl('The tooth is thickest at the riser', 'السن أتخن عند القائمة', const []),
        // With no tooth entered this read 0 + 1e-6 >= 0 and passed: a check
        // satisfied by an absent input. A missing value is a refusal by name.
        passes:
            base.toothEntered && base.toothRiserMm! + 1e-6 >= base.toothNoseMm!,
        detail: base.toothEntered
            ? 't1 ${base.toothNoseMm!.toStringAsFixed(0)} mm at the nose, '
                  't2 ${base.toothRiserMm!.toStringAsFixed(0)} mm at the riser; '
                  'the soffit falls to the riser and returns to the nose, so t2 '
                  'is the deeper of the two'
            : 'the tooth is not entered: t1 at the nose and t2 at the riser are '
                  'both missing, so the check cannot be made',
        source: 'the geometry of a saw-tooth soffit',
      ),
    );

    return (
      marks: marks,
      asMain: asMain,
      spacingMain: spacingMain,
      asTop: asTop,
      spacingTop: spacingTop,
      asDist: asDist,
      distDia: distDia,
      spacingDist: spacingDist,
      checks: checks,
    );
  }

  static List<StairFlight> _designFlights(
    StairSpaceInput spaceInput,
    StairInput base,
    StairSpaceResult space,
  ) {
    // A cantilever is ONE flight: it is fixed at the floor and free at its other
    // end, so there is no landing to turn on and nothing to split it into. Its
    // length is the whole storey's run, and its waist follows from that length
    // (Lc/10), which is why a full-storey cantilever comes out thick: that is
    // the number the practice rule gives, printed rather than hidden by
    // splitting the flight in two.
    if (base.restraint == StairRestraint.cantilever) {
      final risers = math.max(2, space.totalRisers);
      final span = (risers - 1) * space.treadMm;
      var thickness = base.designThicknessMm;
      StairResult designFor(double t) => StairEngine.run(
        base.copyWith(
          goingMm: space.treadMm,
          riserMm: space.riserMm,
          goingsPerFlight: risers - 1,
          centrelineMm: span,
          thicknessMm: t,
        ),
      );
      var design = designFor(thickness);
      final entered = thickness;
      if (base.type != StairType.sawTooth &&
          base.thicknessMode == StairThicknessMode.auto &&
          design.minThicknessMm > thickness) {
        thickness = design.minThicknessMm.ceilToDouble();
        design = designFor(thickness);
      }
      return [
        StairFlight(
          index: 1,
          risers: risers,
          spanMm: span,
          design: design,
          isWorst: true,
          thicknessMm: thickness,
          thicknessRaisedFromMm: thickness > entered ? entered : null,
        ),
      ];
    }
    final spans = <double>[];
    if (space.layout == StairLayout.straight) {
      spans.add(space.flightRunMm);
    } else {
      for (final n in space.risersPerFlight) {
        spans.add((n - 1) * space.treadMm);
      }
    }
    // A stair that does not fit its opening has no flights in the space
    // result, but it still has risers and a going, and the screen has to be
    // able to show why it does not fit. One flight of the risers it needs is
    // the design that refusal is about; without this the screen throws instead
    // of printing the refusal.
    if (spans.isEmpty) {
      spans.add((math.max(1, space.totalRisers - 1)) * space.treadMm);
    }
    final worstSpan = spans.reduce(math.max);
    // One flight governs, even when two spans are equal: a badge on both says
    // nothing about which one the marks were cut for.
    var worstTaken = false;

    final out = <StairFlight>[];
    for (var k = 0; k < spans.length; k++) {
      final span = spans[k];
      final risers =
          space.layout == StairLayout.straight || space.risersPerFlight.isEmpty
          ? space.totalRisers
          : space.risersPerFlight[k];
      var thickness = base.designThicknessMm;
      StairResult designFor(double t) => StairEngine.run(
        base.copyWith(
          goingMm: space.treadMm,
          riserMm: space.riserMm,
          goingsPerFlight: math.max(1, risers - 1),
          centrelineMm: span + base.bearingMm,
          thicknessMm: t,
        ),
      );
      var design = designFor(thickness);
      final entered = thickness;
      // Auto: the flight gets the thickness it needs, never less than his. One
      // re-run is enough, because the minimum comes from the span, not from t.
      // Manual: nothing is replaced, and a waist under the minimum comes back
      // failing from the engine with the number it needs.
      if (base.type != StairType.sawTooth &&
          base.thicknessMode == StairThicknessMode.auto &&
          design.minThicknessMm > thickness) {
        thickness = design.minThicknessMm.ceilToDouble();
        design = designFor(thickness);
      }
      final governs = !worstTaken && (span - worstSpan).abs() < 1e-6;
      if (governs) worstTaken = true;
      out.add(
        StairFlight(
          index: k + 1,
          risers: risers,
          spanMm: span,
          design: design,
          isWorst: governs,
          thicknessMm: thickness,
          thicknessRaisedFromMm: thickness > entered ? entered : null,
        ),
      );
    }
    return out;
  }

  /// The spacing that gives at least [asRequired] mm²/m with [diaMm] bars,
  /// rounded down to 5 mm so the steel never comes out short, and capped.
  static double _spacingFor(
    double diaMm,
    double asRequired, {
    double capMm = 200,
  }) {
    if (asRequired <= 0) return capMm;
    final area = math.pi * diaMm * diaMm / 4;
    final exact = 1000 * area / asRequired;
    // 25 mm, with FLOOR: the stair's grid, the same one the stair engine uses
    // for the main steel. The workbook rounds the stair UP (Stairs!C46 is
    // CEILING(...,25)), which widens the spacing past the area it was chosen
    // for and so prints less steel than the design asks for; that is the
    // sheet's defect and it is not copied here.
    final stepped = roundDownToGrid(exact, BarGrid.setout25,
        what: 'the bar spacing');
    return math.min(capMm, math.max(50.0, stepped));
  }

  /// The least change that develops [ldMm] from the bearing, in one model.
  ///
  /// The check and this answer have to judge the same rule, or the message
  /// tells an engineer to build something the check still fails. The old
  /// version added 8 phi to the available length and judged it against the
  /// straight Ld, while the check compared the plain bearing-plus-support
  /// against 0.75 Ld: two rules, one message. A 90 degree hook develops a
  /// tension bar in 0.75 Ld (table 4-7), so 0.75 Ld is the length to cover
  /// and nothing is added to the concrete.
  static ({String en, String ar}) _smallestFix({
    required double bearing,
    required double support,
    required double ldMm,
    required double ldHookedMm,
  }) {
    // The support width that just covers the hooked length, rounded up to the
    // next 10 mm so the answer is a dimension a shutter can be set to.
    final withHook = (math.max(0, ldHookedMm - bearing) / 10).ceil() * 10.0;
    final plain = (math.max(0, ldMm - bearing) / 10).ceil() * 10.0;
    final short = ldHookedMm - (bearing + support);
    final hookSpare = bearing + withHook - ldHookedMm;
    // Two halves, because the sentence is the one a reader acts on and half of
    // it in the other language is not a sentence.
    String n(double v) => v.round().toString();
    String iso(String v) => isArabic ? '\u2066$v\u2069' : v;
    return (
      en: 'a ${n(withHook)} mm support with a 90 deg hook '
          '(${n(bearing + withHook)} mm, ${n(hookSpare)} mm spare), the '
          'support growing ${n(withHook - support)} mm. The hook on the '
          '${n(support)} mm support leaves it ${n(short)} mm short, and with '
          'no hook the support would have to be ${n(plain)} mm.',
      ar: 'ركيزة ${iso('${n(withHook)} mm')} بكسرة 90° '
          '(${iso('${n(bearing + withHook)} mm')}، فاضل '
          '${iso('${n(hookSpare)} mm')})، والركيزة تكبر '
          '${iso('${n(withHook - support)} mm')}. الكسرة على ركيزة '
          '${iso('${n(support)} mm')} بتسيبها ناقصة '
          '${iso('${n(short)} mm')}، ومن غير كسرة الركيزة لازم تبقى '
          '${iso('${n(plain)} mm')}.',
    );
  }

  static double _areaFor(double diaMm, double spacingMm) =>
      1000 * (math.pi * diaMm * diaMm / 4) / spacingMm;
}

/// The crack-width row for one flight.
///
/// The section is the stair's own input (table 4-11, p.4-68) and it is not the
/// cover class of tables 2-1 to 2-3: the cover class sets the cover, this one
/// sets the crack limit, and the crack module refuses to read one across to the
/// other. Ec comes from Eq [2-1] on p.2-23 unless the project measured one.
///
/// The service moment is the unfactored one: (dead + live) over the flight's own
/// span, with the same cos(theta) the ultimate moment carries, because the
/// section that is checked is cut normal to the slope.
/// The deflection row: table 4-10's ratio, and what happens when it is over. [[tag:page-from-register:4-65]]
///
/// Above the ratio the member is exempt and the row says so with the ratio and
/// the table number. Below it the calculation of cl. 4-3-1-3-1 is required, and this [[tag:page-from-register:4-65]]
/// app does not make it yet: the sustained share of the live load is not an input
/// on the stair, and the long-term term of Eq [4-73] cannot be formed without it. [[tag:page-from-register:4-62]]
/// The row says that by name rather than printing a verdict, and it names the
/// limits the calculation would be judged against so a reader can make it by hand
/// and check the route.
StairCheck _deflectionRow({required StairInput base, required StairResult d}) {
  final fy = base.fy;
  if (fy == null) {
    return StairCheck(
      name: tpl('Deflection', 'الترخيم', const []),
      passes: false,
      detail: tpl(
        'NOT CALCULATED  the steel grade f_y is not in the project, and table '
            '4-10 is read through Eq [4-81] (0.40 + f_y/700), so the ratio this '
            'member may reach cannot be formed.',
        'مش محسوب — رتبة الحديد f_y مش في المشروع، وجدول 4-10 بيتقرأ من خلال '
            'المعادلة [4-81] \u2066(0.40 + f_y/700)\u2069، فالنسبة اللي العنصر ده ممكن '
            'يوصلها مش قابلة للتكوين.',
        const [],
      ),
      source: 'table 4-10 clause ب, Eq [4-81], printed 4-65 \u2066(PDF 145)\u2069',
      // The table and its steel-grade equation were read at printed 4-65 and
      // recorded in docs/clause-readings.md with their row values.
      tag: StairTag.codeVerified,
    ); // [[tag:page-from-register:4-62]]
  }
  final e = stairDeflectionExemption(
    spanMm: d.spanM * 1000,
    totalDepthMm: d.designThicknessMm,
    restraint: d.restraint,
    fy: fy,
  );
  if (e.exempt) {
    return StairCheck(
      name: tpl('Deflection', 'الترخيم', const []),
      passes: true,
      detail: tpl(
        'EXEMPT BY TABLE 4-10  {0}. The deemed-to-satisfy ratio governs, so no '
            'deflection is calculated.',
        'معفي بجدول 4-10 — {0}. النسبة اللي بتعفي من الحساب هي اللي بتحكم، '
            'فمفيش ترخيم بيتحسب.',
        [isArabic ? e.lineAr : e.line],
      ),
      source: 'table 4-10 on printed 4-65 (PDF 145), read on the total depth; '
          'Eq [4-81] for the steel grade; waiver stated in 6-2-1-2-1 item 1 on '
          'printed 6-4',
      tag: StairTag.codeVerified,
    ); // [[tag:page-from-register:4-65]] [[tag:page-from-register:4-62]]
  }
  // The table does not exempt the member, so cl. 4-3-1-3-1 asks for the [[tag:page-from-register:4-65]]
  // calculation. It needs the sustained share of the live load, which is a
  // field on the stair and not a number this row may choose.
  final share = base.liveSustainedShare;
  // No `?? 0`: a missing grade is a refusal at the top of the detail, not a
  // concrete of zero strength, which would make every deflection infinite and
  // still print as a number.
  final fcuForDeflection = base.fcu;
  if (fcuForDeflection == null) {
    throw StateError(
      'the deflection reached the calculation with no concrete grade: '
      'missing ${base.missing.join(', ')}',
    );
  }
  final calc = stairDeflectionCalculation(
    deadKnm2: d.deadKnm2,
    liveKnm2: base.liveKnm2,
    sustainedShare: share,
    spanMm: d.spanM * 1000,
    thicknessMm: d.designThicknessMm,
    effectiveDepthMm: d.effectiveDepthMm,
    asMm2PerM: d.asProvided,
    cosTheta: math.cos(math.atan2(base.riserMm, base.goingMm)),
    fcu: fcuForDeflection,
    fy: fy,
    restraint: d.restraint,
  );
  if (calc == null) {
    final why = share == null
        ? tpl(
            'The sustained share of the live load is not stated for this stair',
            'نسبة الحمل الحي المستمر مش مذكورة للسلم ده',
            const [],
          )
        : (share < 0 || share > 1
              ? tpl(
                  'The sustained share entered is {0}%, which is not a share '
                      'between 0% and 100%',
                  'النسبة المكتوبة {0}٪ مش نسبة بين 0٪ و100٪',
                  [(share * 100).toStringAsFixed(0)],
                )
              : tpl(
                  'The section or the concrete grade is not there to calculate '
                      'on',
                  'القطاع أو رتبة الخرسانة مش موجودين للحساب',
                  const [],
                ));
    return StairCheck(
      name: tpl('Deflection', 'الترخيم', const []),
      passes: false,
      detail: tpl(
        'NOT CALCULATED  {0}, so table 4-10 does not exempt this member and '
            'cl. 4-3-1-3-1 requires the calculation: total deflection under all '
            'loads not more than L/250 (Eq [4-74]), L/450 for a cantilever '
            '(Eq [4-75]), the sustained part times alpha = xi/(1 + 50 mu-prime) '
            '(Eq [4-73], xi = 2.00 at five years), and the instantaneous part '
            'under the live load alone not more than L/360 (cl. 4-3-1-2 item '
            '(ب) on printed 4-63, Eq [4-77]). {1}, and it is not assumed: '
            'enter it in "Sustained share of the live load" on the stair and '
            'the row calculates.',
        'مش محسوب — {0}، فجدول 4-10 مش بيعفي العنصر ده والبند 4-3-1-3-1 بيطلب '
            'الحساب: الترخيم الكلي تحت كل الأحمال ما يزيدش عن L/250 (المعادلة '
            '[4-74])، وL/450 للكابولي (المعادلة [4-75])، والجزء المستمر مضروب '
            'في \u2066alpha = xi\u2069/\u2066(1 + 50 mu-prime)\u2069 (المعادلة \u2066[4-73]\u2069، \u2066xi = 2.00\u2069 عند '
            'خمس سنين)، والفوري تحت الحمل الحي لوحده ما يزيدش عن L/360 (البند '
            '4-3-1-2 فقرة (ب) على ص.4-63، والمعادلة [4-77]). {1}، ومش مفترضة: اكتبها في «نسبة الحمل الحي المستمر» '
            'على السلم والسطر يحسب.',
        [
          tpl(
            'span/h = {0} against {1} ({2} from table 4-10'
                '{3})',
            'span/h = {0} مقابل {1} ({2} من جدول 4-10{3})',
            [
              e.ratio.toStringAsFixed(1),
              e.allowedRatio.toStringAsFixed(1),
              e.tableRatio.toStringAsFixed(0),
              e.steelFactor == 1.0
                  ? ''
                  : ' ÷ (0.40 + f_y/700) = ${e.steelFactor.toStringAsFixed(3)}',
            ],
          ),
          why,
        ],
      ),
      source: 'table 4-10 on printed 4-65 (PDF 145); cl. 4-3-1-3-1 on printed 4-60 '
          'and 4-3-1-3-1-2 on printed 4-62, Eq [4-73] to [4-76]; cl. 4-3-1-2 '
          'item ب on printed 4-63 for L/360, Eq [4-77] for the live-load '
          'deflection',
      tag: StairTag.codeVerified,
    ); // [[tag:page-from-register:4-65]] [[tag:page-from-register:4-63]] [[tag:page-from-register:4-62]]
  }
  return StairCheck(
    name: tpl('Deflection', 'الترخيم', const []),
    passes: calc.ok,
    detail: tpl(
      '{0}  {1}, so table 4-10 does not exempt this member and cl. 4-3-1-3-1 is '
          'calculated. {2}. The coefficient {3} and the cracked inertia are '
          'structural analysis, not code values; the flight is treated as a '
          'one-way member on its horizontal span at its waist section, which is '
          'this app\'s reading and not a clause.',
      '{0} — {1}، فجدول 4-10 مش بيعفي العنصر ده والبند 4-3-1-3-1 بيتحسب. {2}. '
          'المعامل {3} وعزم القصور المتشقق تحليل إنشائي مش قيم كود؛ والرحلة '
          'بتتعامل كعنصر في اتجاه واحد على بحرها الأفقي عند قطاع السماكة، وده '
          'قراءة التطبيق مش بند.',
      [
        calc.ok ? tpl('PASS', 'عدى', const []) : tpl('FAIL', 'فشل', const []),
        isArabic ? e.lineAr : e.line,
        isArabic ? calc.lineAr : calc.line,
        calc.elasticFactor == 5 / 384 ? '5/384' : '1/8',
      ],
    ),
    source: 'table 4-10 on printed 4-65 (PDF 145); cl. 4-3-1-3-1 on printed 4-60 '
        'and 4-3-1-3-1-2 on printed 4-62, Eq [4-73] to [4-76]; Eq [4-70] and [4-71] for I_e and M_cr; '
        'cl. 4-3-1-2 item ب on printed 4-63 for L/360 under the live load, '
        'Eq [4-77] for the definition delta_s = delta_D+L - delta_D; '
        'Ec from Eq [2-1] on printed 2-23',
    tag: StairTag.codeVerified,
  ); // [[tag:page-from-register:4-65]] [[tag:page-from-register:4-62]] [[tag:page-from-register:4-63]]
}

StairCheck _crackWidthRow({
  required StairInput base,
  required StairResult design,
}) {
  final name = tpl('Crack width', 'عرض الشرخ', const []);
  const source =
      '4-3-2 (printed 4-66 to 4-70): Eq [4-83] w_k, Eq [4-84] s_rm, '
      'Eq [4-85] eps_sm; table 4-11 (4-68) for the section, table 4-12 (4-69) '
      'for w_max; Ec from Eq [2-1] on 2-23'; // [[tag:page-from-register:4-66]]
  final section = base.exposureSection;
  if (section == null) {
    return StairCheck(
      name: name,
      passes: false,
      detail: tpl(
        'NOT CALCULATED  the exposure section of table 4-11 (p.4-68) is not '
            'stated for this stair, and the crack check refuses without it: the '
            'cover class of tables 2-1 to 2-3 is a different classification and '
            'cannot be read across. Set the section and the width is checked.',
        'مش محسوب — قطاع التعرض من جدول 4-11 (ص.4-68) مش مذكور للسلم ده، وفحص '
            'الشرخ بيرفض من غيره: فئة الغطاء في جدول 2-1 لـ2-3 تصنيف تاني ومينفعش '
            'يتقرا بدلا منه. حدد القطاع والعرض بيتحسب.',
        const [],
      ),
      source: source,
    );
  }
  final fcu = base.fcu;
  final fy = base.fy;
  if (fcu == null || fy == null) {
    return StairCheck(
      name: name,
      passes: false,
      detail: tpl(
        'NOT CALCULATED  the section is set, but the flight has no concrete or '
            'steel grade to check it against.',
        'مش محسوب — القطاع متحدد، بس الرحلة مفيهاش رتبة خرسانة أو صلب يتفحص '
            'عليها.',
        const [],
      ),
      source: source,
    );
  }
  final theta = math.atan(base.riserMm / base.goingMm);
  final serviceLoad = design.deadKnm2 + base.liveKnm2;
  final serviceMoment = base.restraint == StairRestraint.cantilever
      ? serviceLoad * design.spanM * design.spanM / 2 * math.cos(theta)
      : serviceLoad * design.spanM * design.spanM / 8 * math.cos(theta);
  final ec = ecFor(fcu: fcu);
  final bars = math.max(1, (1000 / design.spacingMm).round());
  final r = crackCheckForRectangularSection(
    section: section,
    bMm: 1000,
    hMm: design.designThicknessMm,
    coverMm: base.coverMm!,
    barDiaMm: base.barMm,
    barCount: bars,
    fcu: fcu,
    fy: fy,
    serviceMomentKnm: serviceMoment,
    ecMpa: ec.mpa,
  );
  // The isolate belongs to the Arabic half only: in English the sentence is
  // already left to right, and a run wrapped there would put invisible marks
  // between a number and the word before it, which is what broke the tests that
  // read 'w_max = 0.30 mm' as one piece.
  String iso(String v) => isArabic ? '\u2066$v\u2069' : v;
  final head = r.passes ? 'PASS' : 'FAIL';
  // A width of zero is not a width: it is the section below its cracking
  // moment, where the code's eps_sm goes to zero because no crack has opened.
  // Printing "0.000 mm" there would read as a measured width of nothing.
  final widthText = r.wkMm <= 0
      ? tpl(
          'no crack: the service moment {0} is below the cracking moment',
          'مفيش شرخ: عزم الخدمة {0} أقل من عزم التشقق',
          [iso('${serviceMoment.toStringAsFixed(1)} kN.m')],
        )
      : tpl(
          'w_k = {0}',
          'w_k = {0}',
          [iso('${r.wkMm.toStringAsFixed(3)} mm')],
        );
  return StairCheck(
    name: name,
    passes: r.passes,
    detail: tpl(
      '{0}  {1} against w_max = {2} (section {3} of table 4-11, p.4-68), on '
          'M_service = {4} at {5} bars of phi {6} per metre. Ec = {7} ({8}).',
      '{0} — {1} مقابل {9} = {2} (القطاع {3} من جدول 4-11، ص.4-68)، على عزم '
          'خدمة {4} عند {5} سيخ قطر {6} في المتر. ومعامل المرونة {7} ({8}).',
      [
        head,
        widthText,
        iso('${r.wMaxMm.toStringAsFixed(2)} mm'),
        iso('${section.index + 1}'),
        iso('${serviceMoment.toStringAsFixed(1)} kN.m'),
        iso('${bars.toStringAsFixed(0)}'),
        iso('${base.barMm.toStringAsFixed(0)} mm'),
        iso('${ec.mpa.toStringAsFixed(0)} N/mm2'),
        ec.basis,
        iso('w_max'),
      ],
    ),
    source: source,
  );
}

/// The lap-staggering row, with its four states.
///
/// A stair's marks run the full length from landing to landing, so this model
/// has no lap splices and the row says NOT APPLICABLE - it does not say PASS,
/// because there is nothing to have passed, and it does not go quiet, because a
/// silent row reads as a check that was made. When a lap is entered the row
/// judges it against item ب of 4-2-5-4-1 (printed 4-57): centres at least 1.3 [[tag:page-from-register:4-57]]
/// lap lengths apart.
StairCheck _lapStaggerRow({required StairInput base}) {
  final source =
      '4-2-5-4-1 item ${isArabic ? 'ب' : 'b'} on printed 4-57 (PDF 137) with fig (4-28-c): tension '
      'laps are staggered and the distance between lap centres is not less than '
      '1.3 times the lap length. Separate from item ${isArabic ? 'ج' : 'c'} on '
      '4-58, which sets the lap length itself'; // [[tag:page-from-register:4-57]]
  final lapMm = base.lapLengthMm;
  final centresMm = base.lapCentresMm;
  if (lapMm == null || centresMm == null) {
    return StairCheck(
      name: tpl('Lap splices staggered', 'توزيع الأطوال المتداخلة', const []),
      passes: false,
      detail: tpl(
        'NOT APPLICABLE  this stair has no lap splices: every mark runs from '
            'landing to landing as one bar, so there is nothing to stagger. '
            'Enter a lap length and a spacing between lap centres and the row '
            'judges them against item b (centres at least 1.3 lap lengths).',
        'مش منطبق — السلم ده مفيهوش أطوال متداخلة: كل علامة ماشية من بسطة '
            'لبسطة سيخ واحد، فمفيش حاجة تتوزع. اكتب طول التداخل والمسافة بين '
            'المراكز والسطر بيحكم عليهم بالبند ب (المراكز 1٫3 طول تداخل على الأقل).',
        const [],
      ),
      source: source,
      // Item ب of 4-2-5-4-1 was read at printed 4-57 (PDF 137) and is recorded [[tag:page-from-register:4-57]]
      // in docs/references/ecp203-readings.md, so the row is the code's.
      tag: StairTag.codeVerified,
    );
  }
  final ok = lapStaggerOk(lapMm: lapMm, centresMm: centresMm);
  final required = 1.3 * lapMm;
  return StairCheck(
    name: tpl('Lap splices staggered', 'توزيع الأطوال المتداخلة', const []),
    passes: ok,
    detail: ok
        ? tpl(
            'PASS  lap centres {0} mm against the {1} mm floor (1.3 x a {2} mm '
                'lap)',
            'عدى — مراكز التداخل {0} مقابل الحد {1} (1.3 × تداخل {2})',
            [
              iso(centresMm.toStringAsFixed(0)),
              iso(required.toStringAsFixed(0)),
              iso(lapMm.toStringAsFixed(0)),
            ],
          )
        : tpl(
            'FAIL  lap centres {0} mm against the {1} mm floor (1.3 x a {2} mm '
                'lap): short by {3} mm',
            'فشل — مراكز التداخل {0} مقابل الحد {1} (1.3 × تداخل {2}): ناقص {3}',
            [
              iso(centresMm.toStringAsFixed(0)),
              iso(required.toStringAsFixed(0)),
              iso(lapMm.toStringAsFixed(0)),
              iso((required - centresMm).toStringAsFixed(0)),
            ],
          ),
    source: source,
    tag: StairTag.codeVerified,
  );
}
