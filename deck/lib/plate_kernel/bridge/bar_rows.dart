/// Every bar in the building as one list, for the general bar schedule.
///
/// The engine already computes them element by element:
/// `columnElementSchedule`, `beamElementSchedules` and `slabElementSchedule`
/// each return rows with a mark, a diameter, a spacing, a shape, a cut length
/// and a count. This reads those rows and writes nothing back: the mark stays
/// the engine's mark, so a bar on a plate and a bar in the general schedule are
/// the same bar with the same name.
///
/// A schedule built from one element's rows is a sample; a general schedule is
/// the building's, which is why this walks the model rather than a fixture.
library;

import '../../engine/design/column/column_engine.dart';
import '../../engine/results/lateral_cases.dart';
import '../../engine/design/column/columns_config_of.dart';
import '../../engine/design/loads/beam_loads.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/slab/slab_panels_for_model.dart';
import '../../engine/design/slab/slab_ribbed_for_model.dart';
import '../../engine/design/quantities/stair_quantities.dart' show stairSpaceInputFor;
import '../../engine/design/schedule/bar_schedules.dart';
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/design/walls/wall_engine.dart';
import '../../engine/design/walls/walls_inputs_of.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/input/project/crack_section.dart';
import '../../engine/input/covers/cover_inputs.dart';
import '../../engine/input/covers/cover_table.dart';
import '../../engine/input/tools/bar_schedule.dart';
import '../plate_kernel.dart';
import '../../engine/input/project/storage_keys.dart';

/// How many bends the sketch is drawn with, from the shape the engine chose.
int _bends(ScheduleShape shape) => switch (shape) {
      ScheduleShape.straight => 0,
      ScheduleShape.hookedOne => 1,
      ScheduleShape.hookedBoth => 2,
      ScheduleShape.closedLink => 4,
      ScheduleShape.cranked => 4,
    };

/// The rows of one element schedule, as kernel bar rows.
///
/// A row the engine could not count keeps its place, carrying the engine's own
/// reason, and the reason goes to [refusals] with the mark in front of it so the
/// plate prints it under the table. It used to be dropped here, and a drop is
/// the one thing a schedule may not do: the table then said the building held
/// fewer bars than the design does, and no line on the paper named the one that
/// went missing.
///
/// [element] overrides the schedule's own code. A footing's schedule is named
/// after the column it carries, so its rows would print the column's name in
/// the ELEMENT column and a reader counting off the sheet could not tell a pad's
/// bar from a column's.
List<BarRow> _rowsOf(
  ElementSchedule s, {
  List<String>? refusals,
  String? element,
}) {
  final String name = element ?? s.code;
  final List<BarRow> out = <BarRow>[];
  for (final BarScheduleRow r in s.rows) {
    if (r.cannotCount.isNotEmpty) {
      out.add(
        BarRow(
          mark: r.mark,
          diameterMm: r.diameterMm,
          count: 0,
          cutLengthMm: r.cutMm > 0 ? r.cutMm : 0,
          shape: r.shape.letter,
          bends: _bends(r.shape),
          element: name,
          spacingMm: r.spacingMm > 0 ? r.spacingMm : null,
          role: r.role.isEmpty ? null : r.role,
          uncounted: r.cannotCount,
        ),
      );
      refusals?.add('${r.mark}: ${r.cannotCount}');
      continue;
    }
    if (r.cutMm <= 0 || r.count <= 0) continue;
    out.add(
      BarRow(
        mark: r.mark,
        diameterMm: r.diameterMm,
        count: r.count,
        cutLengthMm: r.cutMm,
        shape: r.shape.letter,
        bends: _bends(r.shape),
        element: name,
        spacingMm: r.spacingMm > 0 ? r.spacingMm : null,
        role: r.role.isEmpty ? null : r.role,
      ),
    );
  }
  return out;
}

