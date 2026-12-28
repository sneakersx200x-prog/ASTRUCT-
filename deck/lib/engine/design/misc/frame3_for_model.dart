import '../loads/beam_loads.dart';
import '../model/building_model.dart';
import '../../input/tools/column_sections.dart';
import '../frame/frame3d.dart';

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
ModelFrame3 frame3ForModel(
  BuildingModel model, {
  // No default. E is 4700*sqrt(fcu), so a frame built on the engine's own 30
  // has the wrong stiffness and hands every column a moment for another
  // building - and it looks exactly like a result. The caller passes the
  // project's grade or does not build the frame.
  required double fcuMpa,
  double gRatio = 2.4,
  List<Frame3Load> loads = const [],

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
  final eModulus = 4700 * _sqrt(fcuMpa) * 1000; // MPa -> kN/m2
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
          // The base does not translate. Rotations stay free: a pad footing
          // resists moment by bearing pressure, not by a fixed end.
          fixX: l == 0,
          fixY: l == 0,
          fixZ: l == 0,
        ),
      );
    }
    nodeOf.add(row);
  }

  final members = <Frame3Member>[];
  final memberOfColumn = <List<int>>[];
  final lines = model.beamLines;
  final depthMm = model.beamDepthPerLine;
  final beamB = model.beamWidthM;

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
        side =
            (model.columnSectionsMm['C${c.id}']?.$1 ??
                model.columnSideM * 1000) /
            1000;
      }
      final inertia = side * side * side * side / 12;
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
  for (final line in lines) {
    final design = designBeamLineWithLoads(
      model,
      line,
      fcu: fcuForBeams,
      fy: fyForBeams
    );
    // A line with no design has no load to give the frame. It is skipped rather
    // than given zero: a beam carrying nothing is a beam that is not there, and
    // the column design refuses the whole model on that input anyway.
    if (design == null) continue;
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
    double wFor(int spanIndex) {
      final f = spanLiveFactor?.call(line.name, spanIndex) ?? 1.0;
      return deadPart + livePart * f;
    }

    final depth = (depthMm[line.name] ?? model.beamDepthM * 1000) / 1000;
    final inertia = beamB * depth * depth * depth / 12;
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
      totalLoad += w * span * bandFloors;
      // The two columns this span joins: the line's own supports, because a
      // span between two grid lines is a span between two columns only while
      // every column on the line exists. Reading support s as grid index s
      // joined a beam to a column the building does not have, and left the
      // beam that runs past it out of the frame entirely.
      final a = _columnIndexIn(columns, line, s);
      final b = _columnIndexIn(columns, line, s + 1);
      if (a == null || b == null) continue;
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

double _sqrt(double v) {
  if (v <= 0) return 0;
  var x = v;
  for (var i = 0; i < 40; i++) {
    x = 0.5 * (x + v / x);
  }
  return x;
}

/// One column's joint moments at one storey, from the space frame.
class SpaceColumnMoment {
  const SpaceColumnMoment({
    required this.columnId,
    required this.storey,
    required this.momentXKNm,
    required this.momentYKNm,
    required this.shearXKN,
    required this.shearYKN,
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

  /// The horizontal shear the member carries, |V| of its two ends, in each
  /// plane. It was computed in `MemberForces` and thrown away here: a footing
  /// needs the horizontal force its column delivers, and the sliding check had
  /// nothing to read. Not the moment over the height - that is a cantilever's
  /// relation, not a frame's.
  final double shearXKN;
  final double shearYKN;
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
double _worse(double a, double b) => a > b ? a : b;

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
      // The worse of the member's two ends, not the top one. A column is
      // designed for the moment at its ends, and reading only the J end sizes
      // the storey below the roof on the moment at the roof instead of on the
      // one at the joint it shares with the storey below.
      out.add(
        SpaceColumnMoment(
          columnId: model.columns[k].id,
          storey: level + 1,
          momentXKNm: _worse(m.momentZI.abs(), m.momentZJ.abs()),
          momentYKNm: _worse(m.momentYI.abs(), m.momentYJ.abs()),
          shearXKN: _worse(m.shearZI.abs(), m.shearZJ.abs()),
          shearYKN: _worse(m.shearYI.abs(), m.shearYJ.abs()),
        ),
      );
    }
  }
  return out;
}

/// What one case puts on one column's base: the footing's own horizontal load
/// and the moment that overturns it.
class FootingLateralKN {
  const FootingLateralKN({
    required this.horizontalXKN,
    required this.horizontalZKN,
    required this.momentXKNm,
    required this.momentZKNm,
    required this.axialKN,
  });

  final double horizontalXKN;
  final double horizontalZKN;
  final double momentXKNm;
  final double momentZKNm;
  final double axialKN;

  /// The horizontal force in the plan, whichever way it pushes, kN.
  double get horizontalKN =>
      _root(horizontalXKN * horizontalXKN + horizontalZKN * horizontalZKN);

  /// The moment it overturns the footing about, kNm, on the same resultant.
  double get overturningKNm =>
      _root(momentXKNm * momentXKNm + momentZKNm * momentZKNm);

  /// A square root without dart:math: Newton from the value itself, which is
  /// monotonic and settles in a few passes for the magnitudes a footing sees.
  static double _root(double v) {
    if (v <= 0) return 0;
    var x = v > 1 ? v / 2 : 1.0;
    for (var i = 0; i < 40; i++) {
      final next = 0.5 * (x + v / x);
      if ((next - x).abs() < 1e-9) return next;
      x = next;
    }
    return x;
  }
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
    required this.shearXKN,
    required this.shearYKN,
  });

  final String columnId;
  final int storey;

  /// The shear the same member carries at the same storey, in each plane.
  ///
  /// It comes from the frame's own member forces, not from the moment over the
  /// height: that division is the relation for a cantilever fixed at its base,
  /// and a frame column's shear is shared with the beams at both ends. The
  /// storey-1 entry is the base shear the column delivers to its footing.
  final double shearXKN;
  final double shearYKN;

  /// The pair of moments one case puts on this column at this storey - the
  /// same case on both axes - and the name of that case, so a card can say
  /// "governed by live on span 2" rather than printing a number nobody can
  /// trace.
  ///
  /// The case kept is the one whose resultant is largest. The two axes are
  /// never mixed across cases: a column designed for the x earthquake's moment
  /// and the y earthquake's moment at once is designed for a state the
  /// building is never in, and it is the difference between a 650 mm column
  /// and an 800 mm one.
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
    this.byCase = const {},
    this.axialsByCase = const {},
    this.beamMomentsByCase = const {},
    this.footingByCase = const {},
  });

  /// Every case on its own, before any envelope: case name to
  /// `columnId|storey` to that case's moments.
  ///
  /// The envelope above is what the design used to read, and an envelope has
  /// already mixed the cases by the time it is one number. A combination is a
  /// sum of named cases with the clause's factors, so it cannot be built from
  /// an envelope: it is built from these.
  final Map<String, Map<String, SpaceColumnMoment>> byCase;

  /// The same, for the axial: case name to `columnId@storey` to that case's
  /// largest axial, kN.
  final Map<String, Map<String, double>> axialsByCase;

  /// What each case puts on each column's base, by column id and case name:
  /// the footing's horizontal load and the moment it is overturned by.
  ///
  /// A footing is checked for sliding and overturning, and both need the
  /// horizontal force arriving at that base - not the building's base shear,
  /// which is the sum over every column. Read from the frame's own reactions at
  /// the base node, so it is the same solve the columns are designed from.
  final Map<String, Map<String, FootingLateralKN>> footingByCase;

  /// Every beam's worst end moment in each case, by member label. The column
  /// envelope above is the node's view; a joint balances the beams against the
  /// columns, so a storey-level check needs the beams of one case and not the
  /// envelope over all of them.
  final Map<String, Map<String, double>> beamMomentsByCase;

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
class LateralCase {
  const LateralCase({
    required this.name,
    required this.axis,
    required this.storeyForcesKN,
    this.storeyTorsionKNm = const [],
    this.torsionAmplification = 0.6,
    this.torsionSign = 1,
  }) : assert(axis == 'x' || axis == 'y', "axis is 'x' or 'y'");

