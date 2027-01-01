// One door into the chain's inputs.
//
// `LoadsInputs` is what the areal chain is given, and it carries the floor too:
// the slab's kind, its ribs and the block's density. Four files used to build
// one of their own from the same project cells, and only one of them passed the
// floor - so the loads page, the service ratio and the bridge each weighed a
// hollow floor as solid concrete while the design weighed it as hollow. The
// page read 7.50 where the design read 5.56, on the one screen the engineer
// looks at.
//
// This guard does not forbid the other doors - the workbook bridge reads his
// sheet and not the project, and the reference building is a fixture - it
// forbids a new one arriving with a feature, and it pins the floor to the one
// file that reads it.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The files allowed to build the chain's inputs. Each has a reason, and a new
/// file joins this list with its own.
const Map<String, String> allowed = <String, String>{
  'lib/engine/input/loads/loads_inputs.dart':
      'the class itself, and the sheet\'s reference fixture',
  'lib/engine/design/model/loads_of_project.dart':
      'the one reader of the project: the loads, the floor and the walls',
  'lib/engine/design/loads/loads_engine.dart':
      'the bridge reads his workbook\'s cells, not the project',
  'lib/plate_kernel/bridge/reference_building.dart':
      'the bridge\'s reference building, which is a solid floor by definition',
};

final RegExp _door = RegExp(r'\bLoadsInputs\s*\(');

void main() {
  test('no file builds the chain\'s inputs outside the list', () {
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
        reason: 'a second builder of the chain\'s inputs is a second answer to '
            'what a square metre of floor weighs, and the one that forgets the '
            'floor reads a hollow slab as solid concrete. Add it to the list '
            'above with the reason it exists, or build it where it is built');
  });

  test('every listed file still builds one', () {
    // A stale entry hides the next one: a file that stopped building inputs is
    // a name nobody checks any more.
    final List<String> stale = <String>[];
    allowed.forEach((String path, String why) {
      final File f = File(path);
      if (!f.existsSync() || !_door.hasMatch(f.readAsStringSync())) {
        stale.add(path);
      }
    });
    expect(stale, isEmpty, reason: 'these entries no longer build the inputs');
  });

  test('the floor is passed in exactly one place', () {
    // The defect this guards is not a second builder on its own: it is a second
    // builder that does not pass the floor. One file names the slab's kind, and
    // a second one that does is a decision somebody makes.
    final List<String> withFloor = <String>[];
    for (final FileSystemEntity e in Directory('lib').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      final String src = e.readAsStringSync();
      if (!_door.hasMatch(src)) continue;
      if (src.contains('slabKind:')) withFloor.add(e.path);
    }
    expect(withFloor, <String>['lib/engine/design/model/loads_of_project.dart'],
        reason: 'the floor is read from the project in one place, or two '
            'readers disagree about which floor the building has');
  });
}
