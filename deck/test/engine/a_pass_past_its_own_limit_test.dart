// A row the engine called a pass, whose own number is past its own limit.
//
// The board prints two numbers from two sources: the headline is the largest
// ratio among the pass and fail rows, and the count under it is the number of
// rows the engine called fail. So one row carrying `pass` at 132 % prints
// «132 %» over «0 over its limit» - both true, and the pair reads as a
// contradiction because the verdict is the wrong half.
//
// The comparison is between two numbers the row already holds, so the guard is
// cheap. The tolerance is the arithmetic's, not the count's: 1e-9 is a double
// rounding, and a row at 1.01 is a defect rather than a tolerance.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/results/check.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

const double _tolerance = 1e-9;

void main() {
  test('no row is a pass with a ratio above one', () {
    final AppState app = AppState();
    addTearDown(app.dispose);
    app.openProject(referenceProject());
    final List<ElementCheck> rows = checksForModel(app.reading()!);
    expect(rows, isNotEmpty, reason: 'the reference building made no rows');

    final List<String> over = <String>[];
    for (final ElementCheck r in rows) {
      if (r.check.verdict != CheckVerdict.pass) continue;
      final double? ratio = r.check.ratio;
      if (ratio == null) continue;
      if (ratio > 1 + _tolerance) {
        over.add('${r.elementId}/${r.check.id}: verdict pass, ratio '
            '${ratio.toStringAsFixed(4)}, value ${r.check.value}, '
            'limit ${r.check.limit}');
      }
    }
    expect(over, isEmpty,
        reason: 'a row called a pass whose number is past its own limit: the '
            'board prints its ratio as the highest utilisation and counts zero '
            'failures beside it. ${over.length} row(s):\n${over.join('\n')}');
  });
}
