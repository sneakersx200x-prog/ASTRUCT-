// Who builds a building, and with whose loads.
//
// `BuildingModel(` with no `loads:` gets `LoadModel.none` - a building with no
// loads, which designs nothing on another building's numbers. That is a
// fixture, not a door into the project's loads: `model_without_loads_test` is
// about the refusal, and four others measure geometry on a building that has
// no loads at all. They are listed in `no_loads_buildings.txt`, one line each
// with the reason, so the list can be read and can shrink.
//
// The thing worth counting is the other kind: a building built with loads that
// did not come from the project. `loadsOfProject` is the one reader of the
// project's loads; a construction that states anything else joins the register
// with its reason, and a new one is a decision somebody makes.
//
// The earlier version of this guard counted every `BuildingModel(` and allowed
// one. It went red at five while four of the five were buildings with no loads
// on purpose - the guard was measuring the fixture, not the defect.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The one place a project's loads are read.
const String _projectLoads = 'loadsOfProject(';

/// The second reader, for a caller that has already worked out the thickness.
const String _projectInputs = 'loadsInputsOf(';

final RegExp _build = RegExp(r'(?<!\.)BuildingModel\(');

/// The argument text of the construction that starts at [open], the index of
/// its `(`. Balanced, so a nested call does not end it early.
String _arguments(String src, int open) {
  var depth = 0;
  for (var i = open; i < src.length; i++) {
    final String c = src[i];
    if (c == '(') depth++;
    if (c == ')') {
      depth--;
      if (depth == 0) return src.substring(open + 1, i);
    }
  }
  return src.substring(open + 1);
}

/// path -> reason, from the register. A line with no reason is not an entry.
Map<String, String> _register(List<String> problems) {
  final File f = File('test/engine/no_loads_buildings.txt');
  final Map<String, String> out = <String, String>{};
  for (final String line in f.readAsLinesSync()) {
    if (line.trim().isEmpty || line.trimLeft().startsWith('#')) continue;
    final List<String> parts = line.split('|');
    if (parts.length < 3 || parts[2].trim().isEmpty) {
      problems.add('$line: a line with no reason is an entry nobody can review');
      continue;
    }
    out[parts[0].trim()] = parts[2].trim();
  }
  return out;
}

void main() {
  test('a building is built on the project\'s loads, or is on the register',
      () {
    final List<String> problems = <String>[];
    final Map<String, String> registered = _register(problems);
    final Set<String> seen = <String>{};
    for (final FileSystemEntity e in Directory('test').listSync(recursive: true)) {
      if (e is! File || !e.path.endsWith('.dart')) continue;
      // These two hold `BuildingModel(` as text: they are the guards that
      // search for it, and a file that quotes a pattern is not a use of it.
      if (e.path.endsWith('building_model_direct_uses_test.dart')) continue;
      if (e.path.endsWith('no_sample_building_guard_test.dart')) continue;
      if (e.path.endsWith('no_for_tests_in_lib_test.dart')) continue;
      final String src = e.readAsStringSync();
      for (final RegExpMatch m in _build.allMatches(src)) {
        final String args = _arguments(src, m.end - 1);
        final bool fromProject =
            args.contains(_projectLoads) || args.contains(_projectInputs);
        if (fromProject) continue;
        final bool statesLoads = RegExp(r'\bloads\s*:').hasMatch(args);
        // A registered building is allowed either way: the register says why
        // this one has no loads, or why the loads it states are its own.
        if (registered.containsKey(e.path)) {
          seen.add(e.path);
          continue;
        }
        problems.add('${e.path}: ${statesLoads ? 'states loads that are not '
            'the project\'s' : 'builds a building with no loads'} and is not on '
            'the register');
      }
    }
    expect(problems, isEmpty,
        reason: 'a building designed on loads that are not the project\'s is a '
            'wrong number that reads as a real one. Read the loads with '
            'loadsOfProject, or add the file to no_loads_buildings.txt with the '
            'reason the building has none');
  });

  test('every line on the register still builds a building', () {
    final List<String> problems = <String>[];
    final Map<String, String> registered = _register(problems);
    registered.forEach((String path, String why) {
      final File f = File(path);
      if (!f.existsSync() || !_build.hasMatch(f.readAsStringSync())) {
        problems.add('$path: no longer builds a building');
      }
    });
    expect(problems, isEmpty,
        reason: 'a stale line is a list that never shrinks, and it hides the '
            'next building that arrives');
  });
}
