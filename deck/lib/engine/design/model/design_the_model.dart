// ---------------------------------------------------------------------------
// Design the building once, and hand back everything the screens read.
//
// Until this file, the chain was written and tested and called by nobody: the
// slab designer is reached from `slabPanelsForModel`, which had no caller; the
// schedule takes the panels through `scheduleForModel(model, panels:)`, which
// had no caller outside a test; and the bill takes the schedule through
// `QuantityBoard.of`, which no screen imported. Three pieces, each tested on its
// own, and a project that never went through them: the app printed a bill with
// no slab steel in it and called the slab a calculator.
//
// So this is one function, one call, and one place a reader can point at when
// he asks where a number on the screen came from:
//
//   slabs -> panels -> schedule -> columns and footings -> the bill
//
// What it will not do is design on a number nobody entered. A missing grade or a
// missing cover is a gap with a sentence, and the bill is null rather than a
// total with a silent zero inside it.
// ---------------------------------------------------------------------------

import '../../input/project/project_inputs.dart';
import '../column/column_engine.dart';
import '../foundation/footing_engine.dart';
import '../quantities/quantity_board.dart';
import '../schedule/schedule_engine.dart';
import '../slab/slab_panels_for_model.dart';
import '../slab/slab_two_way.dart' show TwoWayDesign;
import 'building_model.dart';

/// Everything one design pass produces, and what stopped the parts it could not.
class ModelDesign {
  const ModelDesign({
    required this.panels,
    required this.schedule,
    required this.columns,
    required this.footings,
    required this.board,
    required this.gaps,
  });

  /// The slab panels the engine designed, and the ones it refused.
  final SlabPanels panels;

  /// The bar schedule, slab marks included.
  final BarSchedule schedule;

  final ColumnsDesign columns;
  final FootingsDesign footings;

  /// The bill, or null where the design is incomplete. Null rather than a total
  /// with a missing part in it: a bill that adds up to less than the building is
  /// the number a reader trusts most and checks least.
  final QuantityBoard? board;

  /// What is missing or was refused, in words, each one naming its input. Empty
  /// when the building was designed end to end.
  final List<String> gaps;

  bool get complete => gaps.isEmpty && board != null;
}

/// Design [model] once. [inputs] is the project's inputs - the same object the
/// model carries - read here for the grades the whole chain stands on, so a
/// project with no grade is refused before anything is sized on a default.
ModelDesign designTheModel(
  BuildingModel model,
  ProjectInputs inputs, {
  ColumnsConfig columns = const ColumnsConfig(),
  FootingsConfig footings = const FootingsConfig(),
}) {
  final gaps = <String>[];

  // The grades first: every engine below takes f_cu and f_y, and a design made
  // on a default grade is a design nobody can price.
  final MaterialsReadiness grades = materialsReadiness(inputs);
  if (grades.fcu == null) gaps.add('the concrete grade f_cu');
  if (grades.fy == null) gaps.add('the steel grade f_y');

  // Slabs: every panel the engine will design, with the ones it refused named.
  final SlabPanels panels = slabPanelsForModel(model);
  gaps.addAll(panels.missing);
  gaps.addAll(panels.refused);

  // The schedule takes the panels. This is the wire that did not exist: the
  // slab marks reach the bar schedule, and through it the bill.
  final BarSchedule schedule = scheduleForModel(
    model,
    panels: <({String id, TwoWayDesign design})>[
      for (final SlabPanel p in panels.panels) p.forSchedule,
    ],
  );

  final ColumnsDesign columnsDesign = modelColumnDesign(model, columns);
  final FootingsDesign footingsDesign = footingsForModel(model, config: footings);

  // The bill is built only when nothing was refused or left out. A partial bill
  // is not a smaller number, it is a wrong one.
  final QuantityBoard? board = panels.complete && gaps.isEmpty
      ? QuantityBoard.of(
          model: model,
          columns: columnsDesign,
          footings: footingsDesign,
          schedule: schedule,
        )
      : null;

  return ModelDesign(
    panels: panels,
    schedule: schedule,
    columns: columnsDesign,
    footings: footingsDesign,
    board: board,
    gaps: gaps,
  );
}
