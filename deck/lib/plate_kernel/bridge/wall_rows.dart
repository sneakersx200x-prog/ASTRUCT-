// The walls of the model, designed and turned into what the wall plate draws.
//
// Two things this file will not do. It will not read the plan editor, which is
// where a wall's place comes from: the walls are handed in, so the pure-Dart
// engine and the drawing path see the same list. And it will not invent a
// coefficient: k_a and cb_d are the code's, nothing in the app carries them
// yet, and a design run on a number nobody entered is a design for another
// building. A missing input refuses by name, and the refusal says which.

import '../../engine/design/model/building_model.dart';
import '../../engine/input/project/project.dart';
import '../../l10n/l10n.dart';
import '../../engine/design/seismic/seismic_engine.dart'
    show SeismicStoreyForce;
import '../../engine/input/tools/development_length.dart';
import '../../engine/design/walls/wall_engine.dart';
import '../../engine/design/walls/walls_for_model.dart';
import '../plate_kernel.dart';

/// The model's walls, designed.
///
/// One reader of the design step: the wall plate takes the designs for the
/// drawing it makes, and the general bar schedule takes the same designs for
/// the rows it prints. Two calls to `designWalls` would be two walls with one
/// name, and the bar on the plate would not be the bar in the schedule.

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

/// The shear at each storey of the project's own seismic run, by level, 0 for
/// the ground storey.
///
/// The shear at a storey is the sum of the forces at and above it - the engine's
/// own [SeismicStoreyForce.shearKN], whose levels are 1-based - so the ground
/// storey's shear is the base shear and every storey above it carries less. A
/// project with no run gives an empty map, and then no wall is designed on a
/// share nobody computed.

/// True when the wall runs along X, which is the direction whose force it
/// resists. A wall that is neither - a diagonal the plan editor should not have
/// drawn - is taken by its longer side rather than dropped.
/// The building's centre, m, across the force: the midpoint of the plan's own
/// extent in that direction. Eq (8-20) measures x from «مركز المبنى» - the
/// building's centre - and not from the centre of stiffness, which is a
/// different point the moment a plan is not symmetric.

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
          wallLengthMm(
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


/// The wall fields the project's rows do not state, by wall: the thickness and
/// the height.
///
/// The model carries a thickness, not whether it was stated: a row with no
/// thickness is read at 250 mm and a row with `NaN` in it at the same 250 mm, so
/// after the model is built the two are one number. The row is read here, before
/// the drawing's start value is mistaken for a number the engineer entered.
