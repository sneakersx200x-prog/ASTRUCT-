// Three screens write the cover, and each one has to leave the others' keys
// alone.
//
// The slab sheet writes `cover/slab` for its own clear cover, and the plan
// writes `cover/fireHours` for the fire period. The cover screen is the only
// one that writes the whole set, and it used to do that on every keystroke from
// a copy taken when it was built: type a beam cover after setting the slab
// cover on the slab sheet, and the slab cover went back to what the cover
// screen remembered. Nothing failed, and the card kept printing the old number.
//
// These tests call the writer the screen calls, with the same stale copy the
// screen holds: the changed keys are the difference between what the screen
// showed and what it now holds, and only those are written.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/cover_inputs.dart';
import 'package:astruct/cover_writer.dart';
import 'package:astruct/project_store.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('cover-writer-test');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    AppState.instance.project = AppState.instance.startProjectIfNone(
      'cover writer',
    );
  });

  tearDown(() async {
    AppState.instance.store.dispose();
    AppState.instance.project = null;
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  double stored(String key) =>
      AppState.instance.project!.value<num>('cover', key)!.toDouble();

  /// What one keystroke on the cover screen does, exactly as the screen does
  /// it: the covers it was built from, the covers it now holds, and the writer.
  Set<String> keystroke(CoverInputs onScreen, CoverInputs after) =>
      writeCoverInputs(after, only: changedCoverKeys(onScreen, after));

  test('an edit on the slab sheet survives a keystroke on the cover screen', () {
    // What the cover screen holds when it is built.
    final onScreen = coverInputsFromAppState();

    // What the slab sheet writes, at slab_screen.dart.
    AppState.instance.touch('cover', 'slab', 30.0);

    // The user then types a beam cover here. The object the screen commits is
    // built from its own copy, which still says 20 for the slab.
    final written = keystroke(onScreen, onScreen.withValue('beam', 40));

    expect(written, {'beam'});
    expect(stored('beam'), 40);
    expect(stored('slab'), 30);
  });

  test('the fire period set on the plan survives a keystroke here', () {
    final onScreen = coverInputsFromAppState();
    // What plan_screen._setFirePeriod writes.
    AppState.instance.touch('cover', 'fireHours', 3.0);

    final written = keystroke(onScreen, onScreen.withValue('slab', 25));

    expect(written, {'slab'});
    expect(stored('fireHours'), 3);
    expect(stored('slab'), 25);
  });

  test('the plaster is written beside the cover, not into it', () {
    final onScreen = coverInputsFromAppState();
    AppState.instance.touch('cover', 'slab', 30.0);

    final written = keystroke(
      onScreen,
      onScreen.withPlaster('slab', 25, PlasterType.cementMortar),
    );

    // The type is its own key and it changed with the thickness, so it is
    // written too. What this test holds is the sentence above: the plaster
    // goes beside the cover, and the cover itself is not rewritten from the
    // stale copy the screen was built with.
    expect(written, {'slabPlaster', 'slabPlasterType'});
    expect(written, isNot(contains('slab')));
    expect(stored('slabPlaster'), 25);
    expect(stored('slab'), 30);
  });

  test('a keystroke that changes nothing writes nothing', () {
    AppState.instance.touch('cover', 'slab', 30.0);
    final current = coverInputsFromAppState();

    expect(keystroke(current, current), isEmpty);
    expect(stored('slab'), 30);
  });
}
