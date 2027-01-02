import '../loads/beam_loads.dart';
import '../model/building_model.dart';
import '../../input/tools/column_sections.dart';
import '../frame/frame3d.dart';
import '../frame/stiffness_factors.dart';

// The whole building as one 3D frame.
//
// frame3d.dart solves a space frame and has done since the frame work landed:
// six degrees a node, member span loads with fixed-end forces, a rigid floor
// per level. Nothing built one from a BuildingModel, so a solver that was
// finished and tested changed nothing in the app. This is the missing half -
// the model, its sections and its loads, in the form that solver takes.
//
// What it does NOT yet do, said here rather than discovered later: it carries
// gravity only, because the model has no lateral load to give it yet. The
// diaphragms are built, so a lateral load applied at a floor will reach every
// column on it the moment there is one.

/// A building in the space-frame solver's terms, with the map back.
class ModelFrame3 {
  const ModelFrame3({
    required this.frame,
    required this.storeys,
    required this.nodeOf,
    required this.memberOfColumn,
    required this.totalLoadKN,
  });

  final Frame3 frame;

  /// The number of storeys the frame was built with.
  final int storeys;

  /// The node index for a column at a level: `nodeOf[level][k]`, where `k` is
  /// the column's position in `model.columns`. Level 0 is the base.
  final List<List<int>> nodeOf;

  /// The member index of a column: `memberOfColumn[level][k]`, the same `k` as
  /// [nodeOf]. Level 0 is the storey between the base and the first floor.
  final List<List<int>> memberOfColumn;

  /// The gravity load the frame was given: every beam's design load over its
  /// own length, at every storey. The reactions have to add up to it.
  final double totalLoadKN;
}

/// Build the space frame for a building.
///
/// Nodes sit at every grid intersection at every level, one per column per
/// level. Columns are vertical members between consecutive levels; beams run
/// between neighbouring intersections along each line, carrying that line's own
/// design load - the same number the beam is designed for and the column is
/// sized on, so the frame stands for the building rather than for a share of
/// it. The base is held against translation at every column and left free to
/// rotate, which is what a pad footing on soil is.
/// The frame, or the reason there is none.
///
/// [frame3ForModel] throws on a model it cannot solve - no beam line, a line
/// with no design, a span with no column at its end - and every one of those is
/// a state the engineer can fix from the screens. A caller that lets the throw
/// through dies with `Bad state` on a project that was one step from a design,
/// and the sentence that says which lines are missing is lost inside the
/// exception. This is the one door that turns it back into a value: the frame
/// or the reason, and never an exception.
class Frame3Attempt {
  const Frame3Attempt({this.frame, this.refusal});

  final ModelFrame3? frame;

  /// The engine's own sentence, when there is no frame.
  final String? refusal;

  bool get ok => frame != null;
}

/// [frame3ForModel], caught. The parameters are the engine's own, passed
/// straight through: a wrapper that defaulted one of them would solve a
/// different building and call it a refusal.
Frame3Attempt attemptFrame3ForModel(
  BuildingModel model, {
  required double fcuMpa,
  double gRatio = 2.4,
  StiffnessFactors stiffness = StiffnessFactors.cracked,
  Map<String, int>? columnSideMmByCode,
  int floorsPerGroup = 3,
  bool baseMomentDesigned = false,
  double? fcuForBeams,
  double? fyForBeams,
}) {
  try {
    return Frame3Attempt(
      frame: frame3ForModel(
        model,
        fcuMpa: fcuMpa,
        gRatio: gRatio,
        stiffness: stiffness,
        columnSideMmByCode: columnSideMmByCode,
        floorsPerGroup: floorsPerGroup,
        baseMomentDesigned: baseMomentDesigned,
        fcuForBeams: fcuForBeams,
        fyForBeams: fyForBeams,
      ),
    );
  } on StateError catch (e) {
    return Frame3Attempt(refusal: e.message);
  }
}

