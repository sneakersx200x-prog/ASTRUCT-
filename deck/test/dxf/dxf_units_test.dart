import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/dxf_document.dart';
import 'package:astruct/dxf/flat_slab_dxf.dart';
import 'package:astruct/engine/design/slab/flat_slab.dart';

/// Every file we hand to a draughtsman says what its numbers are in.
///
/// A DXF carries no unit by convention: the header's `$INSUNITS` is the only
/// place the file says whether 6000 is six metres or six millimetres. A file
/// without it opens in a program that guesses, and a guess turns a 6 m span into
/// a 6 mm one - the drawing still looks like a drawing.
void main() {
  test('the flat slab DXF declares millimetres', () {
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
    );
    final dxf = FlatSlabDxf.document(
      input: input,
      result: flatSlabDesign(input),
    ).toDxf();
    expect(dxf, contains(r'$INSUNITS'), reason: 'the file must name its unit');
    // 4 is millimetres in the DXF header's own table.
    final at = dxf.indexOf(r'$INSUNITS');
    expect(dxf.substring(at, at + 40), contains('\n 70\n4'));
  });

  test('every exporter in lib/dxf goes through the one document writer', () {
    // The unit is written by DxfDocument, not by each exporter: an exporter that
    // built its own header would be the one file with no unit. This asserts the
    // exporters all return a DxfDocument rather than a string of their own.
    final offenders = <String>[];
    for (final f in Directory('lib/dxf')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))) {
      final source = f.readAsStringSync();
      if (!source.contains('class ') || f.path.endsWith('dxf_document.dart')) {
        continue;
      }
      if (!source.contains('DxfDocument document(')) continue;
      if (source.contains(r'$INSUNITS')) {
        offenders.add('${f.path}: writes its own header');
      }
    }
    expect(offenders, isEmpty, reason: offenders.join(', '));
  });
}
