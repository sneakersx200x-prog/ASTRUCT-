// The walls of the model, designed and turned into what the wall plate draws.
//
// Two things this file will not do. It will not read the plan editor, which is
// where a wall's place comes from: the walls are handed in, so the pure-Dart
// engine and the drawing path see the same list. And it will not invent a
// coefficient: k_a and cb_d are the code's, nothing in the app carries them
// yet, and a design run on a number nobody entered is a design for another
// building. A missing input refuses by name, and the refusal says which.

import '../../engine/design/model/building_model.dart';
import '../../engine/design/walls/lateral_share.dart';
import '../../engine/design/walls/walls_inputs_of.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../engine/input/project/seismic_project.dart'
    show decodeSeismicInput, kSeismicInputKey, kSeismicModule;
import '../../engine/design/seismic/seismic_engine.dart'
    show SeismicReport, SeismicStoreyForce;
import '../../engine/results/seismic_base_shear.dart';
import '../../engine/input/project/plan_topology.dart';
import '../../engine/input/tools/development_length.dart';
import '../../engine/input/tools/outcome.dart';
import '../../engine/design/walls/wall_engine.dart';
import '../plate_kernel.dart';

/// The model's walls, designed.
///
/// One reader of the design step: the wall plate takes the designs for the
/// drawing it makes, and the general bar schedule takes the same designs for
/// the rows it prints. Two calls to `designWalls` would be two walls with one
/// name, and the bar on the plate would not be the bar in the schedule.
List<WallDesign> wallDesignsForModel({
  required List<WallNode> walls,
  required WallInputsOfProject inputs,
  List<String>? refusals,
  // The project, when the caller has it: its own seismic run is what says how
  // much horizontal force the walls of this storey share, and a wall's share of
  // it is the Q_u the shear check of 6-8-3-5 needs. Null leaves Q_u to the
  // engineer's number, and the row says the analysis gave none.
  Project? project,
}) {
  if (walls.isEmpty) {
    refusals?.add(tr('The model holds no wall, so there is no wall plate'));
    return const <WallDesign>[];
  }
  // The wall's own thickness and height come off the plan's row, and a row that
  // carries neither is drawn at the sheet's start value - 250 mm of thickness
  // and 3.0 m of height. That is a number nobody entered, and the design read it
  // as the wall's own: a wall 250 mm thick that he never said was 250 mm thick.
  // A row whose thickness is `NaN` lands in the same default, so the two are
  // refused here together, by wall and by field.
  final List<String> unstated = _unstatedWallFields(project, walls);
  if (unstated.isNotEmpty) {
    refusals?.add(trf(
      'The walls are not computed: {0}',
      <String>[unstated.join(' · ')],
    ));
    return const <WallDesign>[];
  }
  final List<String> missing = inputs.missing;
  if (missing.isNotEmpty) {
    // The sentence goes through the dictionary, both limbs: a refusal printed
    // in English inside an Arabic page is the one failure a reader sees at once.
    refusals?.add(trf(
      missing.length == 1
          ? 'The walls are not computed: {0} is not entered'
          : 'The walls are not computed: {0} are not entered',
      <String>[missing.map(tr).join(', ')],
    ));
    return const <WallDesign>[];
  }
  // Where the walls meet, from the plan the model holds: a wall's own ends are
  // what cl 6-8-3-3-3 (أ) sends the concentrated steel to, and the engine can
  // only say what the paper says about an intersection if it is told there is
  // one. The tolerance is half the thickest wall drawn, because that is how far
  // a wall's end can land off another wall's line and still be that wall's
  // joint - not the 0.05 m that decides whether one corner was drawn twice.
  final double jointToleranceM = walls.isEmpty
      ? 0.10
      : walls
              .map((WallNode w) => w.thicknessM)
              .reduce((double a, double b) => a > b ? a : b) /
          2;
  final PlanTopology topology = analysePlan(
    <PlanSegment>[
      for (final WallNode w in walls)
        PlanSegment(
          PlanPoint(w.x0, w.y0),
          PlanPoint(w.x1, w.y1),
          id: w.id,
        ),
    ],
    jointToleranceM: jointToleranceM <= 0 ? 0.10 : jointToleranceM,
  );
  Map<String, List<WallEndJoint>> endJointsOf = <String, List<WallEndJoint>>{
    for (final WallNode w in walls)
      w.id: <WallEndJoint>[
        for (final PlanJoint j in topology.endsOf(w.id))
          WallEndJoint(
            kind: j.kind.name,
            otherIds: j.others(w.id),
          ),
      ],
  };

  // The intersections on a wall's LENGTH: another wall's end dying into it, or
  // two walls crossing. cl 6-8-3-3-3 (أ) sends concentrated steel to the
  // intersections as well as the ends, and the wall that receives a tee has no
  // joint at either of its own ends - so the end list alone would leave the
  // most common intersection in a plan unmentioned. `meetsOf` is every joint
  // the wall touches; what is left after the ends are taken out is the length.
  // The section of each wall, so a joint can carry the one that ends there:
  // 6-8-3-3-3 (ج) is a percentage of that wall's own section.
  final Map<String, double> acOf = <String, double>{
    for (final WallNode w in walls) w.id: w.thicknessM * 1000 * _lengthMm(w),
  };
  Map<String, List<WallEndJoint>> spanJointsOf = <String, List<WallEndJoint>>{
    for (final WallNode w in walls)
      w.id: <WallEndJoint>[
        for (final PlanJoint j in topology.meetsOf(w.id))
          if (!j.endsOf.contains(w.id) && j.kind != PlanJointKind.loose)
            WallEndJoint(
              kind: j.kind.name,
              otherIds: j.others(w.id),
              alongM: PlanPoint(w.x0, w.y0).distanceTo(j.at),
              endingAcMm2: j.endsOf.isEmpty ? null : acOf[j.endsOf.first],
            ),
      ],
  };

  // The walls' shares of the storey shear, by stiffness, from the project's own
  // base shear. A project with no seismic run gives no share, and every wall's
  // Q_u then stays whatever the engineer entered - never a zero.
  final WallLoads Function(String) loadsOf = inputs.loadsOf;
  final Map<String, LateralShare> shares = wallShearShares(
    walls: walls,
    storeyShearKN:
        project == null ? const <int, double>{} : storeyShearKNOf(project),
    fcuMpa: inputs.fcu,
    separateModels: project == null ? false : _separateModels(project),
  );

  final Outcome<List<WallDesign>> designed = designWalls(
    <WallInput>[
      for (final WallNode w in walls) ...<WallInput>[
        WallInput(
          id: w.id,
          x0: w.x0,
          y0: w.y0,
          x1: w.x1,
          y1: w.y1,
          level: w.level,
          t: w.thicknessM * 1000,
          length: _lengthMm(w),
          height: w.heightM * 1000,
          barDiaMm: inputs.verticalBarMm,
          barSpacingMm: inputs.verticalSpacingMm,
          hBarDiaMm: inputs.horizontalBarMm,
          hBarSpacingMm: inputs.horizontalSpacingMm,
          rhoPct: inputs.rhoPct,
          exposureSection: inputs.exposureSection,
          // The wall's own loads: the project's, and the model's when the
          // caller handed a node that already carries them. Null stays null:
          // the engine's row then says the shear was not entered rather than
          // comparing it with a zero.
          //
          // Q_u is one number. The engineer's, when he entered one, and the
          // analysis's share of the storey shear otherwise; the share travels
          // beside it so the card can print both and the arithmetic uses one.
          qU: loadsOf(w.id).qUKn ?? w.qUKn ?? shares[w.id]?.qUKn,
          qUShare: shares[w.id],
          qUOverridden: loadsOf(w.id).qUKn != null || w.qUKn != null,
          puKn: loadsOf(w.id).puKn ?? w.puKn,
          m2Knm: loadsOf(w.id).m2Knm ?? w.m2Knm,
          m1Knm: loadsOf(w.id).m1Knm ?? w.m1Knm,
          seismicWall: loadsOf(w.id).seismicWall ?? w.seismicWall,
          // The concentrated bars are a count at each end, and the clause sets
          // their area; the count itself comes from the wall's length, not from
          // a number typed beside it.
          endBarCount: null,
          // The wall-level design inputs, as the page entered them: Lf, k, the
          // support case and the bracing class. Null stays null, so the rows
          // that need them say which field they are waiting for instead of
          // comparing a slenderness against a limit nobody chose.
          lf: inputs.designOf(w.id).lfMm,
          k: inputs.designOf(w.id).k,
          support: inputs.designOf(w.id).support,
          bracing: inputs.designOf(w.id).bracing,
          // The plan's own reading of this wall's ends: corner, tee, junction,
          // cross or loose. The engine states the end rule and says the
          // intersection rule is not on the page it holds.
          endJoints: endJointsOf[w.id] ?? const <WallEndJoint>[],
          spanJoints: spanJointsOf[w.id] ?? const <WallEndJoint>[],
        )
      ],
    ],
    WallConfig(
      fcu: inputs.fcu!,
      fy: inputs.fy!,
      fcd: inputs.fcd!,
      dc: inputs.dc!,
      dcs: inputs.dcs!,
      ka: inputs.ka!,
      cbd: inputs.cbd!,
      cover: inputs.coverMm!,
    ),
  );
  if (designed is Refused<List<WallDesign>>) {
    refusals?.add(trf('The walls are not computed: {0}', <String>[designed.detail ?? '']));
    return const <WallDesign>[];
  }
  return (designed as Settled<List<WallDesign>>).value;
}

