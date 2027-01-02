// The model's walls, designed - the computation, with no drawing in it.
//
// It lived in `plate_kernel/bridge/wall_rows.dart`, which is where the wall
// plate is built: the design step and the drawing of it shared a file, so the
// only caller of `designWalls` was the drawing path. That is why a wall was
// drawn on the plates and never reached the report - the report had no way to
// ask for a wall design without pulling a plate in after it.
//
// Nothing here draws. The functions that turn a wall into a plate stayed where
// they were; what moved is the arithmetic: the inputs, the shear share each
// wall takes, the design itself, and the fields the design is still short of.
import '../../input/project/project.dart';
import '../../input/project/seismic_project.dart';
import '../../input/tools/outcome.dart';
import '../../input/project/plan_topology.dart';
import '../../../l10n/l10n.dart';
import '../model/building_model.dart';
import '../seismic/seismic_engine.dart';
import '../../results/seismic_base_shear.dart';
import 'lateral_share.dart';
import 'wall_engine.dart';
import 'walls_inputs_of.dart';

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
  // The project's own rows are read before the model's walls, because a row
  // whose position is not a number never reaches the model: the model drops it
  // and the page used to say "the model holds no wall" about a wall the
  // engineer drew and can see on the plan. The row that vanished is named here,
  // by wall and by field.
  final List<String> unstated = _unstatedWallFields(project, walls);
  if (unstated.isNotEmpty) {
    refusals?.add(trf(
      'The walls are not computed: {0}',
      <String>[unstated.join(' · ')],
    ));
    return const <WallDesign>[];
  }
  if (walls.isEmpty) {
    refusals?.add(tr('The model holds no wall, so there is no wall plate'));
    return const <WallDesign>[];
  }
  // The bar the wall is detailed to comes from the frame, and the frame refuses
  // to solve a building whose beam lines carry no design. The wall waits for
  // that bar; the page says which, by the engine's own sentence, instead of the
  // exception reaching the screen as a crash.
  final String? frameReason = inputs.frameReason;
  if (frameReason != null) {
    refusals?.add(
      trf('The walls are not computed: {0}', <String>[frameReason]),
    );
    return const <WallDesign>[];
  }
  // The wall's own thickness and height come off the plan's row, and a row that
  // carries neither is drawn at the sheet's start value - 250 mm of thickness
  // and 3.0 m of height. That is a number nobody entered, and the design read it
  // as the wall's own: a wall 250 mm thick that he never said was 250 mm thick.
  // A row whose thickness is `NaN` lands in the same default, so the two are
  // refused here together, by wall and by field.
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
    for (final WallNode w in walls) w.id: w.thicknessM * 1000 * wallLengthMm(w),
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
          length: wallLengthMm(w),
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

bool _parallelToX(WallNode w) => (w.y1 - w.y0).abs() < (w.x1 - w.x0).abs();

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
            lengthMm: wallLengthMm(w),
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

Map<int, double> storeyShearKNOf(Project project) {
  final SeismicReport? report = seismicReportOf(project);
  final List<SeismicStoreyForce>? forces = report?.values?.forces;
  if (forces == null) return const <int, double>{};
  return <int, double>{
    for (final SeismicStoreyForce f in forces) f.level - 1: f.shearKN,
  };
}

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

double wallLengthMm(WallNode w) {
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

  // A coordinate is a position, not a size: zero is a real coordinate and a
  // negative one is off the grid, so the test here is finiteness and not `> 0`.
  // An `x1` of NaN reads as a wall of NaN length, and every area and every
  // steel number behind it is NaN while the row prints as a design - the same
  // unsafe direction as a NaN thickness, on the input next to it.
  bool placed(Object? v) => v is num && v.toDouble().isFinite;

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
  // A row whose position is not a number never reaches the model, so it is not
  // in `walls` above: the loop over the model would have dropped it without a
  // word. The check reads the project's own rows, so the wall that vanished is
  // named instead of counted.
  for (final MapEntry<String, Map<String, dynamic>> e in byId.entries) {
    for (final String key in <String>['x0', 'y0', 'x1', 'y1']) {
      if (!placed(e.value[key])) {
        out.add('${e.key}: ${tr('the position is not a number')}');
        break;
      }
    }
  }
  return out;
}
