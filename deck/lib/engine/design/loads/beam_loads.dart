import 'dart:math' as math;

import 'package:astruct/l10n/l10n.dart';
import '../../input/project/project.dart';
import '../torsion/torsion_input.dart';

import '../../input/project/crack_section.dart';
import '../beam/beam_deflection_for_line.dart';
import '../beam/tee_section.dart';
import '../beam/beam_design.dart';
import '../seismic/seismic_engine.dart';
import '../beam/beam_patterns.dart';
import '../../input/covers/cover_inputs.dart';
import '../../input/covers/cover_table.dart'
    show CoverColumn, DesignCover, designCover;
import '../../input/project/element_fields.dart';
import '../../input/project/project_inputs.dart';
import '../model/building_model.dart';
import '../../input/tools/flange_width.dart';
import '../beam/continuous_beam.dart';
import '../slab/slab_load_distribution.dart';
import '../torsion/torsion_engine.dart';
import 'combination_engine.dart';

// The slab load a beam carries: his Beams sheet's P and Q, which live in one
// place, slab_load_distribution.dart, because the beams and the columns both
// read them. Nothing in this file restates the rule; it only decides which of
// the two equivalent loads a given design question is asked against.

class BeamLineLoads {
  const BeamLineLoads({
    required this.momentKNm,
    required this.shearKNm,
    required this.fromPanels,
    this.cantileverWidthM = const <double>[],
    this.cantileverApproximate = false,
  });
  final List<double> momentKNm;
  final List<double> shearKNm;
  final bool fromPanels;

  /// The tributary width each span's cantilever load was built from, in metres,
  /// one entry per span and zero for a span supported at both ends.
  ///
  /// A cantilever's slab sits over the beam and not beside it, so the panel
  /// share has nothing to give it: the load is wu x this width. The row prints
  /// the width, because a load built on a width is a different statement from a
  /// load read off a panel edge.
  final List<double> cantileverWidthM;

  /// True when a panel over a cantilever spans two ways, which makes the
  /// tributary-width load an approximation rather than the rule.
  final bool cantileverApproximate;
}

/// True when a panel lying over [beam] spans two ways.
///
/// The panel rule treats a panel twice as long as it is wide as spanning one
/// way; the same boundary decides whether the cantilever's tributary-width load
/// is the rule or an approximation of it.
bool _panelOverIsTwoWay(
  List<SlabPanelGeometry> panels,
  BeamLine line,
  BeamNode beam,
) {
  if (line.supports.isEmpty) return false;
  final alongX = line.alongX;
  final at = alongX ? line.supports.last.yM : line.supports.last.xM;
  for (final p in panels) {
    final inside = alongX
        ? (at >= p.y0 - 1e-9 && at <= p.y1 + 1e-9)
        : (at >= p.x0 - 1e-9 && at <= p.x1 + 1e-9);
    if (!inside) continue;
    final lo = alongX ? p.x0 : p.y0;
    final hi = alongX ? p.x1 : p.y1;
    if (hi <= beam.startM + 1e-9 || lo >= beam.endM - 1e-9) continue;
    final s = p.shortM;
    if (s > 1e-9 && p.longM / s < 2) return true;
  }
  return false;
}

/// The equivalent loads on every span of one beam line, in kN/m.
///
/// A span with no panel beside it has no share, which is not the same as a
/// zero one: [fromPanels] says which happened, and the design of a line
/// outside the slab is the caller's to refuse rather than to invent.
/// Null when the project has no design load.
BeamLineLoads? computeBeamLineLoads(
  BuildingModel model,
  BeamLine line,
  double? wu,
) {
  if (wu == null) return null;
  final plain = line.plainName;
  final axis = plain[0];
  final index = int.tryParse(plain.substring(1)) ?? 1;
  final shares = beamLineShares(
    xLines: model.xLines,
    yLines: model.yLines,
    alongX: axis == 'X',
    gridIndex: index - 1,
    // The panels of the floor this entry is built on: a hole that starts at the
    // third floor is not a hole in the slab the beam under it carries.
    panels: model.slabPanelsOn(line.fromFloor),
    wuKnm2: wu,
    // The line's own spans, not the grid's bays: where a column is missing the
    // beam crosses the bay and carries every panel it runs past.
    spans: [for (final b in line.beams) (b.startM, b.endM)],
  );
  if (shares.length != line.beams.length) return null;
  final panels = model.slabPanelsOn(line.fromFloor);
  final moment = <double>[];
  final shear = <double>[];
  final widths = <double>[];
  var usedPanels = false;
  var approximate = false;
  for (var k = 0; k < line.beams.length; k++) {
    final share = shares[k];
    if (share.fromPanels) usedPanels = true;
    final beam = line.beams[k];
    // A cantilever: the panel sits over the beam, not beside it, so the share
    // is absent by construction. Its load is wu x the line's tributary width.
    if (beam.endIsFree) {
      final w = wu * beam.tributaryWidthM;
      moment.add(w);
      shear.add(w);
      widths.add(beam.tributaryWidthM);
      if (_panelOverIsTwoWay(panels, line, beam)) approximate = true;
      continue;
    }
    // A span with no panel beside it has no share, and a zero in its place is a
    // beam designed on its own weight and reported like any other: 0 against a
    // panel share of 21.422 is 46 per cent of the line's design load. The line
    // refuses instead of inventing the zero. [fromPanels] answers for the whole
    // line, so it cannot stand in for the span.
    if (share.momentKnm == null || share.shearKnm == null) return null;
    widths.add(0);
    moment.add(share.momentKnm!);
    shear.add(share.shearKnm!);
  }
  return BeamLineLoads(
    momentKNm: moment,
    shearKNm: shear,
    fromPanels: usedPanels,
    cantileverWidthM: widths,
    cantileverApproximate: approximate,
  );
}

