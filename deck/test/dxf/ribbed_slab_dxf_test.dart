import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'dxf_guard.dart';
import 'package:astruct/dxf/ribbed_slab_dxf.dart';
import 'package:astruct/engine/design/slab/ribbed_slab.dart';
import 'package:astruct/engine/design/slab/slab_ribbed_for_model.dart';
import 'package:astruct/engine/input/project/project.dart';

/// The ribbed panel's shop drawing, built and read back: a plate that opens
/// with the right header and carries no rib is a plate a fixer builds from
/// nothing.
void main() {
  final RibbedInputs i = RibbedInputs(
    kind: RibbedKind.ribbed,
    spacingMm: 500,
    ribWidthMm: 120,
    toppingMm: 60,
    depthMm: 300,
    shortSpanM: 5,
    longSpanM: 6,
    wuKnm2: 16.2,
    liveKnm2: 4.0,
    coverMm: 25,
    barMm: 12,
    fcu: 30,
    fy: 420,
    toppingBarMm: 10,
  );
  final RibbedPanel panel = RibbedPanel(
    id: 'S1',
    i: 0,
    j: 0,
    inputs: i,
    design: ribbedDesignFrom(i),
  );

  test('the plate opens as a millimetre DXF with its layers', () {
    final String dxf = RibbedSlabDxf.document(
      project: Project(name: 'Ribbed building'),
      panel: panel,
    ).toDxf();
    expect(RegExp(r'^\s*0\s*\nSECTION').hasMatch(dxf), isTrue);
    expect(dxf.trimRight().endsWith('EOF'), isTrue);
    expect(dxf.contains('\$INSUNITS'), isTrue);
    for (final String layer in <String>[
      RibbedSlabDxf.outline,
      RibbedSlabDxf.ribs,
      RibbedSlabDxf.blocks,
      RibbedSlabDxf.steel,
      RibbedSlabDxf.dims,
      RibbedSlabDxf.notes,
      RibbedSlabDxf.title,
    ]) {
      expect(dxf.contains(layer), isTrue, reason: 'layer $layer is missing');
    }
  });

  test('the drawing carries the numbers the design was made with', () {
    final String dxf = RibbedSlabDxf.document(
      project: Project(name: 'Ribbed building'),
      panel: panel,
    ).toDxf();
    final read = readDxf(dxf);
    final Set<String> texts =
        read.texts.map((DxfText t) => t.text.trim()).toSet();
    // The pitch, the rib width, the topping and the depth are on the sheet.
    expect(texts.any((t) => t.contains('620')), isTrue,
        reason: 'the rib pitch is not on the plate: $texts');
    expect(texts.any((t) => t.contains('120')), isTrue,
        reason: 'the rib width is not on the plate');
    expect(texts.any((t) => t.contains('60')), isTrue,
        reason: 'the topping is not on the plate');
    expect(texts.any((t) => t.contains('300')), isTrue,
        reason: 'the depth is not on the plate');
    // The mesh the clause caps, and the clause itself.
    expect(texts.any((t) => t.contains('200')), isTrue,
        reason: 'the topping mesh spacing is not on the plate');
    // The blocks are not structural, and the plate says so.
    expect(texts.any((t) => t.contains('6-2-2-1')), isTrue,
        reason: 'the block clause is not on the plate');
    // The ribs are lines on their own layer: a plate with a topping and no rib
    // is the solid slab's plate with a new title.
    expect(read.lines.any((DxfLine l) => l.layer == RibbedSlabDxf.ribs),
        isTrue);
    expect(read.lines.any((DxfLine l) => l.layer == RibbedSlabDxf.blocks),
        isTrue);

    // The ribs on the plate are the ribs the schedule counts, from one rule:
    // the strip is cut across them, so its length is the side they are spread
    // over (the long one), and the count is the same function the schedule
    // calls. A plate that draws one rib fewer than the bill counts is a bar
    // nobody bends.
    final double stripMm = math.min(i.longSpanM * 1000, RibbedSlabDxf.stripMm);
    final int drawn = read.lines
            .where((DxfLine l) => l.layer == RibbedSlabDxf.ribs)
            .length ~/
        3; // each rib is two faces and its bottom
    expect(
        drawn,
        ribCountAcross(
            widthMm: stripMm,
            pitchMm: panel.design.dimensions.clearSpaceMm + i.ribWidthMm));
  });
}