ModelFrame3 frame3ForModel(
  BuildingModel model, {
  // No default. E is 4700*sqrt(fcu), so a frame built on the engine's own 30
  // has the wrong stiffness and hands every column a moment for another
  // building - and it looks exactly like a result. The caller passes the
  // project's grade or does not build the frame.
  required double fcuMpa,
  double gRatio = 2.4,

  /// cl. 6-1(ي): the effective second moments this frame is solved with. The
  /// clause's cracked set is the default; see [StiffnessFactors].
  StiffnessFactors stiffness = StiffnessFactors.cracked,

  /// Whether the footing under a column is designed to resist moment.
  ///
  /// The frame has always pinned every base - rotations free, because a pad
  /// footing resists moment by bearing pressure - while the effective length
  /// reads the project's own answer to this question and takes alpha = 10 at a
  /// base stated as not designed for moment. One input, two engines, and the
  /// frame never read it: a project that said its footings carry moment was
  /// designed on a pinned base and on a fixed one at the same time, and the
  /// bottom storey's column kept the full V h of a cantilever.
  ///
  /// False is the page's own default reading - a footing is not stated as
  /// moment-designed until somebody says so - and it is what every caller got
  /// before this parameter existed.
  bool baseMomentDesigned = false,
  List<Frame3Load> loads = const [],

  /// Solve the frame on the service loads instead of the design loads.
  ///
  /// False is the design path, and every number it produces is what it was
  /// before this parameter existed. True replaces each line's load with the
  /// same line on the **unfactored** dead and live - the two the crack width
  /// and the deflection are written for - built by the same
  /// [computeBeamLineLoads] the beam's own service moment uses, so the frame
  /// and the beam cannot disagree about what a service load is.
  ///
  /// A building whose model holds no dead or no live has no service case: the
  /// frame refuses by name rather than solving it on a zero.
  bool serviceLoads = false,

  /// Which part of the service load this solve carries, when [serviceLoads].
  ///
  /// The combinations of clause 3-2-1-1 item ج are written over D, L and W as
  /// separate quantities - W = D + L, W = 0.90 D + W - and a combination is
  /// arithmetic on the parts, so the parts have to exist. [both] is the D + L
  /// case; [dead] and [live] are its two halves, solved on the same frame and
  /// the same shared reduction.
  ServicePart servicePart = ServicePart.both,

  /// The width each line is solved with, mm, keyed by line name. Absent,
  /// the model's own per-line width stands, and then the one width for the
  /// building. Passed in, it is the width the design has reached - a frame
  /// solved on the start width while the design has widened the web is a
  /// frame of a section that is not built.
  Map<String, int>? beamWidthMmByLine,

  /// The column sections the design is converging on, keyed the way the plane
  /// frame keys them: `C3-G2`, column C3 in storey band 2, cut by
  /// [floorsPerGroup]. Passed in, they are the sections this frame is solved
  /// with, and a band that is missing is refused by name: a frame solved on the
  /// model's default section while the design converges on another one is a
  /// frame that is not the frame it is designing.
  Map<String, int>? columnSideMmByCode,
  int floorsPerGroup = 3,

  /// How much of a span's live load this case carries, 0 to 1. Null is the
  /// all-spans-loaded case. A patterned case puts 1 on the spans it loads and
  /// 0 on the rest, which is the only way an interior joint sees a moment at
  /// all under gravity: with every span loaded the two hogging moments cancel.
  double Function(String lineName, int span)? spanLiveFactor,

  /// The beam's grades. Left null, they are the project's, which is what a
  /// running app wants; a test with no project passes them so the beam can be
  /// designed at all, since a beam without grades has no section and no load.
  double? fcuForBeams,
  double? fyForBeams,
}) {
  final columns = model.columns;
  final levels = model.floors + 1;
  final heights = model.storeyHeights;
  final eModulus = concreteModulusKNm2(fcuMpa);
  final gModulus = eModulus / gRatio;

  // Level heights, base at 0.
  final levelY = List<double>.filled(levels, 0);
  for (var l = 1; l < levels; l++) {
    final h = heights != null && heights.length >= l
        ? heights[l - 1]
        : model.storeyHeightM;
    levelY[l] = levelY[l - 1] + h;
  }

  // A column is a member only on the floors it stands on, so a level has a
  // node only where a column meets it: a node at every column at every level
  // would draw a column through a hole and hand the solver a member that is
  // not built. -1 marks the ones the building does not have.
  bool standsAt(ColumnNode c, int level) {
    if (level < 0 || level > model.floors) return false;
    if (level == 0) return c.standsOn(1);
    if (c.standsOn(level)) return true;
    return level + 1 <= model.floors && c.standsOn(level + 1);
  }

  final nodes = <Frame3Node>[];
  final nodeOf = <List<int>>[];
  for (var l = 0; l < levels; l++) {
    final row = <int>[];
    for (final c in columns) {
      if (!standsAt(c, l)) {
        row.add(-1);
        continue;
      }
      row.add(nodes.length);
      nodes.add(
        Frame3Node(
          x: c.xM,
          y: levelY[l],
          z: c.yM,
          // The base does not translate. Its rotation is the footing's
          // answer: free for a pad that resists moment by bearing pressure,
          // held for a footing designed to take the moment.
          fixX: l == 0,
          fixY: l == 0,
          fixZ: l == 0,
          fixRx: l == 0 && baseMomentDesigned,
          fixRz: l == 0 && baseMomentDesigned,
        ),
      );
    }
    nodeOf.add(row);
  }

  final members = <Frame3Member>[];
  final memberOfColumn = <List<int>>[];
  final lines = model.beamLines;
  final depthMm = model.beamDepthPerLine;
  // The width each line is solved with: the loop's map first, then the
  // per-line width the model carries, then the one width for the building.
  final beamWidthM = <String, double>{
    for (final l in lines)
      l.name: (beamWidthMmByLine?[l.name] ?? model.beamWidthMm) / 1000.0,
  };

  // Columns: one member per column per storey.
  for (var l = 0; l + 1 < levels; l++) {
    final row = <int>[];
    for (var k = 0; k < columns.length; k++) {
      final c = columns[k];
      // No column on this storey, no member: the node above it belongs to the
      // column that starts there, not to this one.
      if (!c.standsOn(l + 1)) {
        row.add(-1);
        continue;
      }
      final double side;
      if (columnSideMmByCode != null) {
        // The design's own sections, per storey band. The key comes from
        // column_sections.dart, the same function the plane frame reads, so the
        // two frames cannot look up different sections for one column.
        final key = columnSectionKey(c.id, l, floorsPerGroup);
        final mm = columnSideMmByCode[key];
        if (mm == null || mm <= 0) {
          throw StateError(
            'column ${c.id}, storey ${l + 1} (band key "$key"): the section '
            'map has no size for it. A frame solved on the default section '
            'while the design converges on another is a frame that is not the '
            'building being designed, so it is refused rather than guessed.',
          );
        }
        side = mm / 1000.0;
      } else {
        // The design writes its sections under `C8#2` - column and storey,
        // because a column that steps down is two sections and not one - and
        // this read looked only for `C8`, so a designed building was solved on
        // the model's single side and never on its own sections. Both keys are
        // read now, the storey's first: the storey's section is the one that
        // column stands on.
        final (double, double)? recorded =
            _recordedSection(model, c.id, l + 1);
        side = (recorded?.$1 ?? model.columnSideM * 1000) / 1000;
      }
      final inertia = side * side * side * side / 12 * stiffness.column;
      row.add(members.length);
      members.add(
        Frame3Member(
          i: nodeOf[l][k],
          j: nodeOf[l + 1][k],
          eModulusKNm2: eModulus,
          gModulusKNm2: gModulus,
          areaM2: side * side,
          inertiaY: inertia,
          inertiaZ: inertia,
          torsionJ: 0.141 * side * side * side * side,
          label: 'C:${columns[k].id}@$l',
        ),
      );
    }
    memberOfColumn.add(row);
  }

  // Beams: along each line, between neighbouring intersections, at every level
  // above the base.
  var totalLoad = 0.0;
  // Lines the builder drops, by name. A line whose design is missing has a beam
  // in the building and no beam in this frame, and the frame is then not the
  // building: the columns carry no beam load, the reactions do not close, and
  // the failure surfaces far away as "the frame does not balance". The frame
  // refuses here, naming the lines, instead of solving a building without them.
  final undDesignedLines = <String>[];
  // Spans the frame has no member for: a cantilever past the last column.
  final unsolvedSpans = <String>[];
  for (final line in lines) {
    final design = designBeamLineWithLoads(
      model,
      line,
      fcu: fcuForBeams,
      fy: fyForBeams
    );
    // A line with no design has no load to give the frame. It is never given
    // zero: a beam carrying nothing is a beam that is not there.
    if (design == null) {
      undDesignedLines.add(line.name);
      continue;
    }
    // His Q, not P: the frame carries weight, and P is a moment envelope.
    //
    // The live part is the shear share split by the live fraction of the
    // design load, his Loads C37; the dead part is the rest. A patterned case
    // scales only the live part, so its dead load is the same on every span -
    // which is what makes the two hogging moments at an interior joint unequal
    // and the column's moment real.
    final lm = model.loads;
    final liveShare = lm.liveKnm2;
    final fullLoad = design.frameLoadKNm;
    final livePart = (liveShare == null || fullLoad <= 0)
        ? 0.0
        : (design.shearLoadKNm *
                  (lm.liveFactor *
                      liveShare /
                      (design.slabLoadKNm <= 0 ? 1 : design.slabLoadKNm)))
              .clamp(0.0, design.shearLoadKNm);
    final deadPart = fullLoad - livePart;
    // The service load on this line, when the frame is being solved for one:
    // the unfactored dead and live over the same tributary, the wall and the
    // beam's own weight added unfactored. No division anywhere - the two are
    // read from the model's own areal loads, which is the same pair the beam's
    // service moment is built from.
    final BeamLineLoads? serviceDead = !serviceLoads
        ? null
        : (lm.totalDeadKnm2 == null
              ? null
              : computeBeamLineLoads(model, line, lm.totalDeadKnm2!));
    final BeamLineLoads? serviceLive = !serviceLoads
        ? null
        : (lm.liveKnm2 == null
              ? null
              : computeBeamLineLoads(model, line, lm.liveKnm2!));
    if (serviceLoads && (serviceDead == null || serviceLive == null)) {
      throw StateError(
        'the frame was asked for its service loads and ${line.name} has no '
        '${serviceDead == null ? 'dead' : 'live'} load: a service case on half '
        'a building is a moment for a load the member does not carry.',
      );
    }
    double wFor(int spanIndex) {
      if (serviceLoads) {
        return _serviceLineKNm(
          serviceDead!,
          serviceLive!,
          spanIndex,
          wallKNm: servicePart == ServicePart.live ? 0 : design.wallKNm,
          selfKNm: servicePart == ServicePart.live ? 0 : design.selfWeightKNm,
          deadFactor: servicePart == ServicePart.live ? 0 : 1,
          liveFactor: servicePart == ServicePart.dead ? 0 : 1,
        );
      }
      final f = spanLiveFactor?.call(line.name, spanIndex) ?? 1.0;
      return deadPart + livePart * f;
    }

    final depth = (depthMm[line.name] ?? model.beamDepthM * 1000) / 1000;
    final beamB = beamWidthM[line.name] ?? model.beamWidthM;
    final inertia = beamB * depth * depth * depth / 12 * StiffnessFactors.beam;
    // The floors this entry is built over: a banded line is built on its own
    // band, and its load is that band's, not the building's.
    final bandFloors = line.floorsOf(model.floors);
    final firstLevel = line.fromFloor < 1 ? 1 : line.fromFloor;
    final lastLevel = line.toFloor == null || line.toFloor! > model.floors
        ? model.floors
        : line.toFloor!;
    for (var s = 0; s < line.beams.length; s++) {
      final span = line.beams[s].spanM;
      final w = wFor(s);
      // The two columns this span joins: the line's own supports, because a
      // span between two grid lines is a span between two columns only while
      // every column on the line exists. Reading support s as grid index s
      // joined a beam to a column the building does not have, and left the
      // beam that runs past it out of the frame entirely.
      final a = _columnIndexIn(columns, line, s);
      final b = _columnIndexIn(columns, line, s + 1);
      // A span with no column at its far end is a cantilever, and this frame
      // has no member for it: it is solved between two columns or not at all.
      // So its load is not counted either. The line used to add the load before
      // this test, and the member was then dropped here - a load in
      // `totalLoadKN` with nothing under it, which is a difference in every
      // equilibrium check on the building that appears in no member, and a root
      // moment that reaches no column above it.
      //
      // Refused by name rather than dropped: a frame that is the building minus
      // its cantilevers is not the building, and a sum that carries a load no
      // member takes is a number that lies. No project can enter an overhang
      // today (`beamOverhangsM` is written by nothing), so this refuses nothing
      // that exists; it refuses the day one does, instead of designing it wrong.
      if (a == null || b == null) {
        unsolvedSpans.add('${line.name} span ${s + 1}'
            '${line.beams[s].endIsFree ? ' (a cantilever)' : ''}');
        continue;
      }
      totalLoad += w * span * bandFloors;
      for (var l = firstLevel; l <= lastLevel && l < levels; l++) {
        if (nodeOf[l][a] < 0 || nodeOf[l][b] < 0) continue;
        members.add(
          Frame3Member(
            i: nodeOf[l][a],
            j: nodeOf[l][b],
            eModulusKNm2: eModulus,
            gModulusKNm2: gModulus,
            areaM2: beamB * depth,
            // Gravity only: the section that resists vertical bending is
            // b d^3 / 12, and both local axes take it so a beam is equally
            // stiff whichever way the solver's local axes fall.
            inertiaY: inertia,
            inertiaZ: inertia,
            torsionJ: 0.141 * beamB * depth * depth * depth,
            wDownKNm: w,
            label: 'B:${line.name}@${l}s$s',
          ),
        );
      }
    }
  }

  if (lines.isEmpty) {
    throw StateError(
      'the model has no beam line, so the frame has no beam to solve: '
      'columns alone are not the building and their reactions are not its '
      'reactions. Give the model its beam lines before the frame is solved.',
    );
  }
  if (unsolvedSpans.isNotEmpty) {
    throw StateError(
      'the frame has ${unsolvedSpans.length} span(s) it cannot solve '
      '(${unsolvedSpans.join(", ")}): a span with no column at its far end is a '
      'cantilever, and this frame solves a member between two columns or not at '
      'all. Its load is not counted either, so the sum and the members agree. '
      'Design the cantilever as its own member before the frame is solved.',
    );
  }
  if (undDesignedLines.isNotEmpty) {
    throw StateError(
      'the frame has ${lines.length} beam line(s) and ${undDesignedLines.length} '
      'of them are not designed (${undDesignedLines.join(", ")}): a line with no '
      'design has no beam, so this frame is the columns alone and its reactions '
      'are not the building\'s. Design the beam lines before the frame is solved.',
    );
  }

  // One rigid floor per level above the base.
  final diaphragms = <Frame3Diaphragm>[
    for (var l = 1; l < levels; l++)
      if (nodeOf[l].where((n) => n >= 0).length >= 3)
        Frame3Diaphragm(
          nodes: [
            for (final n in nodeOf[l])
              if (n >= 0) n,
          ],
        ),
  ];

  return ModelFrame3(
    frame: Frame3(
      nodes: nodes,
      members: members,
      loads: loads,
      diaphragms: diaphragms,
    ),
    storeys: levels - 1,
    nodeOf: nodeOf,
    memberOfColumn: memberOfColumn,
    totalLoadKN: totalLoad,
  );
}