/// The share of the storey shear each wall takes, by its own stiffness.
///
/// ECP 201-2012 8-7-3-2-3 item 5, p.137 sends the storey forces to the elements
/// that resist them «حسب جساءتها الفعلية» - by their actual stiffness - and
/// 8-7-3-2-4 amplifies the element at the edge of the plan for the torsion. An
/// equal share is not the conservative choice: it drops the torsion, and it
/// hands a 2 m wall the same force as a 4 m one.
///
/// The force is the project's own design base shear, which is the bottom
/// storey's shear - the sum of the storey forces - and so the largest shear a
/// wall of this plan is designed for. An upper storey carries less, and a wall
/// designed on the base shear is designed above its demand rather than below
/// it; the row that prints the number says which force it came from.
///
/// The walls that resist are the ones the model marks as part of the
/// seismic-resisting system. When no wall is marked, every wall is in the
/// division - the plan has nothing else to carry the shear - and the caller's
/// row says so rather than leaving the reader to assume a set.
///
/// Empty when the force is not held or no wall can be divided: no share, and
/// never a share of zero.
Map<String, LateralShare> wallShearShares({
  required List<WallNode> walls,

  /// The shear at each storey, by level, 0 for the ground storey: the sum of
  /// the forces at and above it. Empty is no seismic run, and then no wall has
  /// a share.
  required Map<int, double> storeyShearKN,
  required double? fcuMpa,
  bool separateModels = false,
}) {
  if (storeyShearKN.isEmpty || walls.isEmpty) {
    return const <String, LateralShare>{};
  }
  final bool anyStated = walls.any((WallNode w) => w.seismicWall == true);
  final List<WallNode> resisting = anyStated
      ? <WallNode>[
          for (final WallNode w in walls)
            if (w.seismicWall == true) w
        ]
      : walls;
  if (resisting.isEmpty) return const <String, LateralShare>{};

  final Map<String, LateralShare> out = <String, LateralShare>{};
  // One storey at a time, and one direction at a time inside it: the walls on a
  // storey share that storey's shear, and a wall parallel to the force resists
  // it while the wall across it does not. A wall on a storey the run does not
  // carry gets no share, and its row says so.
  final Set<int> levelSet = <int>{
    for (final WallNode w in resisting) w.level,
  };
  final List<int> levels = levelSet.toList()..sort();
  for (final int level in levels) {
    final double? storeyShear = storeyShearKN[level];
    if (storeyShear == null || storeyShear <= 0) continue;
    final List<WallNode> onLevel = <WallNode>[
      for (final WallNode w in resisting)
        if (w.level == level) w,
    ];
    for (final bool alongX in <bool>[true, false]) {
      final List<WallNode> run = <WallNode>[
        for (final WallNode w in onLevel)
          if (_parallelToX(w) == alongX) w,
      ];
      if (run.isEmpty) continue;
      final List<LateralWall> lateral = <LateralWall>[
        for (final WallNode w in run)
          LateralWall(
            id: w.id,
            thicknessMm: w.thicknessM * 1000,
            lengthMm: _lengthMm(w),
            heightMm: w.heightM * 1000,
            // Across the force, not along it: the torsional lever arm of a wall
            // resisting a force in X is its distance in Y. This is the reading
            // that is not confirmed against the printed clause - see
            // docs/references/seismic-201-readings.md - and it is the one that
            // errs on the high side.
            centrePerpM: alongX ? (w.y0 + w.y1) / 2 : (w.x0 + w.x1) / 2,
          ),
      ];
      final LateralDivision? division = divideLateralForce(
        baseShearKN: storeyShear,
        fcuMpa: fcuMpa,
        walls: lateral,
        // Eq (8-20) on printed p.139: L_e is the distance between the outermost
        // RESISTING elements across the force, and x is measured from the
        // BUILDING's centre - so the two come from different sets of walls, and
        // neither is the centre of stiffness.
        planExtentM: _planExtentM(run, alongX: alongX),
        centreM: _planCentreM(walls, alongX: alongX),
        separateModels: separateModels,
        level: level,
      );
      if (division == null) continue;
      for (final LateralShare share in division.walls) {
        out[share.id] = share;
      }
    }
  }
  return out;
}

