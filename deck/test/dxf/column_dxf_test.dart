import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/dxf/column_dxf.dart';
import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/project/project.dart';
import '../fixtures/cover_fixture.dart';

/// The column's shop drawing, built from the column engine and read back as a
/// DXF.
///
/// Every number on the drawing is a field of the engine's own group result, and
/// the checks hold the drawing against those fields: one circle per bar the
/// engine designed, the size, the cover, the two tie spacings and the height.
/// A drawn number that is not the engine's is an invented number.
void main() {
  // The end conditions are part of the design, not an optional extra: the
  // effective length H0/H is read from the pair of ends off table 6-1 or 6-2,
  // and with neither stated the engine refuses the column and sizes no group.
  // A fixture that leaves them out is a fixture the engine is right to refuse.
  final config = ColumnsConfig(
    brace: BraceState.unbraced,coverMm: testCoverMm, 
    fcu: 30,
    fy: 400,
    topEndCase: ColumnEndCase.two,
    bottomEndCase: ColumnEndCase.one,
  );
  final design = ColumnsDesign(config, [
    const ColumnLocation(
      id: 1,
        xIndex: 0,
        yIndex: 0,
      type: ColumnType.interior,
      reactionKN: 1500,
        deadKN: null,
        baseDeadKN: null,
      mxKNm: 60,
      myKNm: 40,
    ),
  ]);
  final group = design.groups.first;

  setUpAll(() {
    // The refusal says what is missing instead of throwing `Bad state: No
    // element` from a `.first` four lines into the file. The config now states
    // both end cases, so a refusal here is one of the engine's own checks.
    expect(design.groups, isNotEmpty,
        reason: 'the engine refused the design and sized no group: the config '
            'states both end cases (top 2, bottom 1), so the refusal is in one '
            "of the engine's own checks and not in the fixture");
  });

  DxfColumn build() => DxfColumn(group);

  test('the drawing opens as a millimetre DXF with its layers', () {
    final dxf = build().doc().toDxf();
    expect(RegExp(r'^\s*0\s*\nSECTION').hasMatch(dxf), isTrue);
    expect(dxf.trimRight().endsWith('EOF'), isTrue);
    expect(dxf.contains('\$INSUNITS'), isTrue);
    for (final layer in [
      ColumnDxf.outline,
      ColumnDxf.bars,
      ColumnDxf.ties,
      ColumnDxf.dims,
      ColumnDxf.notes,
      ColumnDxf.title,
    ]) {
      expect(dxf.contains(layer), isTrue, reason: 'layer $layer is missing');
    }
  });

  test('one circle per bar the engine designed', () {
    final doc = build().doc();
    final dxf = doc.toDxf();
    // The count is the engine's own: a corner is one bar, not one per face.
    expect('CIRCLE'.allMatches(dxf).length, group.barCount,
        reason: 'the engine designed ${group.barCount} bars');
    expect(doc.entities.where((e) => e.layer == ColumnDxf.bars).length,
        greaterThanOrEqualTo(group.barCount));
  });

  test('the dimensions and the notes are the engine numbers', () {
    final dxf = build().doc().toDxf();
    expect('DIMENSION'.allMatches(dxf).length, greaterThanOrEqualTo(4));
    expect(dxf.contains('${group.bMm.toStringAsFixed(0)} x '
        '${group.hMm.toStringAsFixed(0)} mm'), isTrue);
    expect(dxf.contains('COVER ${config.coverMm.toStringAsFixed(0)} mm'), isTrue);
    expect(dxf.contains('TIES Ø${group.stirrupDiaMm.toStringAsFixed(0)} @ '
        '${group.stirrupEndMm.toStringAsFixed(0)} c/c over '
        '${group.confineLengthMm.toStringAsFixed(0)} mm'), isTrue);
    expect(dxf.contains('TIES Ø${group.stirrupDiaMm.toStringAsFixed(0)} @ '
        '${group.stirrupMidMm.toStringAsFixed(0)} c/c elsewhere'), isTrue);
    expect(dxf.contains('As ${group.asProvidedMm2.toStringAsFixed(0)} mm2 '
        'provided, min ${group.asMinMm2.toStringAsFixed(0)} mm2'), isTrue);
    expect(dxf.contains('${group.barCount} Ø'
        '${group.barDiaMm.toStringAsFixed(0)} main bars'), isTrue);
    // The load line was removed from the column plate on purpose: the plate
    // carries the drawing and the bar, and Pd/mu belong to the design page.
    // The assertion is gone with it rather than kept green against a number
    // the sheet no longer prints.
    // And the clause it does not have says so, rather than being guessed.
    expect(dxf.contains('[clause - pending]'), isTrue);
  });
}

class DxfColumn {
  const DxfColumn(this.group);
  final ColumnGroupResult group;

  dynamic doc() => ColumnDxf.document(
    project: Project(name: 'Test building'),
    name: 'C1',
    bMm: group.bMm,
    hMm: group.hMm,
    heightM: group.groupHeightM,
    coverMm: 25,
    barCount: group.barCount,
    barsPerFaceB: group.barsPerFaceB,
    barsPerFaceH: group.barsPerFaceH,
    barDiaMm: group.barDiaMm,
    stirrupDiaMm: group.stirrupDiaMm,
    stirrupEndMm: group.stirrupEndMm,
    stirrupMidMm: group.stirrupMidMm,
    confineLengthMm: group.confineLengthMm,
    asProvidedMm2: group.asProvidedMm2,
    asMinMm2: group.asMinMm2,
    date: DateTime(2026, 12, 27),
  );
}
