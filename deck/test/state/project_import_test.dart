import 'package:astruct/engine/input/project/project.dart';
import 'package:astruct/engine/input/project/project_export.dart';
import 'package:astruct/state/project_files.dart';
import 'package:astruct/state/project_import.dart';
import 'package:astruct/state/project_store.dart';
import 'package:flutter_test/flutter_test.dart';

/// Writing an import onto the phone, after the question has been asked.
class _MemoryFiles implements ProjectFiles {
  final Map<String, String> files = <String, String>{};

  @override
  String get path => '/memory';

  @override
  Future<void> delete(String name) async => files.remove(name);

  @override
  Future<bool> exists(String name) async => files.containsKey(name);

  @override
  Future<List<String>> names() async => files.keys.toList();

  @override
  Future<String> read(String name) async => files[name]!;

  @override
  Future<void> write(String name, String contents) async {
    files[name] = contents;
  }
}

Project _p(String id, String name, {DateTime? modified}) {
  final Project p = Project(
    name: name,
    id: id,
    created: DateTime(2026, 12, 1),
    modified: modified ?? DateTime(2026, 12, 20, 10),
  );
  p.modules['model'] = <String, dynamic>{'floors': 4, 'slabThicknessMm': 140};
  return p;
}

void main() {
  late _MemoryFiles files;
  late ProjectStore store;

  setUp(() {
    files = _MemoryFiles();
    store = ProjectStore(files: files);
  });

  test('a project that is not on the phone is written whole', () async {
    final Project incoming = _p('a', 'عمارة');
    final ImportPlan plan = planImport(<Project>[incoming], <Project>[]);
    final ImportOutcome out = await applyImport(store, plan);
    expect(out.added, 1);
    expect(out.ok, isTrue);
    final Project back = await store.read('a.json');
    expect(back.toJson(), equals(incoming.toJson()));
  });

  test('an import does not restamp the project as edited today', () async {
    // `modified` is what tells two copies apart. A save stamps "now" because
    // saving is editing; an import is not editing, and a stamp would make every
    // imported project look newer than the phone's copy for ever after.
    final Project incoming = _p('a', 'عمارة', modified: DateTime(2026, 12, 2, 7));
    await applyImport(store, planImport(<Project>[incoming], <Project>[]));
    final Project back = await store.read('a.json');
    expect(back.modified, DateTime(2026, 12, 2, 7));
  });

  test('an older copy from the file replaces the phone copy only when asked',
      () async {
    final Project onPhone = _p('a', 'عمارة', modified: DateTime(2026, 12, 25));
    await store.writeAsIs(onPhone);
    final Project fromFile = _p('a', 'عمارة', modified: DateTime(2026, 12, 2));
    fromFile.modules['model']!['floors'] = 7;

    final ImportPlan plan = planImport(<Project>[fromFile], <Project>[onPhone]);
    // Nothing is written by planning.
    expect((await store.read('a.json')).modules['model']!['floors'], 4);
    expect(plan.needsConfirmation, isTrue);

    final ImportOutcome out = await applyImport(store, plan);
    expect(out.replaced, 1);
    expect((await store.read('a.json')).modules['model']!['floors'], 7);
  });

  test('a different project with the same name comes in beside it, not on it',
      () async {
    final Project onPhone = _p('a', 'عمارة');
    await store.writeAsIs(onPhone);
    final Project fromFile = _p('b', 'عمارة');
    final ImportPlan plan = planImport(<Project>[fromFile], <Project>[onPhone]);
    final ImportOutcome out = await applyImport(store, plan);
    expect(out.renamed, 1);
    expect(files.files.containsKey('a.json'), isTrue);
    final List<Project> all = await store.list();
    expect(all.length, 2);
    expect(all.any((Project p) => p.name == 'عمارة (2)'), isTrue);
  });

  test('a store that cannot write names the project that did not land',
      () async {
    final _RefusingFiles refusing = _RefusingFiles(files);
    final ProjectStore broken = ProjectStore(files: refusing);
    final ImportOutcome out = await applyImport(
      broken,
      planImport(<Project>[_p('a', 'عمارة')], <Project>[]),
    );
    expect(out.ok, isFalse);
    expect(out.failures.single, contains('عمارة'));
  });
}

class _RefusingFiles implements ProjectFiles {
  _RefusingFiles(this.inner);

  final ProjectFiles inner;

  @override
  String get path => inner.path;

  @override
  Future<void> delete(String name) => inner.delete(name);

  @override
  Future<bool> exists(String name) => inner.exists(name);

  @override
  Future<List<String>> names() => inner.names();

  @override
  Future<String> read(String name) => inner.read(name);

  @override
  Future<void> write(String name, String contents) async {
    throw StateError('no space left on device');
  }
}
