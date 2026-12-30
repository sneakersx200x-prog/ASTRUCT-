// How many tests still build a building with the production constructor.
//
// `BuildingModel.forTests()` says out loud that a test is measuring on the
// reference building's loads. The production constructor refuses a model with
// no loads, so a test that uses it must state its loads - which is the honest
// form. The number below is the count that is left, and it may fall, never rise:
// a test that writes a model by hand instead of `forTests` is a test whose
// building is not the one it says it is measuring.
//
// The count is one: `model_without_loads_test.dart`, whose whole subject is the
// production constructor's refusal.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Direct uses of `BuildingModel(` in `test/`. Lower it when a test converts;
/// a rise is a test that went back.
const int ceiling = 1;

final RegExp _direct = RegExp(r'(?<!\.)BuildingModel\(');

void main() {
  test('tests build a building through forTests, or state their loads', () {
    var count = 0;
    final List<String> where = <String>[];
    for (final FileSystemEntity e in Directory('test').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (e.path.endsWith('no_sample_building_guard_test.dart')) continue;
      if (e.path.endsWith('no_for_tests_in_lib_test.dart')) continue;
      if (e.path.endsWith('building_model_direct_uses_test.dart')) continue;
      final int n = _direct.allMatches(e.readAsStringSync()).length;
      if (n > 0) {
        count += n;
        where.add('${e.path}: $n');
      }
    }
    expect(count, lessThanOrEqualTo(ceiling),
        reason: 'a test that builds a model by hand is a test measuring on a '
            'building it did not describe. Convert it to `forTests`, or give it '
            'its own loads, and lower this number. Now: $where');
  });
}