/// The load a line is designed for: his own composition, not the slab share
/// alone.
///
/// His Beams sheet does not design against the panel reduction by itself.
/// Row 8 of his sheet is X1, and there the design load is AC8 + AD8 = 40.005,
/// which is P8 (21.422, the panel's moment-equivalent load) plus 1.4 x (AB8
/// self weight 2.25 + R8 wall 11.024). The wall and the beam's own weight are
/// both dead, both factored, and both missing from a load that stops at the
/// panel reduction.
///
/// The self weight depends on the section the load sizes, so the design runs
/// twice: once with the wall only, then again with the depth that produced.
class BeamLineDesign {
  const BeamLineDesign({
    required this.design,
    required this.result,
    required this.inputs,
    required this.designLoadKNm,
    required this.frameLoadKNm,
    required this.slabLoadKNm,
    required this.wallKNm,
    required this.selfWeightKNm,
    required this.shearLoadKNm,
    required this.elasticMomentKNm,
    required this.redistributedMomentKNm,
    required this.redistributedHoggingKNm,
    required this.elasticHoggingKNm,
    required this.elasticSaggingKNm,
    required this.redistributedSaggingKNm,
    this.redistributionNote,
    this.redistributionFraction = 0,
    this.redistributionCappedBySection = false,
    this.combinationId,
    this.cantileverWidthM = 0,
    this.cantileverApproximate = false,
    this.deflections = const <BeamSpanDeflection>[],
  });

  /// The clause equation this line's design was governed by - 3-1, 3-2, 3-4 -
  /// or null when the design was made on the one factored load and no
  /// combination was asked.
  ///
  /// A design that does not say which equation governed it is a number with no
  /// paper behind it: the reader cannot tell 1.40 D + 1.60 L from 1.50 (D + L),
  /// and the two are not the same steel.
  final String? combinationId;

  /// The moment the section is designed for, after redistribution.
  final double redistributedMomentKNm;

  /// The same case before redistribution: the reference the card prints beside
  /// the design value, so the two can be compared and the drop seen.
  final double elasticMomentKNm;

  /// The hogging pair, on the same rule.
  final double redistributedHoggingKNm;
  final double elasticHoggingKNm;

  /// The span pair, on the same rule. The bottom steel is sized on the
  /// redistributed value, and the elastic one is printed beside it.
  final double elasticSaggingKNm;
  final double redistributedSaggingKNm;

  /// What was applied, or null when there was nothing to redistribute.
  final String? redistributionNote;
  final double redistributionFraction;
  final bool redistributionCappedBySection;

  /// The tributary width the cantilever's load was built from, metres, zero when
  /// the line has no cantilever. Printed on the row: a load built on a width is
  /// not a load read off a panel edge.
  final double cantileverWidthM;

  /// True when the panel over the cantilever spans two ways, which holds the
  /// row in REVIEW: the one-way distribution is what this line carries.
  final bool cantileverApproximate;

  /// True when the section's ratio, not the default, set the fraction.
  bool get redistributionApplied => redistributionNote != null;

  /// Each span's deflection, from its own service loads. Carried as data so the
  /// check row and any screen read one number: the calculation lives where the
  /// loads are built, not inside the function that first needed it.
  final List<BeamSpanDeflection> deflections;

  final BeamDesign design;
  final ContinuousBeamResult result;

  /// The inputs the design was actually made with, so a report prints the
  /// cover and the bars the section was measured with and not a copy.
  final BeamDesignInputs inputs;

  /// The total uniform load the design was made against, kN/m, and its parts.
  ///
  /// [designLoadKNm] is the moment side: his P plus the factored self weight
  /// and wall, and it is what the section is sized for. [frameLoadKNm] is the
  /// same composition on the shear side, his Q, and it is what the frame and
  /// the columns carry: P is inflated by 4/3 to preserve the peak moment of a
  /// non-uniform load, and a column loaded with it would carry a moment
  /// envelope as if it were a weight.
  final double designLoadKNm;
  final double frameLoadKNm;
  final double slabLoadKNm;
  final double wallKNm;
  final double selfWeightKNm;

  /// The same panel reduction on the shear side, his Q: the lower of the two
  /// equivalent loads, the one that reproduces the panel's shear.
  final double shearLoadKNm;

  /// His Beams!AE, the reaction correction factor: the dead part plus the
  /// shear-equivalent slab load over the dead part plus the moment-equivalent
  /// one. He applies it to the envelope support reaction after the pattern
  /// maximum, and it is a ratio of loads, never a constant.
  double get reactionFactor {
    final dead = designLoadKNm - slabLoadKNm;
    return (dead + shearLoadKNm) / math.max(0.0001, dead + slabLoadKNm);
  }
}

/// The larger of two moments, by magnitude, keeping the sign of the one that
/// wins. Hogging is stored negative, so a plain `b < a` picks the sagging
/// number and sizes the top steel on less than the gravity envelope asked for:
/// measured on his Y3 line, a 218.1 kN.m hogging became 159.4 and the top steel
/// fell from 1077 to 754 mm2.
/// The dead part of the frame's line load, kN/m: his Q minus the live share it
/// carries. The same split `frame3_for_model` makes when it loads the frame's
/// members, in one place, so a column's dead load and the frame's dead load are
/// one number and not two that look alike.
double deadPartKNm(BuildingModel model, BeamLineDesign d) {
  final lm = model.loads;
  final double? liveShare = lm.liveKnm2;
  final double fullLoad = d.frameLoadKNm;
  if (liveShare == null || fullLoad <= 0) return fullLoad;
  // The live fraction of the line load is the live part of the **area** load
  // over the whole of it: 1.6 L / (1.4 D + 1.6 L). It is not the live area load
  // over the span's share, which is kN/m2 over kN/m and not a fraction at all:
  // that quotient gave one floor a different live share on every line (0.163 on
  // one, 0.035 on another) and left the rest in the dead a column is designed
  // on, which is where a footing's dead came from too.
  final double wu = model.designLoadKnm2 ?? 0;
  if (wu <= 0) return fullLoad;
  final double livePart = (d.shearLoadKNm * (lm.liveFactor * liveShare / wu))
      .clamp(0.0, d.shearLoadKNm);
  return fullLoad - livePart;
}

double _larger(double a, double? b) {
  if (b == null) return a;
  return b.abs() > a.abs() ? (a.isNegative ? -b.abs() : b.abs()) : a;
}

