// ECP 203-2025, tables 6-7, 6-8 and 6-9-a, all printed on p.6-43.
//
// Table 6-7: a column is slender past 15 (braced) or 10 (unbraced) on lambda_b.
// Table 6-8: a slender column may not pass 30 (braced) or 23 (unbraced).
// Table 6-9-a: the cap lifts to 35 (braced) or 25 (unbraced) when e/t is not
// over 0.05 and Pu,applied/Pu is not over 0.50.
//
// The engine used table 6-7 alone, and only to decide whether to add the
// second-order term: a column past the cap was designed and printed as if the
// page had no ceiling. The third row of 6-9-a (30 at 0.30) is not applied - its
// column-case cell is printed empty - and the tests say so.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/column/column_engine.dart';
import 'package:astruct/engine/design/column/effective_length.dart';
import '../fixtures/cover_fixture.dart';

SlendernessVerdict _v({
  required double lambda,
  required bool braced,
  double eOverT = 0.02,
  double loadRatio = 0.40,
}) => slendernessVerdict(
  lambda: lambda,
  braced: braced,
  eOverT: eOverT,
  loadRatio: loadRatio,
);

void main() {
  test('table 6-7 draws the line: 15 braced, 10 unbraced', () {
    expect(_v(lambda: 12, braced: true).state, SlendernessState.short);
    expect(_v(lambda: 15, braced: true).state, SlendernessState.short);
    expect(_v(lambda: 16, braced: true).state, SlendernessState.slender);
    expect(_v(lambda: 9, braced: false).state, SlendernessState.short);
    expect(_v(lambda: 11, braced: false).state, SlendernessState.slender);
  });

  test('table 6-8 caps it: 30 braced, 23 unbraced', () {
    final braced = _v(lambda: 30, braced: true);
    expect(braced.state, SlendernessState.slender);
    expect(braced.allowedLimit, 30);
    expect(_v(lambda: 31, braced: true, eOverT: 0.20).refused, isTrue);
    expect(_v(lambda: 23, braced: false).state, SlendernessState.slender);
    expect(_v(lambda: 24, braced: false, eOverT: 0.20).refused, isTrue);
  });

  test('table 6-9-a lifts the cap to 35 and 25, on its two conditions', () {
    // e/t 0.03 <= 0.05 and 0.40 <= 0.50, lambda 33 <= 35: the exception reaches.
    final lifted = _v(lambda: 33, braced: true, eOverT: 0.03, loadRatio: 0.40);
    expect(lifted.state, SlendernessState.slender);
    expect(lifted.allowedLimit, 35);
    expect(lifted.noteKey, kSlendernessTable69Applied);
    // The same column past 35 is refused.
    expect(
      _v(lambda: 36, braced: true, eOverT: 0.03, loadRatio: 0.40).refused,
      isTrue,
    );
    // e/t over 0.05 does not reach the exception.
    expect(
      _v(lambda: 33, braced: true, eOverT: 0.06, loadRatio: 0.40).refused,
      isTrue,
    );
    // Nor does a load ratio over 0.50.
    expect(
      _v(lambda: 33, braced: true, eOverT: 0.03, loadRatio: 0.55).refused,
      isTrue,
    );
    // Unbraced: 25 is the lifted cap.
    expect(_v(lambda: 25, braced: false, eOverT: 0.03).allowedLimit, 25);
    expect(_v(lambda: 26, braced: false, eOverT: 0.03).refused, isTrue);
  });

  test('the third row of 6-9-a (30 at 0.30) is not applied', () {
    // At a load ratio of 0.30 the printed third row would allow 30 unbraced.
    // It is not applied, so 28 stays refused and the tighter cap of 23 stands.
    final v = _v(lambda: 28, braced: false, eOverT: 0.02, loadRatio: 0.30);
    expect(v.refused, isTrue);
    expect(v.allowedLimit, 23);
    expect(kSlendernessTable69RowNotApplied, contains('not applied'));
  });

  test('a column past the cap is refused in the design, not just flagged', () {
    // H0/H = 2.20 from table 6-2 (top case 4, bottom case 1) on a 2.80 m clear
    // height: lambda_mm = 2.20 x 2800 = 6160, and on the 250 mm side the load
    // settles at, lambda = 6160/250 = 24.64 against the unbraced cap of 23.
    final d = ColumnsDesign(
      ColumnsConfig(coverMm: testCoverMm, 
        fcu: 30,
        fy: 400,
        nFloors: 5,
        brace: BraceState.unbraced,
        topEndCase: ColumnEndCase.four,
        bottomEndCase: ColumnEndCase.one,
      ),
      [
        ColumnLocation(
          id: 1,
        xIndex: 0,
        yIndex: 0,
          type: ColumnType.interior,
          reactionKN: 10,
        deadKN: null,
        baseDeadKN: null,
          mxKNm: 0,
          myKNm: 0,
        ),
      ],
    );
    expect(d.groups, isNotEmpty);
    final g = d.groups.first;
    expect(g.bMm, 250);
    expect(g.lambda, closeTo(24.64, 0.05));
    expect(g.slenderness.refused, isTrue);
    expect(g.slenderness.allowedLimit, 23);
    expect(g.publishedCarriesDemand, isFalse);
  });
}
