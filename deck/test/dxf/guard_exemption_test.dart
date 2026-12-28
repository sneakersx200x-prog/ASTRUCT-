import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/pile_cap_dxf.dart';
import 'package:astruct/engine/design/foundation/pile_cap_engine.dart';

import 'dxf_guard.dart';

/// A guard that exempts a name nothing in the tree carries checks nothing and
/// says nothing, which is worse than no guard: it reads as a pass. The
/// dimension layer was spelled 'DIMS' in the guard and 'dims' in every writer,
/// so every figure crossed by its own dimension line went unreported.
void main() {
  test('the guard still reports a figure a drawing line crosses', () {
    final doc = DxfDocument(title: 'control');
    // Through the middle of the figure's own box, not along its baseline: a
    // line on the baseline touches the box without crossing it.
    doc.line(0, 70, 2000, 70, layer: 'concrete');
    doc.text('780', x: 500, y: 0, heightMm: 140, layer: 'text');
    final problems = sheetProblems(doc.toDxf(), name: 'control');
    expect(
      problems.where((p) => p.contains('is crossed by a concrete line')),
      isNotEmpty,
      reason: 'the control drawing has a figure on a concrete line and the '
          'guard said nothing: $problems',
    );
  });

  test('the exempted layer is the layer the writers draw dimensions on', () {
    final design = PileCapDesign.tryFrom(
      const PileCapInput(fcu: 30, fy: 400, maxAggregateMm: 20),
    )!;
    final cap = PileCapDxf(
      design: design,
      name: 'PC1',
      projectName: 'Test project',
      date: DateTime.now(),
    ).build(sheet: false);
    final layers = <String>{
      for (final e in cap.entities)
        if (e is DxfDimension) e.layer,
    };
    expect(layers, contains(kDimsLayer),
        reason: 'the cap draws its dimensions on a layer the guard does not '
            'exempt, so the exemption is dead and a crossed figure is reported '
            'as a defect or not at all');
    // The other writers take the same constant (`const String _layerDims =
    // kDimsLayer`), so the compiler holds the one spelling; a second copy of
    // the word is how the two spellings drifted in the first place.
  });
}