/// The shear at each storey of the project's own seismic run, by level, 0 for
/// the ground storey.
///
/// The shear at a storey is the sum of the forces at and above it - the engine's
/// own [SeismicStoreyForce.shearKN], whose levels are 1-based - so the ground
/// storey's shear is the base shear and every storey above it carries less. A
/// project with no run gives an empty map, and then no wall is designed on a
/// share nobody computed.
Map<int, double> storeyShearKNOf(Project project) {
  final SeismicReport? report = seismicReportOf(project);
  final List<SeismicStoreyForce>? forces = report?.values?.forces;
  if (forces == null) return const <int, double>{};
  return <int, double>{
    for (final SeismicStoreyForce f in forces) f.level - 1: f.shearKN,
  };
}

/// True when the wall runs along X, which is the direction whose force it
/// resists. A wall that is neither - a diagonal the plan editor should not have
/// drawn - is taken by its longer side rather than dropped.
bool _parallelToX(WallNode w) => (w.y1 - w.y0).abs() < (w.x1 - w.x0).abs();

/// The building's centre, m, across the force: the midpoint of the plan's own
/// extent in that direction. Eq (8-20) measures x from «مركز المبنى» - the
/// building's centre - and not from the centre of stiffness, which is a
/// different point the moment a plan is not symmetric.
double? _planCentreM(List<WallNode> walls, {required bool alongX}) {
  final double? extent = _planExtentM(walls, alongX: alongX);
  if (extent == null) return null;
  double? lo;
  for (final WallNode w in walls) {
    for (final double v in <double>[
      alongX ? w.y0 : w.x0,
      alongX ? w.y1 : w.x1,
    ]) {
      if (lo == null || v < lo) lo = v;
    }
  }
  if (lo == null) return null;
  return lo + extent / 2;
}