/// Why this line has no design, in the order the gates run: the two grades the
/// project holds, then the design load. Null when there is a design.
///
/// The screen used to print "the loads are not entered" for every refusal, so a
/// project with its loads and without a grade was told its loads were missing -
/// a sentence about the wrong input, which sends the reader to the wrong tab.
String? beamLineRefusal(
  BuildingModel model,
  BeamLine line, {
  double? fcu,
  double? fy,
}) {
  // A line with fewer than two columns has no span at all, and a design that
  // reads the first of an empty list is a crash and not a refusal. Named by the
  // line: a site boundary or a hole can leave a grid line standing on one
  // column, and the reader needs to know which line to look at.
  if (line.beams.isEmpty) {
    return trf('beams.no_span', [
      line.plainName,
      line.supports.length.toString(),
    ]);
  }
  // The model carries the inputs it was built with; there is no default to
  // forget, because a model cannot be built without one.
  final inputs = model.inputs;
  final m = materialsReadiness(inputs);
  final f = fcu ?? m.fcu;
  final y = fy ?? m.fy;
  if (f == null || y == null) {
    final missing = [if (f == null) 'f_cu', if (y == null) 'f_y'].join(' and ');
    return 'the concrete and steel grades are not entered ($missing), and the '
        'section depth and the steel come off them. Enter the grades on the '
        'project and this page designs itself.';
  }
  if (model.designLoadKnm2 == null) {
    return model.designLoadMissing ?? 'the loads are not entered';
  }
  if (projectExposureSection(inputs.project) == null) {
    return 'the exposure section the cover is read by is not stated, so there '
        'is no table to read this line\'s cover from. State the section on the '
        'project and this page designs itself.';
  }
  // A span with no panel beside it carries no share, and the design used to
  // read that as a zero load. The line refuses and names itself instead.
  if (computeBeamLineLoads(model, line, model.designLoadKnm2) == null) {
    return trf('beams.no_panel', [line.plainName]);
  }
  return null;
}

/// The same refusal as a dictionary key, so the screen prints it in the
/// reader's language. [beamLineRefusal] stays as the fallback for a caller with
/// no dictionary.
String? beamLineRefusalKey(
  BuildingModel model,
  BeamLine line, {
  double? fcu,
  double? fy,
}) {
  final m = model.grades;
  final f = fcu ?? m.fcu;
  final y = fy ?? m.fy;
  if (f == null || y == null) return 'beam.refusal.grades';
  if (model.designLoadKnm2 == null) return 'beam.refusal.loads';
  // The section the cover is read by, before the cover itself: a project can
  // hold a number in the cover field and still have no section, and then the
  // number is a cover nobody looked up. The two refusals send the reader to two
  // different fields, so they are two keys.
  if (projectExposureSection(model.inputs.project) == null) {
    return 'beam.refusal.coverSection';
  }
  // The cover the project does not hold. The cover card keeps a placeholder in
  // its field so the card can print something, and a beam designed on it is a
  // beam designed and drawn to a number nobody entered - 25 mm on a section the
  // table may want 40 for. The line refuses and names the field instead.
  if (!coverReadiness(model.inputs).beamCoverEntered) return 'beam.refusal.cover';
  if (computeBeamLineLoads(model, line, model.designLoadKnm2) == null) {
    return 'beams.no_panel';
  }
  return null;
}

/// The slots [beamLineRefusalKey]'s sentence takes, in its own order.
///
/// One key carries a slot - `beams.no_panel` names the span it refused - and
/// the rest are whole sentences. The list is the same length for every key, so
/// a caller hands the pair to the dictionary without asking which case it got.
List<String> beamLineRefusalArgs(BuildingModel model, BeamLine line) {
  final m = model.grades;
  final String missing = <String>[
    if (m.fcu == null) 'f_cu',
    if (m.fy == null) 'f_y',
  ].join(' and ');
  return <String>[missing, line.plainName];
}

