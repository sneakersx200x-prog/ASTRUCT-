// A row prints two numbers side by side, and the name is the only thing that
// says which is which. "Longitudinal steel, minimum" read as "the minimum is
// 1608" while 1608 was the steel provided and the floor was 1450.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/results/checks_for_model.dart';
import 'package:astruct/state/app_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the minimum-steel row says which number is which', () {
    final app = AppState();
    app.openProject(referenceProject());
    final row = checksForModel(app.reading()!)
        .firstWhere((r) => r.elementKey == 'Column {0}' && r.check.id == 'steel_min');
    expect(row.check.nameKey, 'Longitudinal steel against the minimum');
    // And both numbers are on the row: the steel provided, and the floor.
    expect(row.check.value, isNotNull);
    expect(row.check.limit, isNotNull);
    expect(row.check.value, greaterThan(row.check.limit!));
  });
}
