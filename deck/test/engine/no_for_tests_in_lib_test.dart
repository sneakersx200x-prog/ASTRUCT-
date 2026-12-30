// `forTests` is a test's name, not the app's.
//
// `BuildingModel.forTests()` fills the loads with the reference building so a
// test can measure something else on a known building. That is the same
// fallback the production constructor used to make in silence - it is honest in
// a test and it is the defect in the app. This guard is what keeps the name on
// the test side: one call in `lib` and the fallback is back, wearing a name
// that sounds like it cannot be production.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lib never calls forTests', () {
    final List<String> calls = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String src = e.readAsStringSync();
      // The declaration lives in this file; a call anywhere else is the defect.
      if (e.path.endsWith('design/model/building_model.dart')) continue;
      if (src.contains('BuildingModel.forTests')) calls.add(e.path);
    }
    expect(calls, isEmpty,
        reason: 'a test-only fallback in the app is the reference building '
            'designed on in silence, under a name nobody questions');
  });

  test('and the tests do use it, so the name is not decoration', () {
    var files = 0;
    for (final FileSystemEntity e in Directory('test').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('no_for_tests_in_lib_test.dart')) continue;
      if (e.readAsStringSync().contains('BuildingModel.forTests(')) files++;
    }
    expect(files, greaterThan(20));
  });
}