  /// The coefficient of the additional torsion of clause 8-7-3-2-4, read on the
  /// print at pp.6-... no: ECP 201/2012 pp.138-139, Eq **(8-20)**:
  ///
  ///   delta = 1.0 + 0.6 [x / L_e]                          Eq (8-20), p.139
  ///
  /// x is the element's distance from the building's centre in plan, measured
  /// across the direction the earthquake is computed in, and L_e the distance
  /// between the outermost resisting elements on that same line. Item 3 of the
  /// clause takes the signs both ways with one sign for every storey, and item
  /// 4 replaces 0.60 with **1.20** when the analysis is two separate plane
  /// models - the reason the same building can read 1.6 at its edge in one
  /// build and 2.2 in another. The amplification is applied with both signs, so
  /// the pair's moment grows and its net force stays the storey's force.
  final double torsionAmplification;

  /// Which side of the plan the additional torsion's eccentricity is on: +1 or
  /// -1. The clause writes the amplification with both signs because the
  /// eccentricity can be on either side, and the design takes the worse of the
  /// two - so both cases are solved and the envelope keeps the larger force on
  /// each element. One case alone would hand the near side 1 - k x/L_e, which
  /// is a column designed for less than the earthquake puts on it.
  final int torsionSign;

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

/// How much of an uncracked wall's lateral stiffness a cracked wall keeps.
///
/// This is an assumption and it is named as one: no clause in the project's
/// codes gives a factor for a wall's stiffness in a frame analysis, so a value
/// here would be a clause invented. A half is the conservative first step - it
/// takes the walls' share down, which moves the centre of rigidity back toward
/// the columns and puts more of the torsion on them.
///
/// The day a clause is read into the register, this constant becomes that
/// clause's number and the tests that use it say which.
const double kWallCrackedStiffness = 0.5;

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
  /// is seismic. Empty is not "no lateral load" - it is "nobody has applied
  /// them", and the envelope then names them missing rather than designing a
  /// column on gravity alone.
  List<LateralCase> lateralCases = const [],

