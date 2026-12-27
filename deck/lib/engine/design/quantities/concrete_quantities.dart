// The concrete a building takes: one figure per element, and one place that
// measures the two elements nobody measured.
//
// The old app printed two different concrete totals for one project, on two
// screens. The dashboard took its total from the footings' design alone; the
// materials card took `(V_rc + V_pc) * 1.03` from a volume the dashboard never
// produced. The man prices work off that number, so the two screens disagreed
// about the money.
//
// The rule that fixes it is one source per quantity:
//
//   * the footings, the columns and the pile cap are counted by their own
//     designs - this file reads their volumes and never re-derives one;
//   * the slabs and the beams have no design that rolls up a volume, so they are
//     measured here, from the model's own geometry, once;
//   * the total is the sum of the parts, by construction. It cannot disagree
//     with the lines printed beside it because it is them.
//
// What the slab and beam measure assumes, and says: the slab is the whole floor
// area at the slab's thickness, and a beam is its width times the depth below
// the slab times the clear length between column faces. The slab therefore
// already counts the strip over each beam, the beam counts only what hangs
// below it, and the columns count their full height. Nothing is counted twice
// and nothing is left out.
//
// An element the project has not designed is named with the reason, and it
// adds nothing: a total short of a member he was not told about is worse than a
// number he knows is partial.
import 'dart:math' as math;

import '../layout/layout_engine.dart' show polygonArea;
import '../../input/text/l10n.dart';
import '../column/column_engine.dart';
import '../foundation/footing_engine.dart';
import '../foundation/pile_cap_engine.dart';
import '../model/building_model.dart';
import 'concrete_rows.dart';

/// One element's concrete: the number, or why there is none.
class ConcretePart {
  const ConcretePart({
    required this.id,
    required this.label,
    required this.unit,
    required this.volumeM3,
    required this.source,
    this.missing,
  });

  /// A stable key, so a screen or a test can name the part it means.
  final String id;

  /// The line's label, untranslated: the screen puts it through the dictionary.
  final String label;
  final String unit;

  /// Null when the project has not designed this element. Never zero in place
  /// of a missing design: a zero is a computed zero.
  final double? volumeM3;

  /// Where the number comes from, in words: the pages or the geometry.
  final String source;

  /// Why there is no number, when there is none.
  final String? missing;

  bool get designed => volumeM3 != null;

  /// The amount that joins a total. A member that was not designed adds
  /// nothing, and the bill says how many it left out.
  double get counted => volumeM3 ?? 0;
}

/// The concrete of one building, part by part.
class ConcreteQuantities {
  ConcreteQuantities(this.parts);

  final List<ConcretePart> parts;

  /// The sum of the parts that were designed. Equal to them by construction.
  double get totalM3 => parts.fold(0.0, (a, p) => a + p.counted);

  /// The parts with no design behind them, named.
  List<ConcretePart> get notDesigned =>
      parts.where((p) => !p.designed).toList(growable: false);

