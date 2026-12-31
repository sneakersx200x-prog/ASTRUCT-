// A project that has not filled in its inputs is a project the reader must be
// told about by name. `ConcreteQuantities.of` built a message with
// `footings.refusal!` inside a `gapIf(...)` argument - evaluated before the
// test, so a project with no refusal at all threw a null-check and the whole
// reading died instead of reporting the gap.
import 'package:astruct/data/reference_project.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a project with almost nothing entered still returns a reading', () {
    final Project base = referenceProject();
    final Project bare = Project(
      name: 'bare',
      modules: <String, Map<String, dynamic>>{
        'model': base.modules['model']!,
      },
    );
    final app = AppState();
    app.openProject(bare);
    late final Object? reading;
    expect(() => reading = app.reading(), returnsNormally);
    // And it is a reading, not a silent null: the project has geometry.
    expect(reading, isNotNull);
  });

  test('no gap message dereferences a nullable inside its own argument', () {
    // `gapIf(test, message)` takes a String, so `message` is built before the
    // test runs: a `!` in there throws for every project the test would have
    // excluded. The guard is on the source because the crash needs a project
    // whose footings were skipped and whose refusal is null - a state the
    // reference building never reaches, so a behavioural test would pass over
    // the defect.
    final String source = File(
      'lib/engine/design/quantities/concrete_quantities.dart',
    ).readAsStringSync();
    final List<String> offenders = <String>[
      for (final String line in source.split('\n'))
        if (!line.trimLeft().startsWith('//') &&
            (line.contains('refusal!') || line.contains('skipped!')))
          line.trim(),
    ];
    expect(offenders, isEmpty,
        reason: 'a gap message dereferences a nullable: ${offenders.join(" | ")}');
  });
}