/// The index in [columns] of the column standing at support [support] of
/// [line], or null when the line has no such support.
int? _columnIndexIn(List<ColumnNode> columns, BeamLine line, int support) {
  final column = support < 0 || support >= line.supports.length
      ? null
      : line.supports[support];
  if (column == null) return null;
  for (var k = 0; k < columns.length; k++) {
    if (columns[k].id == column.id) return k;
  }
  return null;
}


/// The section the model records for one column at one storey, or null.
///
/// Two key shapes are in the tree: `C8#2` from the design, and the plain id
/// from an older reader. The id is used as it is - the columns are named `C8`,
/// not `8`, and a key built as `'C' + id` produced `CC8` and matched nothing,
/// which is how a designed building came to be solved on one section for every
/// column.
(double, double)? _recordedSection(BuildingModel model, String id, int storey) =>
    model.columnSectionsMm['$id#$storey'] ??
    model.columnSectionsMm[id] ??
    model.columnSectionsMm['C$id#$storey'] ??
    model.columnSectionsMm['C$id'];

/// One column's joint moments at one storey, from the space frame.
class SpaceColumnMoment {
  const SpaceColumnMoment({
    required this.columnId,
    required this.storey,
    required this.momentXKNm,
    required this.momentYKNm,
  });

  final String columnId;

  /// 1 for the first storey above the base, in the same order as
  /// [ModelFrame3.memberOfColumn].
  final int storey;

  /// The moment in the X plane at the top of this column, |M_z| of its upper
  /// end: the same quantity the plane frame reports for an X line, so the two
  /// can be put side by side.
  final double momentXKNm;

  /// The moment in the Y plane at the top of this column, |M_y|.
  final double momentYKNm;
}

/// Every column's joint moment per storey, from the one space-frame solve.
///
/// This exists because the column design needs it and it did not: the screen
/// built the 3D moments per line, for display, and the design read the plane
/// frame per line. Two readers of one structure have to read one solve.
///
/// [result] must be the solve of [mf].frame: passing another frame's result
/// would index members that are not these members, so the length is checked
/// rather than trusted.
List<SpaceColumnMoment> spaceColumnMoments(
  ModelFrame3 mf,
  Frame3Result result,
  BuildingModel model,
) {
  if (result.memberForces.length != mf.frame.members.length) {
    throw ArgumentError(
      'spaceColumnMoments: the result has ${result.memberForces.length} '
      'members and the frame has ${mf.frame.members.length}; the moments '
      'would be read off the wrong members.',
    );
  }
  final out = <SpaceColumnMoment>[];
  for (var k = 0; k < model.columns.length; k++) {
    for (var level = 0; level < mf.memberOfColumn.length; level++) {
      // A level the column does not reach has no member and no moment.
      if (mf.memberOfColumn[level][k] < 0) continue;
      final m = result.memberForces[mf.memberOfColumn[level][k]];
      out.add(
        SpaceColumnMoment(
          columnId: model.columns[k].id,
          storey: level + 1,
          momentXKNm: m.momentZJ.abs(),
          momentYKNm: m.momentYJ.abs(),
        ),
      );
    }
  }
  return out;
}

/// One column's governing moment at one storey, and the case that produced it.
class ColumnEnvelopeMoment {
  const ColumnEnvelopeMoment({
    required this.columnId,
    required this.storey,
    required this.momentXKNm,
    required this.momentYKNm,
    required this.governingCaseX,
    required this.governingCaseY,
  });

  final String columnId;
  final int storey;

  /// The largest |M| in each plane over every case solved, and the name of the
  /// case it came from, so a card can say "governed by live on span 2" rather
  /// than printing a number nobody can trace.
  final double momentXKNm;
  final double momentYKNm;
  final String governingCaseX;
  final String governingCaseY;
}

/// What the envelope could and could not compute.
/// One beam's worst end moment over the cases that were solved, and the case
/// that produced it. The column envelope is the node's view; this is the
/// member's, which is what a beam's own design is sized on.
class BeamEnvelopeMoment {
  const BeamEnvelopeMoment({
    required this.label,
    required this.maxMomentKNm,
    required this.governingCase,
  });

  /// The member's label: line and span, as frame3_for_model names it.
  final String label;

  /// The largest absolute end moment any solved case put on it, kN.m.
  final double maxMomentKNm;

  /// The case name that produced it, or null when it was the gravity case.
  final String? governingCase;
}

class Frame3Envelope {
  const Frame3Envelope({
    required this.moments,
    required this.beamMoments,
    required this.columnAxialsKN,
    required this.casesSolved,
    required this.casesMissing,
  });

  final List<ColumnEnvelopeMoment> moments;

  /// Every beam's worst end moment, by member label. Empty when the frame had
  /// no beam members; a caller that reads a beam by name gets null, not a zero.
  final List<BeamEnvelopeMoment> beamMoments;

  /// Each column's largest axial at the lowest storey it stands on, by member
  /// label, over the cases that were solved, kN. The column design's axial was
  /// the two beam lines' reactions and nothing else; this is the frame's own,
  /// which is what a joint balance has to compare against.
  final Map<String, double> columnAxialsKN;

  /// The case names that were solved, in the order they were solved.
  final List<String> casesSolved;

  /// The cases that were NOT solved, each with the reason. A case in here is
  /// not a zero: a column designed on the cases that happen to be present is a
  /// column designed on an accident, so the design refuses when this is not
  /// empty rather than taking what it has.
  final Map<String, String> casesMissing;

  bool get complete => casesMissing.isEmpty;
}

/// One lateral case: a storey force at every level, in one horizontal axis.
///
/// The wind and seismic engines both produce exactly this shape - a force per
/// storey - and the space frame takes it as a nodal load at each column on the
/// level above. The force is shared equally between the columns of a level,
/// which is the rigid diaphragm a floor slab gives: a building whose plan
/// nobody has entered has no other defensible distribution, and an equal share
/// is stated rather than hidden.
/// Which part of the service load a solve carries.
///
/// A combination of clause 3-2-1-1 item ج is arithmetic on D, L and W as
/// separate quantities: W = D + L is the sum of two solves, and a report that
/// names the combination has to be able to show the parts it was made of.
enum ServicePart {
  /// Dead only: the wall and the beam's own weight belong to it.
  dead,

  /// Live only. The wall and the self weight are not live load and are not
  /// carried here: a live-only solve that included them would put the beam's
  /// own weight into the live case.
  live,

  /// The two together: the D + L case of (3-13-a).
  both,
}

/// One span's service line load, kN/m: the unfactored dead and live over the
/// span's own tributary, added. The wall and the beam's own weight are the
/// caller's, because they are per line and not per span.
double _serviceLineKNm(
  BeamLineLoads dead,
  BeamLineLoads live,
  int spanIndex, {
  required double wallKNm,
  required double selfKNm,
  double deadFactor = 1,
  double liveFactor = 1,
}) {
  final int i = spanIndex < dead.momentKNm.length
      ? spanIndex
      : dead.momentKNm.length - 1;
  final int j = spanIndex < live.momentKNm.length
      ? spanIndex
      : live.momentKNm.length - 1;
  return deadFactor * dead.momentKNm[i] +
      liveFactor * live.momentKNm[j] +
      wallKNm +
      selfKNm;
}

/// One span's service load, kN/m, from the model's own unfactored fields.
///
/// Exposed so a test can pin the number a service case is built on, with the
/// arithmetic written beside it: the dead areal load over the span's tributary,
/// the live the same way, the wall and the beam's own weight unfactored. The
/// frame's own service case calls this, so the tested number and the solved one
/// cannot be two numbers.
double serviceLineKNmOf(
  BuildingModel model,
  BeamLine line,
  int spanIndex,
) {
  final lm = model.loads;
  final double? dead = lm.totalDeadKnm2;
  final double? live = lm.liveKnm2;
  if (dead == null || live == null) {
    throw StateError('${line.name}: the model holds no dead or no live load, '
        'so there is no service load to state');
  }
  final BeamLineLoads? d = computeBeamLineLoads(model, line, dead);
  final BeamLineLoads? l = computeBeamLineLoads(model, line, live);
  if (d == null || l == null) {
    throw StateError('${line.name}: the line loads are not computable');
  }
  final design = designBeamLineWithLoads(model, line);
  return _serviceLineKNm(
    d,
    l,
    spanIndex,
    wallKNm: design?.wallKNm ?? 0,
    selfKNm: design?.selfWeightKNm ?? 0,
  );
}

class LateralCase {
  const LateralCase({
    required this.name,
    required this.axis,
    required this.storeyForcesKN,
    this.storeyTorsionKNm = const [],
  }) : assert(axis == 'x' || axis == 'y', "axis is 'x' or 'y'");

  /// The name the envelope prints beside the moment it governs.
  final String name;

  /// 'x' or 'y': which horizontal direction the force pushes in.
  final String axis;

  /// The force at each storey, index 0 being the first storey above the base,
  /// in kN. A storey that carries nothing is 0.0 and stays in the list: the
  /// list is the building's height, not the loads.
  final List<double> storeyForcesKN;

  /// The torsional moment at each storey, in kNm about the vertical, when the
  /// plan is eccentric. Empty is a case that carries none.
  ///
  /// The wind and the seismic modules both compute it - e times the storey
  /// force, or the code's accidental eccentricity - and a frame that takes only
  /// the central force is a frame that misses the push a corner column gets
  /// when the building twists. It is applied as a force pair, not as a nodal
  /// moment: the columns are connected at their tops by a slab that turns as a
  /// rigid body, and the frame has no diaphragm constraint to say so.
  final List<double> storeyTorsionKNm;

