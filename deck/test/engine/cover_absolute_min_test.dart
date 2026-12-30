// The floor is the environment's number, not a table of four invented ones.
//
// `cover_inputs.dart` used to carry 15 for a slab, 20 for a beam and a column
// and 40 for a footing, and `coverGoverns` was called with `absoluteMinMm: 0`
// from its only caller, so `belowAbsoluteMinimum` never once returned true.
// The four numbers are gone and the floor is now the durability cover read off
// tables (2-21) to (2-23). These tests pin that: a cover under the environment's
// number is flagged, one at or above it is not, and a project with no
// environment stated claims no floor rather than a made-up one.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/input/covers/cover_inputs.dart';

CoverField _field({required double mm, required double floorMm}) => CoverField(
      key: 'slab',
      label: 'Slab cover',
      mm: mm,
      fireMinimumMm: 0,
      table: 'test',
      absoluteMinimumMm: floorMm,
      sourceCell: 'Inputs!C32',
      durabilityMinimumMm: floorMm,
    );

void main() {
  test('a slab cover of 15 under an environment floor of 25 is flagged', () {
    final CoverField f = _field(mm: 15, floorMm: 25);
    expect(f.durabilitySet, isTrue);
    expect(f.belowAbsoluteMinimum, isTrue);
  });

  test('the sheet\'s own 25 on a floor of 25 is not flagged', () {
    final CoverField f = _field(mm: 25, floorMm: 25);
    expect(f.belowAbsoluteMinimum, isFalse);
  });

  test('a cover above the floor is not flagged', () {
    final CoverField f = _field(mm: 30, floorMm: 25);
    expect(f.belowAbsoluteMinimum, isFalse);
  });

  test('no environment stated claims no verdict instead of passing quietly', () {
    // The floor is the environment's number. With no environment stated the
    // field says so through durabilitySet, and the card prints the
    // "no durability verdict is claimed" line, rather than a floor of zero
    // that would read as a pass.
    final CoverField f = _field(mm: 15, floorMm: 0);
    expect(f.durabilitySet, isFalse);
    expect(f.belowAbsoluteMinimum, isFalse);
  });
}
