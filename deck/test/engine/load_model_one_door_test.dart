// One door into the loads.
//
// `LoadModel` can be built four ways - the constructor, `of`, `reference` and
// `none` - and `copyWith` can rewrite it. That is five ways to write the one
// object the dead load, the design load and the bill all read. Today they agree;
// a fifth door that starts writing its own number is exactly how the slab came
// to be designed at 140 mm and weighed at 180.
//
// This guard does not forbid the doors - they exist for real reasons: a
// project's loads, a project with none, the reference building the bridge
// carries. It forbids a NEW file from opening one without being added here, so
// a sixth door is a decision somebody makes rather than something that arrives
// with a feature.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The files allowed to build a `LoadModel`. Each has a reason, and a new file
/// joins this list with its own.
const Map<String, String> allowed = <String, String>{
  'lib/engine/input/loads/load_model.dart': 'the class itself',
  // The one builder moved here from `app_state.dart`, and the list kept the old
  // name: the guard then reported a door that had not moved and stopped
  // reporting the file that had it. Same one door, new address.
  'lib/engine/design/model/loads_of_project.dart':
      'the one builder: the project\'s loads, or none',
  'lib/engine/design/model/building_model.dart':
      'folds a handed-in thickness into the loads it was given',
  'lib/plate_kernel/bridge/reference_building.dart':
      'the bridge\'s own reference building',
};

final RegExp _door = RegExp(
  r'\bLoadModel\s*(\(|\.of\s*\(|\.reference\s*\(|\.none\s*\(|\.copyWith\s*\()',
);

void main() {
  test('no file builds a LoadModel outside the list', () {
    final List<String> opened = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      if (allowed.containsKey(e.path)) continue;
      final String src = e.readAsStringSync();
      for (final RegExpMatch m in _door.allMatches(src)) {
        opened.add('${e.path}: ${m.group(0)}');
      }
    }
    expect(opened, isEmpty,
        reason: 'a new door into the loads is a second writer of the numbers '
            'every element is designed on. Add it to the list above with the '
            'reason it exists, or build the loads where they are already built');
  });

  test('every listed file still opens a door', () {
    // A stale entry hides the next one: a file that stopped building loads is a
    // name nobody checks any more.
    final List<String> stale = <String>[];
    allowed.forEach((String path, String why) {
      final File f = File(path);
      if (!f.existsSync()) {
        stale.add('$path is gone ($why)');
        return;
      }
      if (!_door.hasMatch(f.readAsStringSync())) {
        stale.add('$path no longer builds a LoadModel ($why)');
      }
    });
    expect(stale, isEmpty);
  });
}