  bool get isSeismic => name.toLowerCase().contains('seismic');
}

/// The wall's stiffness factor is not a constant of this file any more. It was
/// 0.5, an assumption this comment said was not a clause - and it stood beside
/// a column at 1.0, so one comparison held two different ideas of what is
/// cracked. cl. 6-1(ي) prints 0.35 for a cracked wall and 0.7 for an uncracked
/// one, and [StiffnessFactors] carries both.

/// The column moments over the cases that break the symmetry.
///
/// Under full gravity every interior joint balances: the two hogging moments
/// either side of it are equal and opposite, so the column carries nothing.
/// What an interior column is designed on is the cases that load one span and
/// not its neighbour - the live load pattern - and, once they are wired, the
/// lateral cases.
///
/// The pattern here is the same shape the plane frame uses: the dead load on
/// every span, the live on one span at a time, plus the all-live case. That is
/// the set that produces the interior moment, and it is a subset of the cases
/// a column must be checked for: wind and seismic are named as missing rather
/// than silently omitted.
/// The envelope, or the reason there is none.
///
/// The same door as [attemptFrame3ForModel] for the callers that solve the
/// whole building: [frame3Envelope] throws the same way, and its callers
/// already have a refusal shape to put the sentence in.
class Frame3EnvelopeAttempt {
  const Frame3EnvelopeAttempt({this.envelope, this.refusal});

  final Frame3Envelope? envelope;
  final String? refusal;

  bool get ok => envelope != null;
}

/// [frame3Envelope], caught. The parameters are passed straight through.
Frame3EnvelopeAttempt attemptFrame3Envelope(
  BuildingModel model, {
  required double fcuMpa,
  double gRatio = 2.4,
  Map<String, int>? columnSideMmByCode,
  int floorsPerGroup = 3,
  Map<String, String> extraMissingCases = const {},
  double? fcuForBeams,
  double? fyForBeams,
  required List<LateralCase> lateralCases,
  StiffnessFactors stiffness = StiffnessFactors.cracked,
  bool baseMomentDesigned = false,
}) {
  try {
    return Frame3EnvelopeAttempt(
      envelope: frame3Envelope(
        model,
        fcuMpa: fcuMpa,
        gRatio: gRatio,
        columnSideMmByCode: columnSideMmByCode,
        floorsPerGroup: floorsPerGroup,
        extraMissingCases: extraMissingCases,
        fcuForBeams: fcuForBeams,
        fyForBeams: fyForBeams,
        lateralCases: lateralCases,
        stiffness: stiffness,
        baseMomentDesigned: baseMomentDesigned,
      ),
    );
  } on StateError catch (e) {
    return Frame3EnvelopeAttempt(refusal: e.message);
  }
}

Frame3Envelope frame3Envelope(
  BuildingModel model, {
  // Required, not defaulted: a concrete grade is the project's, and a frame
  // solved on the engine's own 30 is a frame of another building whose numbers
  // look exactly like real ones. A caller that has no grade does not have a
  // frame, and it refuses by name before it gets here.
  required double fcuMpa,
  double gRatio = 2.4,
  Map<String, int>? columnSideMmByCode,
  int floorsPerGroup = 3,
  Map<String, String> extraMissingCases = const {},
  double? fcuForBeams,
  double? fyForBeams,

  /// The lateral cases: wind in each direction, and seismic where the project
  /// is seismic. Required: a frame built without them is a frame the design
  /// then reads as gravity-only, and nothing on the sheet says so.
  required List<LateralCase> lateralCases,

  /// cl. 6-1(ي): the effective second moments every case below is solved with.
  /// The clause's cracked set by default; [StiffnessFactors.uncracked] is the
  /// exception a caller states.
  StiffnessFactors stiffness = StiffnessFactors.cracked,

  /// Whether the footing is designed to resist moment. Forwarded to every
  /// build below, so the envelope is the envelope of one base condition and not
  /// of two.
  bool baseMomentDesigned = false,

  /// How much of a wall's uncracked lateral stiffness it keeps when the centre
  /// of rigidity is worked out. Null takes the set's own wall factor; a caller
  /// that has read a clause passes that clause's factor instead, and a test
  /// passes 1.0 to see the uncracked answer beside the cracked one.
  double? wallStiffnessFactor,

  /// The width each line is solved with, mm. Forwarded to every case's
  /// build, so the envelope is the envelope of the sections the design
  /// reached and not of the widths the model started from.
  Map<String, int>? beamWidthMmByLine,
}) {
  final spans = <(String, int)>[
    for (final l in model.beamLines)
      for (var s = 0; s < l.beams.length; s++) (l.name, s),
  ];
  // The frame's nodes, once, so a lateral case can be put on the level it
  // belongs to. The node numbering comes off the model and the sections, both
  // of which every case here shares, so the same index is the same column and
  // the same storey in every solve below.
  final double wallFactor = wallStiffnessFactor ?? stiffness.wall;
  final probe = frame3ForModel(
    model,
    fcuMpa: fcuMpa,
    gRatio: gRatio,
    stiffness: stiffness,
    baseMomentDesigned: baseMomentDesigned,
    columnSideMmByCode: columnSideMmByCode,
    floorsPerGroup: floorsPerGroup,
    fcuForBeams: fcuForBeams,
    fyForBeams: fyForBeams,
    beamWidthMmByLine: beamWidthMmByLine,
  );

  for (final c in lateralCases) {
    if (c.storeyTorsionKNm.length > model.floors) {
      throw ArgumentError.value(
        c.name,
        'lateralCases',
        'a case carries torsion at ${c.storeyTorsionKNm.length} storeys and the '
            'building has ${model.floors}',
      );
    }
    if (c.storeyForcesKN.length > model.floors) {
      throw ArgumentError.value(
        c.name,
        'lateralCases',
        'a case carries ${c.storeyForcesKN.length} storeys and the building has '
            '${model.floors}: a force above the roof is not this building',
      );
    }
  }

  // One storey's force, on the columns of the level above it. Equal shares:
  // the floor slab is the diaphragm, and a plan nobody has entered has no
  // better distribution to claim.
  List<Frame3Load> loadsForLateral(LateralCase c) =>
      lateralLoads(
        model,
        probe,
        c,
        wallFactor,
        columnSideMmByCode: columnSideMmByCode,
        floorsPerGroup: floorsPerGroup,
      );

  final cases =
      <
        ({
          String name,
          double Function(String, int) live,
          List<Frame3Load> loads,
        })
      >[
        (
          name: 'gravity, all spans loaded',
          live: (_, __) => 1.0,
          loads: const [],
        ),
        for (final (lineName, spanIndex) in spans)
          (
            name: 'live on $lineName span ${spanIndex + 1}',
            live: (String l, int s) =>
                (l == lineName && s == spanIndex) ? 1.0 : 0.0,
            loads: const <Frame3Load>[],
          ),
        // Gravity in full under each lateral case: a lateral case is a combination,
        // not a load by itself, and a column sized on the wind alone would be sized
        // on a building with no floors.
        for (final c in lateralCases)
          (
            name: c.name,
            live: (String _, int __) => 1.0,
            loads: loadsForLateral(c),
          ),
      ];

  final best = <String, ColumnEnvelopeMoment>{};
  final beamBest = <String, BeamEnvelopeMoment>{};
  final columnAxial = <String, double>{};
  final solved = <String>[];
  // One reduction, eighteen cases: the floor ties and T' K T are geometry, and
  // every case below shares them. The matrix is the same for all of them and
  // only the load vector changes, so the elimination is done once and each case
  // after it is a substitution - the difference between a design that takes
  // seconds and one that takes a moment.
  final share = Frame3Share();
  for (final entry in cases) {
    final mf = frame3ForModel(
      model,
      fcuMpa: fcuMpa,
      gRatio: gRatio,
      stiffness: stiffness,
      baseMomentDesigned: baseMomentDesigned,
      columnSideMmByCode: columnSideMmByCode,
      floorsPerGroup: floorsPerGroup,
      spanLiveFactor: entry.live,
      loads: entry.loads,
      fcuForBeams: fcuForBeams,
      fyForBeams: fyForBeams,
      beamWidthMmByLine: beamWidthMmByLine,
    );
    final r = mf.frame.solve(share: share);
    solved.add(entry.name);
    // The beams' own end moments, from the same solve. The column envelope
    // above is the node's view of what arrives there; a beam is sized on what
    // its own ends carry, which is this.
    for (var mi = 0; mi < mf.frame.members.length; mi++) {
      final String? label = mf.frame.members[mi].label;
      if (label == null) continue;
      if (label.startsWith('C:')) {
        // The base of the column: the lowest storey it stands on.
        final double a = r.memberForces[mi].axialI.abs();
        final double b = r.memberForces[mi].axialJ.abs();
        final double worstAxial = a > b ? a : b;
        final String key = label.substring(2);
        final double? prev = columnAxial[key];
        if (prev == null || worstAxial > prev) columnAxial[key] = worstAxial;
        continue;
      }
      if (!label.startsWith('B:')) continue;
      final Frame3MemberForces f = r.memberForces[mi];
      final double worst = <double>[
        f.momentYI.abs(),
        f.momentYJ.abs(),
        f.momentZI.abs(),
        f.momentZJ.abs(),
      ].reduce((double a, double b) => a > b ? a : b);
      final BeamEnvelopeMoment? prev = beamBest[label];
      if (prev == null || worst > prev.maxMomentKNm) {
        beamBest[label] = BeamEnvelopeMoment(
          label: label,
          maxMomentKNm: worst,
          governingCase: entry.name,
        );
      }
    }
    for (final m in spaceColumnMoments(mf, r, model)) {
      final key = '${m.columnId}|${m.storey}';
      final prev = best[key];
      final xWins = prev == null || m.momentXKNm > prev.momentXKNm;
      final yWins = prev == null || m.momentYKNm > prev.momentYKNm;
      best[key] = ColumnEnvelopeMoment(
        columnId: m.columnId,
        storey: m.storey,
        momentXKNm: xWins ? m.momentXKNm : prev.momentXKNm,
        momentYKNm: yWins ? m.momentYKNm : prev.momentYKNm,
        governingCaseX: xWins ? entry.name : prev.governingCaseX,
        governingCaseY: yWins ? entry.name : prev.governingCaseY,
      );
    }
  }

  final beamMoments = beamBest.values.toList()
    ..sort((a, b) => a.label.compareTo(b.label));

  final moments = best.values.toList()
    ..sort(
      (a, b) => a.columnId == b.columnId
          ? a.storey.compareTo(b.storey)
          : a.columnId.compareTo(b.columnId),
    );

  return Frame3Envelope(
    moments: moments,
    beamMoments: beamMoments,
    columnAxialsKN: columnAxial,
    casesSolved: solved,
    casesMissing: {
      // A lateral family that nobody supplied is named here, so the design
      // cannot take the gravity envelope and call it complete. A family that is
      // supplied is not named: the envelope over its cases is the answer, and
      // the case that governed is printed beside the moment.
      if (!lateralCases.any((c) => c.axis == 'x'))
        'wind, along X':
            'no lateral case pushes along X: the wind case for '
            'this direction has not been applied to the space frame',
      if (!lateralCases.any((c) => c.axis == 'y'))
        'wind, along Y':
            'no lateral case pushes along Y: the wind case for '
            'this direction has not been applied to the space frame',
      if (!lateralCases.any((c) => c.isSeismic))
        'seismic':
            'no seismic case has been applied to the space frame: a '
            'project that is seismic needs one, and a project that is not says '
            'so instead of leaving this empty',
      ...extraMissingCases,
    },
  );
}

