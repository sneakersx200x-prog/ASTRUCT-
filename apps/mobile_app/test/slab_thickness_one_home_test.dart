// The slab's thickness, typed on the screen he types it on.
//
// His words, 21 Dec: «لسه مش بعرف اعدل بكتب السمك و اطلع و ادخل يرجع زي ما
// كان» - I type the thickness, leave and come in, and it is as it was.
//
// The number had two homes: the model's `slabThicknessM`, which the loads, the
// beams, the columns, the footings and the slab design all read, and the cover
// card's own `cover/slabThickness`, which the Inputs sheet read and wrote. So
// the card showed one thickness and the slab was designed on another: type 175
// on the Inputs sheet, open Slabs, and the thickness is 140 again. That is the
// revert, seen from the outside.
//
// This file holds the app-level half: the card and the slab read one number,
// a write on either reaches the other, and a project saved by the build that
// had two keys opens on the number he typed.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/aggregate_engine.dart';
import 'package:astruct/aggregate_screen.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/cover_inputs.dart';
import 'package:astruct/cover_writer.dart';
import 'package:astruct/inputs_screen.dart';
import 'package:astruct/slab_screen.dart';

import 'app_frame.dart';

void main() {
  setUp(() {
    AppState.instance.project = null;
    AppState.instance.startProjectIfNone('one thickness');
    // The loads, because the thickness moves them; not the cover fixture,
    // because it still writes the card's old key and this file is about that
    // key being gone.
    enterLoads();
  });

  test('the cover card shows the thickness the slab is designed on', () {
    AppState.instance.setSlabThicknessMm(175);

    // The slab screen's own number.
    expect(AppState.instance.slabThicknessMmEntered, closeTo(175, 1e-9));
    // And the card's. Before the one home, this read `cover/slabThickness` and
    // answered 140 - the app's opening value - over a slab designed at 175.
    expect(
      coverInputsFromAppState().slabThicknessMm,
      closeTo(175, 1e-9),
      reason: 'the card reads the model\'s one thickness, not a copy',
    );
    // The load under the slab follows it, so the number is not only printed.
    expect(AppState.instance.loads.factoredKnm2, closeTo(14.078, 0.001));
  });

  test('a thickness typed on the card is the slab\'s thickness', () {
    final before = coverInputsFromAppState();
    final edited = before.withGeometry(slabThicknessMm: 190);
    writeCoverInputs(edited, only: changedCoverKeys(before, edited));

    expect(
      AppState.instance.slabThicknessMmEntered,
      closeTo(190, 1e-9),
      reason: 'the card writes the model\'s one thickness',
    );
    // One key: nothing was left behind under the card's old home.
    expect(
      AppState.instance.project!.modules['cover']?.containsKey('slabThickness') ??
          false,
      isFalse,
      reason: 'the second key is gone, so it cannot answer over the first',
    );
    // The slabs screen and the card agree.
    expect(coverInputsFromAppState().slabThicknessMm, closeTo(190, 1e-9));
  });

  test('a project saved with the card\'s old key opens on that number', () {
    final p = AppState.instance.project!;
    p.setValue('model', 'slabThicknessM', 0.14);
    p.setValue('cover', 'slabThickness', 165.0);

    AppState.instance.migrateSlabThickness();

    expect(AppState.instance.slabThicknessMmEntered, closeTo(165, 1e-9));
    expect(p.modules['cover']?.containsKey('slabThickness'), isFalse);
    expect(coverInputsFromAppState().slabThicknessMm, closeTo(165, 1e-9));
  });

  testWidgets('a thickness typed on the slab screen is there after the screen '
      'is built again, and the cover card reads the same number', (t) async {
    enterDesignInputs();
    t.view.physicalSize = const Size(1290, 2796);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);

    Finder showing(String mm) => find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.controller != null &&
          w.controller!.text.replaceAll('.0', '') == mm,
      description: 'a field showing $mm',
    );

    await t.pumpWidget(const MaterialApp(home: SlabScreen()));
    await t.pump();
    expect(showing('140'), findsWidgets, reason: 'the field opens on 140');

    await t.enterText(showing('140').first, '175');
    await t.pump();

    // Leave the screen and come back: the widget is built again from the
    // project, which is the move that showed the old number.
    await t.pumpWidget(const MaterialApp(home: SizedBox()));
    await t.pump();
    await t.pumpWidget(const MaterialApp(home: SlabScreen()));
    await t.pump();

    expect(showing('175'), findsWidgets, reason: 'the screen shows 175 again');
    expect(
      coverInputsFromAppState().slabThicknessMm,
      closeTo(175, 1e-9),
      reason: 'the cover card is a screen on the same number',
    );
  });

  test('the aggregate screen is a third screen on the same number', () {
    // Type it where the aggregate check is entered.
    AppState.instance.setSlabThicknessMm(180);

    // The slab, the card, and the aggregate module's own read all answer 180.
    expect(AppState.instance.slabThicknessMmEntered, closeTo(180, 1e-9));
    expect(coverInputsFromAppState().slabThicknessMm, closeTo(180, 1e-9));
    expect(
      AppState.instance.project!.modules['aggregate']?.containsKey(
            'slabThickness',
          ) ??
          false,
      isFalse,
      reason: 'the aggregate screen no longer keeps a copy of its own',
    );
  });

  test('a project saved with the aggregate screen\'s key opens on it', () {
    final p = AppState.instance.project!;
    p.setValue('model', 'slabThicknessM', 0.14);
    p.setValue('aggregate', 'slabThickness', 170.0);

    AppState.instance.migrateSlabThickness();

    expect(AppState.instance.slabThicknessMmEntered, closeTo(170, 1e-9));
    expect(p.modules['aggregate']?.containsKey('slabThickness') ?? false, isFalse);
    expect(coverInputsFromAppState().slabThicknessMm, closeTo(170, 1e-9));
  });

  test('a project saved with the layout screen\'s key opens on it', () {
    final p = AppState.instance.project!;
    p.setValue('model', 'slabThicknessM', 0.14);
    p.setValue('layout', 'thickness', 155.0);

    AppState.instance.migrateSlabThickness();

    expect(AppState.instance.slabThicknessMmEntered, closeTo(155, 1e-9));
    expect(p.modules['layout']?.containsKey('thickness') ?? false, isFalse);
  });

  testWidgets('the aggregate screen shows the model\'s thickness and writes '
      'it back there', (t) async {
    AppState.instance.setSlabThicknessMm(185);
    t.view.physicalSize = const Size(1290, 2796);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);

    await t.pumpWidget(const MaterialApp(home: AggregateScreen()));
    await t.pump();

    // The field is drawn for a slab member; the screen opens on a beam.
    await t.tap(find.text(AggregateMember.slab.labelAr));
    await t.pump();

    final field = find.byKey(const ValueKey('slabThickness'));
    await t.dragUntilVisible(
      field,
      find.byType(Scrollable).first,
      const Offset(0, -240),
    );
    await t.pump();
    expect(
      t.widget<TextField>(
        find.descendant(of: field, matching: find.byType(TextField)),
      ).controller!.text,
      '185',
      reason: 'it opens on the model\'s 185',
    );
    await t.enterText(
      find.descendant(of: field, matching: find.byType(TextField)),
      '195',
    );
    await t.pump();
    expect(
      AppState.instance.slabThicknessMmEntered,
      closeTo(195, 1e-9),
      reason: 'typing here writes the model\'s one thickness',
    );
    expect(
      coverInputsFromAppState().slabThicknessMm,
      closeTo(195, 1e-9),
      reason: 'and the cover card reads it',
    );
    // The keystroke armed the store's 400 ms debounce, which is a real timer;
    // the test ends it rather than leaving it to the framework.
    AppState.instance.store.dispose();
  });
}
