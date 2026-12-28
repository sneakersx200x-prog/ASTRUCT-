/// What a formwork table prints, computed from the geometry the drawing
/// already has.
///
/// A formwork table with numbers typed beside the drawing is a table the
/// carpenter cannot use. The areas and the levels are the drawing's own
/// numbers multiplied out, so the sheet and the table cannot disagree.
library;

import 'general_plan.dart';

/// One beam as the formwork table needs it.
class FormworkBeam {
  const FormworkBeam({
    required this.mark,
    required this.lengthMm,
    required this.widthMm,
    required this.depthMm,
  });

  final String mark;
  final double lengthMm;
  final double widthMm;
  final double depthMm;
}

/// One line of the formwork table, with the numbers it was computed from.
class FormworkRow {
  const FormworkRow({
    required this.mark,
    required this.sizeMm,
    required this.soffitLevelM,
    required this.sideAreaM2,
    required this.soffitAreaM2,
  });

  final String mark;
  final String sizeMm;
  final String soffitLevelM;
  final double sideAreaM2;
  final double soffitAreaM2;

  List<String> get cells => <String>[
        mark,
        'BEAM',
        sizeMm,
        soffitLevelM,
        sideAreaM2.toStringAsFixed(1),
      ];
}

/// The formwork rows of a set of beams on a floor whose slab is
/// [slabThicknessMm] thick and whose finished level is [floorLevelM].
///
/// The side height is the beam depth less the slab it carries: the side is
/// shut up to the underside of the slab, not to its top.
List<FormworkRow> formworkRowsFrom({
  required List<FormworkBeam> beams,
  required double slabThicknessMm,
  required double floorLevelM,
}) {
  final rows = <FormworkRow>[];
  for (final b in beams) {
    final sideHeightMm = b.depthMm - slabThicknessMm;
    final side = 2 * (b.lengthMm / 1000) * (sideHeightMm / 1000);
    final soffit = (b.lengthMm / 1000) * (b.widthMm / 1000);
    final soffitLevel = floorLevelM - b.depthMm / 1000;
    rows.add(FormworkRow(
      mark: b.mark,
      sizeMm: '${b.widthMm.round()}x${b.depthMm.round()}',
      soffitLevelM: soffitLevel.toStringAsFixed(2),
      sideAreaM2: side,
      soffitAreaM2: soffit,
    ));
  }
  return rows;
}

/// The beams of the plan, so the table is built from the same record the plan
/// draws.
List<FormworkBeam> formworkBeamsFromPlan(
  GeneralPlanInput plan, {
  required Map<String, double> depthByMark,
}) {
  final out = <FormworkBeam>[];
  for (final b in plan.beams) {
    final depth = depthByMark[b.mark];
    if (depth == null) continue;
    final length = (b.x1Mm - b.x0Mm).abs() + (b.y1Mm - b.y0Mm).abs();
    out.add(FormworkBeam(
      mark: b.mark,
      lengthMm: length,
      widthMm: b.widthMm,
      depthMm: depth,
    ));
  }
  return out;
}