/// Every bar of the building, in the order the schedule prints them: columns,
/// then beams, then slabs.
///
/// The order is the set's, not the model's, and it is the same on every run: a
/// schedule whose rows move between prints is one nobody can check a delivery
/// against.
///
/// Each element's rows come from the engine's own schedule for that element, so
/// the general schedule and the plate beside it cannot disagree about a bar's
/// length or its name. An element the design refused is named in [refusals] and
/// contributes no rows - a bar of zero length in its place would be a bar nobody
/// chose.
List<BarRow> barRowsForModel(
  BuildingModel model,
  Project project, {
  List<String>? refusals,
}) {
  final rows = <BarRow>[];

  // Columns: one schedule per storey group the design reached.
  final ColumnsConfig config = columnsConfigOf(
    model: model,
    project: project,
    fcu: project.get<num>(StorageKey.slabFcu)?.toDouble(),
    fy: project.get<num>(StorageKey.slabFy)?.toDouble(),
  );
  final ColumnsDesign columns = modelColumnDesign(model, lateralCasesOf(project, model: model).cases, config);
  if (columns.refusal != null) {
    refusals?.add(columns.refusal!);
  } else {
    for (final ColumnGroupResult g in columns.groups) {
      if (!g.active || g.bMm <= 0 || g.hMm <= 0) continue;
      rows.addAll(_rowsOf(columnElementSchedule(g), refusals: refusals));
    }
  }

  // Beams: one schedule per line the design sized.
  for (final BeamLine line in model.beamLines) {
    final BeamLineDesign? design = designBeamLineWithLoads(model, line);
    if (design == null) {
      refusals?.add('${line.name}: '
          '${beamLineRefusalKey(model, line) ?? 'the design gave no section'}');
      continue;
    }
    for (final ElementSchedule s in beamElementSchedules(
      model,
      line,
      design,
      project: project,
      coverMm: design.inputs.coverMm,
    )) {
      rows.addAll(_rowsOf(s, refusals: refusals));
    }
  }

  // Slabs: one schedule per panel - and a ribbed project's panels are ribbed,
  // so the two-way panel schedule would count a solid slab that is not in the
  // building. The type decides which of the two schedules the panels get.
  final RibbedPanels ribbedPanels = ribbedPanelsForModel(model);
  final bool ribbedProject =
      RibbedInputs.kindFor(project.get<num>(StorageKey.slabType)) != null;
  final SlabPanels panels = slabPanelsForModel(model);
  for (final String m in panels.missing) {
    refusals?.add('The slab design is missing $m');
  }
  for (final String r in panels.refused) {
    refusals?.add(r);
  }
  for (final SlabPanel panel in panels.panels) {
    if (ribbedProject) break;
    rows.addAll(_rowsOf(slabElementSchedule(panel.design, code: panel.id),
        refusals: refusals));
  }

  // The ribbed panels, from the design the model holds. A panel that could not
  // be designed is named, and a row that could not be counted is named too: a
  // schedule that prints nothing where a bar should be reads as a building
  // with no steel there.
  for (final String m in ribbedPanels.missing) {
    refusals?.add('The ribbed slab design is missing $m');
  }
  for (final String r in ribbedPanels.refused) {
    refusals?.add(r);
  }
  for (final RibbedPanel panel in ribbedPanels.panels) {
    final ElementSchedule s = ribbedElementSchedule(
      panel,
      // The cover the panel was designed with, from the panel's own inputs:
      // not the project key, and not a 25 the panel may never have been
      // designed at.
      coverMm: panel.inputs.coverMm,
    );
    rows.addAll(_rowsOf(s, refusals: refusals));
  }

  // Walls: one schedule per wall the design reached. The designs are the wall
  // plate's own - `wallDesignsForModel` - so the bar on the wall sheet and the
  // bar in this schedule are one bar with one name.
  // A building with no walls is a building with no wall bars, not a schedule
  // with a hole in it: the refusal is for the wall plate, which cannot exist
  // without a wall. Walls that exist and cannot be designed are named.
  final List<WallNode> wallNodes = model.walls ?? const <WallNode>[];
  final List<WallDesign> wallDesigns = wallNodes.isEmpty
      ? const <WallDesign>[]
      : wallDesignsForModel(
          walls: wallNodes,
          inputs: wallsInputsOf(project, model),
          refusals: refusals,
          project: project,
        );
  for (final WallDesign d in wallDesigns) {
    rows.addAll(_rowsOf(wallElementSchedule(d), refusals: refusals));
  }

  // Footings: the same design the footing plate draws.
  final FootingsDesign footings = footingsDesignForModel(model, project);
  if (footings.refusal != null) {
    refusals?.add(footings.refusal!);
  } else {
    // A pad is named F1, F2 ... in the order the design returns them, and not
    // after the column it carries: its schedule is called C1-G1 because that is
    // the column, and a schedule whose ELEMENT column says C1-G1 for a pad bar
    // and for a column bar cannot be read by element. The order is the
    // engine's and it does not move between runs, so the number is the same on
    // every print. The refusal schedule the app already prints calls a footing
    // F-01, so this is its own convention and not a new one.
    for (var i = 0; i < footings.results.length; i++) {
      final FootingResult f = footings.results[i];
      if (f.sizeBM <= 0 || f.sizeLM <= 0) continue;
      rows.addAll(_rowsOf(
        footingElementSchedule(footings.config, f),
        refusals: refusals,
        element: 'F${i + 1}',
      ));
    }
  }

  // The stair: the building's own, through the one entry that knows whether the
  // space holds it.
  final num? fcu = project.get<num>(StorageKey.slabFcu);
  final num? fy = project.get<num>(StorageKey.slabFy);
  if (fcu != null && fy != null) {
    // The room the stair has: the bay the plan marks. Without it the schedule
    // designed the stair for the module's own 3.60 m opening, so a building
    // whose bay allows a 5.47 m run got no stair bars at all - the schedule
    // said the stair did not fit a room nobody had given it.
    final ElementSchedule stair = stairScheduleForBuilding(
      project: project,
      fcu: fcu.toDouble(),
      fy: fy.toDouble(),
      spaceInput: stairSpaceInputFor(model),
    );
    rows.addAll(_rowsOf(stair, refusals: refusals));
  }

  return rows;
}
