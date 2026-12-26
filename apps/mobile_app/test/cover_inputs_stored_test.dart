// What the cover card offers has to be stored, and what it shows has to be
// what the project holds.
//
// Three gaps closed here, all of them the same shape: the screen had a control
// the project never heard about, or printed a number nobody entered.
//
// - The plaster type was chosen on the card and stored nowhere. The thickness
//   was stored, so the card looked right until the next build, and then the type
//   was `none` again and the equivalent cover (0.6 of the thickness, capped at
//   25 mm) changed under it.
// - Fire-protective paint was a field with no control: recorded in the model,
//   printed by `paintNote`, and impossible to set.
// - The maximum aggregate size printed 20 mm on a project that held none, while
//   the aggregate screen said the project had not entered one.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/cover_inputs.dart';
import 'package:astruct/cover_writer.dart';
import 'package:astruct/project_store.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('cover-stored-test');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    AppState.instance.project = AppState.instance.startProjectIfNone(
      'cover stored',
    );
  });

  tearDown(() async {
    AppState.instance.store.dispose();
    AppState.instance.project = null;
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  Set<String> keystroke(CoverInputs onScreen, CoverInputs after) =>
      writeCoverInputs(after, only: changedCoverKeys(onScreen, after));

  test('the plaster type is stored, so the equivalent cover survives', () {
    final onScreen = coverInputsFromAppState();
    final written = keystroke(
      onScreen,
      onScreen.withPlaster('slab', 25, PlasterType.cementMortar),
    );

    expect(written, {'slabPlaster', 'slabPlasterType'});
    final slab = coverInputsFromAppState().slab;
    expect(slab.plasterType, PlasterType.cementMortar);
    // 0.6 of 25 mm, which is the whole point of storing the type.
    expect(slab.plasterEquivalentMm, 15);
  });

  test('the paint is a control, and it is recorded', () {
    final onScreen = coverInputsFromAppState();
    final written = keystroke(onScreen, onScreen.withPaint(true));

    expect(written, {'fireProtectivePaint'});
    expect(coverInputsFromAppState().fireProtectivePaint, isTrue);
    expect(coverInputsFromAppState().paintNote, isNotEmpty);
  });

  test('a project with no aggregate size shows none, not 20 mm', () {
    final read = coverReadinessFromAppState();
    // Zero is the card's "not entered", which the field prints as `not set`.
    expect(read.covers.aggregateSizeMm, 0);
    // And it does not block the card: the size feeds the clear spacing check,
    // whose own screen names it when it is missing.
    expect(read.unset, isNot(contains('aggregate size')));

    keystroke(read.covers, read.covers.withGeometry(aggregateSizeMm: 25));

    expect(coverReadinessFromAppState().covers.aggregateSizeMm, 25);
  });

  test(
    'changing the fire period or the durability does not reset the size',
    () {
      keystroke(
        coverReadinessFromAppState().covers,
        coverReadinessFromAppState().covers.withGeometry(aggregateSizeMm: 25),
      );
      final covers = coverReadinessFromAppState().covers;

      expect(covers.withFireHours(3).aggregateSizeMm, 25);
      expect(
        covers.withDurability(ExposureClass.chlorides, 50).aggregateSizeMm,
        25,
      );
      expect(covers.withPaint(true).aggregateSizeMm, 25);
    },
  );
}
