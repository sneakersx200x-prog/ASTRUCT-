// The wall's durability cover, Table 4-13 on printed p.4-72.
//
// The sheet's cover is a constant 25 mm, never checked against an exposure
// class: it passes classes 1 and 2 and fails 3 and 4, and nothing in the app
// said which one it was. The table has two rows, split at f_cu 25:
//
//   f_cu <= 25 : 20, 25, 30, 40 mm for classes 1 to 4
//   f_cu >  25 : 20, 20, 25, 35 mm
//
// The class is an input. Absent or outside 1 to 4 it is refused, not assumed:
// the difference between class 2 and class 4 is 25 against 40 mm.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';

WallConfig _c({double fcu = 25, double cover = 25}) => WallConfig(
  fcu: fcu,
  fy: 400,
  fcd: 12.5,
  dc: 16,
  dcs: 8,
  ka: 0.85,
  cbd: 1.0,
  cover: cover,
);

WallInput _w({int? cls = 2}) => WallInput(
  id: 'W1',
  t: 200,
  length: 3000,
  height: 3000,
  lf: 3000,
  bracing: 1,
  support: 1,
  qU: 100,
  exposureClass: cls,
  fireMin: 0,
  rhoPct: 0.3,
  puKn: 500,
  m2Knm: 0,
  m1Knm: 0,
  k: 1.0,
  seismicWall: false,
  huMm: 2700,
  barDiaMm: 12,
  barSpacingMm: 200,
  hBarDiaMm: 12,
  hBarSpacingMm: 200,
  endBarCount: 4,
  endBarDiaMm: 16,
);

void main() {
  test('the table is read at f_cu 25 and below', () {
    const expected = [20.0, 25.0, 30.0, 40.0];
    for (var cls = 1; cls <= 4; cls++) {
      final d = designWall(_w(cls: cls), _c());
      expect(d.coverRequiredMm, expected[cls - 1], reason: 'class $cls');
    }
  });

  test('and above f_cu 25, where class 2 asks less and class 4 more', () {
    const expected = [20.0, 20.0, 25.0, 35.0];
    for (var cls = 1; cls <= 4; cls++) {
      final d = designWall(_w(cls: cls), _c(fcu: 30));
      expect(d.coverRequiredMm, expected[cls - 1], reason: 'class $cls');
    }
  });

  test('the sheet\'s 25 mm passes classes 1 and 2 and fails 3 and 4', () {
    expect(designWall(_w(cls: 1), _c()).coverOk, isTrue);
    expect(designWall(_w(cls: 2), _c()).coverOk, isTrue);
    expect(designWall(_w(cls: 3), _c()).coverOk, isFalse);
    expect(designWall(_w(cls: 4), _c()).coverOk, isFalse);
    final fail = designWall(_w(cls: 4), _c());
    expect(fail.coverCheck, startsWith('FAIL'));
    expect(fail.coverCheck, contains('p.4-72'));
  });

  test('a 40 mm cover passes every class', () {
    for (var cls = 1; cls <= 4; cls++) {
      expect(designWall(_w(cls: cls), _c(cover: 40)).coverOk, isTrue);
    }
  });

  test('no class is a refusal, not a default', () {
    final d = designWall(_w(cls: null), _c());
    expect(d.coverRequiredMm, isNull);
    expect(d.coverOk, isNull);
    expect(d.coverCheck, startsWith('REVIEW'));
    expect(d.coverCheck, contains('4-13'));
  });

  test('a class outside 1 to 4 is refused', () {
    for (final cls in [0, 5]) {
      final d = designWall(_w(cls: cls), _c());
      expect(d.coverOk, isNull, reason: 'class $cls');
      expect(d.coverCheck, startsWith('REVIEW'));
    }
  });
}
