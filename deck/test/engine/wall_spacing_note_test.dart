// The spacing row prints the bars it judges.
//
// The row's verdict measures the bars the engineer entered, and its sentence
// used to be built from the engine's own choice - so a wall drawn with phi 12
// at 200 mm, over the 180 mm ceiling of a 12 mm vertical bar, printed
// "OK T10@150 ... 150 <= 150" over a verdict of FAIL. One row, two pairs of
// bars, and the wrong pair in the words. These tests hold the two directions:
// the row that passes and the row that fails must each print the pair it
// measured, and OK must mean the row passed on both of its numbers.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;

const WallConfig _config = WallConfig(
  fcu: 35,
  fy: 400,
  fcd: 15,
  dc: 16,
  dcs: 8,
  ka: 0.8,
  cbd: 0.85,
  cover: 25,
);

WallInput _wall({required double hSpace, double hDia = 12}) => WallInput(
  id: 'W1',
  t: 200,
  length: 3000,
  height: 3000,
  lf: 3000,
  bracing: 1,
  support: 1,
  qU: 20,
  exposureSection: ExposureSection.second,
  fireMin: 0,
  rhoPct: 0.3,
  puKn: 500,
  m2Knm: 0,
  m1Knm: 0,
  k: 1.0,
  seismicWall: true,
  huMm: 2700,
  endBarCount: 4,
  endBarDiaMm: 16,
  barDiaMm: 12,
  barSpacingMm: 200,
  hBarDiaMm: hDia,
  hBarSpacingMm: hSpace,
);

Check _row(WallDesign d, String id) =>
    d.checks.firstWhere((Check c) => c.id == id);

void main() {
  test('a horizontal spacing inside the ceiling passes and says so', () {
    // 15 x 12 = 180 is the ceiling on a 12 mm vertical bar, so 150 is inside.
    final WallDesign d = designWall(_wall(hSpace: 150), _config);
    final Check row = _row(d, 'horizontal_bar_spacing');
    expect(row.verdict, CheckVerdict.pass);
    expect(row.value, 150);
    expect(row.limit, 180);
    expect(row.noteEn, startsWith('OK'));
    // The pair in the sentence is the pair the verdict measured.
    expect(row.noteEn, contains('T12@150'));
    expect(row.noteEn, contains('150 <= 180'));
    expect(row.noteEn, isNot(contains('200 <= 180')));
  });

  test('a spacing over the ceiling fails, and the sentence says the same', () {
    // The reference wall: phi 12 at 200 against the 180 ceiling.
    final WallDesign d = designWall(_wall(hSpace: 200), _config);
    final Check row = _row(d, 'horizontal_bar_spacing');
    expect(row.verdict, CheckVerdict.fail);
    expect(row.value, 200);
    expect(row.limit, 180);
    expect(row.noteEn, startsWith('FAIL'));
    expect(row.noteEn, contains('T12@200'));
    expect(row.noteEn, contains('200 <= 180'));
    // The engine's own choice still reaches the reader, as information.
    expect(row.noteEn, contains('The engine would have chosen'));
  });

  test('the note and the verdict name one pair of bars', () {
    for (final double space in <double>[150, 180, 200]) {
      final WallDesign d = designWall(_wall(hSpace: space), _config);
      final Check row = _row(d, 'horizontal_bar_spacing');
      final String call = 'T12@${space.toStringAsFixed(0)}';
      expect(row.noteEn, contains(call),
          reason: 'the row judges $space mm and its sentence must say so');
      expect(row.noteEn.startsWith('OK'), row.verdict == CheckVerdict.pass,
          reason: 'the word and the state are the same answer');
    }
  });
}
