// One key, one writer, and the flag goes out with the write.
//
// `model/exposureClass` had two writers: the cover card and the chips on the
// aggregate screen. Only the cover card cleared `model/exposureNeedsReview`
// afterwards, and that flag is not a label on a card. It puts 'exposure class'
// in the cover readiness's unset list, and the column design, the beam list and
// the bar schedules all read that list: choosing the class on the screen that
// prints جدول 2-21 wrote the class and left the app saying the project had no
// class at all. Only the cover card could take that back, and nothing on the
// aggregate screen said so.
//
// The flag means "this value came from a migration or a guess, not from a
// person". A person choosing is what ends it, whichever screen he is on. These
// tests hold both screens to the one writer and check the flag leaves with the
// choice.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/app_state.dart';
import 'package:astruct/cover_inputs.dart';
import 'package:astruct/cover_writer.dart';
import 'package:astruct/project_store.dart';

void main() {
  late Directory tmp;

  setUp(() async {
    tmp = await Directory.systemTemp.createTemp('exposure-one-writer-test');
    AppState.instance.store.dispose();
    AppState.instance.store = ProjectStore(root: tmp);
    AppState.instance.project = AppState.instance.startProjectIfNone(
      'exposure one writer',
    );
  });

  tearDown(() async {
    AppState.instance.store.dispose();
    AppState.instance.project = null;
    if (await tmp.exists()) await tmp.delete(recursive: true);
  });

  /// The state a migrated project opens in: one number stored, and the flag
  /// saying that number did not come from a choice.
  void markForReview() {
    AppState.instance.project!.setValue('model', 'exposureClass', 2);
    AppState.instance.project!.setValue('model', 'exposureNeedsReview', true);
  }

  Object? stored(String key) =>
      AppState.instance.project!.value<Object?>('model', key);

  test('the number is the home, and it round-trips', () {
    for (final c in ExposureClass.values) {
      expect(exposureClassOfNumber(exposureNumberOf(c)), c);
    }
  });

  test('a class chosen on the cover card ends the flag', () {
    markForReview();
    expect(coverReadinessFromAppState().exposureNeedsReview, isTrue);

    // Only the exposure is written: `only` is what the card says he touched,
    // and every other field on this object is a default that stays out.
    writeCoverInputs(
      const CoverInputs(exposure: ExposureClass.seawater),
      only: {'exposure'},
    );

    expect(stored('exposureClass'), exposureNumberOf(ExposureClass.seawater));
    expect(stored('exposureNeedsReview'), isNull);
    expect(coverReadinessFromAppState().exposureNeedsReview, isFalse);
    expect(coverReadinessFromAppState().unset, isNot(contains('exposure class')));
    expect(coverInputsFromAppState().exposure, ExposureClass.seawater);
  });

  test('a class chosen on the aggregate screen ends the flag too', () {
    markForReview();

    // What the chip on the aggregate screen calls. The chip used to write the
    // key with a bare touch and leave the flag standing.
    writeExposureClass(ExposureClass.chlorides);

    expect(stored('exposureClass'), exposureNumberOf(ExposureClass.chlorides));
    expect(stored('exposureNeedsReview'), isNull);
    expect(coverReadinessFromAppState().exposureNeedsReview, isFalse);
    // The refusal the stuck flag used to produce: the cover readiness names the
    // exposure class as missing, and the column design and the beam list print
    // it as a missing input.
    expect(coverReadinessFromAppState().unset, isNot(contains('exposure class')));
    expect(coverInputsFromAppState().exposure, ExposureClass.chlorides);
  });

  test('both screens leave the same project behind', () {
    markForReview();
    writeExposureClass(ExposureClass.sulphates);
    final fromAggregate = stored('exposureClass');

    markForReview();
    writeCoverInputs(
      const CoverInputs(exposure: ExposureClass.sulphates),
      only: {'exposure'},
    );
    final fromCoverCard = stored('exposureClass');

    expect(fromAggregate, fromCoverCard);
    expect(stored('exposureNeedsReview'), isNull);
  });

  // The tree-wide guard - no file but the one writer writes a flagged key, and
  // every flag key is declared with its writer - lives in
  // flag_one_writer_test.dart, because the rule is not this key's: it is every
  // key that carries a flag. What is here is the behaviour of this one.
}
