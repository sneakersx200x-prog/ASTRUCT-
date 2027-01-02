/// The plate kernel: real millimetres in, paper out.
///
/// Six layers, each able to stand on its own:
///
///  * geometry, layers and entities ([geom], [layer], [entity]);
///  * the paper, the scales and the views ([paper], [scale], [plate_view]);
///  * the composer ([layout]) which places views and refuses what does not fit;
///  * the generators ([generators/stair_plate]) which know one element each;
///  * the exporters ([export]) which write PDF, DXF and SVG of one sheet;
///  * the self-check ([verify]) which measures the drawing that came out.
library;

export 'bridge/bar_rows.dart';
export 'bridge/general_notes.dart';
export 'bridge/footing_rows.dart';
export 'bridge/model_rows.dart';
export 'bridge/plate_marks.dart';
export 'bridge/plate_bridge.dart';
export 'bridge/stair_notes.dart';
export 'bridge/reference_building.dart';
export 'bridge/wall_rows.dart';
export '../../engine/design/walls/walls_inputs_of.dart';
export 'src/emit.dart';
export 'src/entity.dart';
export 'src/export/dxf.dart';
export 'src/export/pdf.dart';
export 'src/export/svg.dart';
export 'src/generators/beam_plate.dart';
export 'src/generators/column_plan_plate.dart';
export 'src/generators/column_plate.dart';
export 'src/generators/footing_plate.dart';
export 'claude/bar_schedule_table.dart';
export 'src/generators/schedule_table.dart';
export 'src/generators/formwork_plate.dart';
export 'src/generators/pile_plates.dart';
export 'src/generators/formwork_quantities.dart';
export 'src/generators/general_plan.dart';
export 'src/generators/general_schedule_plate.dart';
export 'src/generators/slab_plan_plate.dart';
export 'src/generators/slab_plate.dart';
export 'src/generators/wall_plate.dart';
export 'src/generators/slab_supports.dart';
export 'src/generators/stair_plate.dart';
export 'src/generators/stair_plate_notes.dart';
export 'src/geom.dart';
export 'src/layer.dart';
export 'src/layout.dart';
export 'src/paper.dart';
export 'src/register.dart';
export 'src/plate_view.dart';
export 'src/scale.dart';
export 'src/verify.dart';
