// A member that was not measured still has a row.
//
// The results page printed no line at all for the pile cap, the stair and the
// ties when they were not measured - so the reader took the list for the
// building. A row that says "not measured" and why is the fix; a row that is
// missing is the defect.
//
// The type carries the rule: a row with no volume must name its state, and the
// sentence it prints is the dictionary's, so the bill and the page cannot
// describe one state two ways.

import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/design/quantities/concrete_rows.dart';
import 'package:astruct/engine/design/quantities/quantity_reasons.dart';

void main() {
  test('a building with no cap gets a row that says which absence it is', () {
    final rows = pileCapRows(null, inProject: false);
    expect(rows, hasLength(1));
    expect(rows.single.volumeM3, isNull);
    expect(rows.single.missingId, 'pile_cap.not_in_building');
    expect(rows.single.missing,
        quantityReasonById('pile_cap.not_in_building')!.text);
  });

  test('a cap page with no cap gets the other sentence', () {
    final rows = pileCapRows(null, inProject: true);
    expect(rows.single.missingId, 'pile_cap.not_set');
    expect(rows.single.missing, quantityReasonById('pile_cap.not_set')!.text);
  });

  test('no tie-beam design is a row, not an empty list', () {
    final rows = tieBeamRows(null);
    expect(rows, hasLength(1));
    expect(rows.single.missingId, 'tie_beams.not_designed');
    expect(rows.single.volumeM3, isNull);
  });

  test('no marked stair bay is a row, not an empty list', () {
    final rows = stairRows(BuildingModel.forTests(
      xSpans: const <double>[5],
      ySpans: const <double>[6],
      floors: 3,
      slabThicknessM: 0.14,
      columnSideM: 0.5,
      beamWidthM: 0.25,
    ));
    expect(rows, hasLength(1));
    expect(rows.single.missingId, 'stair.no_cell_marked');
    expect(rows.single.volumeM3, isNull);
  });

  test('the rows of a measured part still add up to it', () {
    final rows = <ConcreteRow>[
      const ConcreteRow(
        id: 'a',
        partId: 'p',
        member: 'a',
        section: '',
        volumeM3: 1.5,
      ),
      const ConcreteRow(
        id: 'b',
        partId: 'p',
        member: 'b',
        section: '',
        missing: 'not measured',
        missingId: 'pile_cap.not_set',
      ),
    ];
    expect(rowsSum(rows), closeTo(1.5, 1e-12),
        reason: 'a row that was not measured adds nothing, and is not a zero');
  });
}
