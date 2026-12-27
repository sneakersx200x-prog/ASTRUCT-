// The cover verdict answers two different questions, and used to answer one.
//
// "The durability cover is not set" is a question for the engineer. "The cover
// provided is less than the fire requirement" is a problem with the section.
// Both came out as REVIEW, so a slab 5 mm short of the fire cover read as a
// value nobody had entered - and REVIEW is what a screen shows when it does not
// know, so nobody went looking.
//
// MAX(durability, fire) still cannot be taken while one leg is missing: the
// greater of a number and an unknown is not a number. But a known leg that the
// cover already falls short of decides the verdict on its own, because the
// greater of the two cannot be smaller than it.

import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/design/slab/slab_engine.dart';

/// The cover verdict row, by its own name.
Computed _verdict(SlabInputs i) =>
    i.results.firstWhere((Computed c) => c.label.contains('Cover verdict'));

SlabInputs _slab({required double cover, double? durability}) => SlabInputs(
  fcu: 30,
  fy: 400,
  cover: cover,
  barDiameter: 10,
  thickness: 140,
  durabilityCoverMm: durability,
);

void main() {
  test('a cover short of the fire requirement fails, with the durability leg unset', () {
    final Computed v = _verdict(_slab(cover: 20));
    // The number and the state are separate fields now: the row prints
    // '20.0 < 25' in red with FAIL under it, instead of a FAIL word inside a
    // value the screen then has to colour by reading.
    expect(v.value, '20.0 < 25');
    expect(v.state, Verification.fail);
    expect(v.formula, 'slab.cover.fireRequirement');
  });

  test('a cover that meets the fire leg, with durability unset, stays open', () {
    final Computed v = _verdict(_slab(cover: 30));
    expect(v.value, 'REVIEW');
    expect(v.formula, 'slab.cover.oneLegUnknown');
    expect(v.state, Verification.review);
  });

  test('the durability leg decides too, and passes when both are met', () {
    expect(_verdict(_slab(cover: 30, durability: 35)).state, Verification.fail);
    expect(_verdict(_slab(cover: 40, durability: 35)).value, 'PASS');
  });
}
