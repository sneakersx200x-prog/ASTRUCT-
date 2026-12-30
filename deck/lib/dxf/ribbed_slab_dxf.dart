/// The ribbed panel's shop drawing, as a DXF a draughtsman opens: the ribs at
/// their own spacing, the topping over them, the blocks between them, and the
/// numbers the design carries - all at 1:1 in millimetres.
///
/// The plate the set used to make for a ribbed building was the solid slab's
/// section: a band of concrete with two layers of steel. A ribbed panel is not
/// that section, and a plate that draws it as one is a plate a fixer builds
/// wrong.
library;

import 'dart:math' as math;

import '../engine/design/schedule/bar_schedules.dart' show toppingMeshFor;
import '../engine/design/slab/ribbed_slab.dart';
import '../engine/design/slab/slab_ribbed_for_model.dart';
import '../engine/input/project/project.dart';
import '../report/doc_l10n.dart' show docTr, docTrf;
import 'dxf_document.dart';
import '../report/sheet_steps.dart';

class RibbedSlabDxf {
  const RibbedSlabDxf._();

  static const String outline = 'A-RIBS-OUTLINE';
  static const String ribs = 'A-RIBS-RIB';
  static const String blocks = 'A-RIBS-BLOCKS';
  static const String steel = 'A-RIBS-STEEL';
  static const String dims = 'A-RIBS-DIM';
  static const String notes = 'A-RIBS-NOTES';
  static const String title = 'A-SHEET-TITLE';

  /// How much of the bay the detail shows, mm. A 5 m bay at 1:10 is 500 mm on
  /// the sheet; the detail shows a run of ribs long enough to read the spacing.
  static const double stripMm = 2000;

