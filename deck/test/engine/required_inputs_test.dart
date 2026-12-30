// The card's rows, and the door on each one.
//
// The card is only worth its space if the button lands where the number is
// typed: a row that says "the storey height" and opens the dashboard again is a
// row that costs the reader a tap and teaches him the app is broken.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/required_inputs.dart';
import 'package:astruct/engine/results/source_ref.dart';

void main() {
  ElementCheck row(String element, String need, {bool notComputed = true}) =>
      ElementCheck(
        elementId: element,
        elementName: element,
        elementKey: 'Column {0}',
        elementCode: element,
        check: Check(
          id: 'test.needsInput',
          nameKey: 'a check',
          verdict: notComputed ? CheckVerdict.notComputed : CheckVerdict.pass,
          source: SourceRef.code201('8-8-2-4', page: 'p.151'),
          needsInput: need,
        ),
      );

  test('an input is counted from the rows that wait on it', () {
    final List<RequiredInput> inputs = requiredInputsFor(<ElementCheck>[
      row('C1', 'seismic.axialLoad'),
      row('C2', 'seismic.axialLoad'),
      row('C3', 'seismic.horizontalLoad'),
      row('C4', ''),
    ]);
    expect(inputs.length, 2);
    expect(inputs.first.id, 'seismic.axialLoad');
    expect(inputs.first.opens, 2);
    expect(inputs.first.elements, <String>['C1', 'C2']);
    expect(inputs.first.hasDoor, isTrue);
    expect(inputs.first.place!.navId, 'seismic');
  });

  test('the biggest comes first, and a hidden verdict before a hidden check',
      () {
    final List<RequiredInput> inputs = requiredInputsFor(<ElementCheck>[
      // C1 is judged by one row and blocked by another: the second input hides
      // a check on an element the reader can still judge.
      row('C1', '', notComputed: false),
      row('C1', 'seismic.friction'),
      // C2 has nothing computed at all: this input hides the element.
      row('C2', 'footing.selfWeight'),
    ]);
    // One row each: the tie is broken by the element's own state.
    expect(inputs.first.id, 'footing.selfWeight');
    expect(inputs.first.blocksVerdict, isTrue);
    expect(inputs.last.blocksVerdict, isFalse);
  });

  test('a building gap is named with its module and comes first', () {
    final List<RequiredInput> inputs = requiredInputsFor(
      <ElementCheck>[row('C1', 'seismic.axialLoad')],
      modelGaps: <String>['storeyHeights'],
    );
    expect(inputs.first.id, 'storeyHeights');
    expect(inputs.first.blocksBuilding, isTrue);
    expect(inputs.first.hasDoor, isTrue);
    expect(inputs.first.place!.navId, 'inputs');
    expect(inputs.first.label, isNot('storeyHeights'));
  });

  test('an input with no screen is reported, not printed as a row', () {
    final List<ElementCheck> rows = <ElementCheck>[row('C1', 'nobody.knows')];
    expect(requiredInputsFor(rows).single.hasDoor, isFalse);
    expect(requiredInputsWithoutDoor(rows), <String>['nobody.knows']);
  });
}
