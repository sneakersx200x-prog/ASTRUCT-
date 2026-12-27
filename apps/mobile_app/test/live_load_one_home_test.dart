// The live load has one home, `loads/live`, and every screen is a screen on it.
//
// The site-layout screen kept a copy under `layout/live`: it read that copy and
// wrote it back, so a live load typed there moved the column suggestion on that
// screen and left the beams, the slabs, the columns and the footings designing
// on the loads screen's number. It is the same defect as the slab's thickness,
// on the number that decides every load in the building.
//
// Three tests, the same three shapes as the thickness:
//   1. type it in any of the screens, read it from all of them;
//   2. a project saved with the layout screen's old key opens on that number;
//   3. the layout screen itself, pumped, reads and writes the one key.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:astruct/app_state.dart';
import 'package:astruct/layout_screen.dart';

import 'app_frame.dart';

void main() {
  setUp(() {
    AppState.instance.project = null;
    AppState.instance.startProjectIfNone('one live load');
    enterDesignInputs();
  });

  test('a live load typed anywhere is the load the design reads', () {
    // What the layout screen writes now: the loads screen's key.
    AppState.instance.touch('loads', 'live', 3.5);

    expect(AppState.instance.loadsInputs.live, closeTo(3.5, 1e-9));
    expect(AppState.instance.text('loads', 'live', ''), '3.5');
    // And the layout screen's own copy is not a thing any more.
    expect(
      AppState.instance.project!.modules['layout']?.containsKey('live') ?? false,
      isFalse,
      reason: 'the layout screen writes loads/live, not a copy of its own',
    );
    // The design load under the building follows it: 1.4 of the dead plus 1.6
    // of the live, so 1.5 kN/m2 more of live is 2.4 kN/m2 more of design load.
    expect(AppState.instance.loads.factoredKnm2, greaterThan(12.853));
  });

  test('a project saved with the layout screen\'s key opens on it', () {
    final p = AppState.instance.project!;
    p.clear('loads', 'live');
    p.setValue('layout', 'live', 4.0);

    AppState.instance.migrateLayoutCopies();

    expect(AppState.instance.loadsInputs.live, closeTo(4.0, 1e-9));
    expect(p.modules['layout']?.containsKey('live') ?? false, isFalse);
  });

  test('a project that holds both keeps the loads screen\'s number', () {
    final p = AppState.instance.project!;
    AppState.instance.touch('loads', 'live', 5.0);
    p.setValue('layout', 'live', 2.0);

    AppState.instance.migrateLayoutCopies();

    expect(
      AppState.instance.loadsInputs.live,
      closeTo(5.0, 1e-9),
      reason: 'the loads screen was edited after the layout screen',
    );
    expect(p.modules['layout']?.containsKey('live') ?? false, isFalse);
  });

  testWidgets('the layout screen reads and writes the one live load', (t) async {
    AppState.instance.touch('loads', 'live', 3.0);
    t.view.physicalSize = const Size(1290, 2796);
    t.view.devicePixelRatio = 3.0;
    addTearDown(t.view.reset);

    await t.pumpWidget(const MaterialApp(home: LayoutScreen()));
    await t.pump();

    Finder showing(String value) => find.byWidgetPredicate(
      (w) =>
          w is TextField &&
          w.controller != null &&
          w.controller!.text.replaceAll('.0', '') == value,
      description: 'a field showing $value',
    );

    expect(showing('3'), findsWidgets, reason: 'it opens on the loads 3.0');

    await t.enterText(showing('3').first, '4.5');
    await t.pump();

    expect(
      AppState.instance.loadsInputs.live,
      closeTo(4.5, 1e-9),
      reason: 'typing here writes the loads screen\'s one key',
    );
    expect(
      AppState.instance.project!.modules['layout']?.containsKey('live') ?? false,
      isFalse,
      reason: 'and nothing is left under the layout screen\'s old key',
    );
    // The keystroke armed the store's debounce, which is a real timer.
    AppState.instance.store.dispose();
  });
}