/// Null when the project has no design load, or when a design load handed in
/// beside the loads disagrees with them: the caller prints the reason instead
/// of designing a beam on a number nobody gave.
BeamLineDesign? designBeamLineWithLoads(
  BuildingModel model,
  BeamLine line, {
  double? firePeriodHours = CoverInputs.firePeriodHours,

  /// The largest end moment the frame puts on this line's beams, kN.m, from
  /// frame3Envelope's beamMoments. Null when no frame was solved, and then the
  /// design is the gravity envelope it always was - named here rather than
  /// silently, because a beam designed without its frame is a beam standing in
  /// a building nobody solved.
  double? frameBeamMomentKNm,
  double? columnWidthM,
  double? fcu,
  double? fy,

  /// cl 6-8-2-2-2: whether this line is part of a seismic frame. Null is not
  /// stated, which is not the same as "not seismic" - see BeamDesignInputs.
  bool? seismicBeam,

  /// The frame's ductility grade, from the seismic module. Null is not stated,
  /// and a beam stated as seismic with no grade gets no critical-region spacing
  /// rather than the limited grade's: cl 6-8-2-2-2 and cl 6-8-2-3-1 ask for
  /// different numbers.
  DuctilityLevel? ductility,

  /// The torsion this line carries, and which kind it is. The engine could
  /// always design torsion; no caller ever passed it, so every line was
  /// designed for a torque of zero and read as sound. The type has no default:
  /// an unnamed type comes back as a refusal, never as compatibility.
  double? torsionKnm,
  TorsionType? torsionType,

  /// The factored load to design against, kN/m2, when the caller is running the
  /// clause's combinations one at a time. Null means the model's own
  /// (1.40 D + 1.60 L), which is what every caller before the combinations did.
  double? designLoadOverride,

  /// The equation the design is being made for, carried into the result.
  String? combinationId,
}) {
  final inputs = model.inputs;
  // The column the beam bears on, in metres: the model's own unless the caller
  // states another.
  //
  // The default used to be the literal 0.5, which is the model's default and
  // not the model's value: a project stating a 600 mm column had its beams'
  // clear spans, shear envelopes and bearing worked on a 500 mm one here, while
  // `schedule_engine` passed `model.columnSideM` and designed the same beam on
  // the other. One beam, two clear spans.
  final double beamColumnWidthM = columnWidthM ?? model.columnSideM;
  // A caller that does not name the grades means the project's. There is no
  // fallback past that: the section depth, the steel and the lever arm all come
  // off the two grades, and 30/400 used to stand in for them - so the beam was
  // designed for another building and printed a plausible section.
  // A line with no span has no beam: every column but one on it was cut away
  // by the site or an opening, and a member needs two supports. Null, not a
  // design on a zero-length span.
  if (line.beams.isEmpty) return null;
  final projectMaterials = model.grades;
  final gradeFcu = fcu ?? projectMaterials.fcu;
  final gradeFy = fy ?? projectMaterials.fy;
  if (gradeFcu == null || gradeFy == null) return null;
  // The line's own name, not the band's: `X2@1-2` is the second X line, and
  // reading its index off the band key made it index 1 - the exterior line -
  // and put a wall on an interior beam.
  final plain = line.plainName;
  final axis = plain[0];
  final index = int.tryParse(plain.substring(1)) ?? 1;
  final exterior = axis == 'X'
      ? (index == 1 || index == model.yLines.length)
      : (index == 1 || index == model.xLines.length);
  final wall = exterior ? model.wallLoadKNm : 0.0;
  final designLoad = designLoadOverride ?? model.designLoadKnm2;
  final slab = computeBeamLineLoads(model, line, designLoad);
  if (designLoad == null || slab == null) return null;
  // No span, no design. The caller's refusal names it already; this is the
  // second gate for a caller that reached the design without asking.
  if (line.beams.isEmpty) return null;

  // His Loads C37: the live fraction of the factored slab load, 0.2490. It
  // splits the panel reduction into the dead part and the live part so the
  // live load can be patterned on its own.
  final lm = model.loads;
  final live = lm.liveKnm2;
  final lamL = designLoad <= 0 || live == null
      ? 0.0
      : (lm.liveFactor * live / designLoad).clamp(0.0, 1.0);
  var depthMm = 0.0;
  // The cover the project holds, raised to its section and its fire period: the
  // beam is designed and drawn at this number, so it cannot be a default.
  // The beam's cover, or no beam. The section is what the cover table is read
  // by, and a beam designed without it was designed at the card's number and
  // drawn to a cover the table may not allow - the line refuses and the screen
  // names the section, the same way it refuses a missing grade.
  final DesignCover? beamCover = designCover(
    typedMm: coverInputs(inputs).beamMm,
    section: projectExposureSection(inputs.project),
    column: CoverColumn.general,
    fcu: gradeFcu,
    largestBarMm: 16,
    fireMm: designFireMm(inputs, 'beam'),
  );
  if (beamCover == null) return null;
  var usedInputs = BeamDesignInputs(
    // The aggregate the project states, for the clear spacing of 7-3-3-1: null
    // when it states none, and then the gap is the bar's diameter.
    nominalMaxAggMm: inputs.maybeNumber('cover', 'aggregateSize'),
    fcu: gradeFcu,
    fy: gradeFy,
    coverMm: beamCover.mm,
  );
  late BeamDesign d;
  late ContinuousBeamResult r;
  var envelope = const BeamPatternEnvelope(
    maxAbsMomentKNm: 0,
    maxHoggingKNm: 0,
    maxSaggingKNm: 0,
    maxShearAtFaceKN: 0,
    patternsSolved: 0,
    redistributedMaxAbsMomentKNm: 0,
    redistributedMaxHoggingKNm: 0,
    redistributedMaxSaggingKNm: 0,
  );
  var self = 0.0;
  // The cover the beam is designed with: what the cover card holds, raised to
  // جدول (٤-١٣) ص.٤-٧٢ for the project's exposure section and to the largest
  // bar in the beam. It used to be the card's 25 mm alone, so a section-2
  // project designed its beams 5 mm shallow and drew them to a cover the table
  // does not allow. A project with no section has no cover here: the line
  // refuses below rather than designing on the card's number.
  final DesignCover? designCoverOfBeam = designCover(
    typedMm: coverInputs(inputs).beamMm,
    section: projectExposureSection(inputs.project),
    column: CoverColumn.general,
    fcu: gradeFcu,
    largestBarMm: math.max(beamBottomBarMm(inputs), beamTopBarMm(inputs)),
    // The fire clause's cover is a floor the design takes, not a check beside
    // it: a beam designed at 25 with a red row that says fire wants 30 was
    // designed by the row.
    fireMm: designFireMm(inputs, 'beam'),
  );
  if (designCoverOfBeam == null) return null;
  // The service load the crack width is checked at, kN/m2: the dead and the
  // live added with no factors, which is the state the member is in when it
  // cracks. Null while either is missing.
  final double? serviceLoadKnm2 = switch ((lm.totalDeadKnm2, lm.liveKnm2)) {
    (final double dead, final double live) => dead + live,
    _ => null,
  };
  for (var pass = 0; pass < 2; pass++) {
    final w = <double>[];
    for (var i = 0; i < line.beams.length; i++) {
      w.add(slab.momentKNm[i] + model.deadFactor * (wall + self));
    }
    final shearW = <double>[];
    for (var i = 0; i < line.beams.length; i++) {
      shearW.add(slab.shearKNm[i] + model.deadFactor * (wall + self));
    }
    r = ContinuousBeam([
      for (var i = 0; i < line.beams.length; i++)
        BeamSpan(
          lengthM: line.beams[i].spanM,
          wKnm: w[i],
          freeEnd: line.beams[i].endIsFree,
        ),
    ]).solve();
    // The live load is patterned: every span loaded, alternate spans, and each
    // span on its own, with the dead load on all of them. The section is
    // designed for the envelope, not for the all-spans-loaded case.
    //
    // Two envelopes, because his sheet uses two different panel loads for two
    // different jobs: the moment is designed on P, the moment-equivalent, and
    // the shear on Q, the shear-equivalent. Running the moment envelope on Q
    // would size the stirrups for a load the beam does not carry.
    envelope = envelopeBeam(
      lengthsM: [for (final b in line.beams) b.spanM],
      wDeadKnm: [
        for (var i = 0; i < line.beams.length; i++)
          slab.momentKNm[i] * (1 - lamL) + model.deadFactor * (wall + self),
      ],
      wLiveKnm: [
        for (var i = 0; i < line.beams.length; i++) slab.momentKNm[i] * lamL,
      ],
      columnWidthM: beamColumnWidthM,
      freeEnd: line.beams.isNotEmpty && line.beams.last.endIsFree,
    );
    final shearEnvelope = envelopeBeam(
      lengthsM: [for (final b in line.beams) b.spanM],
      wDeadKnm: [
        for (var i = 0; i < line.beams.length; i++)
          slab.shearKNm[i] * (1 - lamL) + model.deadFactor * (wall + self),
      ],
      wLiveKnm: [
        for (var i = 0; i < line.beams.length; i++) slab.shearKNm[i] * lamL,
      ],
      columnWidthM: beamColumnWidthM,
      freeEnd: line.beams.isNotEmpty && line.beams.last.endIsFree,
    );
    // The same envelope on the unfactored loads, for the crack width. The
    // design moment is the factored one; a width computed from it is a width at
    // a load the member never sees in service. Nothing held a service moment
    // for a beam before this, so cl. 4-3-2 refused every beam with «the service
    // moment is not held» and no width was ever printed.
    bool serviceMomentHogging = false;
    final double? serviceMomentKNm = switch (serviceLoadKnm2) {
      null => null,
      final double serviceLoad => () {
        final deadSlab = computeBeamLineLoads(model, line, lm.totalDeadKnm2!);
        final liveSlab = computeBeamLineLoads(model, line, lm.liveKnm2!);
        if (deadSlab == null || liveSlab == null) return null;
        final e = envelopeBeam(
          lengthsM: [for (final b in line.beams) b.spanM],
          wDeadKnm: [
            for (var i = 0; i < line.beams.length; i++)
              deadSlab.momentKNm[i] + (wall + self),
          ],
          wLiveKnm: [
            for (var i = 0; i < line.beams.length; i++)
              liveSlab.momentKNm[i],
          ],
          columnWidthM: beamColumnWidthM,
          freeEnd: line.beams.isNotEmpty && line.beams.last.endIsFree,
        );
        // The largest absolute moment, and the face it is on. The crack check
        // needs the second: the steel it must be given is the steel of that
        // face, and this returned the moment without it.
        serviceMomentHogging = e.maxHoggingKNm.abs() >= e.maxSaggingKNm.abs();
        return e.maxAbsMomentKNm;
      }(),
    };
    usedInputs = BeamDesignInputs(
      nominalMaxAggMm: inputs.maybeNumber('cover', 'aggregateSize'),
      // The grades the project holds, passed in rather than taken from the
      // engine's own defaults: a beam designed on a grade the project does not
      // carry is a beam for another building.
      fcu: gradeFcu,
      fy: gradeFy,
      // cl 4-2-1-2-4-ج: the clause's percentage floor is 0.25 per cent of A_c for
      // mild steel and 0.15 to 0.18 per cent for deformed. The grade is the
      // only place the app holds that fact, and fy <= 240 is the boundary
      // development_length.dart already draws for the same two cases. Without
      // this every beam took the mild figure, 725 mm2 where the clause asks
      // 435 on a 250 x 600 with a 1250 x 140 flange.
      mildSteel: gradeFy <= 240,
      // The bar diameters the schedule prints, from the same place: the project
      // when it holds them, the sheet's value when it does not. Two callers,
      // one source.
      bottomBarMm: beamBottomBarMm(inputs),
      topBarMm: beamTopBarMm(inputs),
      // The covers he edits, so the beam's fire line checks the number the
      // cover card shows instead of a default of its own.
      covers: coverInputs(inputs),
      // And the cover the section is measured with, from the same card: the
      // fire line read the card's beam field while d, the bar cage and the
      // closed link were built at the engine's own 25 mm, so a project on a
      // 30 mm cover was designed 5 mm shallow and drawn to a cover the card
      // does not hold.
      coverMm: designCoverOfBeam.mm,
      designCover: designCoverOfBeam,
      serviceMomentKnm: serviceMomentKNm,
      serviceMomentHogging: serviceMomentHogging,
      // The cantilever's load was built on a width, and a two-way panel over it
      // is the case that width is an approximation for. Carried into the design
      // so the row holds REVIEW and prints the width.
      // The exposure section the crack width is held to, from the project
      // and from nowhere else: it is a property of the environment, so one
      // field on the cover module serves every beam, and no screen picks its
      // own. Absent, the engine refuses the check with the reason it prints.
      exposureSection: projectExposureSection(inputs.project),
      cantileverApproximate: slab.cantileverApproximate,
      cantileverWidthM:
          slab.cantileverWidthM.isEmpty ? 0 : slab.cantileverWidthM.last,
      widthMm: model.beamWidthM * 1000,
      flangeWidthMm: flangeWidthMmFor(model, line),
      // The clause's own b_e, so the design can bound the AQ8 width with it.
      flangeLimitMm: flangeWidthsFor(model, line).beMm,
      flangeThicknessMm: model.slabThicknessM * 1000,
      // The tightest storey sets the limit: a beam may be as deep as the
      // shortest clear height allows, not the tallest one.
      maxDepthMm:
          (model.heightsM.reduce((a, b) => a < b ? a : b) -
              model.slabThicknessM -
              2.1) *
          1000,
      columnWidthM: beamColumnWidthM,
      // The bearing length is the width the beam actually bears on, which is a
      // typed input: the column in the model is not that length, because a
      // 300 x 600 column carrying a beam on its 300 face bears on 300 and a
      // beam landing on a wall bears on something else again. Absent, the
      // column's own width stands in - stated on the row as an assumption and
      // held in REVIEW, never as a PASS: an assumption that passes as if it
      // were a reading is the defect, and a check nobody can run is the other.
      supportWidthMm:
          kBeamSupportWidthMm.read(inputs.project) ??
          (beamColumnWidthM > 0 ? beamColumnWidthM * 1000 : 0),
      supportWidthAssumed:
          kBeamSupportWidthMm.read(inputs.project) == null &&
              beamColumnWidthM > 0,
      firePeriodHours: firePeriodHours,
      seismicBeam: seismicBeam,
      ductility: ductility,
      // The line's own torsion, from the project. The engine could always
      // design torsion and nothing ever fed it: `torsionKnm` arrived null from
      // every caller, the design ran on zero, and a beam carrying a slab's
      // torque read exactly like a beam carrying none. A value the caller
      // states still wins, and an absent entry stays absent - null, not zero.
      torsionKNm: torsionKnm ?? _torsionOf(inputs.project, line),
      torsionType: torsionType ?? _torsionTypeOf(inputs.project, line),
      shearOverrideKN: shearEnvelope.maxShearAtFaceKN,
      // The design moment is the redistributed one: the envelope carries both
      // sets, and the reinforcement is sized on the redistributed set, with the
      // elastic value kept on the envelope for the card to print beside it.
      // The frame's own beam moment, when the caller solved one, sits beside
      // the gravity envelope and the larger governs. Gravity alone is a beam
      // standing in a building that does not exist: 24 of 51 beams on his
      // building carry a different moment once a wind case is in the solve.
      // The two are not added - a beam sized on gravity plus the frame would
      // be sized on the same load twice - the larger of the two is the demand.
      // The positive moment sizes the bottom steel, and the positive moment is
      // not the largest moment: on a continuous beam the largest is the
      // support's, so feeding `designAbsMomentKNm` here sized every bottom bar
      // in the building against a hogging moment. The frame's own number is an
      // absolute maximum for the same reason and stays with the hogging
      // override until the envelope keeps its sign; the sagging comes from the
      // gravity envelope, which is where a sagging moment is computed.
      momentOverrideKNm: envelope.designSaggingKNm,
      hoggingOverrideKNm: _larger(
        envelope.designHoggingKNm,
        frameBeamMomentKNm,
      ),
      saggingOverrideKNm: envelope.designSaggingKNm,
    );
    d = designBeamLine(r, usedInputs);
    // No section is a refusal, not a design with a zero in it. Returning the
    // object let any caller read an area and a spacing off a beam that has no
    // depth, and the four other refusals in this function already return null,
    // so every caller has a null path it already handles.
    if (d.depthMm <= 0) return null;
    depthMm = d.depthMm;
    // His AB: concrete weight of the web below the slab.
    self =
        25.0 *
        (model.beamWidthM) *
        ((depthMm - model.slabThicknessM * 1000) / 1000);
  }
  // One load is reported for the line and one is handed to the column engine,
  // so it has to be the span that governs it. `.first` gave the first span's
  // share: a line whose first span carries 18.58 and whose third carries 40.005
  // was printed, and carried into the columns, at 18.58. The shear is read at
  // the same span, because the reaction factor is a ratio of one span's two
  // loads and mixing two spans would make it a ratio of nothing.
  var governing = 0;
  for (var i = 1; i < slab.momentKNm.length; i++) {
    if (slab.momentKNm[i] > slab.momentKNm[governing]) governing = i;
  }
  final governingMoment = slab.momentKNm[governing];
  final governingShear = slab.shearKNm[governing];

  // The deflection of each span, from its own SERVICE loads: the dead and the
  // live run separately through the same panel reduction the crack width uses,
  // with the wall and the self weight added unfactored to the dead.
  final double? sustained =
      inputs.project?.maybeNumber('slab', 'sustainedLiveFraction');
  // The two duration factors of Eq 4-73, from the project: the print leaves
  // the ages to the designer.
  final double? zeta1 = inputs.project?.maybeNumber('slab', 'zeta1');
  final double? zeta2 = inputs.project?.maybeNumber('slab', 'zeta2');
  final BeamLineLoads? deadLine = lm.totalDeadKnm2 == null
      ? null
      : computeBeamLineLoads(model, line, lm.totalDeadKnm2!);
  final BeamLineLoads? liveLine = lm.liveKnm2 == null
      ? null
      : computeBeamLineLoads(model, line, lm.liveKnm2!);
  final List<BeamSpanDeflection> deflections = <BeamSpanDeflection>[];
  for (var i = 0; i < line.beams.length; i++) {
    final bool cantilever = line.beams[i].endIsFree;
    // The elastic coefficient of w L^4/(E I) for the end condition: 1/8 for a
    // cantilever, 5/384 simply supported at both ends, 1/185 for a span with
    // one end continuous and 1/384 for an interior span. Structural analysis,
    // not a clause, and the row says so.
    final bool oneSpan = line.beams.length == 1;
    final bool atEnd = i == 0 || i == line.beams.length - 1;
    final double supportFactor = cantilever
        ? 1 / 8
        : (oneSpan
              ? 5 / 384
              : (atEnd ? 1 / 185 : 1 / 384));
    final String basis = cantilever
        ? 'cantilever, 1/8 (structural analysis)'
        : (oneSpan
              ? 'simply supported at both ends, 5/384 (structural analysis)'
              : (atEnd
                    ? 'one end continuous, 1/185 (structural analysis)'
                    : 'both ends continuous, 1/384 (structural analysis)'));
    final double serviceDead =
        (deadLine == null ? 0.0 : deadLine.momentKNm[i]) + wall + self;
    final double serviceLive =
        liveLine == null ? 0.0 : liveLine.momentKNm[i];
    // The section the span is, from the same geometry the design used: the
    // width is min(b_e of cl 6-3-1-8, the entered flange width) and the flange
    // is the slab over the beam. A sagging span has its flange in compression,
    // so the whole T carries; the web's rectangle would understate I_g and
    // overstate the deflection.
    final ({double ytMm, double igMm4, double yBarMm}) section = teeSection(
      bwMm: model.beamWidthM * 1000,
      hMm: d.depthMm,
      bfMm: usedInputs.flangeLimitMm > 0
          ? math.min(usedInputs.flangeWidthMm, usedInputs.flangeLimitMm)
          : usedInputs.flangeWidthMm,
      hfMm: usedInputs.flangeThicknessMm,
      flangeInCompression: true,
    );
    deflections.add(
      beamSpanDeflection(
        spanIndex: i,
        spanMm: line.beams[i].spanM * 1000,
        cantilever: cantilever,
        supportFactor: supportFactor,
        supportBasis: basis,
        widthMm: model.beamWidthM * 1000,
        depthMm: d.depthMm,
        // The section the design chose: the depth and the bars it printed, and
        // the bottom effective depth the engine measured them at.
        effectiveDepthMm:
            d.result?.dBottom ??
            (d.depthMm - usedInputs.coverMm - usedInputs.bottomBarMm / 2),
        asMm2: d.asPosMm2,
        asDashMm2: d.result?.asPrimePos ?? 0,
        fcu: gradeFcu,
        fy: gradeFy,
        deadKnm: serviceDead,
        liveKnm: serviceLive,
        igMm4: section.igMm4,
        ytMm: section.ytMm,
        sustainedLiveFraction: sustained,
        adjoiningAffected:
            inputs.project?.maybeBool('slab', 'deflectionAdjoiningAffected'),
        zeta1: zeta1,
        zeta2: zeta2,
      ),
    );
  }

  return BeamLineDesign(
    design: d,
    result: r,
    inputs: usedInputs,
    elasticMomentKNm: envelope.maxAbsMomentKNm,
    redistributedMomentKNm: envelope.designAbsMomentKNm,
    elasticHoggingKNm: envelope.maxHoggingKNm,
    redistributedHoggingKNm: envelope.designHoggingKNm,
    elasticSaggingKNm: envelope.maxSaggingKNm,
    redistributedSaggingKNm: envelope.designSaggingKNm,
    redistributionNote: envelope.redistributionNote,
    redistributionFraction: envelope.redistributionFraction,
    redistributionCappedBySection: envelope.redistributionCappedBySection,
    cantileverWidthM:
        slab.cantileverWidthM.isEmpty ? 0 : slab.cantileverWidthM.last,
    cantileverApproximate: slab.cantileverApproximate,
    designLoadKNm: governingMoment + model.deadFactor * (wall + self),
    frameLoadKNm: governingShear + model.deadFactor * (wall + self),
    slabLoadKNm: governingMoment,
    wallKNm: wall,
    selfWeightKNm: self,
    shearLoadKNm: governingShear,
    combinationId: combinationId,
    deflections: deflections,
  );
}

