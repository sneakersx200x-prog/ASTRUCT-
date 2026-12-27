import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/flat_slab_dxf.dart';
import 'package:astruct/engine/design/slab/flat_slab.dart';

/// The file a fixer opens, checked as a file.
///
/// A DXF is not a picture: its numbers are read by a CAD program and by a man
/// measuring on the sheet, so the two things that matter are where the bars are
/// and that the geometry is at 1:1. The screen stretches the vertical axis to
/// make a 200 mm slab readable across 6 m; if that stretch reached the file, the
/// sheet would carry a thickness nobody entered.
void main() {
  final input = FlatSlabInput(
    spanXM: 6,
    spanYM: 5,
    thicknessMm: 200,
    coverMm: 25,
    barDiaMm: 12,
    columnXmm: 400,
    columnYmm: 400,
    columnReactionKn: 300,
    fcu: 30,
    fy: 420,
    panelsX: 3,
    panelsY: 3,
    liveLoadKnm2: 6.5,
    deadLoadKnm2: 4,
    adjacentSpanDiff: 0.05,
    // Condition 2 is three limits, and a project supplies all three: the bays
    // that are not adjacent, and the edge bay against its interior neighbour.
    nonAdjacentSpanDiff: 0.05,
    edgeBayM: 4,
    interiorBayM: 5,
    midspanTopLengthMm: 1800,
  );

  String dxfOf(FlatSlabInput i) =>
      FlatSlabDxf.document(input: i, result: flatSlabDesign(i)).toDxf();

  test('the two groups of top steel are on their own layers', () {
    final dxf = dxfOf(input);
    expect(dxf, contains(FlatSlabDxf.faceSteel));
    expect(dxf, contains(FlatSlabDxf.midSteel));
  });

  test('the sentence about the two groups is in the file, as text', () {
    final dxf = dxfOf(input);
    expect(
      dxf,
      contains('are two groups - not one continuous bar'),
      reason: 'the drawing opens in CAD, where a caption that is not TEXT is '
          'not there',
    );
  });

  test('the geometry is at 1:1, so the slab is the thickness entered', () {
    final doc = FlatSlabDxf.document(
      input: input,
      result: flatSlabDesign(input),
    );
    final outline = doc.entities
        .whereType<dynamic>()
        .where((e) => '${e.layer}' == FlatSlabDxf.outline)
        .toList();
    expect(outline, isNotEmpty);
    final dxf = doc.toDxf();
    // The slab's top face is y = 0 and its soffit y = -200: the thickness the
    // engineer entered, not a stretched axis.
    expect(dxf, contains('-200.0'));
  });

  test('a length entered is dimensioned, and a length not entered is not', () {
    final withLength = dxfOf(input);
    expect(withLength, contains('1800'));
    final without = dxfOf(
      FlatSlabInput(
        spanXM: 6,
        spanYM: 5,
        thicknessMm: 200,
        coverMm: 25,
        barDiaMm: 12,
        columnXmm: 400,
        columnYmm: 400,
        columnReactionKn: 300,
        fcu: 30,
        fy: 420,
        panelsX: 3,
        panelsY: 3,
        liveLoadKnm2: 6.5,
        deadLoadKnm2: 4,
        adjacentSpanDiff: 0.05,
    // Condition 2 is three limits, and a project supplies all three: the bays
    // that are not adjacent, and the edge bay against its interior neighbour.
    nonAdjacentSpanDiff: 0.05,
    edgeBayM: 4,
    interiorBayM: 5,
      ),
    );
    expect(without, contains('the clause gives the moment'));
  });
}