  static DxfDocument document({
    required Project project,
    required RibbedPanel panel,
    String? member,
    String revision = 'A',
    double plotScale = 10,
    String lang = 'en',
  }) {
    final RibbedInputs i = panel.inputs;
    final RibbedPanelDesign d = panel.design;
    final doc = DxfDocument(
      title: '${docTr(lang, member ?? 'Ribbed slab panel')} — ${project.name}',
      paperWidthMm: 420,
      paperHeightMm: 297,
      plotScale: plotScale,
    );
    doc.layer(outline, 7, lineWeightMm: 0.25);
    doc.layer(ribs, 7, lineWeightMm: 0.35);
    doc.layer(blocks, 8, lineWeightMm: 0.18);
    doc.layer(steel, 1, lineWeightMm: 0.50);
    doc.layer(dims, 7, lineWeightMm: 0.18);
    doc.layer(notes, 30, lineWeightMm: 0.18);
    doc.layer(title, 7, lineWeightMm: 0.25);

    // The strip is cut ACROSS the ribs, so its length is the side the ribs are
    // spaced along: the long one. A strip drawn on the short side shows a panel
    // narrower than the one the schedule counts ribs over.
    final double bayMm = i.longSpanM * 1000;
    final double shownMm = bayMm > 0 && bayMm < stripMm ? bayMm : stripMm;
    final double pitchMm = d.dimensions.clearSpaceMm + i.ribWidthMm;
    final double ts = i.toppingMm;
    final double ribDepth = i.depthMm - ts;

    const double x0 = 0;
    final double x1 = x0 + shownMm;
    const double y0 = 0;
    final double yToppingBottom = y0 + ribDepth;
    final double yTop = yToppingBottom + ts;

    // The topping across the whole run.
    doc
      ..line(x0, yToppingBottom, x1, yToppingBottom, layer: outline)
      ..line(x0, yTop, x1, yTop, layer: outline);

    // The ribs and the blocks between them, at the pitch the design states.
    final int ribCount = ribCountAcross(widthMm: shownMm, pitchMm: pitchMm);
    for (int k = 0; k < ribCount; k++) {
      final double xr = x0 + k * pitchMm;
      final double xrEnd = math.min(xr + i.ribWidthMm, x1);
      doc
        ..line(xr, y0, xr, yToppingBottom, layer: ribs)
        ..line(xrEnd, y0, xrEnd, yToppingBottom, layer: ribs)
        ..line(xr, y0, xrEnd, y0, layer: ribs);
      // The rib's bars: the count the design made, in the rib's own width.
      final int bars = d.curtailment?.barsRequired ?? 2;
      final double bar = i.barMm;
      for (int b = 0; b < bars; b++) {
        final double xb = xr + (b + 0.5) * ((xrEnd - xr) / bars);
        doc.circle(xb, y0 + i.coverMm + bar / 2, bar / 2, layer: steel);
      }
      // The block between this rib and the next: drawn, never filled, because
      // it is not concrete.
      final double xb0 = xrEnd;
      final double xb1 = math.min(xr + pitchMm, x1);
      if (xb1 > xb0 + 1) {
        doc
          ..line(xb0, yToppingBottom, xb1, yToppingBottom, layer: blocks)
          ..line(xb1, yToppingBottom, xb1, y0, layer: blocks)
          ..line(xb0, y0, xb1, y0, layer: blocks)
          ..line(xb0, y0, xb0, yToppingBottom, layer: blocks);
      }
    }

    // The topping's mesh, at the spacing the clause caps.
    final ToppingMesh mesh = toppingMeshFor(
      areaPerM: d.topping == null
          ? 0
          : (d.topping!.asFlexureMm2PerM > d.topping!.asMinMm2PerM
              ? d.topping!.asFlexureMm2PerM
              : d.topping!.asMinMm2PerM),
      toppingBarMm: i.toppingBarMm,
    );
    if (mesh.counted) {
      final double yMesh = yTop - i.coverMm - mesh.barMm! / 2;
      // The spacing is the design's and can be zero on a mesh that is not set
      // out: a zero step never ends. walkSteps walks nothing then, and stops at
      // a cap when a step is real but too fine for the run.
      for (final double x
          in stepsAcrossOrNone(
              from: x0, to: x1 + 1e-9, step: mesh.spacingMm ?? 0)) {
        doc.circle(x, yMesh, mesh.barMm! / 2, layer: steel);
      }
    }

    // The dimensions: the depth, the topping, one rib, one clear space.
    doc
      ..dimension(
        a: DxfPoint(x1, y0),
        b: DxfPoint(x1, yTop),
        axis: DxfDimAxis.y,
        lineAtMm: x1 + 220,
        layer: dims,
        textHeightMm: 70,
        arrowMm: 30,
      )
      ..dimension(
        a: DxfPoint(x0, y0),
        b: DxfPoint(math.min(x0 + i.ribWidthMm, x1), y0),
        axis: DxfDimAxis.x,
        lineAtMm: y0 - 200,
        layer: dims,
        textHeightMm: 60,
        arrowMm: 25,
      );
    if (pitchMm > 0) {
      doc.dimension(
        a: DxfPoint(x0, y0),
        b: DxfPoint(math.min(x0 + pitchMm, x1), y0),
        axis: DxfDimAxis.x,
        lineAtMm: y0 - 380,
        layer: dims,
        textHeightMm: 60,
        arrowMm: 25,
      );
    }

    // The words: what the member is, the section's numbers, the bars.
    doc
      ..text(
        '${docTr(lang, member ?? 'Ribbed slab panel')} — ${project.name} · ${panel.id}',
        x: x0,
        y: yTop + 620,
        heightMm: 90,
        layer: title,
      )
      ..text(
        docTrf(lang, 'ECP 203-2025 · ribs at {0} mm · b {1} · ts {2} · t {3} mm',
            <String>[
              pitchMm.toStringAsFixed(0),
              i.ribWidthMm.toStringAsFixed(0),
              ts.toStringAsFixed(0),
              i.depthMm.toStringAsFixed(0),
            ]),
        x: x0,
        y: yTop + 480,
        heightMm: 55,
        layer: title,
      )
      ..text(
        docTrf(lang, 'RIB {0} Ø{1} · COVER {2} mm', <String>[
          '${d.curtailment?.barsRequired ?? 0}',
          i.barMm.toStringAsFixed(0),
          i.coverMm.toStringAsFixed(0),
        ]),
        x: x0,
        y: yTop + 340,
        heightMm: 60,
        layer: notes,
      )
      ..text(
        mesh.counted
            ? docTrf(lang, 'TOPPING MESH Ø{0} @ {1} c/c', <String>[
                mesh.barMm!.toStringAsFixed(0),
                mesh.spacingMm!.toStringAsFixed(0),
              ])
            : docTr(lang, 'TOPPING MESH: not counted'),
        x: x0,
        y: yTop + 230,
        heightMm: 60,
        layer: notes,
      )
      ..text(
        docTr(lang, 'Blocks between ribs are not structural: 6-2-2-1 · p. 6-14'),
        x: x0,
        y: y0 - 560,
        heightMm: 50,
        layer: notes,
      )
      ..text(
        docTrf(lang, 'DETAIL: {0} mm of {1} mm shown · scale 1:{2} · mm', <String>[
          shownMm.toStringAsFixed(0),
          bayMm.toStringAsFixed(0),
          plotScale.toStringAsFixed(0),
        ]),
        x: x0,
        y: y0 - 680,
        heightMm: 50,
        layer: notes,
      );
    return doc;
  }
}