  /// How much of a wall's uncracked lateral stiffness it keeps when the centre
  /// of rigidity is worked out. Defaults to [kWallCrackedStiffness]; a caller
  /// that has read a clause passes that clause's factor instead, and a test
  /// passes 1.0 to see the uncracked answer beside the cracked one.
  double wallStiffnessFactor = kWallCrackedStiffness,
}) {
  final spans = <(String, int)>[
    for (final l in model.beamLines)
      for (var s = 0; s < l.beams.length; s++) (l.name, s),
  ];
  // The frame's nodes, once, so a lateral case can be put on the level it
  // belongs to. The node numbering comes off the model and the sections, both
  // of which every case here shares, so the same index is the same column and
  // the same storey in every solve below.
  final probe = frame3ForModel(
    model,
    fcuMpa: fcuMpa,
    gRatio: gRatio,
    columnSideMmByCode: columnSideMmByCode,
    floorsPerGroup: floorsPerGroup,
    fcuForBeams: fcuForBeams,
    fyForBeams: fyForBeams,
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
  List<Frame3Load> loadsForLateral(LateralCase c) {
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
      final share = c.storeyForcesKN[s] / present.length;
      // The additional torsion of 8-7-3-2-4: every element's share is scaled by
      // its distance from the building's centre across the push, and the pair
      // of signs keeps the storey's total. The outermost elements are the ones
      // the coefficient is measured between, so L_e is the extent of the
      // columns in the cross direction.
      final List<double> across = <double>[
        for (final int k in present)
          c.axis == 'x' ? model.columns[k].yM : model.columns[k].xM,
      ];
      final double acrossMin = across.reduce((a, b) => a < b ? a : b);
      final double acrossMax = across.reduce((a, b) => a > b ? a : b);
      final double acrossCentre = (acrossMin + acrossMax) / 2;
      final double acrossSpan = acrossMax - acrossMin;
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
          holds.add((
            c.axis == 'x' ? col.xM : col.yM,
            (sideM * sideM * sideM * sideM) / (12.0 * h * h * h),
          ));
        }
        for (final wall in model.walls ?? const <WallNode>[]) {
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
            alongX ? (wall.y0 + wall.y1) / 2 : (wall.x0 + wall.x1) / 2,
            wallStiffnessFactor *
                wall.thicknessM *
                length *
                length *
                length /
                (wallH * wallH * wallH),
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
          arms.add((c.axis == 'x' ? col.xM : col.yM) - centre);
        }
      }
      final sumSq = arms.fold(0.0, (a, r) => a + r * r);
      for (var pos = 0; pos < present.length; pos++) {
        final n = probe.nodeOf[level][present[pos]];
        // delta = 1 + k x / L_e, on the element's own side of the centre.
        final double amplified = acrossSpan > 0
            ? share *
                (1 +
                    c.torsionSign *
                        c.torsionAmplification *
                        (across[pos] - acrossCentre) /
                        acrossSpan)
            : share;
        var fx = c.axis == 'x' ? amplified : 0.0;
        var fz = c.axis == 'y' ? amplified : 0.0;
        if (torsion != null && torsion != 0 && sumSq > 0 && pos < arms.length) {
          // A push along x turned about the vertical gives a force along z, and
          // the other way round. The sign is the arm's own.
          final f = torsion * arms[pos] / sumSq;
          if (c.axis == 'x') {
            fz += f;
          } else {
            fx += f;
          }
        }
        out.add(Frame3Load(n, fx: fx, fz: fz));
      }
    }
    return out;
  }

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
  final byCase = <String, Map<String, SpaceColumnMoment>>{};
  final axialsByCase = <String, Map<String, double>>{};
  final beamMomentsByCase = <String, Map<String, double>>{};
  final footingByCase = <String, Map<String, FootingLateralKN>>{};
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
      columnSideMmByCode: columnSideMmByCode,
      floorsPerGroup: floorsPerGroup,
      spanLiveFactor: entry.live,
      loads: entry.loads,
      fcuForBeams: fcuForBeams,
      fyForBeams: fyForBeams,
    );
    final r = mf.frame.solve(share: share);
    solved.add(entry.name);
    // The beams' own end moments, from the same solve. The column envelope
    // above is the node's view of what arrives there; a beam is sized on what
    // its own ends carry, which is this.
    final Map<String, double> caseAxials = <String, double>{};
    final Map<String, double> caseBeams = <String, double>{};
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
        caseAxials[key] = worstAxial;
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
      caseBeams[label] = worst;
      final BeamEnvelopeMoment? prev = beamBest[label];
      if (prev == null || worst > prev.maxMomentKNm) {
        beamBest[label] = BeamEnvelopeMoment(
          label: label,
          maxMomentKNm: worst,
          governingCase: entry.name,
        );
      }
    }
    final Map<String, SpaceColumnMoment> caseMoments = {};
    for (final m in spaceColumnMoments(mf, r, model)) {
      final key = '${m.columnId}|${m.storey}';
      caseMoments[key] = m;
      final prev = best[key];
      // One case at a time, and the case is kept whole. Taking the largest Mx
      // from one case and the largest My from another puts the earthquake along
      // x and the earthquake along y on the column in the same instant, which
      // is a state the building is never in: on the 15x12 m model that pair
      // alone moved a column from 650 to 800 mm and added 40 per cent of steel.
      //
      // The case that governs is the one whose resultant is largest, and the
      // pair that goes forward is that case's own. Gravity keeps both axes at
      // once, because a dead load bends both frames at the same time.
      final double now = m.momentXKNm * m.momentXKNm + m.momentYKNm * m.momentYKNm;
      final double was = prev == null
          ? -1
          : prev.momentXKNm * prev.momentXKNm + prev.momentYKNm * prev.momentYKNm;
      if (now > was) {
        best[key] = ColumnEnvelopeMoment(
          columnId: m.columnId,
          storey: m.storey,
          momentXKNm: m.momentXKNm,
          momentYKNm: m.momentYKNm,
          governingCaseX: entry.name,
          governingCaseY: entry.name,
          shearXKN: m.shearXKN,
          shearYKN: m.shearYKN,
        );
      }
    }
    // The base reactions of this case: the horizontal force each footing has to
    // hold, and the moment it is overturned by. The base node does not
    // translate, so the reaction there is the whole force the column delivers.
    for (var k = 0; k < model.columns.length; k++) {
      final int node = probe.nodeOf[0][k];
      if (node < 0) continue;
      final List<double>? react = r.reactions[node];
      if (react == null || react.length < 6) continue;
      (footingByCase[model.columns[k].id] ??=
          <String, FootingLateralKN>{})[entry.name] = FootingLateralKN(
        horizontalXKN: react[0],
        horizontalZKN: react[2],
        momentXKNm: react[3],
        momentZKNm: react[5],
        axialKN: react[1],
      );
    }
    byCase[entry.name] = caseMoments;
    axialsByCase[entry.name] = caseAxials;
    beamMomentsByCase[entry.name] = caseBeams;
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
    byCase: byCase,
    axialsByCase: axialsByCase,
    beamMomentsByCase: beamMomentsByCase,
    footingByCase: footingByCase,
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

/// The largest end moment the frame puts on each beam line, by line name.
///
/// One map, computed once from one envelope, for every consumer that designs a
/// beam: the screen, the schedule, the quantities. Two consumers that each
/// solve their own frame are two numbers for one beam, and the engineer sees
/// the difference without being told which is his.
Map<String, double> beamMomentByLine(Frame3Envelope envelope) {
  final Map<String, double> out = <String, double>{};
  for (final BeamEnvelopeMoment b in envelope.beamMoments) {
    final String body = b.label.substring(2);
    final int at = body.lastIndexOf('@');
    if (at <= 0) continue;
    final String line = body.substring(0, at);
    final double? prev = out[line];
    if (prev == null || b.maxMomentKNm > prev) out[line] = b.maxMomentKNm;
  }
  return out;
}