  ConcretePart? byId(String id) {
    for (final p in parts) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// The slab and beam measure, from the model's own geometry.
  ///
  /// Both are per floor and multiplied by the floor count here, once. A caller
  /// that multiplies again would be the second answer this file exists to
  /// prevent.
  static ConcreteQuantities of({
    required BuildingModel model,
    required ColumnsDesign columns,
    required FootingsDesign footings,
    PileCapDesign? pileCap,
  }) {
    final parts = <ConcretePart>[];

    parts.add(
      ConcretePart(
        id: 'footings_rc',
        label: tr('Footings, reinforced'),
        unit: 'm3',
        volumeM3: footings.results.isEmpty ? null : footings.totalConcreteM3,
        source:
            'the ${footings.results.length} footings on the Footings pages, '
            'summed from their own designs',
        missing: footings.results.isEmpty
            ? tpl(
                'no footing has been designed: the columns it stands on have no '
                    'design yet, or the bearing pressure is not entered',
                'لا قاعدة مصمَّمة: الأعمدة التي تقف عليها ليس لها تصميم بعد، أو '
                    'ضغط التحمّل غير مُدخل',
                const [],
              )
            : null,
      ),
    );

    parts.add(
      ConcretePart(
        id: 'footings_lean',
        label: tr('Footings, plain (lean)'),
        unit: 'm3',
        volumeM3: footings.results.isEmpty
            ? null
            : footings.results.fold<double>(0.0, (a, r) => a + r.leanM3),
        source: 'the blinding under each footing, from the same pages',
        missing: footings.results.isEmpty
            ? tpl(
                'no footing has been designed, so there is no blinding under one',
                'لا قاعدة مصمَّمة، فلا نظافة تحتها',
                const [],
              )
            : null,
      ),
    );

    parts.add(
      ConcretePart(
        id: 'columns',
        label: tr('Columns'),
        unit: 'm3',
        volumeM3: columns.groups.isEmpty ? null : columns.concreteM3,
        source:
            'the ${columns.groups.length} column groups on the Column pages, '
            'each section over its own storeys',
        missing: columns.groups.isEmpty
            ? tpl(
                'no column has been designed: the project has no grades, or the '
                    'frame did not reach a column',
                'لا عمود مصمَّم: المشروع بلا أدوار، أو الإطار لم يصل إلى عمود',
                const [],
              )
            : null,
      ),
    );

    final slab = _slab(model);
    parts.add(slab);

    final beam = _beams(model);
    parts.add(beam);

    parts.add(
      ConcretePart(
        id: 'pile_cap',
        label: tr('Pile cap'),
        unit: 'm3',
        volumeM3: pileCap?.concreteM3,
        source: pileCap == null
            ? 'not designed'
            : 'the cap on the Pile cap page: '
                  '${pileCap.i.lengthMm.toStringAsFixed(0)} × '
                  '${pileCap.i.widthMm.toStringAsFixed(0)} × '
                  '${pileCap.i.thicknessMm.toStringAsFixed(0)} mm',
        missing: pileCap == null
            ? tpl(
                'the project has set no cap, so no concrete is counted for one',
                'المشروع لم يضع قاعدة خازوقية، فلا خرسانة محسوبة لها',
                const [],
              )
            : null,
      ),
    );

    return ConcreteQuantities(List<ConcretePart>.unmodifiable(parts));
  }

  /// The slab: the floor area less the openings that pierce that floor, at the
  /// slab's thickness, over every floor.
  static ConcretePart _slab(BuildingModel model) => slabPart(model);

  /// The beams: width × the depth below the slab × the clear length between
  /// column faces, over every floor.
  ///
  /// A line whose depth the design did not produce has no section, so the beams
  /// are not measured at all and the reason names how many lines that is. A
  /// measure of the lines that happened to be sized would print a total that
  /// looks complete.
  static ConcretePart _beams(BuildingModel model) =>
      beamPart(model, model.beamDepthPerLine);

}

/// The slab part: the floor area less the openings, at the slab's thickness,
/// over every floor.
///
/// Pure on purpose: a test hands it a small model and adds the number up by
/// hand, and the bill reads the same function, so there is one measure of slab
/// concrete and not two.
ConcretePart slabPart(BuildingModel model) {
  final t = model.slabThicknessM;
  final panelArea = model.panels.fold<double>(0.0, (a, p) => a + p.areaM2);
  if (t <= 0 || panelArea <= 0 || model.floors < 1) {
    return ConcretePart(
      id: 'slabs',
      label: tr('Slabs'),
      unit: 'm3',
      volumeM3: null,
      source: 'the floor area at the slab thickness, over every floor',
      missing: t <= 0
          ? tpl(
              'the slab thickness is not set',
              'سماكة البلاطة غير مُدخلة',
              const [],
            )
          : tpl('the plan has no area yet', 'المسقط ليس له مساحة بعد', const []),
    );
  }
  // The model keeps an opening as its polygon, without the floor range the
  // drawing gave it, so an opening is taken out of every floor. That is the
  // reading the plan area itself uses (`BuildingModel.planAreaM2`), and the
  // conservative one: a hole counted through one floor too many gives a smaller
  // slab than the building has, never a bigger one.
  //
  // The volume is the sum of the rows, not a second measure of the same thing:
  // panel by panel, and the openings taken out as a row of their own.
  final rows = slabRows(model);
  if (rows.isEmpty) {
    return ConcretePart(
      id: 'slabs',
      label: tr('Slabs'),
      unit: 'm3',
      volumeM3: null,
      source: 'the floor area at the slab thickness, over every floor',
      missing: 'the plan has no area yet',
    );
  }
  final openingArea = model.openings.fold<double>(0.0, (a, o) => a + polygonArea(o));
  final volume = rowsSum(rows);
  return ConcretePart(
    id: 'slabs',
    label: tr('Slabs'),
    unit: 'm3',
    volumeM3: volume,
    source:
        'the ${panelArea.toStringAsFixed(2)} m2 of floor less '
        '${openingArea.toStringAsFixed(2)} m2 of openings, at '
        '${(t * 1000).toStringAsFixed(0)} mm, over ${model.floors} floors '
        '= ${volume.toStringAsFixed(3)} m3',
  );
}

/// The beam part: width × the depth below the slab × the clear length between
/// column faces, over every floor.
///
/// [depthMmPerLine] is the depth the design produced for each line, by name.
/// A line with no entry has no section, so the beams are not measured at all
/// and the reason names how many lines that is: a measure of the lines that
/// happened to be sized would print a total that looks complete.
ConcretePart beamPart(
  BuildingModel model,
  Map<String, double> depthMmPerLine,
) {
  final lines = model.beamLines;
  // A line is sized when its depth came from the design AND its width came with
  // it. A width taken from one default for every line would be a measure of a
  // building nobody designed, so a missing width is named like a missing depth
  // rather than filled in.
  final unsized = lines
      .where(
        (l) =>
            !depthMmPerLine.containsKey(l.name) ||
            !model.beamWidthMmPerLine.containsKey(l.name),
      )
      .toList();
  if (lines.isEmpty) {
    return ConcretePart(
      id: 'beams',
      label: tr('Beams'),
      unit: 'm3',
      volumeM3: null,
      source: 'the beam lines at their designed sections',
      missing: tpl(
        'the model has no beam line',
        'الموديل ليس فيه خط كمرة',
        const [],
      ),
    );
  }
  if (unsized.isNotEmpty) {
    return ConcretePart(
      id: 'beams',
      label: tr('Beams'),
      unit: 'm3',
      volumeM3: null,
      source: 'the beam lines at their designed sections',
      missing: tpl(
        '${unsized.length} of ${lines.length} beam lines have no designed '
            'section, so no beam is measured: '
            '${unsized.map((l) => l.name).join(", ")}',
        '${unsized.length} من ${lines.length} خط كمرة بلا مقطع مصمَّم، فلا كمرة '
            'تُحسب: ${unsized.map((l) => l.name).join("، ")}',
        const [],
      ),
    );
  }
  final t = model.slabThicknessM;
  // The sum of the rows: span by span, each between column faces, the column at
  // each end already counting its own section over its full height.
  final volume = rowsSum(beamRows(model, depthMmPerLine));
  return ConcretePart(
    id: 'beams',
    label: tr('Beams'),
    unit: 'm3',
    volumeM3: volume,
    source:
        'width × the depth below the ${(t * 1000).toStringAsFixed(0)} mm slab '
        '× the clear length between column faces, over ${model.floors} floors '
        '= ${volume.toStringAsFixed(3)} m3',
  );
}

/// The beam soffit the plaster area adds: two sides of every beam above the
/// slab, over every floor. `الكميات BOQ`!D64's own term.
///
/// A line with no designed depth contributes nothing here and is named by the
/// caller's own beam measure, so the plaster area cannot quietly lose a beam.
double beamSoffitAreaM2(BuildingModel model) {
  final depths = model.beamDepthPerLine;
  final t = model.slabThicknessM;
  var area = 0.0;
  for (final line in model.beamLines) {
    final depth = depths[line.name];
    if (depth == null) continue;
    final belowSlab = depth / 1000 - t;
    if (belowSlab <= 0) continue;
    for (final b in line.beams) {
      area += 2 * belowSlab * math.max(0.0, b.spanM - model.columnSideM);
    }
  }
  return area * model.floors;
}
