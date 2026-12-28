// The column's seismic detailing rows, against cl 6-8-2-2-3.
//
// The engine states three things it will not guess: whether the frame is
// seismic, which ductility grade it is, and what the row measures. The one
// number it computes on its own is the tie spacing in the critical region,
//
//   s0 = min(8 d_b at f_y 420, 6 d_b at f_y 500, 24 d_s, min(b, h)/2, 150 mm)
//
// and for a 400 x 400 column with 16 mm bars, 10 mm ties and f_y = 420 the four
// terms are 128, 240, 200 and 150: s0 is 128 mm, set by the bar.

import 'package:astruct/l10n/column_seismic_text.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_seismic_detail.dart';
import 'package:astruct/engine/design/seismic/seismic_engine.dart';

ColumnSeismicDetail _detail({
  bool? seismic = true,
  DuctilityLevel? grade = DuctilityLevel.limited,
  double tieEndMm = 100,
}) => columnSeismicDetail(
  seismic: seismic,
  grade: grade,
  bMm: 400,
  hMm: 400,
  clearHeightMm: 3000,
  barDiaMm: 16,
  stirrupDiaMm: 10,
  fyMpa: 420,
  fcuMpa: 30,
  puKN: 1500,
  barsOnFaceB: 3,
  barsOnFaceH: 3,
  tieEndMm: tieEndMm,
  tieMidMm: 200,
  confineLengthMm: 600,
);

void main() {
  test('nobody said whether the frame is seismic: no clause is claimed', () {
    final ColumnSeismicDetail d = _detail(seismic: null);
    expect(d.standsAs, 'NOT STATED');
    expect(d.rows, isEmpty);
    expect(columnSeismicText(d.headingKey), contains('not stated'));
  });

  test('a frame stated as not seismic carries no seismic rows', () {
    final ColumnSeismicDetail d = _detail(seismic: false);
    expect(d.standsAs, 'NOT APPLICABLE');
    expect(d.rows, isEmpty);
  });

  test('a seismic frame with no ductility grade picks neither clause', () {
    final ColumnSeismicDetail d = _detail(grade: null);
    expect(d.standsAs, 'NOT STATED');
    expect(d.rows, isEmpty);
    // The ordinary rows still print, because they are the ordinary rule.
    expect(d.general, isNotEmpty);
  });

  test('s0 is the least of the four terms, and it is 128 mm here', () {
    final ColumnSeismicDetail d = _detail();
    final ColumnSeismicRow s0 = d.rows.first;
    expect(s0.source, 'cl 6-8-2-2-3 (أ), p.6-84');
    // 8 d_b = 128 governs: 24 d_s = 240, min(b, h)/2 = 200, and the cap is 150.
    expect(s0.measuredValue, contains('128'));
    expect(s0.measuredValue, contains('the row carries 100 mm'));
  });

  test('a tie at 100 mm passes s0 = 128, and one at 140 does not', () {
    expect(_detail(tieEndMm: 100).rows.first.verdict, ColumnSeismicVerdict.pass);
    // 140 > 128: the row fails, and the failure is the row's own verdict.
    expect(_detail(tieEndMm: 140).rows.first.verdict, ColumnSeismicVerdict.fail);
    // The half millimetre the engine allows: 128.5 still passes, 128.6 does not.
    expect(_detail(tieEndMm: 128.5).rows.first.verdict,
        ColumnSeismicVerdict.pass);
    expect(_detail(tieEndMm: 128.6).rows.first.verdict,
        ColumnSeismicVerdict.fail);
  });

  test('a row the engine does not compute says so instead of passing', () {
    final ColumnSeismicDetail d = _detail();
    final Iterable<ColumnSeismicRow> notRead = d.rows.where(
      (r) => r.verdict == ColumnSeismicVerdict.notRead,
    );
    expect(notRead, isNotEmpty);
    expect(d.unreadCount, greaterThan(0));
    for (final ColumnSeismicRow r in notRead) {
      expect(columnSeismicText(r.measuredStateKey!), contains('not computed'));
    }
  });
}