/// The span between the outermost walls of [walls] across the force, m - L_e of
/// Eq (8-20) when the set handed in is the resisting ones.
///
/// Across the force because that is the direction the torsional lever arm is
/// measured in, and it is the walls' own extent rather than a number nobody
/// entered: a smaller extent gives a larger factor, so reading it off the plan
/// is the safe side of a missing input.
double? _planExtentM(List<WallNode> walls, {required bool alongX}) {
  double? lo;
  double? hi;
  for (final WallNode w in walls) {
    for (final double v in <double>[
      alongX ? w.y0 : w.x0,
      alongX ? w.y1 : w.x1,
    ]) {
      if (lo == null || v < lo) lo = v;
      if (hi == null || v > hi) hi = v;
    }
  }
  if (lo == null || hi == null) return null;
  final double extent = hi - lo;
  return extent > 0 ? extent : null;
}

/// cl 8-7-3-2-4 item 4, p.139: 1.2 instead of 0.6 where the two directions are
/// modelled separately. It is the seismic input's own flag; a project that
/// never set it is not the separate-models case.
bool _separateModels(Project project) {
  final String? raw = project.value<String>(kSeismicModule, kSeismicInputKey);
  return decodeSeismicInput(raw)?.separateModels ?? false;
}

/// The wall plates' inputs, from the model's walls and a complete config.
///
/// Every refusal names the wall and the number it is waiting for: a set that
/// silently drops a wall is a set that says the building has fewer walls than
/// it has.
List<WallPlateInput> wallPlateInputsFor({
  required List<WallNode> walls,
  required WallInputsOfProject inputs,
  List<String>? refusals,
  // The plan's grid, when the caller has it: a wall's axis is the line it
  // stands on, and the plan already names those lines. A wall that lies on no
  // line gets no name rather than a guessed one.
  List<GridLine> xLines = const <GridLine>[],
  List<GridLine> yLines = const <GridLine>[],
  Project? project,
}) {
  if (walls.isEmpty) {
    refusals?.add(tr('The model holds no wall, so there is no wall plate'));
    return const <WallPlateInput>[];
  }
  final List<WallDesign> designs = wallDesignsForModel(
    walls: walls,
    inputs: inputs,
    refusals: refusals,
    project: project,
  );
  if (designs.isEmpty) return const <WallPlateInput>[];

  // The lap: the engine's development length for this bar, and the splice rule
  // of item ج on 4-58. Whether the steel at the section is less than twice what
  // is required is read from the design's own two areas, not assumed; a wall's
  // vertical bars are all spliced at the floor, which is what makes the second
  // condition true.
  final List<WallPlateInput> out = <WallPlateInput>[];
  for (final WallDesign d in designs) {
    final double? vDia = d.barDiaMm;
    final double? vSpace = d.barSpacingMm;
    final double? hDia = d.horizontalBarDiaMm;
    final double? hSpace = d.horizontalBarSpacingMm;
    if (vDia == null || vSpace == null || hDia == null || hSpace == null) {
      refusals?.add('${d.input.id}: the design placed no distributed steel');
      continue;
    }
    final double ld = developmentLengthMm(
      phiMm: vDia,
      fy: inputs.fy!,
      fcu: inputs.fcu!,
      surface: BarSurface.deformed,
    );
    final double provided = d.asProvidedPerFaceMm2 ?? 0;
    final double required = d.areq ?? 0;
    final double lap = tensionLapMm(
      ldMm: ld,
      lessThanTwiceRequired: required > 0 && provided < 2 * required,
      moreThanHalfSpliced: true,
    );
    final WallNode node = walls.firstWhere((WallNode w) => w.id == d.input.id);
    final bool horizontal = (node.y0 - node.y1).abs() < 0.01;
    String? axis;
    for (final GridLine l in horizontal ? yLines : xLines) {
      // The node is in metres and the plan's lines are in millimetres.
      if ((l.atMm - (horizontal ? node.y0 : node.x0) * 1000).abs() < 1) {
        axis = l.name;
        break;
      }
    }
    out.add(WallPlateInput(
      mark: d.input.id,
      lengthMm: d.input.length ??
          _lengthMm(
            WallNode(
              id: d.input.id,
              x0: d.input.x0 ?? 0,
              y0: d.input.y0 ?? 0,
              x1: d.input.x1 ?? 0,
              y1: d.input.y1 ?? 0,
              thicknessM: (d.input.t ?? 0) / 1000,
              heightM: (d.input.height ?? 0) / 1000,
            ),
          ),
      heightMm: d.input.height ?? 0,
      thicknessMm: d.input.t ?? 0,
      coverMm: d.coverMm,
      meshes: <WallMesh>[
        WallMesh(
          mark: 'V',
          diameterMm: vDia,
          spacingMm: vSpace,
          direction: 'vertical',
        ),
        WallMesh(
          mark: 'H',
          diameterMm: hDia,
          spacingMm: hSpace,
          direction: 'horizontal',
        ),
      ],
      fcu: inputs.fcu,
      fy: inputs.fy,
      ldMm: ld,
      lapMm: lap,
      axisLabel: axis,
      rhoPct: inputs.rhoPct,
      // The shear row travels to the plate in the engine's own words: the plate
      // is what the engineer holds, and a wall with no Q_u is a wall nobody has
      // checked against 6-8-3-5.
      shearNote: d.shear65Check,
    ));
  }
  return out;
}