/// The effective flange width his Beams sheet gives a line, in mm.
///
/// His AQ8 is not the panel width. For a beam with slab on one side only (an
/// edge line) it is
///   b_w + MIN( (MIN(b_w + adjacent span, b_w + 2 x 8 x h_f,
///                   b_w + 0.2 x alpha x L) - b_w) / 2, 6 h_f )
/// and for a line with slab on both sides the same without the halving. The
/// constants are his: Tables C276 = 8 and C277 = 0.2, and alpha from his AP8
/// is 1.0 on the first span, 0.8 in the middle and 0.7 on the last.
///
/// On his grid X1 therefore gets 250 + MIN(800/2, 840) = 650, which is what
/// his own row prints. Using the whole half panel instead, 3000, is four and a
/// half times his number and is not his rule.
double flangeWidthMmFor(BuildingModel model, BeamLine line) {
  // The line's own name, not the band's: `X2@1-2` is the second X line, and
  // reading its index off the band key made it index 1 - the exterior line -
  // and put a wall on an interior beam.
  final plain = line.plainName;
  final axis = plain[0];
  final index = int.tryParse(plain.substring(1)) ?? 1;
  final exterior = axis == 'X'
      ? (index == 1 || index == model.yLines.length)
      : (index == 1 || index == model.xLines.length);
  final hf = model.slabThicknessM * 1000;
  final bw = model.beamWidthM * 1000;
  final perp = axis == 'X' ? model.ySpans : model.xSpans;
  final adjacent = perp.fold(0.0, (a, b) => b > a ? b : a) * 1000;

  var governing = bw;
  for (var k = 0; k < line.beams.length; k++) {
    final l = line.beams[k].spanM * 1000;
    // His AP8 is 0.8 on the end spans and 0.7 in the middle; 1.0 only when
    // the line has a single span.
    final alpha = line.beams.length == 1
        ? 1.0
        : (k == 0 || k == line.beams.length - 1 ? 0.8 : 0.7);
    final spanLimit = bw + adjacent;
    final slabLimit = bw + 2 * 8 * hf;
    final alphaLimit = bw + 0.2 * alpha * l;
    final least = [
      spanLimit,
      slabLimit,
      alphaLimit,
    ].reduce((a, b) => a < b ? a : b);
    final added = (least - bw) / (exterior ? 2 : 1);
    final bf = bw + (added < 6 * hf ? added : 6 * hf);
    if (bf > governing) governing = bf;
  }
  return governing;
}