/// One storey's force, on the columns of the level above it, for one lateral
/// case. Equal shares across the columns present: the floor slab is the
/// diaphragm, and a plan nobody has entered has no better distribution to
/// claim. The torsion is applied as a force pair about the centre of
/// rigidity, not as a nodal moment - see the notes in the body.
///
/// A function and not a closure because two callers need it: the envelope
/// that sizes the columns, and the base actions that size the footings. Two
/// copies of this distribution would be two buildings.
List<Frame3Load> lateralLoads(
  BuildingModel model,
  ModelFrame3 probe,
  LateralCase c,
  double wallStiffnessFactor, {
  Map<String, int>? columnSideMmByCode,
  int floorsPerGroup = 3,
}) {
  final out = <Frame3Load>[];
  for (var s = 0; s < c.storeyForcesKN.length; s++) {
    final level = s + 1;
    if (level >= probe.nodeOf.length) break;
    // The columns that exist at this level: a level with a hole in it has
    // fewer nodes, and a force shared over a column that is not there is a
    // force that reaches nothing.
    final present = <int>[
      for (var k = 0; k < probe.nodeOf[level].length; k++)
        if (probe.nodeOf[level][k] >= 0) k,
    ];
    if (present.isEmpty) continue;
    // 8-7-3-2-3 item 5, printed p.138: «توزع القوى الأفقية Fi ... على عناصر
    // مقاومة الأحمال الأفقية حسب جساءتها الفعلية». The storey force is shared
    // by the elements' own stiffness, not equally: an equal share gives a
    // 500 mm column and a 250 mm one the same force, and the stiffer element
    // is designed for less than it takes. The stiffnesses are the ones the
    // centre of rigidity below already uses - 12EI/h3, fixed at both ends - so
    // the two read one number and not two that look alike.
    //
    // The walls **are** in this list, on the same scale and with the same
    // cracked factor the centre of rigidity uses for them: E t L^3 / h^3 beside
    // the column's E s^4 / h^3. They were left out, and the force was then
    // resisted twice - the frame distributed the whole storey force over its
    // columns while the wall design divided the same force over its walls.
    // Measured on the reference building: 1477.4 kN applied, 1477.4 kN in the
    // columns and 1477.4 kN in the walls, 2.0x the force.
    final double hStorey = model.storeyHeights != null &&
            model.storeyHeights!.length > s
        ? model.storeyHeights![s]
        : model.storeyHeightM;
    final shareStiffness = <double>[];
    for (final k in present) {
      final col = model.columns[k];
      // One source for the section: the design's map when the caller has one,
      // the model's recorded sections otherwise, and the model's single side
      // only for a project that records none - which [columnSectionsMissing]
      // then says out loud.
      final sideMm = columnSideMmByCode?[columnSectionKey(
            col.id,
            s,
            floorsPerGroup,
          )] ??
          (model.columnSectionsMm['${col.id}#${s + 1}']?.$1 ??
              model.columnSectionsMm[col.id]?.$1) ??
          model.columnSideM * 1000;
      final sideM = sideMm / 1000;
      // The same 12 E I / h^3 the centre of rigidity uses, on one scale:
      // E s^4 / h^3 for a column, E t L^3 / h^3 for a wall.
      shareStiffness.add(
        sideM * sideM * sideM * sideM / (hStorey * hStorey * hStorey),
      );
    }
    // The walls of this storey, in the direction of the push and not across it,
    // on the centre of rigidity's own expression so a wall cannot be stiffer in
    // one place than in the other.
    final int columnCount = shareStiffness.length;
    for (final wall in model.walls ?? const <WallNode>[]) {
      if (wall.level != s) continue;
      // Only a wall the project declares as part of the resisting system takes
      // a share. The model carries no material for a wall, so a masonry wall
      // drawn on the plan is indistinguishable from a shear wall - and handing
      // it 96 % of the storey force is handing it a force it cannot carry.
      // Null is nobody having said, which is not a yes.
      if (wall.seismicWall != true) continue;
      final alongX = (wall.x1 - wall.x0).abs() >= (wall.y1 - wall.y0).abs();
      if (alongX != (c.axis == 'x')) continue;
      final length = alongX
          ? (wall.x1 - wall.x0).abs()
          : (wall.y1 - wall.y0).abs();
      if (length <= 0 || wall.thicknessM <= 0) continue;
      final wallH = wall.heightM > 0 ? wall.heightM : hStorey;
      shareStiffness.add(
        wallStiffnessOnTheColumnScale(
          thicknessM: wall.thicknessM,
          lengthM: length,
          heightM: wallH,
          cracked: wallStiffnessFactor,
        ),
      );
    }
    final shareTotal = shareStiffness.fold(0.0, (a, e) => a + e);
    // Every element's share over the total, and the total is every element:
    // the shares sum to the storey force by construction, which is the check
    // LateralBaseActions prints.
    final allShares = <double>[
      for (final k in shareStiffness)
        shareTotal <= 0
            ? c.storeyForcesKN[s] / present.length
            : c.storeyForcesKN[s] * k / shareTotal,
    ];
    // The columns take their own shares and only theirs: a wall's share handed
    // to a frame node would put the wall's force back on the frame.
    final shares = allShares.take(columnCount).toList();
    // The torsion turns the floor about its own centre of stiffness, which
    // for a plan of equal columns is the centroid of the columns. The force
    // on each column is the rotation's share: M times its lever arm over the
    // sum of the squares of the arms, which is what makes the pair's moment
    // come back to M and its net force come back to zero.
    // Null, not zero: a storey the case does not list is a storey nobody
    // gave a torque, and a torque of zero is a stated symmetric floor.
    final torsion = s < c.storeyTorsionKNm.length
        ? c.storeyTorsionKNm[s]
        : null;
    final arms = <double>[];
    if (torsion != null && torsion != 0) {
      // The lever of a rotation about the vertical: a turn displaces a point
      // along Z in proportion to how far it is along X, and along X in
      // proportion to how far it is along Z. The arm is therefore the
      // coordinate along the wind, not across it - the other one gives a pair
      // of forces that lean on each other instead of turning the floor.
      //
      // It is measured from the centre of rigidity, not from the geometric
      // centre: a floor turns about the point its stiff elements hold, and a
      // plan with unequal columns has that point away from the middle. Using
      // the middle understates the torsion on the stiff side and overstates
      // it on the flexible one.
      final columns = model.columns;
      final heights = model.storeyHeights;
      final h = heights != null && heights.length >= level
          ? heights[level - 1]
          : model.storeyHeightM;
      // Every element that resists a push in this direction, with the point
      // it holds: the columns, then the walls that run along the push.
      final holds = <(double position, double stiffness)>[];
      for (final k in present) {
        final col = columns[k];
        final sideMm =
            columnSideMmByCode?[columnSectionKey(
              col.id,
              s,
              floorsPerGroup,
            )] ??
            model.columnSideM * 1000;
        final sideM = sideMm / 1000;
        // A column's lateral stiffness in one direction, fixed at both ends:
        // 12 E I / h^3. The modulus cancels in the centre of rigidity, so
        // only I/h^3 is needed.
        // 12 E I / h^3 with I = s^4 / 12 is E s^4 / h^3: the 12 cancels. It
        // stood here as s^4 / (12 h^3), twelve times too soft against a wall's
        // t L^3 / h^3 - the wall's own 12 has always cancelled - so the two
        // elements were compared on two different scales.
        // The lever of a torsion about the vertical is the distance measured
        // ACROSS the push, not along it: 8-7-2 p.139 defines x as «بعد العنصر
        // ... مقاسًا في اتجاه متعامد على الاتجاه الذي يتم فيه حساب الأحمال».
        // It stood here as the coordinate along the push, which put every
        // element's arm on the wrong axis.
        holds.add((
          c.axis == 'x' ? col.yM : col.xM,
          (sideM * sideM * sideM * sideM) / (h * h * h),
        ));
      }
      for (final wall in model.walls ?? const <WallNode>[]) {
        // A wall the project does not declare as resisting moves neither the
        // centre of rigidity nor the shares: it is in the building, and it is
        // not in the analysis.
        if (wall.seismicWall != true) continue;
        final alongX = (wall.x1 - wall.x0).abs() >= (wall.y1 - wall.y0).abs();
        // A wall resists only the push in its own plane: one running along X
        // does nothing for a wind along Y, and counting it would put a stiff
        // element where the building has none.
        if (alongX != (c.axis == 'x')) continue;
        final length = alongX
            ? (wall.x1 - wall.x0).abs()
            : (wall.y1 - wall.y0).abs();
        if (length <= 0 || wall.thicknessM <= 0) continue;
        final wallH = wall.heightM > 0 ? wall.heightM : h;
        // In-plane bending of a wall: I = t L^3 / 12, and 12 E I / h^3 - on
        // the cracked section, because a wall that has cracked is not the
        // uncracked rectangle the drawing shows, and a torsion computed on
        // the uncracked one is slightly on the wrong side: it hands the stiff
        // side more of the push than it will take.
        holds.add((
          // Perpendicular to the push, the same rule as the columns above.
          alongX ? (wall.y0 + wall.y1) / 2 : (wall.x0 + wall.x1) / 2,
          wallStiffnessOnTheColumnScale(
            thicknessM: wall.thicknessM,
            lengthM: length,
            heightM: wallH,
            cracked: wallStiffnessFactor,
          ),
        ));
      }
      final total = holds.fold(0.0, (a, e) => a + e.$2);
      if (total <= 0) {
        // Nothing resists this direction: there is no point the floor turns
        // about, and a centre of zero would put the torsion somewhere real.
        throw StateError(
          '${c.name}: no element resists a push along ${c.axis} at storey '
          '$level, so the floor has no centre of rigidity',
        );
      }
      var centre = 0.0;
      for (final e in holds) {
        centre += e.$2 * e.$1;
      }
      centre = centre / total;
      for (final k in present) {
        final col = columns[k];
        arms.add((c.axis == 'x' ? col.yM : col.xM) - centre);
      }
    }
    // The force pair must net to zero on the elements that receive it. The
    // centre of rigidity includes the walls, and a wall is not a member of
    // this frame: the columns' arms then do not add to zero, and the pair left
    // a net horizontal force on the floor that nobody applied - 591 kN on a
    // five-storey frame pushed by 500. The arms are taken about the columns'
    // own centroid for the pair; the torsion moment itself is still the case's,
    // computed about the centre that knows the walls.
    final double meanArm =
        arms.isEmpty ? 0.0 : arms.fold(0.0, (a, r) => a + r) / arms.length;
    final List<double> pairArms = <double>[for (final a in arms) a - meanArm];
    final sumSq = pairArms.fold(0.0, (a, r) => a + r * r);
    for (var pos = 0; pos < present.length; pos++) {
      final n = probe.nodeOf[level][present[pos]];
      final share = shares[pos];
      var fx = c.axis == 'x' ? share : 0.0;
      var fz = c.axis == 'y' ? share : 0.0;
      if (torsion != null && torsion != 0 && sumSq > 0 && pos < arms.length) {
        // A torsion about the vertical adds a shear in the SAME direction as
        // the push, signed by which side of the centre of rigidity the element
        // stands on: an element at distance r across the push takes T r / sum
        // r^2 along the push. It stood here as a force along z - out of the
        // floor, where it changed no lateral design and added a vertical load
        // nobody applied.
        final f = torsion * pairArms[pos] / sumSq;
        if (c.axis == 'x') {
          fx += f;
        } else {
          fx += f;
        }
      }
      out.add(Frame3Load(n, fx: fx, fz: fz));
    }
  }
  return out;
}

