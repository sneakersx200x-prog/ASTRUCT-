// How many members of the reference building change their cover when the
// durability condition is set: the number the change is judged on.
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/covers/cover_inputs.dart';
import 'package:astruct/engine/input/covers/durability_table.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_inputs.dart';

Map<String, double> _covers(Project p) {
  final ProjectInputs i = ProjectInputs(project: p);
  final CoverInputs c = coverInputs(i);
  return <String, double>{
    'slab': c.slab.governingCoverMm,
    'beam': c.beam.governingCoverMm,
    'column': c.column.governingCoverMm,
    'footing': c.footing.governingCoverMm,
  };
}

void main() {
  test('durability: how many members change', () {
    final Project base = referenceProject();
    final Map<String, double> before = _covers(base);
    print('BASE ${before}');
    print('conditions ${kDurabilityConditions.length}');
    for (final DurabilityCondition d in kDurabilityConditions) {
      final Project p = referenceProject();
      p.setValue('cover', kDurabilityConditionKey, d.id);
      final Map<String, double> after = _covers(p);
      final List<String> moved = <String>[
        for (final String k in before.keys)
          if ((after[k]! - before[k]!).abs() > 1e-9)
            '$k ${before[k]}->${after[k]}',
      ];
      print('${d.id.padRight(26)} ${moved.length} ${moved.join(", ")}');
    }
  });
}
