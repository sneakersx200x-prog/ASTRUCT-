// The config's missing fields as data, so a reader cannot print one field's
// sentence for another's.
//
// Three separate fixes to three callers - a `first` in two places and a screen
// that printed the grades line for any empty group list - left the shape alone,
// and the shape is what let the fourth caller write it again. A gap carries the
// field it is about now.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';

import '../fixtures/cover_fixture.dart';

ColumnsConfig _config({double? fcu, double? fy, double coverMm = 0}) =>
    ColumnsConfig(
      brace: BraceState.unbraced,
      coverMm: coverMm,
      fcu: fcu,
      fy: fy,
      topEndCase: ColumnEndCase.one,
      bottomEndCase: ColumnEndCase.one,
      maxDimMm: 1000,
    );

void main() {
  test('every missing field is a gap with its own field on it', () {
    final ColumnsConfig c = _config();
    expect(c.gaps.length, 3);
    expect(
      c.gaps.map((g) => g.field).toList(),
      <ColumnConfigGap>[ColumnConfigGap.fcu, ColumnConfigGap.fy, ColumnConfigGap.cover],
    );
    expect(c.missing.length, 3, reason: 'the sentences are a view of the gaps');
  });

  test('a gap names only the field that is actually missing', () {
    final ColumnsConfig gradesOnly = _config(fcu: 30, fy: 420);
    expect(gradesOnly.gaps.map((g) => g.field).toList(),
        <ColumnConfigGap>[ColumnConfigGap.cover]);
    expect(gradesOnly.gaps.single.message, contains('4-13'));

    final ColumnsConfig steelOnly = _config(fcu: 30, coverMm: testCoverMm);
    expect(steelOnly.gaps.map((g) => g.field).toList(),
        <ColumnConfigGap>[ColumnConfigGap.fy]);

    final ColumnsConfig complete = _config(fcu: 30, fy: 420, coverMm: testCoverMm);
    expect(complete.gaps, isEmpty);
    expect(complete.missing, isEmpty);
  });
}