/// Why a wall is not an element of the distribution, in one sentence the page
/// prints.
///
/// A 6 m wall at 0.25 m is `t L3 / h3` = 1.648 against 0.000159 for a 500 mm
/// column: including it would hand it 99.9 % of the storey force and leave the
/// frame - the only thing that is solved - carrying 0.1 %. Until a wall is a
/// member of the frame and is designed on its share, the frame takes the whole
/// force, which is conservative for the frame, and the wall is not designed.
const String kWallNotInTheFrameNote =
    'a wall takes a share of the storey force only when the project declares it '
    'part of the resisting system, and then by its own stiffness - bending and '
    'shear - beside the columns\'. The model carries no material for a wall, so '
    'a wall that is not declared is in the building and not in the analysis, and '
    'the frame carries the whole force';

/// The row that says there is nothing to divide with.
///
/// A building whose walls are all undeclared is a frame carrying the whole
/// storey force. That is not a refusal and not a zero: it is what the project
/// said, and the page says it back.
const String kNoMarkedWallNote =
    'no wall is declared as part of the resisting system, so the storey force is '
    'distributed over the frame alone. A wall on the plan that is meant to '
    'resist has to be declared, and it then takes its share by its stiffness';

/// A wall's in-plane stiffness, on the scale the columns are measured on.
///
/// `1 / k = h^3 / (t L^3) + 2.5 h / (t L)`: the first term is the bending of a
/// member fixed at both ends (12 E I / h^3 with I = t L^3 / 12, the same 12 the
/// column's s^4 / h^3 carries), and the second is its shear deformation with
/// G = 0.4 E and A = t L. E cancels against the column's own scale, so this is
/// a shape and not a modulus.
///
/// Bending alone is not the wall's stiffness. On a 5 m wall 3.2 m high - L/h of
/// 1.56, a squat wall - the shear term is 1.5 times the bending term, and a
/// stiffness with only the bending in it hands the wall about 97 % of the storey
/// force against 92 % for the real one. The wall then takes more than it can
/// deliver at the drift it is designed for.
///
/// [cracked] is the centre of rigidity's own factor, applied to the whole
/// stiffness and not to the bending term alone: a cracked wall is softer in both
/// terms, and the factor is there to be conservative in both.
double wallStiffnessOnTheColumnScale({
  required double thicknessM,
  required double lengthM,
  required double heightM,
  double cracked = 0.5,
}) {
  if (thicknessM <= 0 || lengthM <= 0 || heightM <= 0) return 0;
  final double bending = heightM * heightM * heightM /
      (thicknessM * lengthM * lengthM * lengthM);
  final double shear = 2.5 * heightM / (thicknessM * lengthM);
  return cracked / (bending + shear);
}

/// One element's share of one storey's lateral force: its own stiffness, and
/// the force that stiffness takes.
///
/// 8-7-3-2-3 item 5, p.137. The page prints the rule and the frame prints the
/// number: an element with twice the stiffness of its neighbour takes twice the
/// force, and the row that shows only the force leaves the reader unable to
/// check it.
class LateralElementShare {
  const LateralElementShare({
    required this.columnId,
    required this.storey,
    required this.stiffness,
    required this.shareKN,
    required this.totalKN,
    this.directKN = 0,
    this.torsionalKN = 0,
    this.eccentricityM = 0,
  });

  /// What the stiffness alone would give this element, kN: F x k / sum k. The
  /// difference between this and [shareKN] is the moment the floor carries.
  final double directKN;

  /// The part of [shareKN] that the storey's torsion put on this element, kN,
  /// signed by which side of the centre of stiffness it stands on. The opposite
  /// sign takes the same amount away, and the two together sum to zero: a
  /// torsion redistributes, it does not add.
  final double torsionalKN;

  /// The accidental eccentricity the torsion was formed with, m: e_ai = 0.05
  /// L_i, 8-7-2 equation (8-15) p.135.
  final double eccentricityM;

  final String columnId;

  /// 1 for the first storey above the base.
  final int storey;

  /// 12EI/h3, in the units the centre of rigidity uses. Only its ratio to the
  /// other elements means anything, and that is the ratio the share follows.
  final double stiffness;

  /// The force this element takes at this storey, kN, along the case's axis.
  final double shareKN;

  /// The storey force the shares add up to.
  final double totalKN;
}

/// Every element's share of every storey of one lateral case.
///
/// The same arithmetic [lateralLoads] puts on the frame, read out for the page:
/// one place computes it, so the row and the analysis cannot disagree.
List<LateralElementShare> lateralShares(
  BuildingModel model,
  ModelFrame3 probe,
  LateralCase c, {
  Map<String, int>? columnSideMmByCode,
  int floorsPerGroup = 3,
  double wallStiffnessFactor = 0.5,
}) {
  // The distribution the frame is actually loaded with, read here rather than
  // computed a second time. It used to be recomputed by stiffness, and the two
  // agreed only while the case carried no torsion: the moment 8-7-3-2-4 item 1
  // (8-19, p.138) puts on a floor is applied by lateralLoads and was invisible
  // on this page, so the row printed one number for a force the design carried
  // at another. A share read off the frame cannot drift from the frame.
  final List<Frame3Load> loads = lateralLoads(
    model,
    probe,
    c,
    wallStiffnessFactor,
    columnSideMmByCode: columnSideMmByCode,
    floorsPerGroup: floorsPerGroup,
  );
  final bool alongX = c.axis.toLowerCase().startsWith('x');
  final out = <LateralElementShare>[];
  var at = 0;
  for (var s = 0; s < c.storeyForcesKN.length; s++) {
    final level = s + 1;
    if (level >= probe.nodeOf.length) break;
    final StoreyStiffnesses f = _storeyStiffnesses(
      model,
      probe,
      c,
      s,
      columnSideMmByCode: columnSideMmByCode,
      floorsPerGroup: floorsPerGroup,
      wallStiffnessFactor: wallStiffnessFactor,
    );
    if (f.present.isEmpty) continue;
    final List<double> stiffness = <double>[...f.columns, ...f.walls];
    final total = stiffness.fold(0.0, (double a, double e) => a + e);
    for (var pos = 0; pos < f.present.length; pos++) {
      // The stiffness share is what the element would take with no torsion;
      // the frame's own number is what it takes. The difference is the moment
      // the floor was given, and the row can say which of the two it prints.
      final double direct = total <= 0
          ? c.storeyForcesKN[s] / f.present.length
          : c.storeyForcesKN[s] * stiffness[pos] / total;
      final double applied = at < loads.length
          ? (alongX ? loads[at].fx.abs() : loads[at].fy.abs())
          : direct;
      at++;
      out.add(
        LateralElementShare(
          columnId: model.columns[f.present[pos]].id,
          storey: level,
          stiffness: stiffness[pos],
          shareKN: applied,
          totalKN: c.storeyForcesKN[s],
          directKN: direct,
          torsionalKN: applied - direct,
          eccentricityM: s < c.storeyTorsionKNm.length &&
                  c.storeyForcesKN[s] != 0
              ? c.storeyTorsionKNm[s] / c.storeyForcesKN[s]
              : 0,
        ),
      );
    }
  }
  return out;
}

