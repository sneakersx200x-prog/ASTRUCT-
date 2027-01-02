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

import '../../engine/design/misc/frame_beam_pass.dart';
import '../../engine/design/walls/walls_for_model.dart';
import '../../engine/design/column/column_engine.dart';
import '../../engine/results/lateral_cases.dart';
import '../../engine/input/project/project_inputs.dart';
import '../../engine/design/column/columns_config_of.dart';
import '../../engine/design/loads/beam_loads.dart';
import '../../engine/design/model/building_model.dart';
import '../../engine/design/slab/slab_panels_for_model.dart';
import '../../engine/design/slab/slab_ribbed_for_model.dart';
import '../../engine/design/quantities/stair_quantities.dart' show stairSpaceInputFor;
import '../../engine/design/schedule/bar_schedules.dart';
import '../../engine/design/foundation/combined_footing_engine.dart';
import '../../engine/design/foundation/footing_engine.dart';
import '../../engine/design/walls/wall_engine.dart';
import '../../engine/input/project/combined_footing_project.dart';
import '../../engine/input/project/project.dart';
import '../../engine/input/tools/bar_schedule.dart';
import '../plate_kernel.dart';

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
List<BarRow> barRowsOfElement(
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
/// The column config the bar schedule's column rows are designed on.
///
/// One reader for the grades, the app's own: a project that keeps them
/// somewhere other than the slab module answered null here, and the schedule
/// then carried column rows from a design nobody ran - confident, and wrong.
ColumnsConfig barScheduleColumnsConfig(BuildingModel model, Project project) {
  final MaterialsReadiness grades =
      materialsReadiness(ProjectInputs(project: project));
  // The config every footing path designs with, so this schedule's column rows
  // and the footing beside them are the same design: the grades from the
  // project's own reader, and the lateral cases and seismic flag the reading
  // uses.
  return footingsColumnsConfigOf(
    model: model,
    project: project,
    fcu: grades.fcu,
    fy: grades.fy,
  );
}

List<BarRow> barRowsForModel(
  BuildingModel model,
  Project project, {
  List<String>? refusals,

  /// The column design the column rows are built from, when the caller holds
  /// the state that owns it: the app asks `columnsDesignFor` once per model
  /// revision, off the main isolate, and every sheet that needs columns reads
  /// that one design. A caller without a state - the tests - passes none and
  /// this function designs one itself, which is the door the app no longer
  /// uses.
  ColumnsDesign? columns,
}) {
  final rows = <BarRow>[];

  /// The key's own holes filled, without a dictionary lookup: the schedule row
  /// is built for a plate that prints it in the project's language, and a row
  /// that arrives with `{0}` in it is a row with a hole in it in every
  /// language. Where a page has the dictionary it uses trf instead.
  String _fill(String key, List<String> args) {
    var s = key;
    for (var i = 0; i < args.length; i++) {
      s = s.replaceAll('{$i}', args[i]);
    }
    return s;
  }

  void addRefusal(String kind, String code, String reason) {
    rows.addAll(barRowsOfElement(
      notDesignedElementSchedule(kind, code, note: reason),
      refusals: refusals,
    ));
  }

  // Columns: one schedule per storey group the design reached.
  final ColumnsConfig config = barScheduleColumnsConfig(model, project);
  final MaterialsReadiness grades =
      materialsReadiness(ProjectInputs(project: project));
  // The settled design, because that is the one the screen shows and the one
  // the footing beside it was designed on. The single pass reached a section
  // the frame was never solved on: the schedule then carried a column the page
  // above it does not draw, and the footing's own rows could not be counted.
  final ColumnsDesign settled = columns ??
      modelColumnDesignSettled(
          model, lateralCasesOf(project, model: model).cases, config);
  if (settled.refusal != null) {
    // The key and its slots together: a schedule row is text a reader keeps,
    // and a hole in it is a row that says nothing where it should say what.
    addRefusal(
      'Column',
      'COL',
      settled.refusalArgs.isEmpty
          ? settled.refusal!
          : _fill(settled.refusal!, settled.refusalArgs),
    );
  } else {
    for (final ColumnGroupResult g in settled.groups) {
      if (!g.active || g.bMm <= 0 || g.hMm <= 0) continue;
      rows.addAll(
        barRowsOfElement(
          columnElementSchedule(
            g,
            fcu: grades.fcu,
            fy: grades.fy,
          ),
          refusals: refusals,
        ),
      );
    }
  }

  // Beams: one schedule per line the design sized, from the frame's door - the
  // same map the page and the beam sheet read.
  final Map<String, BeamLineDesign> onFrame = beamDesignsForModel(model);
  for (final BeamLine line in model.beamLines) {
    final BeamLineDesign? design = onFrame[line.name];
    if (design == null) {
      addRefusal(
        'Beam',
        line.name,
        beamLineRefusalKey(model, line) ?? 'the design gave no section',
      );
      continue;
    }
    for (final ElementSchedule s in beamElementSchedules(
      model,
      line,
      design,
      project: project,
      coverMm: design.inputs.coverMm,
    )) {
      rows.addAll(barRowsOfElement(s, refusals: refusals));
    }
  }

  // Slabs: one schedule per panel - and a ribbed project's panels are ribbed,
  // so the two-way panel schedule would count a solid slab that is not in the
  // building. The type decides which of the two schedules the panels get.
  final RibbedPanels ribbedPanels = ribbedPanelsForModel(model);
  final bool ribbedProject =
      RibbedInputs.kindFor(project.value<num>('slab', 'type')) != null;
  final SlabPanels panels = slabPanelsForModel(model);
  if (panels.missing.isNotEmpty) {
    addRefusal('Slab', 'SLAB-MISSING',
        'The slab design is missing ${panels.missing.join('; ')}');
  }
  for (var i = 0; i < panels.refused.length; i++) {
    addRefusal('Slab', 'SLAB-REFUSED-${i + 1}', panels.refused[i]);
  }
  for (final SlabPanel panel in panels.panels) {
    if (ribbedProject) break;
    rows.addAll(barRowsOfElement(slabElementSchedule(panel.design, code: panel.id),
        refusals: refusals));
  }

  // The ribbed panels, from the design the model holds. A panel that could not
  // be designed is named, and a row that could not be counted is named too: a
  // schedule that prints nothing where a bar should be reads as a building
  // with no steel there.
  if (ribbedPanels.missing.isNotEmpty) {
    addRefusal('Ribbed slab', 'RIB-MISSING',
        'The ribbed slab design is missing ${ribbedPanels.missing.join('; ')}');
  }
  for (var i = 0; i < ribbedPanels.refused.length; i++) {
    addRefusal('Ribbed slab', 'RIB-REFUSED-${i + 1}', ribbedPanels.refused[i]);
  }
  for (final RibbedPanel panel in ribbedPanels.panels) {
    final ElementSchedule s = ribbedElementSchedule(
      panel,
      // The cover the panel was designed with, from the panel's own inputs:
      // not the project key, and not a 25 the panel may never have been
      // designed at.
      coverMm: panel.inputs.coverMm,
    );
    rows.addAll(barRowsOfElement(s, refusals: refusals));
  }

  // Walls: one schedule per wall the design reached. The designs are the wall
  // plate's own - `wallDesignsForModel` - so the bar on the wall sheet and the
  // bar in this schedule are one bar with one name.
  // A building with no walls is a building with no wall bars, not a schedule
  // with a hole in it: the refusal is for the wall plate, which cannot exist
  // without a wall. Walls that exist and cannot be designed are named.
  final List<WallNode> wallNodes = model.walls ?? const <WallNode>[];
  if (wallNodes.isEmpty) {
    rows.addAll(barRowsOfElement(noWallsInProjectSchedule(), refusals: refusals));
  }
  final List<String> wallRefusals = <String>[];
  final List<WallDesign> wallDesigns = wallNodes.isEmpty
      ? const <WallDesign>[]
      : wallDesignsForModel(
          walls: wallNodes,
          inputs: wallsInputsOf(project, model),
          refusals: wallRefusals,
          project: project,
        );
  for (var i = 0; i < wallRefusals.length; i++) {
    addRefusal('Wall', 'WALL-REFUSED-${i + 1}', wallRefusals[i]);
  }
  for (final WallDesign d in wallDesigns) {
    rows.addAll(
      barRowsOfElement(
        wallElementSchedule(
          d,
          fcu: project.value<num>('slab', 'fcu')?.toDouble(),
          fy: project.value<num>('slab', 'fy')?.toDouble(),
        ),
        refusals: refusals,
      ),
    );
  }

  // Pile caps may be generated from the model and soil path, so absence from
  // the manual pileCap module is not proof that the building has no cap. The
  // saved manual cap's grade refusal is still printed when that module exists.
  // Combined-footing values have no persisted Project reader, so the removed
  // combined-footing absence/refusal builders could only describe an
  // unsupported one-off input, not this schedule's project state.
  final bool manualPileCapInProject = project.has('pileCap', 'pileCount') ||
      project.has('pileCap', 'thickness');
  final double? manualPileCapFcu = project.maybeNumber('pileCap', 'fcu');
  final double? manualPileCapFy = project.maybeNumber('pileCap', 'fy');
  if (manualPileCapInProject &&
      (manualPileCapFcu == null || manualPileCapFy == null)) {
    rows.addAll(barRowsOfElement(
      noPileCapGradesSchedule(fcu: manualPileCapFcu, fy: manualPileCapFy),
      refusals: refusals,
    ));
  }

  // Footings: the same design the footing plate draws.
  final FootingsDesign footings = footingsDesignForModel(model, project);
  if (model.columnsOnBase.isEmpty) {
    if (model.footings?.isNotEmpty == true) {
      addRefusal('Footing', 'F-NO-COLUMN',
          'The model has footing nodes but no ground-floor column locations to design them under.');
    } else {
      rows.addAll(barRowsOfElement(noFootingsInModelSchedule(), refusals: refusals));
    }
  } else if (footings.refusal != null) {
    addRefusal('Footing', 'F-REFUSED', footings.refusal!);
  } else {
    for (var i = 0; i < footings.skipped.length; i++) {
      final skipped = footings.skipped[i];
      final String reasons = skipped.reasons
          .map((FootingReason reason) => reason.en)
          .join('; ');
      addRefusal('Footing', 'F-SKIPPED-${i + 1}',
          '${skipped.column}: $reasons');
    }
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
      rows.addAll(barRowsOfElement(
        footingElementSchedule(footings.config, f),
        refusals: refusals,
        element: 'F${i + 1}',
      ));
    }
  }

  // The combined footing: the eighth element type, and the only one that is
  // not in the building model. It is a footing a man designs on its own page
  // and the project keeps, so it is read from the project and designed here
  // with the same engine the sheet uses. Until this existed a project could
  // design a combined footing, print its sheet, and get a general bar schedule
  // that never mentioned it - seven of the eight types reached the table.
  final CombinedFootingProject combined = CombinedFootingProject.read(project);
  if (combined.edited) {
    final CombinedFootingDesign? design =
        CombinedFootingDesign.tryFrom(combined.input);
    if (design == null) {
      addRefusal(
        'Combined footing',
        'CF1',
        'The combined footing is not designed: '
        '${combined.input.missing.join('; ')}',
      );
    } else {
      rows.addAll(barRowsOfElement(
        combinedFootingElementSchedule(
          design,
          // The footing is the project's own, not the app's starter: without
          // this the element prints SAMPLE INPUT over numbers a man entered.
          fromCells: 'the combined-footing page',
        ),
        refusals: refusals,
        element: 'CF1',
      ));
    }
  }

  // The stair schedule is wired to the building's own space input here, so
  // the former generic stair-gap row is no longer truthful.
  final num? fcu = project.value<num>('slab', 'fcu');
  final num? fy = project.value<num>('slab', 'fy');
  if (fcu == null || fy == null) {
    final missing = <String>[
      if (fcu == null) 'the concrete grade f_cu',
      if (fy == null) 'the steel grade f_y',
    ];
    addRefusal('Stair', 'ST1',
        'The stair schedule is not designed: ${missing.join(' and ')} is not entered');
  } else {
    // The room the stair has: the bay the plan marks. Without it the schedule
    // designed the stair for the module's own 3.60 m opening, so a building
    // whose bay allows a 5.47 m run got no stair bars at all - the schedule
    // said the stair did not fit a room nobody had given it.
    final ElementSchedule? stair = stairScheduleForBuilding(
      project: project,
      fcu: fcu.toDouble(),
      fy: fy.toDouble(),
      spaceInput: stairSpaceInputFor(model),
    );
    if (stair == null) {
      // No bay, no stair: the module's own 3.60 m opening used to stand in for
      // a stair the plan never marked, and the general schedule printed its bars.
      addRefusal('Stair', 'ST1',
          'no stair is on the plan: the bay a stair stands in is marked on the '
          'plan page');
    } else {
      rows.addAll(barRowsOfElement(stair, refusals: refusals));
    }
  }

  // The allowance is informational and deliberately uncounted. Calculate it
  // from counted bars only, so refusals and the allowance itself do not
  // inflate the steel basis.
  final double steelKg = rows.where((BarRow row) => row.isCounted).fold<double>(
        0,
        (double sum, BarRow row) =>
            sum + row.count * row.cutLengthMm / 1000 * row.diameterMm * row.diameterMm / 162,
      );
  if (steelKg > 0) {
    rows.addAll(barRowsOfElement(wasteAllowanceSchedule(steelKg), refusals: refusals));
  }

  return rows;
}
