// Three numbers that were read from a key nothing writes.
//
// A scan of the tree for inputs with more than one home found these, and each
// one puts a wrong number on a sheet rather than on a screen:
//
//   * the slab's thickness: `setSlabThicknessMm` cleared `slab/thickness` and
//     left the cover card's and the aggregate screen's copies in the file, so a
//     stale copy could answer over the real number;
//   * the slab's cover: `slab/cover` was the slab screen's own key while the
//     fire and durability checks read `cover/slab`;
//   * `loads/tSlab`, which nothing writes and `loadsFromAppState` read - and
//     that load is what the service-to-factored ratio is taken from, which
//     sizes every footing. So every pad was sized on the sheet's 140 whatever
//     the slab was.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/cover_inputs.dart';
import 'package:astruct/cover_writer.dart';
import 'package:astruct/project_store.dart';

import 'app_frame.dart';

void main() {
  setUp(() {
    AppState.instance.project = null;
    AppState.instance.startProjectIfNone('one home');
    enterDesignInputs();
  });

  test('a thickness typed once leaves no old copy behind', () {
    final p = AppState.instance.project!;
    // The three homes the number has had.
    p.setValue('cover', 'slabThickness', 150.0);
    p.setValue('aggregate', 'slabThickness', 150.0);
    p.setValue('layout', 'thickness', 150.0);

    AppState.instance.setSlabThicknessMm(200);

    for (final where in [
      ('slab', 'thickness'),
      ('cover', 'slabThickness'),
      ('aggregate', 'slabThickness'),
      ('layout', 'thickness'),
    ]) {
      expect(
        p.modules[where.$1]?.containsKey(where.$2) ?? false,
        isFalse,
        reason: '${where.$1}/${where.$2} still holds a copy of the thickness',
      );
    }
    // And the number every reader asks is the one he typed.
    expect(AppState.instance.slabThicknessMmEntered, closeTo(200, 1e-9));
    expect(coverInputsFromAppState().slabThicknessMm, closeTo(200, 1e-9));
  });

  test('the slab\'s cover has one home, and the old key moves into it', () {
    final p = AppState.instance.project!;
    p.clear('cover', 'slab');
    p.setValue('slab', 'cover', 35.0);

    AppState.instance.migrateCoverKeys();

    expect(coverInputsFromAppState().slabMm, closeTo(35, 1e-9));
    expect(p.modules['slab']?.containsKey('cover') ?? false, isFalse);
  });

  test('the cover card\'s own number wins over the slab screen\'s copy', () {
    final p = AppState.instance.project!;
    p.setValue('cover', 'slab', 30.0);
    p.setValue('slab', 'cover', 20.0);

    AppState.instance.migrateCoverKeys();

    expect(coverInputsFromAppState().slabMm, closeTo(30, 1e-9));
    expect(p.modules['slab']?.containsKey('cover') ?? false, isFalse);
  });

  test('the column\'s least dimension is the section it is designed on', () {
    final p = AppState.instance.project!;
    // The cover card's own copy, over a model still on its creation 0.50.
    p.setValue('model', 'columnSideM', 0.50);
    p.setValue('cover', 'columnLeast', 700.0);

    AppState.instance.migrateCoverKeys();

    expect(AppState.instance.model.columnSideM * 1000, closeTo(700, 1e-9));
    expect(coverInputsFromAppState().columnLeastDimensionMm, closeTo(700, 1e-9));
    expect(p.modules['cover']?.containsKey('columnLeast') ?? false, isFalse);

    // And a model that holds a side of its own keeps it: the card was the older
    // number.
    p.setValue('model', 'columnSideM', 0.60);
    p.setValue('cover', 'columnLeast', 700.0);
    AppState.instance.migrateCoverKeys();
    expect(AppState.instance.model.columnSideM * 1000, closeTo(600, 1e-9));
    expect(p.modules['cover']?.containsKey('columnLeast') ?? false, isFalse);
  });

  test('the exposure class is a number, and a name only moves into it', () {
    final p = AppState.instance.project!;
    p.clear('model', 'exposureClass');
    p.setValue('cover', 'exposure', 'chlorides');

    AppState.instance.migrateCoverKeys();

    expect(
      p.modules['model']?['exposureClass'],
      2,
      reason: 'the name moved into the number the project keeps',
    );
    expect(p.modules['cover']?.containsKey('exposure') ?? false, isFalse);
    expect(coverInputsFromAppState().exposure, ExposureClass.chlorides);
    expect(
      coverReadinessFromAppState().exposureNeedsReview,
      isFalse,
      reason: 'one choice, moved: nothing to review',
    );
  });

  test('two exposure choices that disagree are reviewed, not resolved', () {
    final p = AppState.instance.project!;
    p.setValue('model', 'exposureClass', 2); // chlorides
    p.setValue('cover', 'exposure', 'carbonation');

    final before = coverReadinessFromAppState();
    expect(
      before.exposureNeedsReview,
      isTrue,
      reason: 'the two copies disagree and the code will not pick one',
    );
    expect(
      before.unset,
      contains('exposure class'),
      reason: 'no sheet gets a cover verdict until he chooses',
    );

    AppState.instance.migrateCoverKeys();
    expect(
      coverReadinessFromAppState().exposureNeedsReview,
      isTrue,
      reason: 'the migration marks it and does not resolve it',
    );

    // He chooses on the card: one write, and the review is over.
    final current = coverInputsFromAppState();
    final chosen = current.withDurability(
      ExposureClass.carbonation,
      current.durabilityCoverMm,
    );
    writeCoverInputs(chosen, only: {'exposure'});

    expect(coverInputsFromAppState().exposure, ExposureClass.carbonation);
    expect(p.modules['cover']?.containsKey('exposure') ?? false, isFalse);
    expect(
      coverReadinessFromAppState().exposureNeedsReview,
      isFalse,
      reason: 'both screens read the number, so they agree again',
    );
  });

  test('the footing ratio is taken on the slab the project holds', () {
    // The service-to-factored ratio comes from the loads, and the loads come
    // from the slab's thickness. Read from `loads/tSlab` - a key nobody writes
    // - every project used the sheet's 140.
    final at140 = serviceRatioFromAppState()!;
    final ratio140 = at140.raw;

    AppState.instance.setSlabThicknessMm(200);

    final at200 = serviceRatioFromAppState()!;
    expect(
      at200.raw,
      isNot(closeTo(ratio140, 1e-9)),
      reason: 'a thicker slab carries more dead load, so the ratio moves',
    );
    expect(
      AppState.instance.loadsInputs.tSlab,
      closeTo(200, 1e-9),
      reason: 'the loads screen and the footing ratio read the same thickness',
    );
  });

  test('a project with no thickness key still has the sheet\'s reference', () {
    // Nothing invented: a project that never entered one keeps the reference
    // the loads engine carries, which is what the screen says it shows.
    final p = AppState.instance.project!;
    p.clear('model', 'slabThicknessM');
    expect(
      loadsFromAppState(),
      isNotNull,
      reason: 'a missing thickness is not a missing load',
    );
  });
}