/// The elements that divide one storey's force, and how much of it each kind
/// takes.
class LateralSplit {
  const LateralSplit({
    required this.wallCount,
    required this.wallKN,
    required this.columnCount,
    required this.columnKN,
  });

  /// How many walls take a share: the declared ones, on every storey.
  final int wallCount;

  /// The force the walls take over the whole case, kN.
  final double wallKN;

  final int columnCount;

  /// The force the columns take over the whole case, kN.
  final double columnKN;

  double get totalKN => wallKN + columnKN;
}

/// The one division the analysis makes, summed by kind.
///
/// It is built from the same stiffnesses [lateralShares] reads, so the sentence
/// the page prints and the force the frame is loaded with are one number and not
/// two that happen to agree today.
LateralSplit lateralSplitOf(
  BuildingModel model,
  ModelFrame3 probe,
  LateralCase c, {
  Map<String, int>? columnSideMmByCode,
  int floorsPerGroup = 3,
  double wallStiffnessFactor = 0.5,
}) {
  var wallCount = 0;
  var columnCount = 0;
  var wallKN = 0.0;
  var columnKN = 0.0;
  for (var s = 0; s < c.storeyForcesKN.length; s++) {
    final level = s + 1;
    if (level >= probe.nodeOf.length) break;
    final StoreyStiffnesses f = _storeyStiffnesses(
      model,
      probe,
      c,
      s,
      columnSideMmByCode: columnSideMmByCode,
      floorsPerGroup: floorsPerGroup,
      wallStiffnessFactor: wallStiffnessFactor,
    );
    if (f.present.isEmpty) continue;
    final List<double> stiffness = <double>[...f.columns, ...f.walls];
    final total = stiffness.fold(0.0, (double a, double e) => a + e);
    final double force = c.storeyForcesKN[s];
    if (total <= 0) {
      // Nothing stands in the way of the push: the frame takes the storey, as
      // [lateralShares] divides it.
      columnCount += f.present.length;
      columnKN += force;
      continue;
    }
    for (final double k in f.columns) {
      columnCount++;
      columnKN += force * k / total;
    }
    for (final double k in f.walls) {
      wallCount++;
      wallKN += force * k / total;
    }
  }
  return LateralSplit(
    wallCount: wallCount,
    wallKN: wallKN,
    columnCount: columnCount,
    columnKN: columnKN,
  );
}

/// What stands on one storey and how stiff it is, on the column scale.
class StoreyStiffnesses {
  const StoreyStiffnesses({
    required this.present,
    required this.columns,
    required this.walls,
  });

  /// The column indices standing on this storey.
  final List<int> present;

  /// E s^4 / h^3 for each of [present], in the same order.
  final List<double> columns;

  /// The declared walls on this storey, on the same scale.
  final List<double> walls;
}

StoreyStiffnesses _storeyStiffnesses(
  BuildingModel model,
  ModelFrame3 probe,
  LateralCase c,
  int s, {
  Map<String, int>? columnSideMmByCode,
  int floorsPerGroup = 3,
  double wallStiffnessFactor = 0.5,
}) {
  final present = <int>[
    for (var k = 0; k < probe.nodeOf[s + 1].length; k++)
      if (probe.nodeOf[s + 1][k] >= 0) k,
  ];
  final columns = <double>[];
  for (final k in present) {
    final col = model.columns[k];
    final sideMm = columnSideMmByCode?[columnSectionKey(
          col.id,
          s,
          floorsPerGroup,
        )] ??
        (model.columnSectionsMm['${col.id}#${s + 1}']?.$1 ??
            model.columnSectionsMm[col.id]?.$1) ??
        model.columnSideM * 1000;
    final sideM = sideMm / 1000;
    final hStorey = model.storeyHeights != null &&
            model.storeyHeights!.length > s
        ? model.storeyHeights![s]
        : model.storeyHeightM;
    // E s^4 / h^3, the scale the centre of rigidity and the storey force use:
    // 12 E I / h^3 with I = s^4 / 12 cancels the 12.
    columns.add(sideM * sideM * sideM * sideM / (hStorey * hStorey * hStorey));
  }
  final walls = <double>[];
  for (final wall in model.walls ?? const <WallNode>[]) {
    if (wall.level != s) continue;
    // Only a declared resisting wall takes a share; see [lateralLoads].
    if (wall.seismicWall != true) continue;
    final alongX = (wall.x1 - wall.x0).abs() >= (wall.y1 - wall.y0).abs();
    if (alongX != (c.axis == 'x')) continue;
    final length =
        alongX ? (wall.x1 - wall.x0).abs() : (wall.y1 - wall.y0).abs();
    if (length <= 0 || wall.thicknessM <= 0) continue;
    final wallH = wall.heightM > 0
        ? wall.heightM
        : (model.storeyHeights != null && model.storeyHeights!.length > s
            ? model.storeyHeights![s]
            : model.storeyHeightM);
    walls.add(
      wallStiffnessOnTheColumnScale(
        thicknessM: wall.thicknessM,
        lengthM: length,
        heightM: wallH,
        cracked: wallStiffnessFactor,
      ),
    );
  }
  return StoreyStiffnesses(present: present, columns: columns, walls: walls);
}

/// What one column's base takes under one lateral case, from the frame's own
/// support reactions.
///
/// A footing is designed on the force and the moment that arrive at the bottom
/// of its column. Neither is V_b divided by anything: the storey force is put
/// on the floor, the space frame solves, and each column takes what its own
/// stiffness takes. That is 8-7-3-2-3 item 5 p.138 (the forces distribute over
/// the lateral elements by their actual stiffness), and it is why an equal
/// share is offered nowhere in this file.
class ColumnBaseAction {
  const ColumnBaseAction({
    required this.columnId,
    required this.shearKN,
    required this.overturningKNm,
  });

  /// The model's own column id, so the footing that stands on it can find it.
  final String columnId;

  /// The horizontal force at the base, kN, along the case's axis.
  final double shearKN;

  /// The moment at the base about the horizontal axis across the push, kNm.
  final double overturningKNm;
}

/// The base actions of every column under one case, with the sum checked
/// against the force the case put on the building.
class LateralBaseActions {
  const LateralBaseActions({
    required this.caseName,
    required this.axis,
    required this.columns,
    required this.sumShearKN,
    required this.caseForceKN,
    this.reason,
  });

  final String caseName;
  final String axis;
  final List<ColumnBaseAction> columns;

  /// Sum of the columns' base shears, kN.
  final double sumShearKN;

  /// The force the case itself carries: the sum of its storey forces, which is
  /// the run's own base shear. Null when the case carries no forces at all.
  final double? caseForceKN;

  /// Why there are no actions. Null when there are.
  final String? reason;

  /// What the columns took, minus what the case delivered.
  double? get differenceKN =>
      caseForceKN == null ? null : sumShearKN - caseForceKN!;

  /// True when the distribution adds back to its source.
  ///
  /// A distribution whose sum does not return the original is a wrong
  /// distribution however reasonable each number in it looks, so the caller
  /// refuses on this instead of designing a footing on a share that came from
  /// nowhere.
  bool get addsUp {
    if (reason != null) return false;
    final double? c = caseForceKN;
    if (c == null) return false;
    final double scale = c.abs() > 1 ? c.abs() : 1.0;
    return differenceKN!.abs() <= 1e-6 * scale;
  }
}

