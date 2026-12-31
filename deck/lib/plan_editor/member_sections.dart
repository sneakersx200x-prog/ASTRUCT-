// The section a member is drawn at, on the plan itself.
//
// The drawing states a member's section, its cover and its bars, and it states
// them from the design the engine ran: nothing here computes a bar, a cover or
// a size. A member the engine has not designed has no section, and the plan
// draws nothing for it rather than a section on a default.
import '../engine/design/model/member_keys.dart';
import 'package:astruct/dxf/column_plan_dxf.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/model/building_model.dart';

/// One member's section, in the numbers the design holds.
class MemberSection {
  const MemberSection({
    required this.bMm,
    required this.hMm,
    required this.barCount,
    required this.barDiaMm,
    required this.coverMm,
    required this.tieDiaMm,
    this.code = '',
  });

  /// The two sides of the concrete, mm. [bMm] is the one across the section.
  final double bMm, hMm;

  /// The bars the design placed, and their diameter, mm.
  final int barCount;
  final double barDiaMm;

  /// The cover and the tie's diameter, mm: what the bars stand off the concrete
  /// by, and what holds them there.
  final double coverMm, tieDiaMm;

  /// The group's own name, when the design gave it one.
  final String code;

  /// `30×60`, the section on the drawing. Millimetres are the drawing's unit
  /// for a section and no unit is printed beside it twice.
  String get sizeText =>
      '${bMm.toStringAsFixed(0)}×${hMm.toStringAsFixed(0)}';

  /// `8Ø16`: the count first, the way a bar schedule writes it, and the same
  /// diameter sign the column card and the schedule print - the section sign
  /// ⌀ is not in the drawing font and came out as a box.
  String get barText => '$barCountØ${barDiaMm.toStringAsFixed(0)}';
}

/// The columns' sections, keyed the way the plan names a member: `col:i,j`.
///
/// The key is the model's own grid index, so the plan, the 3D and the schedule
/// name one column with one string and none of them has to know the others.
Map<String, MemberSection> memberSectionsOf(
  BuildingModel? model,
  ColumnsDesign? design,
) {
  if (model == null || design == null) return const <String, MemberSection>{};
  final ColumnsConfig cfg = design.config;
  final Map<String, MemberSection> out = <String, MemberSection>{};
  final ColumnPlanDxf plan = ColumnPlanDxf(model: model, groups: design.groups);
  for (final ColumnNode c in model.columns) {
    final ColumnGroupResult? g = plan.groupFor(c);
    if (g == null) continue;
    if (g.bMm <= 0 || g.hMm <= 0 || g.barCount <= 0) continue;
    out[columnKeyOf(c.i, c.j)] = MemberSection(
      bMm: g.bMm,
      hMm: g.hMm,
      barCount: g.barCount,
      barDiaMm: g.barDiaMm,
      coverMm: cfg.coverMm,
      tieDiaMm: cfg.stirrupDiaMm,
      code: g.code,
    );
  }
  return out;
}
