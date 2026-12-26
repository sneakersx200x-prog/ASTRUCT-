import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/walls_engine.dart';

/// The walls guide's durability row compared the exposure requirement against
/// the sheet's own 25 mm cover instead of the project's: a verdict on a number
/// that is not this project's. The row now takes the project's cover and says
/// NOT COMPUTED when the project holds none - the same family as the aggregate's
/// limit rows.

WallInput _wall({double? clearCoverMm, int exposureClass = 4}) => WallInput(
  t: 200,
  hw: 3000,
  lw: 4000,
  lf: 4000,
  braced: true,
  support: Support.multiple,
  n: 1500,
  m: 150,
  rho: 0.5,
  fcu: 30,
  fy: 360,
  qU: 120,
  clearCoverMm: clearCoverMm,
  exposureClass: exposureClass,
  fireMin: 60,
);

StepValue _step(List<StepValue> steps, String key) =>
    steps.firstWhere((s) => s.key == key);

void main() {
  test('a wall with no project cover gets no cover verdict', () {
    final steps = WallsEngine.run(_wall());
    final cover = _step(steps, 'cover');
    expect(cover.computed, isFalse);
    expect(cover.reason, contains('محتاج: الغطاء'));
  });

  test('the cover row compares the project cover, not the sheet 25 mm', () {
    // Exposure class 4 on f_cu > 25 asks 35 mm. The sheet's own 25 mm fails
    // that, and a project at 40 mm passes it: the row has to follow the
    // project, and the sheet's number is printed beside it.
    final sheetCover = _step(
      WallsEngine.run(_wall(clearCoverMm: WallsEngine.clearCoverSheetMm)),
      'cover',
    );
    expect(sheetCover.value, contains('مرفوض'));
    // At the sheet's own 25 mm there is no difference to name.
    expect(sheetCover.value, isNot(contains('والشيت ٢٥، والمشروع')));

    // A project cover that differs and still misses prints both numbers.
    final short = _step(WallsEngine.run(_wall(clearCoverMm: 30)), 'cover');
    expect(short.value, contains('مرفوض'));
    expect(short.value, contains('والشيت ٢٥، والمشروع ٣٠'));

    final projectCover = _step(
      WallsEngine.run(_wall(clearCoverMm: 40)),
      'cover',
    );
    expect(projectCover.value, contains('مقبول'));
  });
}