/// The base actions of every column under [c], from one solve of the same space
/// frame the column design uses.
///
/// The reactions are read, not the member shears: a reaction is the force the
/// column delivers to the ground in the global axes, which is what a footing
/// stands under, and it carries its own sign so the columns add back to the
/// force that was applied.
LateralBaseActions columnBaseActionsForCase(
  BuildingModel model,
  LateralCase c, {
  required double fcuMpa,
  double gRatio = 2.4,
  Map<String, int>? columnSideMmByCode,
  int floorsPerGroup = 3,
  StiffnessFactors stiffness = StiffnessFactors.cracked,
  double? wallStiffnessFactor,
  bool baseMomentDesigned = false,
  // The beams' grades, required and not defaulted. Without them a beam line
  // has no design, a beam with no design gives the frame no load, and the frame
  // comes back weightless - measured: a 20 kN push on a weightless frame came
  // back as 3.375 kN of reaction, which is not a small error, it is a solve on a
  // structure with no weight in it. The reactions of a weightless frame do not
  // add back to the load applied, so a caller without the grades has no
  // distribution to offer and is made to say so here rather than at the footing.
  required double fcuForBeams,
  required double fyForBeams,
}) {
  final ModelFrame3 probe = frame3ForModel(
    model,
    fcuMpa: fcuMpa,
    gRatio: gRatio,
    stiffness: stiffness,
    baseMomentDesigned: baseMomentDesigned,
    columnSideMmByCode: columnSideMmByCode,
    floorsPerGroup: floorsPerGroup,
    fcuForBeams: fcuForBeams,
    fyForBeams: fyForBeams,
  );
  final List<Frame3Load> loads = lateralLoads(
    model,
    probe,
    c,
    wallStiffnessFactor ?? stiffness.wall,
    columnSideMmByCode: columnSideMmByCode,
    floorsPerGroup: floorsPerGroup,
  );
  if (loads.isEmpty) {
    return LateralBaseActions(
      caseName: c.name,
      axis: c.axis,
      columns: const <ColumnBaseAction>[],
      sumShearKN: 0,
      caseForceKN: null,
      reason: 'the case reaches no column of this model',
    );
  }
  final ModelFrame3 mf = frame3ForModel(
    model,
    fcuMpa: fcuMpa,
    gRatio: gRatio,
    columnSideMmByCode: columnSideMmByCode,
    floorsPerGroup: floorsPerGroup,
    fcuForBeams: fcuForBeams,
    fyForBeams: fyForBeams,
    // Gravity in full under the lateral case, the same way the column envelope
    // puts it there: a lateral case is a combination, not a load by itself.
    spanLiveFactor: (String _, int __) => 1.0,
    loads: loads,
  );
  final Frame3Result r = mf.frame.solve();

  final List<ColumnBaseAction> out = <ColumnBaseAction>[];
  var sum = 0.0;
  for (var k = 0; k < model.columns.length; k++) {
    final int node = mf.nodeOf[0][k];
    if (node < 0) continue;
    final List<double>? reaction = r.reactions[node];
    if (reaction == null) continue;
    // The sign is the engine's own: with the loads put on the floors the
    // reactions sum to the force that was applied - measured, 1477.39 on both
    // sides of a 1477.39 kN case - so nothing is flipped here. A flip would
    // make the sum return the negative of its source and the check would
    // refuse a distribution that is right.
    final double shear = c.axis == 'x' ? reaction[0] : reaction[2];
    final double moment = c.axis == 'x' ? reaction[5].abs() : reaction[3].abs();
    out.add(
      ColumnBaseAction(
        columnId: model.columns[k].id,
        shearKN: shear,
        overturningKNm: moment,
      ),
    );
    sum += shear;
  }
  if (out.isEmpty) {
    return LateralBaseActions(
      caseName: c.name,
      axis: c.axis,
      columns: const <ColumnBaseAction>[],
      sumShearKN: 0,
      caseForceKN: null,
      reason: 'the frame has no reaction at the base of any column',
    );
  }
  return LateralBaseActions(
    caseName: c.name,
    axis: c.axis,
    columns: out,
    sumShearKN: sum,
    caseForceKN: c.storeyForcesKN.fold<double>(
      0,
      (double a, double b) => a + b,
    ),
  );
}

/// One column's lateral actions, built storey by storey.
///
/// The base reaction alone gives the total shear at a column but not the height
/// it acts at, and the column base in this model is pinned: the reaction moment
/// is zero there by the model, not because the footing does not overturn. So the
/// moment is built from the force - sum H_i z_i over the storeys - and H_i comes
/// from a solve with that storey's force alone.
class ColumnLateralAction {
  const ColumnLateralAction({
    required this.columnId,
    required this.shearKN,
    required this.overturningKNm,
  });

  final String columnId;

  /// The horizontal force at the base of this column, kN: the sum of its shares
  /// of every storey's force.
  final double shearKN;

  /// The overturning moment at the base of this column, kNm: sum H_i z_i, with
  /// z_i the height of storey i above the base.
  final double overturningKNm;
}

/// Every column's lateral actions under one case, with both sums checked.
class StoreywiseLateral {
  const StoreywiseLateral({
    required this.caseName,
    required this.axis,
    required this.columns,
    required this.sumShearKN,
    required this.caseForceKN,
    required this.sumOverturningKNm,
    required this.caseOverturningKNm,
    this.reason,
  });

  final String caseName;
  final String axis;
  final List<ColumnLateralAction> columns;
  final double sumShearKN;
  final double caseForceKN;
  final double sumOverturningKNm;
  final double caseOverturningKNm;

  /// Why there are no actions. Null when there are.
  final String? reason;

  /// Both sums return their source: the shears add to the case's own force, and
  /// the moments add to the case's own base moment. A distribution that fails
  /// either is refused whole - a moment repaired from a distribution that does
  /// not close is a number nobody can trace.
  bool get addsUp {
    if (reason != null) return false;
    if (columns.isEmpty) return false;
    final double fs = caseForceKN.abs() > 1 ? caseForceKN.abs() : 1.0;
    final double fm =
        caseOverturningKNm.abs() > 1 ? caseOverturningKNm.abs() : 1.0;
    return (sumShearKN - caseForceKN).abs() <= 1e-6 * fs &&
        (sumOverturningKNm - caseOverturningKNm).abs() <= 1e-6 * fm;
  }
}

/// The lateral actions of every column under [c], one solve per storey.
///
/// Each storey's solve is checked on its own before its share is used: the
/// columns' shears at the base must add to that storey's force. A storey that
/// does not close refuses the whole case, because a moment built from a
/// distribution that does not close is a moment with no source.
StoreywiseLateral storeywiseLateralActions(
  BuildingModel model,
  LateralCase c, {
  required double fcuMpa,
  required double fcuForBeams,
  required double fyForBeams,
  double gRatio = 2.4,
  Map<String, int>? columnSideMmByCode,
  int floorsPerGroup = 3,
  StiffnessFactors stiffness = StiffnessFactors.cracked,
  double? wallStiffnessFactor,
  bool baseMomentDesigned = false,
}) {
  final List<double> heights = model.heightsM;
  final int n = c.storeyForcesKN.length;
  if (n == 0) {
    return StoreywiseLateral(
      caseName: c.name,
      axis: c.axis,
      columns: const <ColumnLateralAction>[],
      sumShearKN: 0,
      caseForceKN: 0,
      sumOverturningKNm: 0,
      caseOverturningKNm: 0,
      reason: 'the case carries no storey force',
    );
  }
  if (n > heights.length) {
    return StoreywiseLateral(
      caseName: c.name,
      axis: c.axis,
      columns: const <ColumnLateralAction>[],
      sumShearKN: 0,
      caseForceKN: 0,
      sumOverturningKNm: 0,
      caseOverturningKNm: 0,
      reason: 'the case has $n storeys and the building has ${heights.length}',
    );
  }

  final Map<String, double> shears = <String, double>{};
  final Map<String, double> moments = <String, double>{};
  final List<String> refusals = <String>[];
  var caseMoment = 0.0;
  var z = 0.0;
  for (var s = 0; s < n; s++) {
    z += heights[s];
    final double f = c.storeyForcesKN[s];
    caseMoment += f * z;
    if (f.abs() < 1e-12) continue;
    final double? torsion = s < c.storeyTorsionKNm.length
        ? c.storeyTorsionKNm[s]
        : null;
    final LateralCase only = LateralCase(
      name: '${c.name}, storey ${s + 1}',
      axis: c.axis,
      storeyForcesKN: <double>[for (var k = 0; k < n; k++) k == s ? f : 0.0],
      storeyTorsionKNm: <double>[
        for (var k = 0; k < n; k++)
          k == s && torsion != null ? torsion : 0.0,
      ],
    );
    final LateralBaseActions a = columnBaseActionsForCase(
      model,
      only,
      fcuMpa: fcuMpa,
      gRatio: gRatio,
      columnSideMmByCode: columnSideMmByCode,
      floorsPerGroup: floorsPerGroup,
      stiffness: stiffness,
      wallStiffnessFactor: wallStiffnessFactor,
      baseMomentDesigned: baseMomentDesigned,
      fcuForBeams: fcuForBeams,
      fyForBeams: fyForBeams,
    );
    if (a.reason != null) {
      refusals.add('storey ${s + 1}: ${a.reason}');
      continue;
    }
    if (!a.addsUp) {
      refusals.add(
        'storey ${s + 1}: the columns took ${a.sumShearKN.toStringAsFixed(2)} '
        'of ${a.caseForceKN?.toStringAsFixed(2)} kN',
      );
      continue;
    }
    for (final ColumnBaseAction col in a.columns) {
      shears[col.columnId] = (shears[col.columnId] ?? 0) + col.shearKN;
      moments[col.columnId] =
          (moments[col.columnId] ?? 0) + col.shearKN * z;
    }
  }
  if (refusals.isNotEmpty) {
    return StoreywiseLateral(
      caseName: c.name,
      axis: c.axis,
      columns: const <ColumnLateralAction>[],
      sumShearKN: 0,
      caseForceKN: 0,
      sumOverturningKNm: 0,
      caseOverturningKNm: 0,
      reason: refusals.join('; '),
    );
  }

  final List<ColumnLateralAction> out = <ColumnLateralAction>[
    for (final String id in shears.keys)
      ColumnLateralAction(
        columnId: id,
        shearKN: shears[id]!,
        overturningKNm: moments[id] ?? 0,
      ),
  ];
  return StoreywiseLateral(
    caseName: c.name,
    axis: c.axis,
    columns: out,
    sumShearKN: out.fold<double>(0, (double a, ColumnLateralAction x) => a + x.shearKN),
    caseForceKN: c.storeyForcesKN.fold<double>(0, (double a, double b) => a + b),
    sumOverturningKNm: out.fold<double>(
      0,
      (double a, ColumnLateralAction x) => a + x.overturningKNm,
    ),
    caseOverturningKNm: caseMoment,
  );
}
