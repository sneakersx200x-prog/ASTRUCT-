// No exposure section, no cover: the column is refused by name.
//
// The cover is read from جدول (٤-١٣) ص.٤-٧٢ through the project's exposure
// section. Without a section the table cannot be entered, and the column used to
// be designed and drawn at whatever number the cover card held - a cover the
// table allows for section 1 at f_cu > 25 and for nothing else. A section-3
// building was 5 mm shallow, a section-4 one 15 mm, and nothing on the page said
// so. The design now has no cover and no rows, and names what it is short of.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import 'package:astruct/engine/input/covers/cover_table.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;

ColumnsConfig _config(double coverMm) => ColumnsConfig(
  coverMm: coverMm,
  fcu: 30,
  fy: 420,
  hGroundM: 6.0,
  hTypicalM: 6.0,
  beamMaxDepthMm: 300,
  braceX: BraceState.braced,
  braceY: BraceState.braced,
  braceWallsConcrete: true,
  braceSymmetric: true,
  braceNoLargeOpenings: true,
  braceNoSuddenStiffness: true,
  braceUniformLoads: true,
  topEndCase: ColumnEndCase.one,
  bottomEndCase: ColumnEndCase.one,
);

ColumnsDesign _design(ColumnsConfig c) => ColumnsDesign(c, <ColumnLocation>[
  const ColumnLocation(
    id: 1,
    xIndex: 0,
    yIndex: 0,
    type: ColumnType.interior,
    reactionKN: 900,
    deadKN: null,
    baseDeadKN: null,
    mxKNm: 300,
    myKNm: 150,
  ),
]);

void main() {
  test('a column with no cover is missing the exposure section, by name', () {
    final ColumnsConfig c = _config(0);
    expect(c.missing, isNotEmpty);
    expect(c.missing.join(' '), contains('exposure section'));

    final ColumnsDesign d = _design(c);
    expect(d.groups, isEmpty,
        reason: 'a column with no cover was designed anyway');
    expect(d.refusal, isNotNull,
        reason: 'an empty table with no sentence reads as a building with no '
            'columns');
  });

  test('a column with a cover designs, and the section decides the cover', () {
    // Table 4-13, the general column, f_cu 30: section 1 is 25 mm and section
    // 3 is 30 mm. The same typed 25 gives two different covers.
    final DesignCover one = designCover(
      typedMm: 25,
      section: ExposureSection.first,
      column: CoverColumn.general,
      fcu: 30,
      largestBarMm: 16,
    )!;
    final DesignCover three = designCover(
      typedMm: 25,
      section: ExposureSection.third,
      column: CoverColumn.general,
      fcu: 30,
      largestBarMm: 16,
    )!;
    expect(one.mm, 25);
    expect(three.mm, 30);
    expect(three.mm, isNot(one.mm),
        reason: 'the cover does not move with the section');

    final ColumnsDesign d = _design(_config(three.mm));
    expect(d.config.missing, isEmpty);
    expect(d.groups, isNotEmpty);
  });
}