/// Both flange widths for a line, side by side, because they are two different
/// things and a sheet that prints one without the other hides the difference.
///
/// [designMm] is his AQ8 rule, and it is the width the positive steel is
/// designed with: the web plus half the least of the adjacent span, 16 hf and
/// 0.2 alpha L, capped at 6 hf, with alpha 1.0 single span, 0.8 end spans, 0.7
/// middle. The width is the least of the three, and that is clause 6-3-1-8,
/// p. 6-38, eq [6-27a]: the effective flange width of a T or L section, the
/// least of the spacing, b + 16 t_s and b + L/5. His workbook's cell Beams!CK8
/// prints the same rule with the clause number mirrored (the 2025 print sets
/// chapter-6 numbers with their groups reversed), so the rule is the code's and
/// only the number in that cell was wrong.
///
/// [beMm] is b_e from cl 6-3-1-8 for a T section and cl 6-3-1-9 for an L,
/// printed as a check. Nothing in his workbook reads it: it is a number the
/// clause defines and the design does not use. Keeping it beside the design
/// width, rather than swapping one for the other, is the point.
///
/// Two things the earlier version got wrong, both in the direction that made
/// the check weaker than the clause:
///
/// 1. It applied the T limits to every line. An edge line carries slab on one
///    side only, so it is an L section, and 6 ts and L2/10 are the limits.
/// 2. It passed the full span as L2 for every line. The clause takes L2 as the
///    distance between points of contraflexure, 0.70 L for a span continuous at
///    both ends and 0.80 L at one end, and only a single-span line gets L.
({
  double designMm,
  double beMm,
  String? review,
  String clause,
  FlangeSection section,
})
flangeWidthsFor(BuildingModel model, BeamLine line) {
  final design = flangeWidthMmFor(model, line);
  final plain = line.plainName;
  final axis = plain[0];
  final index = int.tryParse(plain.substring(1)) ?? 1;
  // An edge line has slab on one side only: that is the L section.
  final exterior = axis == 'X'
      ? (index == 1 || index == model.yLines.length)
      : (index == 1 || index == model.xLines.length);
  final perp = axis == 'X' ? model.ySpans : model.xSpans;
  final adjacent = perp.fold(0.0, (a, b) => b > a ? b : a) * 1000;
  // The span the design width comes from is the longest one, so its end
  // condition is the one the clause is read with.
  var longestIndex = 0;
  for (var k = 0; k < line.beams.length; k++) {
    if (line.beams[k].spanM > line.beams[longestIndex].spanM) longestIndex = k;
  }
  final longest = line.beams.isEmpty
      ? 0.0
      : line.beams[longestIndex].spanM * 1000;
  final ends = line.beams.length <= 1
      ? FlangeEnds.simplySupported
      : (longestIndex == 0 || longestIndex == line.beams.length - 1)
      ? FlangeEnds.oneContinuous
      : FlangeEnds.bothContinuous;
  final fw = flangeWidthBe(
    webWidthMm: model.beamWidthM * 1000,
    spanMm: longest,
    slabThicknessMm: model.slabThicknessM * 1000,
    // The clear spacing to the adjacent beam, not the span: his grid gives the
    // bay, the clause wants the gap between webs.
    spacingMm: adjacent - model.beamWidthM * 1000,
    ends: ends,
    section: exterior ? FlangeSection.l : FlangeSection.t,
  );
  return (
    designMm: design,
    beMm: fw.beMm,
    review: fw.review,
    clause: fw.clause,
    // Which section the line is, so a screen can say it and name the equation
    // that governs it: 6-27-a for a T, 6-27-b for an L or a sloped flange.
    section: exterior ? FlangeSection.l : FlangeSection.t,
  );
}

