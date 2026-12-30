// The columns a removed beam leaves standing on their own.
//
// A span taken out of a line is two runs. The columns at its ends are still
// columns, and nothing on the drawing said so - a man counted beams to find
// out. This is the rule the ring is drawn from, and it is a count, not a look:
// the two columns at the ends of the gap, and no others.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';

BuildingModel _model({
  List<(bool, int, int)>? gaps,
  List<(int, int)>? columns,
}) => BuildingModel(
  xSpans: const <double>[5, 5, 5],
  ySpans: const <double>[6, 6],
  floors: 2,
  beamGaps: gaps,
  columnCrossings: columns,
);

void main() {
  test('a whole grid leaves no column stranded', () {
    expect(_model().columnsMissingBeam, isEmpty);
  });

  test('a gap strands the two columns at its ends, and only those', () {
    final BuildingModel m = _model(gaps: <(bool, int, int)>[(true, 1, 1)]);
    // The line at y = 6, its middle span: between x = 5 and x = 10.
    expect(m.columnsMissingBeam, <String>{'col:1,1', 'col:2,1'});
  });

  test('an edge column with one of its two beams gone is stranded too', () {
    // The first span of the line at y = 6: the column at x = 0 is an edge
    // column, and the beam it lost is one of the two it had.
    final BuildingModel m = _model(gaps: <(bool, int, int)>[(true, 1, 0)]);
    expect(m.columnsMissingBeam, contains('col:0,1'));
    expect(m.columnsMissingBeam.length, 2,
        reason: 'the two ends of the one span that went');
  });

  test('a column that is not there is not reported stranded', () {
    // The column at (1,1) is taken out of the project, and the span beside it
    // goes with it: a crossing with no column has nothing to mark.
    final BuildingModel m = _model(
      gaps: <(bool, int, int)>[(true, 1, 1)],
      columns: <(int, int)>[
        for (var j = 0; j < 3; j++)
          for (var i = 0; i < 4; i++)
            if (!(i == 2 && j == 1)) (i, j),
      ],
    );
    // (1,1) and (3,1) each lost a beam to the removed column; the crossing at
    // (2,1) has no column at all, and a column that is not there cannot be
    // standing on its own.
    expect(m.columnsMissingBeam, <String>{'col:1,1', 'col:3,1'});
  });

  test('a line with every span out leaves its columns named, not silent', () {
    final BuildingModel m = _model(gaps: <(bool, int, int)>[
      for (var k = 0; k < 3; k++) (true, 1, k),
    ]);
    expect(m.columnsMissingBeam, <String>{
      'col:0,1',
      'col:1,1',
      'col:2,1',
      'col:3,1',
    });
  });
}
