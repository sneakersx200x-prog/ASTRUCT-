// The stair's cover is not a default.
//
// `StairInput.fromJson` filled a missing cover with
// `const CoverInputs().slab.governingCoverMm` - 20 mm - whatever the project's
// fire and durability tables asked. The cover goes straight into d and into the
// steel, so a stair designed on 20 mm against a real cover of 30 was a stair
// with 10 mm more effective depth than it has, and less steel than it needs.
// `StairCover.forStair` existed and nothing called it.
import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/stair/stair_engine.dart';

void main() {
  test('a saved stair with no cover comes back with no cover, not 20', () {
    final s = StairInput.fromJson(<String, dynamic>{
      'goingMm': 300,
      'riserMm': 175,
      'flightWidthM': 1.2,
      'thicknessMm': 150,
      'fcu': 30,
      'fy': 400,
    });
    expect(
      s.coverMm,
      isNull,
      reason: 'the cover is a project input, and 20 mm was a value nobody gave',
    );
  });

  test('and the stair names it in missing', () {
    final s = StairInput.fromJson(<String, dynamic>{
      'goingMm': 300,
      'riserMm': 175,
      'flightWidthM': 1.2,
      'thicknessMm': 150,
      'fcu': 30,
      'fy': 400,
    });
    expect(s.missing, contains('the cover to the reinforcement'));
  });

  test('a cover that is saved is kept, and is not replaced', () {
    final s = StairInput.fromJson(<String, dynamic>{'coverMm': 35});
    expect(s.coverMm, 35);
    expect(s.missing, isNot(contains('the cover to the reinforcement')));
  });
}
