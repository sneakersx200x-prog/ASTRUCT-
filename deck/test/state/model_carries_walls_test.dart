// The app's own model carries the project's walls.
//
// `AppState._buildModel` built the BuildingModel field by field and never read
// the walls: every screen that designs from the model designed a building with
// no walls in it, so a wall the project holds never reached a design, a
// schedule or a total. The plate and the 3D read the walls through
// `modelFor3D`; this is the same reading, on the path the screens use.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astruct/engine/design/model/building_model.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';

class _MemoryFiles implements ProjectFiles {
  final Map<String, String> held = <String, String>{};
  @override
  String get path => '(memory)';
  @override
  Future<void> delete(String name) async => held.remove(name);
  @override
  Future<bool> exists(String name) async => held.containsKey(name);
  @override
  Future<List<String>> names() async => held.keys.toList();
  @override
  Future<String> read(String name) async => held[name]!;
  @override
  Future<void> write(String name, String contents) async =>
      held[name] = contents;
}

Project _project() {
  final Project p = Project(name: 'with walls');
  p.setValue('model', 'xSpans', <double>[5.0, 5.0]);
  p.setValue('model', 'ySpans', <double>[4.0]);
  p.setValue('model', 'floors', 2);
  p.setValue('model', 'storeyHeights', <double>[3.0, 3.0]);
  p.setValue('model', 'columnSideM', 0.4);
  p.setValue('model', 'beamWidthM', 0.25);
  p.setValue('model', 'slabThicknessM', 0.14);
  p.modules['walls'] = <String, dynamic>{
    'rows': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'W1',
        'x0': 0.0,
        'y0': 0.0,
        'x1': 10.0,
        'y1': 0.0,
        't': 200.0,
        'h': 3000.0,
        'level': 0,
      },
      <String, dynamic>{
        'id': 'W2',
        'x0': 0.0,
        'y0': 0.0,
        'x1': 0.0,
        'y1': 4.0,
        't': 200.0,
        'h': 3000.0,
        'level': 0,
      },
    ],
    'loads': <String, dynamic>{
      'W1': <String, dynamic>{'seismic': true},
      'W2': <String, dynamic>{'seismic': false},
    },
  };
  return p;
}

void main() {
  test('the model the app builds holds the project walls', () {
    final AppState s = AppState(
      isAr: false,
      themeMode: ThemeMode.light,
      webFonts: false,
      store: ProjectStore(files: _MemoryFiles()),
    );
    addTearDown(s.dispose);
    s.openProject(_project());
    final BuildingModel? m = s.model;
    expect(m, isNotNull, reason: 'the project states every model input');
    final List<WallNode>? walls = m!.walls;
    expect(
      walls,
      isNotNull,
      reason:
          'the project holds two walls and the model has none: a wall the '
          'project holds that never reaches the model never reaches a design',
    );
    expect(walls!.map((WallNode w) => w.id).toList(), <String>['W1', 'W2']);
    // The seismic flag rides with the wall it belongs to: a wall the project
    // says is not part of the resisting system is in the building without
    // being in the analysis.
    expect(walls.first.seismicWall, isTrue);
    expect(walls.last.seismicWall, isFalse);
  });
}