double _lengthMm(WallNode w) {
  final double dx = (w.x1 - w.x0) * 1000;
  final double dy = (w.y1 - w.y0) * 1000;
  return (dx * dx + dy * dy) <= 0 ? 0 : math_sqrt(dx * dx + dy * dy);
}

double math_sqrt(double v) {
  var x = v;
  if (x <= 0) return 0;
  var guess = x / 2;
  for (var i = 0; i < 40; i++) {
    guess = (guess + x / guess) / 2;
  }
  return guess;
}

/// The wall fields the project's rows do not state, by wall: the thickness and
/// the height.
///
/// The model carries a thickness, not whether it was stated: a row with no
/// thickness is read at 250 mm and a row with `NaN` in it at the same 250 mm, so
/// after the model is built the two are one number. The row is read here, before
/// the drawing's start value is mistaken for a number the engineer entered.
List<String> _unstatedWallFields(Project? project, List<WallNode> walls) {
  final Object? raw = project?.modules['walls']?['rows'];
  if (raw is! List) return const <String>[];
  final Map<String, Map<String, dynamic>> byId = <String, Map<String, dynamic>>{
    for (final Object? r in raw)
      if (r is Map) '${r['id'] ?? ''}': r.cast<String, dynamic>(),
  };
  bool stated(Object? v) {
    if (v is! num) return false;
    final double d = v.toDouble();
    return d.isFinite && d > 0;
  }

  final List<String> out = <String>[];
  for (final WallNode w in walls) {
    final Map<String, dynamic>? row = byId[w.id];
    if (!stated(row?['t'])) {
      out.add('${w.id}: ${tr('the thickness is not stated')}');
    }
    if (!stated(row?['h'])) {
      out.add('${w.id}: ${tr('the height is not stated')}');
    }
  }
  return out;
}
