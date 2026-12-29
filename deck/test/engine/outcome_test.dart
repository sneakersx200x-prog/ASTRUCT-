// The one answer shape an engine gives when it can refuse.
//
// A bare list, an empty list and a null are all absences: none can say why. The
// slab schedule paid for that with a RangeError. An Outcome is either the design
// or the refusal, sealed so a consumer that has not handled the refusal does not
// compile, and the refusal carries a code and its numbers rather than a sentence
// in one language.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/l10n/l10n.dart';
import 'package:astruct/engine/input/tools/outcome.dart';
import 'package:astruct/engine/design/walls/wall_engine.dart';
import 'package:astruct/engine/input/tools/crack_width.dart' show ExposureSection;

const _config = WallConfig(
  fcu: 25,
  fy: 400,
  fcd: 12.5,
  dc: 16,
  dcs: 8,
  ka: 0.85,
  cbd: 1.0,
  cover: 25,
);

const _wall = WallInput(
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
  seismicWall: false,
  huMm: 2700,
  barDiaMm: 12,
  barSpacingMm: 200,
  hBarDiaMm: 12,
  hBarSpacingMm: 200,
  endBarCount: 4,
  endBarDiaMm: 16,
);

void main() {
  test('a settled outcome carries the design', () {
    final o = designWalls([_wall], _config);
    expect(o, isA<Settled<List<WallDesign>>>());
    switch (o) {
      case Settled(:final value):
        expect(value, hasLength(1));
        expect(value.single.capacityCheck, startsWith('OK'));
      case Refused():
        fail('a wall with a full config is designed');
    }
  });

  test('a refusal carries a code and numbers, not a sentence', () {
    final o = designWalls([_wall, _wall], null);
    expect(o, isA<Refused<List<WallDesign>>>());
    switch (o) {
      case Settled():
        fail('a wall with no config has no design');
      case Refused(:final code, :final numbers, :final rows, :final detail):
        expect(code, RefusalCode.missingInputs);
        // The numbers are what a screen formats; the code picks the sentence.
        expect(numbers[RefusalKeys.requested], 2);
        expect(rows, isEmpty);
        // The detail is for logs, and nothing user-facing reads it.
        expect(detail, isNotNull);
    }
  });

  test('the keys are declared once and are distinct', () {
    expect(RefusalKeys.all, hasLength(RefusalKeys.all.toSet().length));
    for (final k in RefusalKeys.all) {
      expect(k.trim(), k);
      expect(k, isNotEmpty);
    }
    expect(RefusalKeys.all, contains(RefusalKeys.required));
    expect(RefusalKeys.all, contains(RefusalKeys.provided));
    expect(RefusalKeys.all, contains(RefusalKeys.shortfall));
  });

  _translationTests();

  test('a refusal\'s numbers cannot be changed under the screen reading them', () {
    final numbers = refusalNumbers({RefusalKeys.required: 900, RefusalKeys.provided: 640});
    expect(numbers[RefusalKeys.required], 900);
    expect(
      () => numbers[RefusalKeys.required] = 0,
      throwsA(isA<UnsupportedError>()),
    );
  });
}

// Every refusal code has a sentence, and every sentence has a translation.
//
// The engine names the code and the screen formats the sentence, so a code
// without a key is a refusal that prints nothing, and a key without a
// translation is English on an Arabic card. Both fail here rather than in a
// render.
void _translationTests() {
  test('every refusal code has a sentence key', () {
    for (final code in RefusalCode.values) {
      expect(
        kRefusalSentences[code],
        isNotNull,
        reason: '$code has no sentence',
      );
      expect(kRefusalSentences[code]!.trim(), isNotEmpty);
    }
  });

  test('every sentence has an Arabic translation', () {
    for (final entry in kRefusalSentences.entries) {
      final en = entry.value;
      final ar = translations[en];
      expect(ar, isNotNull, reason: 'no Arabic for ${entry.key}: $en');
      expect(ar!.trim(), isNotEmpty);
      expect(
        ar,
        isNot(en),
        reason: 'the Arabic for ${entry.key} is the English',
      );
    }
  });
}
