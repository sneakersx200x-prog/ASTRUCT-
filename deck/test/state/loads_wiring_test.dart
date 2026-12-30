import 'package:flutter_test/flutter_test.dart';
import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/state/app_state.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_store.dart';
import 'package:astruct/engine/input/project/storage_keys.dart';

/// The project's own loads reach the model, and a project without them has no
/// design load at all.
///
/// Two buildings with different loads must produce two different design loads.
/// A building with no loads entered must produce none - not the sheet's 12.853,
/// which is what every project used to design on because the load model was
/// filled with the reference building and `computeLoads` was never called.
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
  Future<void> write(String name, String contents) async => held[name] = contents;
}

Project _geometry() => Project(name: 'p')..put(StorageKey.modelXSpans, <double>[5, 5, 5])
  ..put(StorageKey.modelYSpans, <double>[6, 6])
  ..put(StorageKey.modelFloors, 3)
  ..put(StorageKey.modelStoreyHeights, <double>[3.0, 3.0, 3.0])
  ..put(StorageKey.modelColumnSideM, 0.5)
  ..put(StorageKey.modelBeamWidthM, 0.25)
  ..put(StorageKey.modelSlabThicknessM, 0.14);

Project _withLoads({required double live, required double finishes}) => _geometry()
  ..put(StorageKey.loadsGConc, 25.0)
  ..put(StorageKey.loadsFinishes, finishes)
  ..put(StorageKey.loadsPlaster, 0.5)
  ..put(StorageKey.loadsPartitions, 1.2)
  ..put(StorageKey.loadsExtra, 0.3)
  ..put(StorageKey.loadsRoofFinishes, 1.5)
  ..put(StorageKey.loadsLive, live)
  ..put(StorageKey.loadsRoofLive, 1.0);

AppState _open(Project p) {
  final AppState state = AppState(store: ProjectStore(files: _MemoryFiles()));
  state.openProject(p);
  return state;
}

void main() {
  test('two projects with different loads design on different numbers', () {
    final double? a = _open(_withLoads(live: 2.0, finishes: 1.5)).model!.designLoadKnm2;
    final double? b = _open(_withLoads(live: 5.0, finishes: 3.0)).model!.designLoadKnm2;
    expect(a, isNotNull);
    expect(b, isNotNull);
    expect(a == b, isFalse, reason: 'the project loads did not reach the model');
    // 1.4 x (0.14 x 25 + 1.5 + 0.5 + 1.2 + 0.3) + 1.6 x 2.0
    expect(a, closeTo(1.4 * (3.5 + 3.5) + 1.6 * 2.0, 1e-9 * a!.abs() + 1e-12));
  });

  test('a project with no loads has no design load, not the sheet number', () {
    final model = _open(_geometry()).model!;
    expect(model.designLoadKnm2, isNull);
    expect(model.loads.factoredKnm2, isNull);
  });

  test('the reference building is not what a bare project carries', () {
    final model = _open(_geometry()).model!;
    expect(model.loads.concreteKnm3, isNot(25.0));
    expect(model.loads.wallKnm, 0);
  });
}
