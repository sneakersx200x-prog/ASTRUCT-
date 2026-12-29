// The walls of the model, designed and turned into what the wall plate draws.
//
// Two things this file will not do. It will not read the plan editor, which is
// where a wall's place comes from: the walls are handed in, so the pure-Dart
// engine and the drawing path see the same list. And it will not invent a
// coefficient: k_a and cb_d are the code's, nothing in the app carries them
// yet, and a design run on a number nobody entered is a design for another
// building. A missing input refuses by name, and the refusal says which.

import '../../engine/design/model/building_model.dart';
import '../../engine/design/walls/walls_inputs_of.dart';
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
}) {
  if (walls.isEmpty) {
    refusals?.add('The model holds no wall, so there is no wall plate');
    return const <WallDesign>[];
  }
  final List<String> missing = inputs.missing;
  if (missing.isNotEmpty) {
    refusals?.add(
      'The walls are not computed: ${missing.join(', ')} '
      '${missing.length == 1 ? 'is' : 'are'} not entered',
    );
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
            otherIds: <String>[
              for (final String id in j.segmentIds)
                if (id != w.id) id,
            ],
          ),
      ],
  };

  final Outcome<List<WallDesign>> designed = designWalls(
    <WallInput>[
      for (final WallNode w in walls) ...<WallInput>[
        WallInput(
          id: w.id,
          x0: w.x0,
          y0: w.y0,
          x1: w.x1,
          y1: w.y1,
          t: w.thicknessM * 1000,
          length: _lengthMm(w),
          height: w.heightM * 1000,
          barDiaMm: inputs.verticalBarMm,
          barSpacingMm: inputs.verticalSpacingMm,
          hBarDiaMm: inputs.horizontalBarMm,
          hBarSpacingMm: inputs.horizontalSpacingMm,
          rhoPct: inputs.rhoPct,
          exposureSection: inputs.exposureSection,
          // The wall's own loads, as the model holds them. Null stays null: the
          // engine's row then says the shear was not entered rather than
          // comparing it with a zero.
          qU: w.qUKn,
          puKn: w.puKn,
          m2Knm: w.m2Knm,
          m1Knm: w.m1Knm,
          seismicWall: w.seismicWall,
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
    refusals?.add('The walls are not computed: ${designed.detail}');
    return const <WallDesign>[];
  }
  return (designed as Settled<List<WallDesign>>).value;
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
}) {
  if (walls.isEmpty) {
    refusals?.add('The model holds no wall, so there is no wall plate');
    return const <WallPlateInput>[];
  }
  final List<WallDesign> designs =
      wallDesignsForModel(walls: walls, inputs: inputs, refusals: refusals);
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
