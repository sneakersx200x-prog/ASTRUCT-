// بند ٨، ص.٦-٧ (PDF ١٩٨) من 6-2-1-2-3 «التسليح»:
//
//   «أصغر قطر للأسياخ الرئيسية هو ٦ مم للأسياخ المستقيمة و٨ مم للأسياخ المكوسحة
//    ويمكن استعمال أسياخ ذات قطر أصغر في حالة استعمال الشبك أو في الوحدات سابقة
//    الصب.»
//
// The floors are 6 mm straight and 8 mm deformed, with welded mesh and precast
// units named as the two places a smaller bar is allowed. These tests hold the
// floors, the exception, and the fact that the chooser walks a list the floor
// has already filtered - a rule in a comment is not a rule.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/slab/slab_bar_size.dart';
import 'package:astruct/engine/design/slab/slab_two_way.dart';

void main() {
  test('a straight bar has a 6 mm floor and a deformed bar 8 mm', () {
    expect(slabMainBarFloorMm(SlabBarForm.straight), 6);
    expect(slabMainBarFloorMm(SlabBarForm.deformed), 8);
    expect(slabMainBarFloorMm(SlabBarForm.weldedMesh), isNull);
    expect(slabMainBarFloorMm(SlabBarForm.precastUnit), isNull);
  });

  test('a 6 mm deformed bar is below the floor, a 6 mm straight bar is not', () {
    expect(
      slabBarDiameterVerdict(diameterMm: 6, form: SlabBarForm.deformed).meets,
      isFalse,
    );
    expect(
      slabBarDiameterVerdict(diameterMm: 6, form: SlabBarForm.straight).meets,
      isTrue,
    );
  });

  test('the floor is inclusive at 8 mm and fails a hair under it', () {
    expect(
      slabBarDiameterVerdict(diameterMm: 8, form: SlabBarForm.deformed).meets,
      isTrue,
    );
    expect(
      slabBarDiameterVerdict(diameterMm: 7.9, form: SlabBarForm.deformed).meets,
      isFalse,
    );
  });

  test('mesh and precast units may use a bar under either floor', () {
    for (final SlabBarForm f in [SlabBarForm.weldedMesh, SlabBarForm.precastUnit]) {
      final SlabBarDiameterVerdict v =
          slabBarDiameterVerdict(diameterMm: 5, form: f);
      expect(v.meets, isTrue);
      expect(v.lineEn, contains('allows'));
    }
  });

  test('a non-positive diameter is not a bar', () {
    expect(
      () => slabBarDiameterVerdict(diameterMm: 0, form: SlabBarForm.deformed),
      throwsArgumentError,
    );
  });

  test('the filter keeps the app list and drops a 6 mm deformed bar from it', () {
    expect(
      slabBarsAllowedByClause(diameters: kSlabBars, form: SlabBarForm.deformed),
      kSlabBars,
    );
    expect(
      slabBarsAllowedByClause(
        diameters: <double>[6, 10, 12],
        form: SlabBarForm.deformed,
      ),
      <double>[10, 12],
    );
    // The same 6 mm bar is allowed where the clause names its exception.
    expect(
      slabBarsAllowedByClause(
        diameters: <double>[6, 10],
        form: SlabBarForm.weldedMesh,
      ),
      <double>[6, 10],
    );
  });

  test('the chooser still picks a bar, and every bar it can pick clears the floor', () {
    final SlabBarChoice c = chooseBar(600);
    expect(c.line, isNotNull);
    expect(c.line!.diameter, greaterThanOrEqualTo(8));
  });
}
