// The case that governs a column, on the column's own row.
//
// The space frame names the case behind every joint moment, the record carries
// it into JointMoment.caseX/caseY, and nothing read it: a column designed by
// the seismic case printed its moment with no case beside it, which is the same
// defect as a number with no clause one layer up.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every column carries the case its design moment came from, or says '
      'why it has none', () {
    final app = AppState();
    app.openProject(referenceProject());
    final rows = checksForModel(app.reading()!)
        .where((r) => r.elementKey == 'Column {0}' && r.check.id == 'column_governing_case')
        .toList();
    expect(rows, isNotEmpty);
    for (final row in rows) {
      // Either the case is named, or the row says the design fell back to the
      // plane frame. A blank row is what this guard exists to stop.
      expect(
        row.check.fillInEn!.isNotEmpty || row.check.verdict.name == 'notComputed',
        isTrue,
        reason: '${row.elementId} printed neither a case nor a reason',
      );
    }
    // And at least one column actually names a case: a list where every row
    // says "no lateral case" on a project that has one is a list that passes
    // while the name is still being dropped.
    expect(rows.where((r) => (r.check.fillInEn ?? '').isNotEmpty), isNotEmpty,
        reason: 'no column on a project with a seismic run named its case');
  });
}
