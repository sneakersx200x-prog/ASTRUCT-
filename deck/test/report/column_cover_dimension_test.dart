// The cover, drawn on the sheet.
//
// The printed section carried 450 x 450, the bars and the tie call - and no
// cover. A bar-bender sets the steel in from the face by that number, and the
// page is what he builds from: a section that leaves it out is a section he
// sets by eye.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/painters/column_section_geometry.dart';

void main() {
  test('the sheet dimensions the cover, inside the paper', () {
    const double paperW = 120, paperH = 120, cover = 25;
    final ColumnSectionGeometry geo = ColumnSectionGeometry.build(
      paperW: paperW,
      paperH: paperH,
      bMm: 450,
      hMm: 450,
      barCount: 8,
      coverMm: cover,
      barDiaMm: 16,
      tieDiaMm: 8,
    );
    final List<SheetLabel> covers = <SheetLabel>[
      for (final SheetLabel l in geo.labels)
        if (l.text == cover.round().toString()) l,
    ];
    expect(covers, isNotEmpty,
        reason: 'the sheet does not print the cover ${cover.round()}');
    for (final SheetLabel l in covers) {
      expect(l.x, greaterThanOrEqualTo(0),
          reason: 'the cover dimension runs off the left of the paper');
      expect(l.y, greaterThanOrEqualTo(0));
    }
    // And the measure itself, not only the number: two leader lines from the
    // face and the tie, and the line between them.
    expect(
      geo.marks.whereType<SheetLine>().length,
      greaterThanOrEqualTo(3),
      reason: 'the cover is printed as a number with nothing measuring it',
    );
  });
}