/// The line designed on the clause's combinations, and which one governed.
///
/// The design used to be made on one number, 1.40 D + 1.60 L - equation (3-1) -
/// whatever else the building carried. This runs the equations whose cases the
/// building actually has, designs the line at each, and keeps the worst: the
/// largest sagging moment, the largest hogging moment and the largest shear,
/// each with the equation that produced it. They need not be the same equation,
/// and a report that names one for all three is a report that guessed.
///
/// The dead and the live are the only cases a line carries today: wind and
/// earthquake reach the frame as storey forces, not as a line load, so a
/// combination naming them is not run here rather than run on a zero.
///
/// Returns null when the building holds no dead or no live load: a combination
/// of two cases with one of them missing is a design on half a building.
BeamLineCombinations? designBeamLineOnCombinations(
  BuildingModel model,
  BeamLine line, {
  double? firePeriodHours = CoverInputs.firePeriodHours,
  double? frameBeamMomentKNm,
  double? columnWidthM,
  double? fcu,
  double? fy,
  bool? seismicBeam,
  DuctilityLevel? ductility,
  double? torsionKnm,
  TorsionType? torsionType,
}) {
  final lm = model.loads;
  final double? dead = lm.totalDeadKnm2;
  final double? live = lm.liveKnm2;
  if (dead == null || live == null) return null;

  BeamLineDesign? designFor(String id, double wu) => designBeamLineWithLoads(
    model,
    line,
    firePeriodHours: firePeriodHours,
    frameBeamMomentKNm: frameBeamMomentKNm,
    columnWidthM: columnWidthM,
    fcu: fcu,
    fy: fy,
    seismicBeam: seismicBeam,
    ductility: ductility,
    torsionKnm: torsionKnm,
    torsionType: torsionType,
    designLoadOverride: wu,
    combinationId: id,
  );

  // (3-2) applies only where the live is at most three quarters of the dead,
  // and the gate is on the two totals, which are these two numbers.
  final double liveToDead = dead <= 0 ? double.infinity : live / dead;
  final List<(String, double)> runs = <(String, double)>[];
  for (final DesignCombination c in LoadCombinations.ultimate(alpha: null)) {
    final Set<LoadCaseType> types = c.types;
    if (!types.contains(LoadCaseType.dead)) continue;
    if (types.any((t) => t != LoadCaseType.dead && t != LoadCaseType.live)) {
      continue;
    }
    if (c.needsLiveBelowThreeQuartersOfDead && liveToDead > 0.75 + 1e-12) {
      continue;
    }
    final double? fd = c.factors[LoadCaseType.dead];
    final double fl = c.factors[LoadCaseType.live] ?? 0;
    if (fd == null) continue;
    runs.add((c.id, fd * dead + fl * live));
  }
  if (runs.isEmpty) return null;

  BeamLineDesign? sagging;
  BeamLineDesign? hogging;
  BeamLineDesign? shear;
  final List<String> run = <String>[];
  for (final (String id, double wu) in runs) {
    final BeamLineDesign? d = designFor(id, wu);
    if (d == null) continue;
    run.add('$id ${wu.toStringAsFixed(3)} kN/m2');
    if (sagging == null ||
        d.redistributedSaggingKNm > sagging.redistributedSaggingKNm) {
      sagging = d;
    }
    if (hogging == null ||
        d.redistributedHoggingKNm > hogging.redistributedHoggingKNm) {
      hogging = d;
    }
    if (shear == null ||
        d.design.shearKN > shear.design.shearKN) {
      shear = d;
    }
  }
  if (sagging == null || hogging == null || shear == null) return null;
  return BeamLineCombinations(
    sagging: sagging,
    hogging: hogging,
    shear: shear,
    run: run,
  );
}

/// The line under the clause: one design per equation, and the three that
/// govern the sagging moment, the hogging moment and the shear.
class BeamLineCombinations {
  const BeamLineCombinations({
    required this.sagging,
    required this.hogging,
    required this.shear,
    required this.run,
  });

  final BeamLineDesign sagging;
  final BeamLineDesign hogging;
  final BeamLineDesign shear;

  /// Every equation that was run, with the load it was run at, so the report
  /// can print what was tried and not only what won.
  final List<String> run;

  /// The design the section comes from: the sagging one, because the bottom
  /// steel is the one a reader looks for first. The hogging and the shear are
  /// printed beside it with their own equations.
  BeamLineDesign get governing => sagging;
}

/// The line's stored torque, or null when nobody entered one.
///
/// Null and zero are different answers: null is "no torque is entered", zero is
/// "the torque is zero", and only the second is a design for no torsion.
double? _torsionOf(Project? project, BeamLine line) =>
    readBeamTorsion(project, line.name)?.tKNm;

TorsionType? _torsionTypeOf(Project? project, BeamLine line) =>
    readBeamTorsion(project, line.name)?.type;
