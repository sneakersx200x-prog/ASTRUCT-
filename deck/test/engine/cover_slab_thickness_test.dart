// The cover design measures the slab the project actually has.
//
// `slabThicknessOf` read `model/slabThicknessM` alone, and the slab page writes
// `slab/thickness`, so every project that entered its thickness on the page was
// measured against the app's opening value of 140 mm. The fire table's minimum
// thickness per period then turned two verdicts inside out: a 90 mm slab passed
// the 100 mm floor it is under, and a 160 mm slab failed the 150 mm floor it
// clears. Neither number is the design's - the design reads the cover - but a
// verdict on a section the engineer did not enter is a verdict he cannot use.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/covers/cover_inputs.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

CoverInputs _covers({required double thicknessMm, required double fireHours}) {
  final Project p = Project(name: 'thickness')
    ..setValue('slab', 'thickness', thicknessMm)
    ..setValue('cover', 'fireHours', fireHours);
  return coverInputs(ProjectInputs(project: p));
}

void main() {
  test('a 90 mm slab is not called sound: the cover reads 90, not 140', () {
    final CoverInputs c = _covers(thicknessMm: 90, fireHours: 2);
    expect(c.slabThicknessMm, 90,
        reason: 'the page key is millimetres and it is the one the engineer typed');
    // The two-hour floor is 100 mm, so a 90 mm slab is under it. With the 140
    // stand-in the row passed a slab that is 10 mm short of the table.
    expect(c.slabMinimumThicknessMm, 100);
    expect(c.slabThicknessOk, isFalse);
  });

  test('a 160 mm slab carries a four-hour period: it passes', () {
    final CoverInputs c = _covers(thicknessMm: 160, fireHours: 4);
    expect(c.slabThicknessMm, 160);
    expect(c.slabMinimumThicknessMm, 150);
    expect(c.slabThicknessOk, isTrue,
        reason: 'the 140 stand-in failed the 150 mm floor this slab clears');
  });

  test('the model key is metres and still reads when the page has nothing', () {
    final Project p = Project(name: 'model only')
      ..setValue('model', 'slabThicknessM', 0.18)
      ..setValue('cover', 'fireHours', 2);
    final CoverInputs c = coverInputs(ProjectInputs(project: p));
    expect(c.slabThicknessMm, 180);
  });
}
